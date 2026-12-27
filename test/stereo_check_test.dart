// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart'
    show SynchronousFuture, ValueNotifier, ValueListenable;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/stereo_check.dart';
import 'package:ocf_preview/stereo_check_access.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/app_localizations_en.dart';

class _FixtureStrings extends AppLocalizationsEn {
  _FixtureStrings(this.values);
  final Map<String, String> values;

  @override
  String get stereoCheckPlayLeft => values['stereoCheckPlayLeft']!;
  @override
  String get stereoCheckPlayRight => values['stereoCheckPlayRight']!;
  @override
  String get stereoCheckLeftSent => values['stereoCheckLeftSent']!;
  @override
  String get stereoCheckRightSent => values['stereoCheckRightSent']!;
}

class _FixtureDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _FixtureDelegate(this.locale, this.values);
  final Locale locale;
  final Map<String, String> values;

  @override
  bool isSupported(Locale candidate) => candidate == locale;
  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture<AppLocalizations>(_FixtureStrings(values));
  @override
  bool shouldReload(_FixtureDelegate old) => values != old.values;
}

class _Audio implements StereoCheckAudio {
  final started = <StereoChannel>[];
  Completer<void>? ready;
  bool stopped = false;
  bool disposed = false;

  @override
  Future<bool> play(
    StereoChannel side, {
    required bool Function() canStart,
  }) async {
    await ready?.future;
    if (disposed || !canStart()) return false;
    started.add(side);
    return true;
  }

  @override
  void stop() => stopped = true;
  @override
  void dispose() => disposed = true;
}

Future<void> _open(
  WidgetTester tester,
  _Audio audio, {
  required bool Function() canPlay,
  ValueChanged<StereoChannel>? onToneStarted,
  TextDirection direction = TextDirection.ltr,
  _FixtureDelegate? fixture,
  ValueListenable<StereoCheckAccess>? access,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData.dark(),
      locale: fixture?.locale,
      supportedLocales: [
        const Locale('en'),
        if (fixture != null) fixture.locale,
      ],
      localizationsDelegates: [
        if (fixture != null) fixture,
        ...GlobalMaterialLocalizations.delegates,
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(2)),
        child: Directionality(textDirection: direction, child: child!),
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => StereoCheckPage(
                  audio: audio,
                  canPlay: canPlay,
                  access: access,
                  onToneStarted: onToneStarted,
                ),
              ),
            ),
            child: const Text('Open the stereo check'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open the stereo check'));
  await tester.pumpAndSettle();
}

