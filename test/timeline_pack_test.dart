// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/custom_presentation.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/session_zip.dart';
import 'package:ocf_preview/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixtureDir = Platform.environment['OCF_MEDIA_FIXTURES'];

  test('timeline archives require a distinct playback capability and exact sources', () {
    final bed = LocalAudio('a' * 64, 'wav', 'Bed', MediaRole.signalBed, 10);
    final block = SessionSegment(
      title: 'Bed segment',
      bedKey: bed.key,
      voices: [],
      fixedFrames: 48000,
    );
    final draft = SessionTimeline(title: 'Timeline', blocks: [block, block]);
    final recipe = PackRecipe(
      draft.title,
      MixDraft()..noise = null,
      [bed],
      {bed.key},
      {},
      draft,
    );
    final encoded = recipe.encode();
    expect(encoded['requiredCapabilities'], ['ocf.timeline.v1']);
    expect(encoded, isNot(contains('mix')));
    expect(PackRecipe.decode(encoded).timeline!.blocks.length, 2);
    for (final tamper in <Map<String, Object?>>[
      {
        'requiredCapabilities': ['ocf.mix.v1'],
      },
      {'mix': MixDraft().encode()},
      {
        'media': [bed.toJson(), bed.toJson()],
      },
      {'media': []},
      {
        'includedMedia': [bed.key, bed.key],
      },
      {
        'includedMedia': ['../extra.wav'],
      },
    ]) {
      expect(
        () => PackRecipe.decode({...encoded, ...tamper}),
        throwsFormatException,
      );
    }
  });

  test('silent timeline and standalone preset survive pack and backup', () async {
    final root = await Directory.systemTemp.createTemp('ocf-silent-portable-');
    addTearDown(() => root.delete(recursive: true));
    final source = await Directory('${root.path}/source').create();
    final target = await Directory('${root.path}/target').create();
    final work = await Directory('${root.path}/work').create();
    final hold = SessionSegment(
      title: 'Hold',
      fixedFrames: 96000,
      voices: [],
    );
    final timeline = SessionTimeline(title: 'Silent session', blocks: [hold]);
    final recipe = PackRecipe(
      timeline.title,
      MixDraft()..noise = null,
      [],
      {},
      {},
      timeline,
    );
    final encoded = recipe.encode();
    expect(encoded['schemaVersion'], 1);
    final nested = encoded['timeline'] as Map<String, Object?>;
    expect(nested['schemaVersion'], 9);
    expect(PackRecipe.decode(encoded).encode(), encoded);
    expect(
      () => PackRecipe.decode({
        ...encoded,
        'timeline': {...nested, 'schemaVersion': 1},
      }),
      throwsFormatException,
    );

    await TimelineStore(source).write(timeline, [hold]);
    final sourceBytes =
        await File('${source.path}/session-timeline.json').readAsString();
    final backup = await prepareNativeBackup(source: source, workParent: work);
    addTearDown(backup.dispose);
    final reviewed = await prepareNativeRestore(
      archive: backup.file,
      target: target,
      workParent: work,
    );
    addTearDown(reviewed.dispose);
    expect(reviewed.unresolvedMedia, 0);
    final targetFile = File('${target.path}/session-timeline.json');
    expect(await targetFile.exists(), false);
    await reviewed.apply();
    final restored = await TimelineStore(target).read();
    expect(restored.timeline.toJson(), timeline.toJson());
    expect(restored.presets.single.toJson(), hold.toJson());
    expect(restored.timeline.resolveDurations({}), [96000]);
    expect(await targetFile.readAsString(), sourceBytes);
  });

  test('full ZIP keeps exact bytes, repeated inputs once, cues, cover and cap offline', () async {
    final root = await Directory.systemTemp.createTemp('ocf-timeline-pack-');
    addTearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });
    final source = ManagedLibrary(Directory('${root.path}/original'));
    final rec = await source.importFile(
      File('$fixtureDir/test.wav'),
      'Synthetic bed.wav',
      MediaRole.signalBed,
    );
    final rec2 = await source.importFile(
      File('$fixtureDir/test.flac'),
      'Second stereo bed.flac',
      MediaRole.signalBed,
    );
    final voice = await source.importFile(
      File('$fixtureDir/test.mp3'),
      'Synthetic cue.mp3',
      MediaRole.narration,
    );
    final first = SessionSegment(
      title: 'First stereo bed',
      bedKey: rec.key,
      voices: [],
      loopBed: true,
      fixedFrames: 5 * timelineRate,
    );
    final follow = SessionSegment(
      title: 'Second bed with cue',
      bedKey: rec2.key,
      loopBed: true,
      voices: [SegmentVoice(voice.key, timelineRate, .75)],
      fixedFrames: 5 * timelineRate,
    );
    final timeline = SessionTimeline(
      title: 'Portable timeline proof',
      background: TimelineBackground.pink,
      transitionCue: TimelineTransitionCue.chime,
      blocks: [first, follow, first],
      limitFrames: 13 * timelineRate,
    );
    final items = [rec, rec2, voice];
    final catalog = {for (final item in items) item.key: item};
    final cover = await CustomPresentation.fromTimeline(
      timeline,
      timeline.resolveDurations(catalog),
    ).makeCover();
    expect(cover, isNotNull);
    final recipe = PackRecipe(
      timeline.title,
      MixDraft()..noise = null,
      items,
      timeline.sources,
      {},
      timeline,
    );
    final archive = File('${root.path}/transfer.zip');
    await SessionPack.export(
      archive,
      recipe,
      source,
      zip: true,
      artwork: cover,
    );
    final verification = await root.createTemp('inspect-');
    final entries = SessionZip.extract(archive, verification);
    expect(entries, {
      'session.json',
      SessionZip.coverPath,
      for (final i in items) 'media/${i.key}',
    });
    final metadata = jsonDecode(
      await File('${verification.path}/session.json').readAsString(),
    ) as Map<String, Object?>;
    expect(metadata['timeline'], timeline.toJson());
    final demo = Platform.environment['OCF_TIMELINE_DEMO'];
    if (demo != null) await archive.copy(demo);

    await source.root.delete(recursive: true);
    final receiving = ManagedLibrary(Directory('${root.path}/receiving'));
    final preview = await SessionPack.preview(archive, receiving, zip: true);
    expect(preview.missing, isEmpty);
    expect(preview.included, 3);
    expect(preview.artwork, cover);
    expect(preview.recipe.timeline!.toJson(), timeline.toJson());
    await preview.install(receiving);
    final installed = await receiving.list();
    expect(installed.length, 3);
    for (final clip in installed) {
      final hash =
          (await sha256.bind(File(receiving.pathOf(clip)).openRead()).first)
              .toString();
      expect(hash, clip.sha256);
    }
    final store = TimelineStore(receiving.root);
    await store.write(preview.recipe.timeline!, [], artwork: preview.artwork);
    final reopened = await store.read();
    expect(reopened.artwork, cover);
    expect(reopened.timeline.toJson(), timeline.toJson());
    final installedByKey = {for (final i in installed) i.key: i};
    expect(
      reopened.timeline.resolveDurations(installedByKey),
      [5, 5, 5].map((s) => s * timelineRate),
    );

    final reexport = File('${root.path}/reexport.zip');
    await SessionPack.export(
      reexport,
      PackRecipe(
        timeline.title,
        MixDraft()..noise = null,
        installed,
        timeline.sources,
        {},
        reopened.timeline,
      ),
      receiving,
      zip: true,
      artwork: reopened.artwork,
    );
    final importedAgain = await SessionPack.preview(
      reexport,
      receiving,
      zip: true,
    );
    expect(importedAgain.included, 3);
    expect(importedAgain.recipe.timeline!.toJson(), timeline.toJson());
    await importedAgain.cancel();

    final json = File('${root.path}/recipe.json');
    await SessionPack.export(json, recipe, source, zip: false, artwork: cover);
    final empty = ManagedLibrary(Directory('${root.path}/empty'));
    final settingsOnly = await SessionPack.preview(json, empty, zip: false);
    expect(settingsOnly.missing.map((v) => v.key).toSet(), timeline.sources);
    expect(settingsOnly.artwork, isNull);
    await settingsOnly.cancel();
  }, skip: fixtureDir == null);
}
