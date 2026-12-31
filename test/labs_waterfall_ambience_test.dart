// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/labs_waterfall_ambience.dart';
import 'package:ocf_preview/managed_source_picker.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'original waterfall is deterministic, conservative stereo PCM and seamless',
    () {
      final samples = synthesizeWaterfallAmbienceV1();
      expect(
        sha256.convert(samples),
        sha256.convert(synthesizeWaterfallAmbienceV1()),
      );
      final data = ByteData.sublistView(samples);
      const frames = waterfallAmbienceRate * waterfallAmbienceSeconds;
      expect(samples.length, 44 + frames * 4);
      expect(String.fromCharCodes(samples.sublist(0, 4)), 'RIFF');
      expect(data.getUint16(22, Endian.little), 2);
      expect(data.getUint32(24, Endian.little), waterfallAmbienceRate);
      expect(data.getUint16(34, Endian.little), 16);

      var sumL = 0.0, sumR = 0.0, energyL = 0.0, energyR = 0.0;
      var cross = 0.0, peak = 0.0, deltaEnergy = 0.0;
      var lastL = 0.0, lastR = 0.0;
      final firstL = data.getInt16(44, Endian.little) / 32768;
      final firstR = data.getInt16(46, Endian.little) / 32768;
      final windows = <double>[];
      var windowEnergy = 0.0;
      for (var i = 0; i < frames; i++) {
        final l = data.getInt16(44 + i * 4, Endian.little) / 32768;
        final r = data.getInt16(46 + i * 4, Endian.little) / 32768;
        sumL += l;
        sumR += r;
        energyL += l * l;
        energyR += r * r;
        cross += l * r;
        peak = math.max(peak, math.max(l.abs(), r.abs()));
        if (i != 0)
          deltaEnergy += math.pow(l - lastL, 2) + math.pow(r - lastR, 2);
        lastL = l;
        lastR = r;
        windowEnergy += l * l + r * r;
        if ((i + 1) % waterfallAmbienceRate == 0) {
          windows.add(math.sqrt(windowEnergy / (2 * waterfallAmbienceRate)));
          windowEnergy = 0;
        }
      }
      final rms = math.sqrt((energyL + energyR) / (2 * frames));
      final correlation = cross / math.sqrt(energyL * energyR);
      final deltaRms = math.sqrt(deltaEnergy / (2 * (frames - 1)));
      final seam = math.max((firstL - lastL).abs(), (firstR - lastR).abs());
      expect(sumL / frames, closeTo(0, .00005));
      expect(sumR / frames, closeTo(0, .00005));
      expect(peak, lessThanOrEqualTo(math.pow(10, -13 / 20) + .00005));
      expect(rms, closeTo(math.pow(10, -27 / 20), .001));
      expect(correlation, inInclusiveRange(.15, .95));
      // Adjacent changes at the repeat boundary are typical broadband noise,
      // never a large discontinuity or silence. No wave-sized swells or taps.
      expect(seam, lessThan(4 * deltaRms));
      expect(
        windows.reduce(math.min) / windows.reduce(math.max),
        greaterThan(.75),
      );
      // Nonzero HF energy, with a substantial lower-mid body.
      expect(deltaRms / rms, inInclusiveRange(.2, 1.5));
      print(
        'Waterfall RMS=$rms, peak=$peak, stereo correlation=$correlation, '
        'seam=$seam, adjacent RMS=$deltaRms, window ratio='
        '${windows.reduce(math.min) / windows.reduce(math.max)}',
      );
    },
  );

  testWidgets(
    'five localized labels; only explicitly enabled Labs picker shows waterfall',
    (tester) async {
      final root = await tester.runAsync(
        () => Directory.systemTemp.createTemp('waterfall-labels-'),
      );
      addTearDown(() => root!.delete(recursive: true));
      final library = ManagedLibrary(root!);
      final labels = {
        Locale('en'): 'Waterfall (synthesized)',
        Locale('es'): 'Cascada (sintetizada)',
        Locale('pt', 'BR'): 'Cachoeira (sintetizada)',
        Locale('fr'): 'Cascade (synthétisée)',
        Locale('zh', 'CN'): '瀑布（合成）',
      };
      for (final entry in labels.entries) {
        await tester.pumpWidget(
          MaterialApp(
            locale: entry.key,
            supportedLocales: labels.keys.toList(),
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Builder(
              builder: (context) => Text(waterfallAmbienceLabel(context)),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(entry.value), findsOneWidget);
      }
      Widget host(bool waterfall) => MaterialApp(
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Scaffold(
          body: ManagedSourcePresets(
            library: library,
            accepts: (_) => true,
            onSelected: (_) {},
            ambience: true,
            waterfall: waterfall,
          ),
        ),
      );
      await tester.pumpWidget(host(false));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('labs-waterfall-preset')), findsNothing);
      await tester.pumpWidget(host(true));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('labs-waterfall-preset')), findsOneWidget);
    },
  );

  test('real native managed import retains exact bytes and deduplicates without relabeling other roles', () async {
    final root = await Directory.systemTemp.createTemp('waterfall-native-');
    addTearDown(() => root.delete(recursive: true));
    final library = ManagedLibrary(root);
    final item = await importWaterfallAmbience(library);
    expect(item.role, MediaRole.ambience);
    expect(item.seconds, closeTo(waterfallAmbienceSeconds, .01));
    expect(item.title, waterfallAmbienceFilename);
    expect(
      await File(library.pathOf(item)).readAsBytes(),
      synthesizeWaterfallAmbienceV1(),
    );
    expect((await importWaterfallAmbience(library)).key, item.key);
    expect(await library.list(), hasLength(1));
    final other = ManagedLibrary(
      await Directory('${root.path}/other').create(),
    );
    await other.importFile(
      File(library.pathOf(item)),
      'same.wav',
      MediaRole.signalBed,
    );
    await expectLater(importWaterfallAmbience(other), throwsFormatException);
    expect((await other.list()).single.role, MediaRole.signalBed);
  }, skip: Platform.environment['OCF_VISUAL_MIX_PACED_NULL'] != '1');
}
