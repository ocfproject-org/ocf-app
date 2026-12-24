// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/personal_assembly.dart';
import 'package:ocf_preview/personal_draft_catalog.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/regular_locale_admission.dart';
import 'package:ocf_preview/regular_locale_pins.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final packPath = Platform.environment['OCF_TEST_FULL_SPANISH_PERSONAL_PACK'];
  const digest =
      '2e19274afd8795691dc6369d7a1d07471fd8f504ebb0deb0f48973807eef3a2d';
  test(
    'pinned Spanish session reopens and renders with exactly its local sources',
    () async {
      final en = PersonalFunctionCatalog.decode(
        await File('assets/personal/en-US.json').readAsString(),
      );
      final draft = await PersonalDraftLoader(
        bundle: _Pack(await File(packPath!).readAsBytes()),
        receipts: {
          'es': (
            sha256: digest,
            coreRevision: '6c2be67e432879f3f938bc261a6e2c207c749a3d',
          ),
        },
      ).load('es');
      await _verifyRenderedSession('es', en, draft.matchTiming(en));
    },
    skip: packPath == null,
    timeout: const Timeout(Duration(minutes: 6)),
  );

  // Staging alone must not start native playback in the ordinary model suite.
  final directory = Platform.environment['OCF_REGULAR_LOCALE_FIXTURES'];
  final renderRequested =
      Platform.environment['OCF_TEST_REGULAR_PERSONAL_RENDER'] == '1';
  for (final locale in regularLocaleTags) {
    test(
      'regular admitted $locale full Personal session renders and replays',
      () async {
        expect(
          directory,
          isNotNull,
          reason: 'Supply the exact staged payload.',
        );
        final pulseSink = _requireIsolatedPulse();
        final content = await _admitRegularFixture(directory!);
        final en = PersonalFunctionCatalog.decode(
          await File('assets/personal/en-US.json').readAsString(),
        );
        final siblingLocale = locale == 'es' ? 'pt-BR' : 'es';
        final localized = await loadPersonalRecordingCatalog(
          en,
          locale: locale,
          loader: content.personal,
        );
        final sibling = await loadPersonalRecordingCatalog(
          en,
          locale: siblingLocale,
          loader: content.personal,
        );
        expect(localized.functions, hasLength(59));
        expect(sibling.functions, hasLength(59));
        await _verifyRenderedSession(
          locale,
          en,
          localized,
          sibling: sibling,
          pulseSink: pulseSink,
        );
      },
      skip: renderRequested
          ? false
          : 'Explicit native opt-in, exact staged receipt and isolated sink required.',
      timeout: const Timeout(Duration(minutes: 6)),
    );
  }
}

// The receipt is the actual staged ordinary Linux payload. The only injected
// piece is native build evidence, deliberately derived here for this source
// fixture (not an installed app/installer proof). Digest and content pins
// remain the production, app-owned values; no hash override or fallback.
Future<RegularLocaleContent> _admitRegularFixture(String directory) async {
  final bundle = _RegularPack(directory);
  final receipt = await bundle.load(regularLocaleReceiptPath);
  final bytes = Uint8List.sublistView(receipt);
  final metadata = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
  final git = Process.runSync('git', ['rev-parse', 'HEAD']);
  expect(git.exitCode, 0);
  final revision = (git.stdout as String).trim();
  expect(metadata['app_revision'], revision);
  final content = await resolveInstalledRegularLocales(
    enabled: true,
    platform: TargetPlatform.linux,
    isWeb: false,
    expectedChannel: 'github-linux-deb',
    bundle: bundle,
    readNative: () async => {
      'channel': 'github-linux-deb',
      'package': 'ocf-preview',
      'appRevision': revision,
      'versionName': metadata['version_name'] as String,
      'versionCode': (metadata['version_code'] as int).toString(),
      'receiptSha256': sha256.convert(bytes).toString(),
    },
  );
  expect(
    content,
    isNotNull,
    reason: 'The ordinary paired receipt must admit.',
  );
  return content!;
}

List<List<String>> _pulse(String kind) {
  final server = Platform.environment['PULSE_SERVER']!;
  final result = Process.runSync('pactl', [
    '--server=$server',
    'list',
    'short',
    kind,
  ]);
  expect(result.exitCode, 0, reason: '${result.stderr}');
  return const LineSplitter()
      .convert(result.stdout as String)
      .where((line) => line.trim().isNotEmpty)
      .map((line) => line.trim().split(RegExp(r'\s+')))
      .toList();
}

