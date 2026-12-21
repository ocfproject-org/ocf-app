// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/personal_assembly.dart';
import 'package:ocf_preview/personal_draft_catalog.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final legacySpanishPack =
      Platform.environment['OCF_TEST_FULL_SPANISH_PERSONAL_PACK'];
  final currentPacks =
      Platform.environment['OCF_TEST_FULL_LOCALE_PERSONAL_PACKS'];
  final registry = jsonDecode(
    File('tool/private-locale-registry.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  for (final locale in ['es', 'pt-BR']) {
    final packPath = currentPacks == null
        ? (locale == 'es' ? legacySpanishPack : null)
        : '$currentPacks/$locale.json';
    final digest = currentPacks == null
        ? '2e19274afd8795691dc6369d7a1d07471fd8f504ebb0deb0f48973807eef3a2d'
        : registry['locales'][locale]['personal'] as String;
    final revision = currentPacks == null
        ? '6c2be67e432879f3f938bc261a6e2c207c749a3d'
        : registry['core_revision'] as String;
    _verifySession(locale, packPath, digest, revision);
  }
}

void _verifySession(
  String locale,
  String? packPath,
  String digest,
  String revision,
) {
  test(
    'pinned $locale session reopens and renders with exactly its local sources',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-es-session-');
      addTearDown(() => root.delete(recursive: true));
      final library = ManagedLibrary(root);
      final en = PersonalFunctionCatalog.decode(
        await File('assets/personal/en-US.json').readAsString(),
      );
      final draft = await PersonalDraftLoader(
        bundle: _Pack(await File(packPath!).readAsBytes()),
        receipts: {locale: (sha256: digest, coreRevision: revision)},
      ).load(locale);
      final es = draft.matchTiming(en);
      final plan = es.functions.firstWhere(
        (p) => p.id == 'OCF-BOD-003' && p.supportsPremixedPreparation,
        orElse: () =>
            es.functions.firstWhere((p) => p.supportsPremixedPreparation),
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
      final expected = <String, LocalAudio>{};
      for (final key in required) {
        final prompt = es.prompts[key]!.identity();
        expect(prompt.locale, locale);
        final audio = await local(MediaRole.narration);
        expected[key] = audio;
        await takes.accept(prompt, audio);
      }
      final reopenedTakes = await PersonalTakeIndex(root).read();
      final byKey = {
        for (final media in await library.list()) media.key: media,
      };
      final resolved = {
        for (final key in required)
          key: byKey[reopenedTakes[es.prompts[key]!.identity()]]!,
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
      player.seekTo(frames / timelineRate - 1);
      for (
        var attempt = 0;
        attempt < 100 && !player.trackCompleted;
        attempt++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(player.trackCompleted, isTrue);
      print(
        'Verified ${resolved.length} $locale takes, ${reopened.blocks.length} blocks, ${frames / timelineRate}s FLAC.',
      );
    },
    skip: packPath == null,
    timeout: const Timeout(Duration(minutes: 6)),
  );
}

class _Pack extends CachingAssetBundle {
  _Pack(this.bytes);
  final Uint8List bytes;
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(bytes);
}
