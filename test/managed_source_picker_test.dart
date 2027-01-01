// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/audio_source_chooser.dart';
import 'package:ocf_preview/affirmation_track.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/managed_source_picker.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/mix_panel.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/quick_play_ambience.dart';
import 'package:ocf_preview/session_pack.dart';

const _locales = [Locale('en'), Locale('es'), Locale('pt', 'BR'), Locale('fr')];

MaterialApp _host(Locale locale, Widget child) => MaterialApp(
  locale: locale,
  supportedLocales: _locales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> tapIo(
  WidgetTester tester,
  Finder target,
  bool Function() ready, {
  Finder? open,
}) async {
  await tester.runAsync(() async {
    if (open != null) {
      await tester.ensureVisible(open);
      await tester.pump();
      await tester.tap(open.hitTestable());
      await tester.pump(const Duration(milliseconds: 400));
    }
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        220,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target.hitTestable());
    for (var i = 0; i < 400 && !ready(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await tester.pump(const Duration(milliseconds: 25));
    }
  });
  expect(ready(), isTrue);
}

class FixturePickerLibrary extends ManagedLibrary {
  FixturePickerLibrary(super.root);
  File? selected;

  @override
  Future<LocalAudio?> pickAndImport(MediaRole role) async {
    final file = selected;
    if (file == null) return null;
    return importFile(file, file.uri.pathSegments.last, role);
  }
}

Future<void> waitFor(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 200 && !ready(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    await tester.pump();
  }
  expect(ready(), isTrue);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final items = [
    for (final (i, role) in MediaRole.values.indexed)
      LocalAudio('${i + 1}' * 64, 'wav', 'Fixture ${role.name}', role, 2),
  ];
  for (final locale in _locales) {
    testWidgets(
      'real three file-lane role menus, separate generated lane and remove: $locale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(380, 1100));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final copy = await AppLocalizations.delegate.load(locale);
        final draft = MixDraft()..noise = NoiseColor.pink;
        await tester.pumpWidget(
          _host(
            locale,
            MixPanel(media: items, draft: draft, active: false, onSave: null),
          ),
        );
        for (var lane = 0; lane < 3; lane++) {
          final chooser = find.byType(AudioSourceChooser<String>).at(lane);
          final library = find.descendant(
            of: chooser,
            matching: find.widgetWithText(
              OutlinedButton,
              copy.audioSourceLibrary,
            ),
          );
          await _tap(tester, library);
          final dialog = find.byType(AlertDialog);
          final eligible = mixLaneChoices(items, lane);
          for (final item in items) {
            expect(
              find.descendant(of: dialog, matching: find.text(item.title)),
              eligible.contains(item) ? findsOneWidget : findsNothing,
            );
          }
          await _tap(
            tester,
            find.descendant(
              of: dialog,
              matching: find.text(eligible.first.title),
            ),
          );
          expect(draft.files[lane], eligible.first.key);
          expect(draft.noise, NoiseColor.pink);
        }
        final generated = find.byKey(const ValueKey('mix-generated-source'));
        await _tap(
          tester,
          find.descendant(
            of: generated,
            matching: find.widgetWithText(
              OutlinedButton,
              copy.audioSourcePresets,
            ),
          ),
        );
        await _tap(
          tester,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(copy.mixUiWhite),
          ),
        );
        expect(draft.noise, NoiseColor.white);
        final first = find.byType(AudioSourceChooser<String>).first;
        await _tap(
          tester,
          find.descendant(
            of: first,
            matching: find.text(copy.audioSourceRemove),
          ),
        );
        expect(draft.files.first, isNull);
        expect(draft.files[1], isNotNull);
        expect(draft.noise, NoiseColor.white);
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('real bundled managed ambience keeps exact bytes, independent lane, native PCM, pack and backup', () async {
    final sandbox = await Directory.systemTemp.createTemp(
      'ocf-managed-source-test-',
    );
    addTearDown(() => sandbox.delete(recursive: true));
    final source = await Directory('${sandbox.path}/source').create();
    final target = await Directory('${sandbox.path}/target').create();
    final work = await Directory('${sandbox.path}/work').create();
    final library = ManagedLibrary(source);
    expect(await library.list(), isEmpty);
    final selected = await importManagedAmbience(
      library,
      NoiseColor.rainFieldV1,
    );
    final blob = await rootBundle.load(rainFieldV1Asset);
    final bytes = blob.buffer.asUint8List(
      blob.offsetInBytes,
      blob.lengthInBytes,
    );
    expect(selected.sha256, sha256.convert(bytes).toString());
    expect(selected.role, MediaRole.ambience);
    expect(await File(library.pathOf(selected)).readAsBytes(), bytes);
    final again = await importManagedAmbience(library, NoiseColor.rainFieldV1);
    expect(again.key, selected.key);
    expect((await library.list()).length, 1);

    final conflictRoot = await Directory('${sandbox.path}/conflict').create();
    final conflictLib = ManagedLibrary(conflictRoot);
    final conflicting = await conflictLib.importFile(
      File(library.pathOf(selected)),
      'same.flac',
      MediaRole.signalBed,
    );
    await expectLater(
      importManagedAmbience(conflictLib, NoiseColor.rainFieldV1),
      throwsFormatException,
    );
    expect((await conflictLib.list()).single.role, MediaRole.signalBed);
    expect(conflicting.key, selected.key);

    final mix = MixDraft()..noise = NoiseColor.pink;
    mix.files[0] = selected.key;
    mix.repeats[0] = true;
    mix.muted[3] = true;
    await mix.save(source);
    expect((await MixDraft.load(source))!.encode(), mix.encode());

    final engine = NativeEngine(independent: true);
    final tap = engine.openLabsVisualAudio();
    try {
      tap.enable(true);
      engine.playMix(
        files: [library.pathOf(selected), null, null],
        gains: [1, 0, 0, 0],
        noise: mix.noise,
        loopMask: mix.loopMask,
        stopAfter: 4,
        fade: 0,
        speechOffset: 0,
        speechLength: 0,
        speechGap: 0,
        ambienceCrossfade: 0,
      );
      var audible = false;
      for (var i = 0; i < 100 && !audible; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        audible = tap.read()?.any((sample) => sample.abs() > 0.00001) ?? false;
      }
      expect(audible, isTrue);
      expect(engine.state, PlaybackState.playing);
      engine.pause();
      expect(engine.state, PlaybackState.paused);
      engine.resume();
      engine.stop();
    } finally {
      tap.dispose();
      engine.dispose();
    }

    final recipe = PackRecipe(
      'Managed ambience fixture',
      mix,
      [selected],
      {selected.key},
    );
    final pack = File('${work.path}/managed.zip');
    await SessionPack.export(pack, recipe, library, zip: true);
    final review = await SessionPack.preview(
      pack,
      ManagedLibrary(target),
      zip: true,
    );
    try {
      expect(review.recipe.mix.files[0], selected.key);
      expect(review.recipe.mix.noise, NoiseColor.pink);
      expect(review.missing, isEmpty);
      expect(review.included, 1);
    } finally {
      await review.cancel();
    }

    final backup = await prepareNativeBackup(source: source, workParent: work);
    try {
      final restore = await prepareNativeRestore(
        archive: backup.file,
        target: target,
        workParent: work,
      );
      try {
        expect(restore.unresolvedMedia, 0);
        await restore.apply();
        expect((await MixDraft.load(target))!.encode(), mix.encode());
        expect(
          await File(ManagedLibrary(target).pathOf(selected)).readAsBytes(),
          bytes,
        );
      } finally {
        await restore.dispose();
      }
    } finally {
      await backup.dispose();
    }
  }, skip: Platform.environment['OCF_FADE_PACED_NULL'] != '1');
  testWidgets(
    'actual mix direct managed file selection admits role and fails closed on same bytes in a conflicting role',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync(
        'ocf-mix-direct-fixture-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final library = FixturePickerLibrary(root);
      final draft = MixDraft()..noise = NoiseColor.pink;
      final file = File('${root.path}/ambience.flac');
      await tester.runAsync(() async {
        final blob = await rootBundle.load(rainFieldV1Asset);
        await file.writeAsBytes(
          blob.buffer.asUint8List(blob.offsetInBytes, blob.lengthInBytes),
        );
      });
      library.selected = file;
      final chosen = <LocalAudio>[];
      final copy = await AppLocalizations.delegate.load(const Locale('en'));
      await tester.pumpWidget(
        _host(
          const Locale('en'),
          MixPanel(
            library: library,
            media: const [],
            draft: draft,
            active: false,
            onMediaAdded: chosen.add,
            onSave: null,
          ),
        ),
      );
      Finder fileButton(int lane) => find.descendant(
        of: find.byType(AudioSourceChooser<String>).at(lane),
        matching: find.widgetWithText(
          OutlinedButton,
          copy.audioSourceChooseFile,
        ),
      );
      await tapIo(tester, fileButton(0), () => draft.files[0] != null);
      expect(chosen.single.role, MediaRole.ambience);
      expect(draft.files[0], chosen.single.key);
      expect(
        await tester.runAsync(
          () => File(library.pathOf(chosen.single)).readAsBytes(),
        ),
        await tester.runAsync(file.readAsBytes),
      );
      expect(draft.noise, NoiseColor.pink);
      final role = find.descendant(
        of: find.byType(SimpleDialog),
        matching: find.text(copy.libraryRoleSignalBed),
      );
      await tapIo(
        tester,
        role,
        () => find
            .descendant(
              of: find.byType(AudioSourceChooser<String>).at(1),
              matching: find.text(copy.libraryRecordingMetadataMismatch),
            )
            .evaluate()
            .isNotEmpty,
        open: fileButton(1),
      );
      expect(draft.files[1], isNull);
      expect(draft.files[0], chosen.single.key);
      expect(
        (await tester.runAsync(library.list))!.single.role,
        MediaRole.ambience,
      );
      library.selected = null;
      await _tap(tester, fileButton(0));
      await waitFor(
        tester,
        () => tester.widget<OutlinedButton>(fileButton(0)).onPressed != null,
      );
      expect(draft.files[0], chosen.single.key);
      expect(tester.takeException(), isNull);
    },
    skip: Platform.environment['OCF_FADE_PACED_NULL'] != '1',
  );

  testWidgets(
    'actual affirmation track chooses a direct voice and verified bundled bed then saves exact managed keys',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1150));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync(
        'ocf-affirmation-direct-fixture-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final library = FixturePickerLibrary(root);
      final voiceFile = File('${root.path}/voice.wav');
      await tester.runAsync(() async {
        final blob = await rootBundle.load(
          'assets/starter/stereo-reference.wav',
        );
        await voiceFile.writeAsBytes(
          blob.buffer.asUint8List(blob.offsetInBytes, blob.lengthInBytes),
        );
      });
      library.selected = voiceFile;
      final shelf = MorningSessionStore(library);
      SessionTimeline? saved;
      final copy = await AppLocalizations.delegate.load(const Locale('en'));
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            supportedLocales: _locales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: AffirmationTrackPage(
              library: library,
              loadMedia: library.list,
              recordVoice: (_) async => fail('selection must not record'),
              loadMorningScript: () async => null,
              importBed: () async => fail('shared managed adapter required'),
              preview: (_) async => fail('save must not start playback'),
              save: (timeline, pin) async {
                await shelf.saveTimeline(timeline);
                saved = timeline;
              },
            ),
          ),
        );
        for (var i = 0; i < 400; i++) {
          final button = find
              .widgetWithText(OutlinedButton, copy.audioSourceChooseFile)
              .first;
          if (button.evaluate().isNotEmpty &&
              tester.widget<OutlinedButton>(button).onPressed != null)
            break;
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump(const Duration(milliseconds: 20));
        }
      });
      final voice = find.byType(AudioSourceChooser<String>).first;
      await _tap(
        tester,
        find.descendant(
          of: voice,
          matching: find.widgetWithText(
            OutlinedButton,
            copy.audioSourceChooseFile,
          ),
        ),
      );
      await tapIo(
        tester,
        find.descendant(
          of: find.byType(SimpleDialog),
          matching: find.text(copy.libraryRoleAffirmation),
        ),
        () => find.text('voice.wav').evaluate().isNotEmpty,
      );
      final bed = find.byType(AudioSourceChooser<String>).at(1);
      await _tap(
        tester,
        find.descendant(
          of: bed,
          matching: find.widgetWithText(
            OutlinedButton,
            copy.audioSourcePresets,
          ),
        ),
      );
      await tapIo(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(copy.quickRainField),
        ),
        () => find.text('rain-field-v1.flac').evaluate().isNotEmpty,
      );
      await tapIo(tester, find.text(copy.atSave), () => saved != null);
      final available = (await tester.runAsync(library.list))!;
      final expectedVoice = available.singleWhere(
        (row) => row.role == MediaRole.affirmation,
      );
      final expectedBed = available.singleWhere(
        (row) => row.role == MediaRole.ambience,
      );
      expect(saved!.blocks.single.voices.single.audioKey, expectedVoice.key);
      expect(saved!.blocks.single.bedKey, expectedBed.key);
      expect(saved!.blocks.single.loopBed, isTrue);
      expect(
        (await tester.runAsync(shelf.list))!.single.recipe!.timeline!.sources,
        saved!.sources,
      );
      expect(tester.takeException(), isNull);
    },
    skip: Platform.environment['OCF_FADE_PACED_NULL'] != '1',
  );
}
