// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:ffi' show DynamicLibrary;
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/audio_source_chooser.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/language_store.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/now_playing.dart';
import 'package:ocf_preview/personal_draft_catalog.dart';
import 'package:ocf_preview/personal_function_page.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/recording.dart';
import 'package:ocf_preview/regular_locale_admission.dart';
import 'package:ocf_preview/regular_locale_pins.dart';
import 'package:ocf_preview/saved_sessions_page.dart';
import 'package:ocf_preview/settings_dropdown.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';
import 'package:ocf_preview/timeline_page.dart';
import 'package:ocf_preview/welcome.dart';

const _target = 'OCF-BOD-003';
const _oneSecond = 48000;
const _expectedFrames = 482 * _oneSecond;
const _cover =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=';

class _PinnedBundle extends CachingAssetBundle {
  _PinnedBundle(this.root);
  final String root;

  @override
  Future<ByteData> load(String key) async {
    final path = regularEnglishAssets.containsKey(key)
        ? key
        : regularLocalizedAssets.containsKey(key) ||
              key == regularLocaleReceiptPath
        ? '$root/$key'
        : throw FormatException('Unexpected pinned asset: $key');
    if (await FileSystemEntity.type(path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw FormatException('Non-regular pinned asset: $key');
    }
    final bytes = await File(path).readAsBytes();
    final limit = key == regularLocaleReceiptPath ? 16 * 1024 : 8 * 1024 * 1024;
    if (bytes.isEmpty || bytes.length > limit)
      throw FormatException('Bad asset length: $key');
    return ByteData.sublistView(bytes);
  }
}

class _Offline extends HttpOverrides {
  int attempts = 0;
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    attempts++;
    throw StateError('Unexpected network access in ordinary Personal fixture');
  }
}