void main() {
  test('stereo check respects mute and caps decoded-tone peak', () {
    expect(stereoCheckVolume(0), 0);
    expect(stereoCheckVolume(double.nan), 0);
    expect(stereoCheckVolume(.12), .12);
    expect(stereoCheckVolume(.4) * .125, closeTo(.04375, 1e-7));
    expect(stereoCheckVolume(1), .35);
  });

  for (final width in [320.0, 1280.0]) {
    testWidgets('stereo controls stay compact at width ${width.toInt()}', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await _open(tester, _Audio(), canPlay: () => true);
      final left = tester.getRect(
        find.widgetWithText(OutlinedButton, 'Play left tone'),
      );
      final right = tester.getRect(
        find.widgetWithText(OutlinedButton, 'Play right tone'),
      );
      expect(right.right - left.left, lessThanOrEqualTo(300));
      expect(left.height, greaterThanOrEqualTo(48));
      expect(right.height, greaterThanOrEqualTo(48));
      expect(left.height, right.height);
      expect(left.right, lessThan(right.left));
      expect(left.center.dy, right.center.dy);
      expect((left.left + right.right) / 2, closeTo(width / 2, 1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('optional offline check plays only the chosen side', (
    tester,
  ) async {
    final audio = _Audio();
    final recorded = <StereoChannel>[];
    await _open(
      tester,
      audio,
      canPlay: () => true,
      onToneStarted: recorded.add,
    );
    expect(recorded, isEmpty);
    expect(audio.started, isEmpty);
    final left = find.text('Play left tone');
    final right = find.text('Play right tone');
    expect(tester.getCenter(left).dx, lessThan(tester.getCenter(right).dx));
    expect(tester.getCenter(left).dy, tester.getCenter(right).dy);
    await tester.ensureVisible(left);
    await tester.tap(left);
    await tester.pumpAndSettle();
    expect(audio.started, [StereoChannel.left]);
    expect(find.textContaining('only on the left'), findsOneWidget);
    await tester.ensureVisible(right);
    await tester.tap(right);
    await tester.pumpAndSettle();
    expect(audio.started, [StereoChannel.left, StereoChannel.right]);
    expect(recorded, [StereoChannel.left, StereoChannel.right]);
    expect(find.textContaining('only on the right'), findsOneWidget);
    final stop = find.text('Stop test');
    await tester.ensureVisible(stop);
    await tester.tap(stop);
    await tester.pumpAndSettle();
    expect(audio.stopped, isTrue);
    expect(find.text('Stereo test stopped.'), findsOneWidget);
    await tester.tap(find.byTooltip('Back from stereo check'));
    await tester.pumpAndSettle();
    expect(audio.disposed, isTrue);
  });

  for (final locale in [const Locale('es'), const Locale('pt', 'BR')]) {
    testWidgets(
      'draft ${locale.toLanguageTag()} pairs native labels and status at 200%',
      (tester) async {
        final draft = jsonDecode(
          File('localization/stereo-draft/${locale.toLanguageTag()}.json')
              .readAsStringSync(),
        ) as Map<String, dynamic>;
        final source =
            jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map;
        expect(draft['status'], 'translation-draft');
        final rows = (draft['strings'] as Map).cast<String, dynamic>();
        expect(
          rows.keys.toSet(),
          source.keys
              .whereType<String>()
              .where(
                (key) => key.startsWith('stereoCheck') && key != 'stereoCheck',
              )
              .toSet(),
        );
        final values = <String, String>{};
        for (final entry in rows.entries) {
          expect(entry.value['source'], source[entry.key]);
          values[entry.key] = entry.value['translation'] as String;
        }
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final audio = _Audio();
        await _open(
          tester,
          audio,
          canPlay: () => true,
          fixture: _FixtureDelegate(locale, values),
        );
        for (final (side, suffix) in [
          (StereoChannel.left, 'Left'),
          (StereoChannel.right, 'Right'),
        ]) {
          final button = find.text(values['stereoCheckPlay$suffix']!);
          await tester.scrollUntilVisible(button, 110);
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(audio.started.last, side);
          final status = find.text(values['stereoCheck${suffix}Sent']!);
          await tester.scrollUntilVisible(status, 110);
          expect(
            find.ancestor(
              of: status,
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is Semantics && widget.properties.liveRegion == true,
              ),
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        }
      },
    );
  }

  testWidgets('RTL at 200% keeps both stereo controls tied to physical ears', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final audio = _Audio();
    await _open(
      tester,
      audio,
      canPlay: () => true,
      direction: TextDirection.rtl,
    );
    final left = find.widgetWithText(OutlinedButton, 'Play left tone');
    final right = find.widgetWithText(OutlinedButton, 'Play right tone');
    expect(tester.getCenter(left).dx, lessThan(tester.getCenter(right).dx));
    expect(tester.getCenter(left).dy, tester.getCenter(right).dy);
    for (final side in [StereoChannel.right, StereoChannel.left]) {
      final button = find.text('Play ${side.name} tone');
      await tester.scrollUntilVisible(
        button,
        side == StereoChannel.right ? 110 : -110,
      );
      expect(Directionality.of(tester.element(button)), TextDirection.rtl);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(audio.started.last, side);
      expect(find.textContaining('only on the ${side.name}'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    expect(audio.started, [StereoChannel.right, StereoChannel.left]);
  });

  testWidgets(
    'primary becomes busy while test route open: disable tones and stop only the independent test',
    (tester) async {
      final audio = _Audio();
      final access = ValueNotifier(StereoCheckAccess.ready);
      addTearDown(access.dispose);
      await _open(
        tester,
        audio,
        canPlay: () => access.value == StereoCheckAccess.ready,
        access: access,
      );
      final left = find.widgetWithText(OutlinedButton, 'Play left tone');
      await tester.ensureVisible(left);
      await tester.tap(left);
      await tester.pumpAndSettle();
      expect(audio.started, [StereoChannel.left]);
      access.value = StereoCheckAccess.busy;
      await tester.pumpAndSettle();
      expect(audio.stopped, isTrue);
      expect(tester.widget<OutlinedButton>(left).onPressed, isNull);
      expect(
        find.text('Stop the current session before testing stereo.'),
        findsOneWidget,
      );
      await tester.tap(left);
      await tester.pump();
      expect(audio.started, [StereoChannel.left]);
      access.value = StereoCheckAccess.ready;
      await tester.pumpAndSettle();
      expect(tester.widget<OutlinedButton>(left).onPressed, isNotNull);
      expect(
        find.text('Stop the current session before testing stereo.'),
        findsNothing,
      );
      expect(audio.started, [StereoChannel.left]); // No automatic tone restart.
      await tester.tap(find.byTooltip('Back from stereo check'));
      await tester.pumpAndSettle();
      expect(audio.disposed, isTrue);
    },
  );

  testWidgets('does not replace an active session or play after Back', (
    tester,
  ) async {
    final audio = _Audio();
    var idle = false;
    final recorded = <StereoChannel>[];
    await _open(
      tester,
      audio,
      canPlay: () => idle,
      onToneStarted: recorded.add,
    );
    final left = find.text('Play left tone');
    await tester.ensureVisible(left);
    await tester.tap(left);
    await tester.pumpAndSettle();
    expect(audio.started, isEmpty);
    expect(find.textContaining('Stop the current session'), findsOneWidget);

    idle = true;
    audio.ready = Completer<void>();
    await tester.tap(left);
    await tester.pump();
    await tester.tap(find.byTooltip('Back from stereo check'));
    await tester.pumpAndSettle();
    audio.ready!.complete();
    await tester.pumpAndSettle();
    expect(audio.started, isEmpty);
    expect(audio.disposed, isTrue);
    expect(recorded, isEmpty);
  });
}