String _requireIsolatedPulse() {
  final server = Platform.environment['PULSE_SERVER'] ?? '';
  final sink = Platform.environment['PULSE_SINK'];
  final runnerTemp = Platform.environment['RUNNER_TEMP'];
  expect(Platform.isLinux, isTrue);
  expect(
    server.startsWith('unix:/tmp/ocf-') ||
        (Platform.environment['GITHUB_ACTIONS'] == 'true' &&
            Platform.environment['RUNNER_ENVIRONMENT'] == 'github-hosted' &&
            runnerTemp != null &&
            server.startsWith('unix:$runnerTemp/ocf-')),
    isTrue,
    reason: 'Use an isolated fixture Pulse socket, not the user session.',
  );
  expect(['ocf_test', 'ocf_fixture'].contains(sink), isTrue);
  final sinks = _pulse('sinks');
  expect(sinks, hasLength(1));
  expect(sinks.single[1], sink);
  expect(sinks.single[2], 'module-null-sink.c');
  expect(_pulse('sink-inputs'), isEmpty);
  return sinks.single[0];
}

Future<void> _verifyRenderedSession(
  String locale,
  PersonalFunctionCatalog en,
  PersonalFunctionCatalog localized, {
  PersonalFunctionCatalog? sibling,
  String? pulseSink,
}) async {
  final root = await Directory.systemTemp.createTemp(
    'ocf-${locale.toLowerCase()}-session-',
  );
  addTearDown(() => root.delete(recursive: true));
  final library = ManagedLibrary(root);
  final plan = localized.functions.firstWhere(
    (p) => p.id == 'OCF-BOD-003' && p.supportsPremixedPreparation,
    orElse: () =>
        localized.functions.firstWhere((p) => p.supportsPremixedPreparation),
  );
  final required = plan.requiredPrompts();
  final bytes = await File('assets/starter/stereo-reference.wav')
      .readAsBytes();
  var marker = 0;
  Future<LocalAudio> local(MediaRole role) async {
    final folder = await Directory('${root.path}/recording-drafts')
        .create(recursive: true);
    final id = ++marker;
    final f = File('${folder.path}/source-$id.wav');
    final copy = bytes.sublist(0);
    copy[copy.length - 14] ^= id;
    await f.writeAsBytes(copy);
    return library.saveRecording(f, 'Synthetic source $id', role, null);
  }

  final focus10 = await local(MediaRole.signalBed);
  final focus11 = await local(MediaRole.signalBed);
  final unknownPrep = await local(MediaRole.completeRecording);
  final english = await local(MediaRole.narration);
  final takes = PersonalTakeIndex(root);
  final opener = plan.slots['opener']!;
  await takes.accept(en.prompts[opener]!.identity(), english);
  TakePrompt? otherPrompt;
  LocalAudio? otherTake;
  if (sibling != null) {
    final prompt = sibling.prompts[opener]!.identity();
    expect(prompt.locale, isNot(locale));
    otherPrompt = prompt;
    final audio = await local(MediaRole.narration);
    otherTake = audio;
    await takes.accept(prompt, audio);
  }
  final expected = <String, LocalAudio>{};
  for (final key in required) {
    final prompt = localized.prompts[key]!.identity();
    expect(prompt.locale, locale);
    final audio = await local(MediaRole.narration);
    expected[key] = audio;
    await takes.accept(prompt, audio);
  }
  final reopenedTakes = await PersonalTakeIndex(root).read();
  if (sibling != null) {
    expect(reopenedTakes[en.prompts[opener]!.identity()], english.key);
    expect(reopenedTakes[otherPrompt!], otherTake!.key);
  }
  final byKey = {
    for (final media in await library.list()) media.key: media,
  };
  final resolved = {
    for (final key in required)
      key: byKey[reopenedTakes[localized.prompts[key]!.identity()]]!,
  };
  expect(
    resolved.map((k, v) => MapEntry(k, v.key)),
    expected.map((k, v) => MapEntry(k, v.key)),
  );

  SessionTimeline assemble({LocalAudio? prep}) => assemblePersonalFunction(
    plan: plan,
    takes: resolved,
    focus10: focus10,
    focus11: focus11,
    title: plan.title,
    premixedPreparation: prep,
  );
  final saved = File('${root.path}/timeline.json');
  await saved.writeAsString(jsonEncode(assemble().toJson()));
  final reopened = SessionTimeline.fromJson(
    jsonDecode(await saved.readAsString()) as Map<String, Object?>,
  );
  final expectedVoices = {
    for (final p in plan.place({
      for (final e in expected.entries)
        e.key: timelineFramesForSeconds(e.value.seconds),
    }))
      if (p.resource != null) expected[p.resource]!.key,
  };
  expect(reopened.sources, {focus10.key, focus11.key, ...expectedVoices});
  expect(
    reopened.blocks.expand((b) => b.voices).map((v) => v.audioKey).toSet(),
    expectedVoices,
  );
  expect(reopened.blocks.map((b) => b.bedKey).toSet(), {
    focus10.key,
    focus11.key,
  });

  if (otherTake != null) {
    expect(reopened.sources, isNot(contains(otherTake.key)));
  }

  // Explicit premixes are opaque: they never masquerade as a verified take.
  final mixed = assemble(prep: unknownPrep);
  final premix = mixed.blocks.singleWhere(
    (b) => b.bedKey == unknownPrep.key,
  );
  expect(premix.voices, isEmpty);
  expect(premix.loopBed, isFalse);
  expect(mixed.sources, isNot(contains(english.key)));

  final native = await buildNativeTimelinePlan(
    reopened,
    library,
    byKey.values,
  );
  final out = File('${root.path}/localized.flac');
  (int, int)? last;
  expect(
    await NativeFlacExport().render(
      blocks: native.blocks,
      sweeps: native.sweeps,
      waking: null,
      wakingWindows: native.waking,
      stop: native.stop,
      fade: native.fade,
      path: out.path,
      title: reopened.title,
      cover: base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
      ),
      onProgress: (frames, total) => last = (frames, total),
    ),
    isTrue,
  );
  final frames = native.stop == 0
      ? native.durations.fold(0, (sum, length) => sum + length)
      : native.stop;
  expect(last, (frames, frames));
  expect(
    NativeEngine.fileDuration(out.path, inspect: true),
    closeTo(frames / timelineRate, .02),
  );
  final player = NativeEngine();
  addTearDown(player.dispose);
  player.playFile(out.path, false, 0, 0);
  for (
    var attempt = 0;
    attempt < 50 && player.trackElapsed < .1;
    attempt++
  ) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  expect(player.trackElapsed, greaterThanOrEqualTo(.1));
  if (pulseSink != null) {
    final playing = _pulse('sink-inputs');
    expect(playing, hasLength(1));
    expect(playing.single[1], pulseSink);
  }
  player.seekTo(frames / timelineRate - 1);
  for (
    var attempt = 0;
    attempt < 100 && !player.trackCompleted;
    attempt++
  ) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  expect(player.trackCompleted, isTrue);
  if (sibling != null) {
    for (final media in byKey.values) {
      expect(
        sha256.convert(await File(library.pathOf(media)).readAsBytes()).toString(),
        media.sha256,
      );
    }
  }
  print(
    'Verified ${resolved.length} $locale takes, ${reopened.blocks.length} blocks, ${frames / timelineRate}s FLAC.',
  );
}

class _RegularPack extends CachingAssetBundle {
  _RegularPack(this.directory);

  final String directory;

  @override
  Future<ByteData> load(String key) async {
    final String path;
    if (regularEnglishAssets.containsKey(key)) {
      path = key;
    } else if (key == regularLocaleReceiptPath ||
        regularLocalizedAssets.containsKey(key)) {
      path = '$directory/$key';
    } else {
      throw FormatException('Unexpected fixture asset: $key');
    }
    if (await FileSystemEntity.type(path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw FormatException('Missing or non-regular fixture asset: $key');
    }
    final file = File(path);
    final limit = key == regularLocaleReceiptPath ? 16 * 1024 : 8 * 1024 * 1024;
    final length = await file.length();
    if (length == 0 || length > limit) {
      throw FormatException('Invalid fixture asset size: $key');
    }
    final bytes = await file.readAsBytes();
    if (bytes.length != length) {
      throw FormatException('Fixture asset changed while reading: $key');
    }
    return ByteData.sublistView(bytes);
  }
}

class _Pack extends CachingAssetBundle {
  _Pack(this.bytes);
  final Uint8List bytes;
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(bytes);
}