/// Engineering-only, nonmusical stereo sample markers. No spoken material,
/// official audio, captured microphone, or real Focus profile is used.
Future<LocalAudio> _marker(
  ManagedLibrary library,
  String name,
  MediaRole role,
  int left,
  int right,
) async {
  final bytes = ByteData(44 + _oneSecond * 4);
  void token(int at, String label) {
    for (var i = 0; i < label.length; i++) {
      bytes.setUint8(at + i, label.codeUnitAt(i));
    }
  }

  token(0, 'RIFF');
  bytes.setUint32(4, 36 + _oneSecond * 4, Endian.little);
  token(8, 'WAVE');
  token(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little);
  bytes.setUint16(22, 2, Endian.little);
  bytes.setUint32(24, _oneSecond, Endian.little);
  bytes.setUint32(28, _oneSecond * 4, Endian.little);
  bytes.setUint16(32, 4, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  token(36, 'data');
  bytes.setUint32(40, _oneSecond * 4, Endian.little);
  for (var i = 0; i < _oneSecond; i++) {
    bytes.setInt16(44 + i * 4, left, Endian.little);
    bytes.setInt16(46 + i * 4, right, Endian.little);
  }
  final drafts = await Directory('${library.root.path}/recording-drafts')
      .create(recursive: true);
  final source = await File('${drafts.path}/$name.wav')
      .writeAsBytes(bytes.buffer.asUint8List(), flush: true);
  final audio = await library.saveRecording(source, name, role, null);
  expect(audio.seconds, 1);
  expect(audio.role, role);
  return audio;
}

typedef _Tone = ({LocalAudio audio, int left, int right});
typedef _Expected = ({
  PersonalFunctionPlan plan,
  Map<String, _Tone> takes,
  List<PersonalPlacement> placements,
});

/// Independently decode *all* FLAC frames, collecting exact absolute sample
/// probes while limiting RAM to one decoder chunk. Beds use L=2R, so L-2R
/// cancels their contribution even at complementary joins. Every spoken
/// event's center must contain its own asymmetric, locale-distinct marker;
/// nearby gaps must not. The test uses the documented linked gain budget
/// for one .30 bed and one unity voice (no sweep, C1, or optional mix lane).
Future<void> _verifyDecoded(File output, _Expected exact) async {
  Future<int> meta(String argument) async {
    final result = await Process.run('metaflac', [argument, output.path]);
    expect(result.exitCode, 0, reason: 'FLAC metadata $argument');
    return int.parse((result.stdout as String).trim());
  }

  expect(await meta('--show-total-samples'), _expectedFrames);
  expect(await meta('--show-sample-rate'), _oneSecond);
  expect(await meta('--show-channels'), 2);
  expect(await meta('--show-bps'), 24);
  final speeches = exact.placements.where((e) => e.resource != null).toList();
  final probes = <int, double>{};
  final names = <int, String>{};
  const linked = 1.0 / 1.3;
  for (final event in speeches) {
    final voice = exact.takes[event.resource]!;
    final at = event.start + _oneSecond ~/ 2;
    probes[at] = (voice.left - 2 * voice.right) * 256 * event.gain * linked;
    names[at] = event.event;
    for (final gap in [
      event.start - _oneSecond ~/ 10,
      event.start + event.speechFrames + _oneSecond ~/ 10,
    ]) {
      if (gap >= 0 &&
          gap < _expectedFrames &&
          !speeches.any(
            (e) => gap >= e.start && gap < e.start + e.speechFrames,
          )) {
        probes[gap] = 0;
        names[gap] = 'gap near ${event.event}';
      }
    }
  }
  final requested = probes.keys.toList()..sort();
  expect(requested.length, greaterThan(speeches.length));
  final process = await Process.start('flac', [
    '--decode',
    '--silent',
    '--stdout',
    '--force-raw-format',
    '--endian=little',
    '--sign=signed',
    output.path,
  ]);
  final errors = process.stderr.transform(utf8.decoder).join();
  var frames = 0;
  var next = 0;
  var carry = <int>[];
  int signed24(List<int> data, int offset) {
    final value =
        data[offset] | (data[offset + 1] << 8) | (data[offset + 2] << 16);
    return (value & 0x800000) != 0 ? value - 0x1000000 : value;
  }

  try {
    await for (final chunk in process.stdout) {
      final bytes = carry.isEmpty ? chunk : <int>[...carry, ...chunk];
      final count = bytes.length ~/ 6;
      while (next < requested.length && requested[next] < frames + count) {
        final at = requested[next++];
        expect(at, greaterThanOrEqualTo(frames));
        final offset = (at - frames) * 6;
        final left = signed24(bytes, offset);
        final right = signed24(bytes, offset + 3);
        // 24-bit integer rounding on each of two asymmetric channels plus
        // native float arithmetic. This is a sample-domain check, not
        // a loose level estimate or a duration-only assertion.
        expect(
          (left - 2 * right).toDouble(),
          closeTo(probes[at]!, 6),
          reason: 'marker/gap ${names[at]} at frame $at',
        );
        expect(left.abs(), lessThan(8388607));
        expect(right.abs(), lessThan(8388607));
      }
      frames += count;
      carry = bytes.sublist(count * 6);
    }
    expect(await process.exitCode, 0, reason: await errors);
    expect(carry, isEmpty);
    expect(frames, _expectedFrames);
    expect(next, requested.length);
  } finally {
    process.kill();
  }
  print(
    'Independent FLAC decode: $frames stereo 24-bit frames, ${speeches.length} authored speech markers and ${requested.length - speeches.length} gap probes.',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final env = Platform.environment;
  final requested = env['OCF_ORDINARY_PERSONAL_ASSEMBLY'] == '1';
  testWidgets(
    'ordinary EN/ES/PT-BR/FR/zh-Hans real Personal assembly, saved timeline, stereo FLAC and replay',
    (t) async {
      expect(Platform.isLinux, isTrue);
      expect(
        env['XDG_DATA_HOME'],
        matches(RegExp(r'^/tmp/ocf-ordinary-personal\.[A-Za-z0-9]+/data$')),
      );
      final scratch = Directory(env['XDG_DATA_HOME']!).parent;
      for (final (name, leaf) in [
        ('XDG_DATA_HOME', 'data'),
        ('XDG_CONFIG_HOME', 'config'),
        ('XDG_RUNTIME_DIR', 'runtime'),
      ]) {
        final expected = '${scratch.path}/$leaf';
        expect(env[name], expected);
        expect(Directory(expected).resolveSymbolicLinksSync(), expected);
      }
      final native = '${scratch.path}/native/libocf_engine.so';
      expect(env['LD_LIBRARY_PATH'], '${scratch.path}/native');
      // The actual playback binding must be the test-only paced-null build.
      // Do not allow a mistaken run to open the user's physical audio output.
      expect(
        DynamicLibrary.open(native).providesSymbol('ocf_test_resume_output'),
        isTrue,
      );
      final source = env['OCF_ROUTE_SOURCE'];
      expect(source, matches(RegExp(r'^[0-9a-f]{40}$')));
      final sha = Process.runSync('git', ['rev-parse', 'HEAD']);
      expect(sha.exitCode, 0);
      expect((sha.stdout as String).trim(), source);
      final bundle = _PinnedBundle(env['OCF_REGULAR_LOCALE_FIXTURES']!);
      final bytes = Uint8List.sublistView(
        (await t.runAsync(() => bundle.load(regularLocaleReceiptPath)))!,
      );
      final receipt = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      expect(receipt['app_revision'], source);
      expect(receipt['channel'], 'github-linux-deb');
      final admitted = (await t.runAsync(
        () => resolveInstalledRegularLocales(
          enabled: true,
          platform: TargetPlatform.linux,
          isWeb: false,
          expectedChannel: 'github-linux-deb',
          bundle: bundle,
          readNative: () async => {
            'channel': 'github-linux-deb',
            'package': 'ocf-preview',
            'appRevision': source!,
            'versionName': receipt['version_name'] as String,
            'versionCode': '${receipt['version_code']}',
            'receiptSha256': sha256.convert(bytes).toString(),
          },
        ),
      ))!;
      expect(admitted.languageChoices, OcfLanguage.values);
      final englishBefore = File('assets/personal/en-US.json')
          .readAsBytesSync();
      final english = PersonalFunctionCatalog.decode(
        utf8.decode(englishBefore),
      );
      final appRoot = Directory('${scratch.path}/data/ocf-preview');
      expect(appRoot.existsSync(), isFalse);
      appRoot.createSync(recursive: true);
      File('${appRoot.path}/welcome-v1-dismissed').writeAsStringSync('1\n');
      File('${appRoot.path}/app-language-v1.txt')
          .writeAsStringSync('english\n');
      final publicCache = Directory('${appRoot.path}/catalog-cache')
        ..createSync(recursive: true);
      for (final file in ['catalog.json', 'documentation-index.json']) {
        File('assets/catalog/$file').copySync('${publicCache.path}/$file');
      }
      final library = ManagedLibrary(appRoot);
      final index = PersonalTakeIndex(appRoot);
      final working = File('${appRoot.path}/session-timeline.json');
      late List<int> workingBytes;
      final expected = <String, _Expected>{};
      late LocalAudio focus10, focus11;
      final cases = [
        ('en-US', OcfLanguage.english, const Locale('en'), 'English'),
        (
          'es',
          OcfLanguage.spanish,
          const Locale('es'),
          'Español (provisional)',
        ),
        (
          'pt-BR',
          OcfLanguage.brazilianPortuguese,
          const Locale('pt', 'BR'),
          'Português (Brasil, provisório)',
        ),
        ('fr', OcfLanguage.french, const Locale('fr'), 'Français (provisoire)'),
        ('zh-Hans', OcfLanguage.simplifiedChinese, const Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans'), '简体中文（暂定）'),
      ];
      await t.runAsync(() async {
        focus10 = await _marker(
          library,
          'Synthetic fixture bed A',
          MediaRole.signalBed,
          2048,
          1024,
        );
        focus11 = await _marker(
          library,
          'Synthetic fixture bed B',
          MediaRole.signalBed,
          3072,
          1536,
        );
        for (final (localeIndex, caseData) in cases.indexed) {
          final locale = caseData.$1;
          final catalog = await loadPersonalRecordingCatalog(
            english,
            locale: locale == 'en-US' ? null : locale,
            loader: admitted.personal,
          );
          expect(catalog.functions, hasLength(59));
          final plan = catalog.functions.singleWhere((p) => p.id == _target);
          final required = plan.requiredPrompts();
          expect(required, hasLength(40));
          final takes = <String, _Tone>{};
          for (final (i, key) in required.toList().indexed) {
            final prompt = catalog.prompts[key]!.identity();
            expect(prompt.locale, locale);
            expect(prompt.resource, key);
            expect(prompt.sourceRevision, prompt.wordingRevision);
            final left = 1200 + localeIndex * 400 + i * 17;
            final right = -(500 + localeIndex * 130 + i * 11);
            final audio = await _marker(
              library,
              'Synthetic $locale take ${i + 1}',
              MediaRole.narration,
              left,
              right,
            );
            takes[key] = (audio: audio, left: left, right: right);
            await index.accept(prompt, audio);
          }
          final placements = plan.place({
            for (final key in required) key: _oneSecond,
          });
          expect(placements.last.end, _expectedFrames);
          if (expected.isNotEmpty)
            expect(placements, expected.values.first.placements);
          expected[locale] = (plan: plan, takes: takes, placements: placements);
        }
        final block = SessionSegment(
          title: 'Unrelated fixture working block',
          voices: const [],
          fixedFrames: _oneSecond,
        );
        await TimelineStore(appRoot).write(
          SessionTimeline(title: 'Unrelated fixture draft', blocks: [block]),
          [block],
        );
        workingBytes = await working.readAsBytes();
        final rows = await PersonalTakeIndex(appRoot).read();
        expect(rows, hasLength(200));
        expect(rows.values.toSet(), hasLength(200));
        for (final audio in await library.list()) {
          expect(
            sha256
                .convert(await File(library.pathOf(audio)).readAsBytes())
                .toString(),
            audio.sha256,
          );
        }
      });
      final oldHttp = HttpOverrides.current;
      final offline = _Offline();
      HttpOverrides.global = offline;
      addTearDown(() => HttpOverrides.global = oldHttp);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(600, 1450);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      late NativeEngine engine;
      var copy = lookupAppLocalizations(const Locale('en'));
      Future<void> settle() async {
        await t.runAsync(() async {
          for (var i = 0; i < 8; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 15));
            await t.pump(const Duration(milliseconds: 40));
          }
        });
      }

      Future<void> until(String description, bool Function() ready) async {
        await t.runAsync(() async {
          // The test has 162 managed WAV sidecars. A real directory scan
          // can enqueue hundreds of asynchronous stat/read completions;
          // avoid artificially pacing each one at the old 25 ms test tick.
          final wall = Stopwatch()..start();
          while (!ready() && wall.elapsed < const Duration(seconds: 20)) {
            await Future<void>.delayed(const Duration(milliseconds: 3));
            await t.pump(const Duration(milliseconds: 35));
          }
        });
        expect(t.takeException(), isNull, reason: description);
        expect(ready(), isTrue, reason: description);
      }

      Future<void> reveal(Finder target) async {
        if (target.hitTestable().evaluate().isEmpty) {
          await t.scrollUntilVisible(
            target,
            180,
            scrollable: find.byType(Scrollable).first,
            maxScrolls: 40,
          );
        }
        await t.ensureVisible(target);
        await settle();
      }

      Future<void> tap(Finder target) async {
        await reveal(target);
        expect(target.hitTestable(), findsOneWidget);
        await t.runAsync(() async {
          await t.tap(target.hitTestable());
          await t.pump(const Duration(milliseconds: 40));
        });
        await settle();
      }

      Finder destination(String label) => find.byWidgetPredicate(
        (w) => w is NavigationDestination && w.label == label,
      );
      Future<void> select(String label) async {
        await until(
          'destination $label available',
          () => destination(label).evaluate().isNotEmpty,
        );
        await tap(destination(label));
      }

      Future<void> backFrom(Type page) async {
        await t.runAsync(() async {
          Navigator.of(t.element(find.byType(page))).pop();
          await t.pump(const Duration(milliseconds: 40));
        });
        await settle();
      }

      Widget app() => OcfPreview(
        createEngine: () => engine = NativeEngine(),
        language: LocalLanguageStore(root: appRoot),
        appearance: LocalAppearanceStore(root: appRoot),
        welcome: LocalWelcomeStore(root: appRoot),
        languageChoices: admitted.languageChoices,
        personalDraftLoader: admitted.personal,
        regularLocales: admitted,
      );
      await t.pumpWidget(app());
      Future<void> switchLanguage(
        OcfLanguage choice,
        Locale locale,
        String label,
      ) async {
        await select(copy.tabSettings);
        final control = find.byType(SettingsDropdown<OcfLanguage>);
        await reveal(control);
        final button = find.descendant(
          of: control,
          matching: find.byType(DropdownButton<OcfLanguage>),
        );
        await until(
          'language selector enabled',
          () =>
              button.evaluate().length == 1 &&
              t.widget<DropdownButton<OcfLanguage>>(button).onChanged != null,
        );
        await t.tap(button);
        await settle();
        await t.tap(find.text(label).hitTestable().last);
        await settle();
        await until(
          'language override stored ${choice.name}',
          () =>
              File('${appRoot.path}/app-language-v1.txt').readAsStringSync() ==
                  choice.name + '\n' &&
              t.widget<MaterialApp>(find.byType(MaterialApp)).locale ==
                  choice.locale,
        );
        expect(
          await t.runAsync(() => LocalLanguageStore(root: appRoot).load()),
          choice,
        );
        copy = lookupAppLocalizations(locale);
      }

      final savedIds = <String>{};
      final savedByLocale = <String, String>{};
      final titles = <String>[];
      for (final (locale, choice, visibleLocale, label) in cases) {
        if (locale != 'en-US')
          await switchLanguage(choice, visibleLocale, label);
        final sourcePlan = expected[locale]!;
        final title = 'Synthetic ordinary route $locale';
        titles.add(title);
        await select(copy.tabCreate);
        final build = find.widgetWithText(
          OutlinedButton,
          copy.buildPersonalFunction,
        );
        await until(
          'ordinary Create route ready $locale',
          () =>
              build.evaluate().length == 1 &&
              t.widget<OutlinedButton>(build).onPressed != null,
        );
        await tap(build);
        await until(
          'editable Personal Function $locale',
          () => find.text(copy.pfSetupHelp).evaluate().isNotEmpty,
        );
        expect(find.text(sourcePlan.plan.title), findsWidgets);
        final name = find.byWidgetPredicate(
          (w) =>
              w is TextField && w.decoration?.labelText == copy.pfSessionName,
        );
        await reveal(name);
        await t.enterText(name, title);
        await settle();
        for (final (level, bed) in [(10, focus10), (11, focus11)]) {
          final menu = find.byKey(ValueKey('personal-source-$level'));
          await reveal(menu);
          await tap(
            find.descendant(
              of: menu,
              matching: find.text(copy.audioSourceLibrary),
            ),
          );
          await tap(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.text(bed.title),
            ),
          );
          expect(
            t.widget<AudioSourceChooser<String>>(menu).selection!.value,
            bed.key,
          );
        }
        // Open the actual localized source-word editor and guided recorder,
        // then cancel without touching a microphone or the accepted fixture.
        final opener = sourcePlan.plan.slots['opener']!;
        await tap(find.byKey(ValueKey(opener)));
        final field = find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == copy.pfWords,
        );
        final catalogue = await t.runAsync(
          () => loadPersonalRecordingCatalog(
            english,
            locale: locale == 'en-US' ? null : locale,
            loader: admitted.personal,
          ),
        );
        final canonical = catalogue!.prompts[opener]!;
        expect(
          t.widget<TextField>(field).controller!.text == canonical.text,
          isTrue,
        );
        await tap(find.widgetWithText(FilledButton, copy.pfOpenRecorder));
        expect(
          t.widget<RecordingPage>(find.byType(RecordingPage)).guided!.prompt,
          canonical.identity(),
        );
        await backFrom(RecordingPage);
        await until(
          'return to source editor',
          () => find.byType(PersonalFunctionPage).evaluate().isNotEmpty,
        );
        final ready = find.text(copy.pfReadyCount(40, 40));
        await reveal(ready);
        expect(ready, findsOneWidget);
        final review = find.widgetWithText(FilledButton, copy.pfReview);
        await reveal(review);
        // Recorder return reloads verified take metadata asynchronously.
        // Do not treat the temporarily retained 40/40 display as readiness.
        await until(
          'verified take metadata reloaded $locale',
          () =>
              review.evaluate().length == 1 &&
              t.widget<FilledButton>(review).onPressed != null,
        );
        await tap(review);
        await until(
          'actual timeline review $locale',
          () => find.byType(TimelinePage).evaluate().length == 1,
        );
        final starter = t
            .widget<TimelinePage>(find.byType(TimelinePage))
            .starter!;
        expect(starter.title, title);
        expect(starter.practicedFunctionId, _target);
        expect(starter.blocks, hasLength(15));
        expect(starter.limitFrames, 0);
        final save = find.widgetWithText(
          OutlinedButton,
          copy.timelineSaveNamed,
        );
        await until(
          'named session save ready',
          () =>
              save.evaluate().length == 1 &&
              t.widget<OutlinedButton>(save).onPressed != null,
        );
        await tap(save);
        await until(
          'named session confirmation',
          () => find.text(copy.savedSessionsConfirmation).evaluate().isNotEmpty,
        );
        final shelf = MorningSessionStore(ManagedLibrary(appRoot));
        final named = (await t.runAsync(shelf.list))!
            .singleWhere((s) => s.title == title);
        expect(savedIds.add(named.id), isTrue);
        savedByLocale[locale] = named.id;
        final reopened = (await t.runAsync(
          () => MorningSessionStore(ManagedLibrary(appRoot)).load(named.id),
        ))!;
        expect(reopened.playable, isTrue);
        final actual = reopened.recipe!.timeline!;
        expect(actual.toJson(), starter.toJson());
        expect(await t.runAsync(working.readAsBytes), workingBytes);
        expect(actual.sources, {
          focus10.key,
          focus11.key,
          ...sourcePlan.takes.values.map((v) => v.audio.key),
        });
        final actualPlacements = <({String audio, int start, double gain})>[];
        var cursor = 0;
        final catalog = (await t.runAsync(library.list))!;
        final durations = actual.resolveDurations({
          for (final a in catalog) a.key: a,
        });
        for (final (i, block) in actual.blocks.indexed) {
          for (final voice in block.voices)
            actualPlacements.add((
              audio: voice.audioKey,
              start: cursor + voice.startFrame,
              gain: voice.gain,
            ));
          expect(block.loopBed, isTrue);
          expect(
            block.bedKey,
            block.focusLevel == 11 ? focus11.key : focus10.key,
            reason: 'No substitute Focus 20 bed',
          );
          cursor += durations[i];
        }
        expect(cursor, _expectedFrames);
        expect(actualPlacements, [
          for (final e in sourcePlan.placements)
            if (e.resource != null)
              (
                audio: sourcePlan.takes[e.resource]!.audio.key,
                start: e.start,
                gain: e.gain,
              ),
        ]);
        // Use the real save-confirmation shortcut. Popping the editor
        // while its floating notification remains on-screen obscures the
        // bottom navigation in the synthetic compact viewport.
        final savedShortcut = find.widgetWithText(
          SnackBarAction,
          copy.savedSessionsTitle,
        );
        await until(
          'saved session confirmation shortcut $locale',
          () => savedShortcut.hitTestable().evaluate().length == 1,
        );
        await tap(savedShortcut);
        final row = find.widgetWithText(ListTile, title);
        await until(
          'actual saved timeline reopened $locale',
          () => row.evaluate().isNotEmpty,
        );
        await tap(row);
        await until(
          'actual saved timeline native playback $locale',
          () =>
              find.byType(NowPlayingPanel).evaluate().length == 1 &&
              engine.state == PlaybackState.playing &&
              engine.timelineElapsed > .1,
        );
        expect(engine.playbackDuration, 482);
        final panel = find.byType(NowPlayingPanel);
        await tap(
          find.descendant(of: panel, matching: find.byTooltip(copy.clipPause)),
        );
        await until(
          'real pause $locale',
          () => engine.state == PlaybackState.paused,
        );
        final paused = engine.timelineElapsed;
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 125)),
        );
        expect(engine.timelineElapsed, paused);
        await tap(
          find.descendant(
            of: panel,
            matching: find.byTooltip(copy.playerResume),
          ),
        );
        await until(
          'real resume $locale',
          () => engine.state == PlaybackState.playing,
        );
        await tap(
          find.descendant(of: panel, matching: find.byTooltip(copy.stop)),
        );
        await until(
          'real stop $locale',
          () => engine.state == PlaybackState.stopped,
        );
        await until(
          'saved session shelf restored after stopping $locale',
          () => find.byType(SavedSessionsPage).evaluate().length == 1,
        );
        await backFrom(SavedSessionsPage);
        await until(
          'assembly timeline restored after shelf $locale',
          () => find.byType(TimelinePage).evaluate().length == 1,
        );
        await backFrom(TimelinePage);
        expect(
          (await t.runAsync(shelf.list))!.map((s) => s.id).toSet(),
          savedIds,
        );
        print(
          'Actual $locale editor → named saved session → reopen → replay: 40 exact accepted takes, 15 blocks, 482 seconds; native playback and stored recipe verified.',
        );
      }
      // Reopen the ordinary app against precisely the same synthetic profile.
      await t.pumpWidget(const SizedBox());
      await settle();
      await t.pumpWidget(app());
      await until(
        'fresh Chinese app remembers actual language choice',
        () => destination(copy.tabSettings).evaluate().isNotEmpty,
      );
      expect(
        t.widget<MaterialApp>(find.byType(MaterialApp)).locale,
        const Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans'),
      );
      await select(copy.tabCreate);
      await tap(find.widgetWithText(OutlinedButton, copy.savedSessionsTitle));
      for (final title in titles) {
        await until(
          'saved recipe projected after cold reopen: $title',
          () => find.text(title).evaluate().length == 1,
        );
        expect(find.text(title), findsOneWidget);
      }
      expect(
        (await t.runAsync(MorningSessionStore(library).list))!
            .map((s) => s.id)
            .toSet(),
        savedIds,
      );
      // Complete all ordinary user journeys and the cold reopen first.
      // If the UI fails, do not repeat expensive reference exports.
      for (final (locale, _, _, _) in cases) {
        final sourcePlan = expected[locale]!;
        final reopened = (await t.runAsync(
          () => MorningSessionStore(library).load(savedByLocale[locale]!),
        ))!;
        expect(reopened.playable, isTrue);
        final actual = reopened.recipe!.timeline!;
        final catalog = (await t.runAsync(library.list))!;
        final title = reopened.title;
        // The actual app consumes this saved timeline on the native plan.
        // Export one complete source per locale; no repeated reference render.
        final plan = (await t.runAsync(
          () => buildNativeTimelinePlan(actual, library, catalog),
        ))!;
        expect(plan.stop, 0);
        expect(plan.fade, 0);
        expect(plan.sweeps, isEmpty);
        expect(plan.waking, isEmpty);
        final exported = File('${scratch.path}/$locale.flac');
        await t.runAsync(() async {
          (int, int)? last;
          expect(
            await NativeFlacExport().render(
              blocks: plan.blocks,
              sweeps: plan.sweeps,
              waking: null,
              wakingWindows: plan.waking,
              stop: plan.stop,
              fade: plan.fade,
              bedTransitionFrames: plan.bedTransitionFrames,
              mixFlags: plan.mixFlags,
              ambiencePath: plan.ambiencePath,
              path: exported.path,
              title: title,
              cover: base64Decode(_cover),
              onProgress: (done, total) => last = (done, total),
            ),
            isTrue,
          );
          expect(last, (_expectedFrames, _expectedFrames));
          await _verifyDecoded(exported, sourcePlan);
          final player = NativeEngine(independent: true);
          try {
            player.playFile(exported.path, false, 0, 0);
            for (var i = 0; i < 100 && player.trackElapsed < .1; i++)
              await Future<void>.delayed(const Duration(milliseconds: 20));
            expect(player.trackElapsed, greaterThanOrEqualTo(.1));
            player.seekTo(481.5);
            for (var i = 0; i < 150 && !player.trackCompleted; i++)
              await Future<void>.delayed(const Duration(milliseconds: 20));
            expect(player.trackCompleted, isTrue);
            expect(
              player.takeWholeTrackReceipt(),
              isFalse,
              reason: 'Seeking does not satisfy whole-play learning',
            );
          } finally {
            player.dispose();
          }
        });
        print(
          'Actual $locale complete 482-second decoded stereo FLAC and native file replay verified.',
        );
      }
      for (final entry in regularEnglishAssets.entries)
        expect(
          sha256.convert(File(entry.key).readAsBytesSync()).toString(),
          entry.value,
        );
      expect(
        File('assets/personal/en-US.json').readAsBytesSync(),
        englishBefore,
      );
      expect(offline.attempts, 0);
      await t.pumpWidget(const SizedBox());
      await settle();
    },
    skip: !requested,
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
