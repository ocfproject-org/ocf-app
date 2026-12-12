// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/timeline.dart';

void main() {
  late Directory root;
  setUp(() async => root = await Directory.systemTemp.createTemp('ocf-takes-'));
  tearDown(() async => root.delete(recursive: true));
  LocalAudio media(String unit, {MediaRole role = MediaRole.narration}) =>
      LocalAudio(unit * 64, 'wav', 'Verification take', role, 1.25);
  TakePrompt prompt(
    String tail, {
    String locale = 'en-US',
    String source = 'a',
    String words = 'Plus Recall',
  }) => personalPrompt(
    resource: 'hplus.$tail',
    locale: locale,
    sourceRevision: source * 64,
    wording: words,
  );

  test(
    'unassign keeps shared bytes and a saved timeline reference intact',
    () async {
      final chosen = prompt('shared.body-comfort');
      final otherLocale = prompt('shared.body-comfort', locale: 'es');
      final altWording = prompt(
        'shared.body-comfort',
        words: 'Different words',
      );
      final store = PersonalTakeIndex(root);
      final original = media('1');
      final other = media('2');
      final mediaRoot = await Directory('${root.path}/media').create();
      final audio = await File('${mediaRoot.path}/${original.key}')
          .writeAsString('synthetic media fixture');
      final sidecar = await File('${audio.path}.json').writeAsString('{}');
      final timelineStore = TimelineStore(root);
      final timeline = SessionTimeline(
        title: 'Saved routine',
        blocks: [
          SessionSegment(
            title: 'Recorded prompt',
            voices: [SegmentVoice(original.key, 0, 0.5)],
          ),
        ],
      );
      await timelineStore.write(timeline, []);
      final saved = await File('${root.path}/session-timeline.json')
          .readAsBytes();

      await store.accept(chosen, original);
      await store.accept(otherLocale, other);
      await store.accept(altWording, original);
      await store.unassign(chosen, expectedAudio: original.key);

      expect(await store.read(), {
        otherLocale: other.key,
        altWording: original.key,
      });
      expect(await audio.readAsString(), 'synthetic media fixture');
      expect(await sidecar.readAsString(), '{}');
      expect(
        await File('${root.path}/session-timeline.json').readAsBytes(),
        saved,
      );
      expect((await timelineStore.read()).timeline.sources, {original.key});
    },
  );

  test(
    'a stale unassign cannot remove a replacement or write any changes',
    () async {
      final key = prompt('shared.body-comfort');
      final other = prompt('shared.body-comfort', locale: 'pt-BR');
      final index = PersonalTakeIndex(root);
      await index.accept(key, media('a'));
      await index.accept(other, media('a'));
      await index.accept(key, media('b'));
      final file = File('${root.path}/personal-accepted-takes.json');
      final before = await file.readAsBytes();

      await expectLater(
        index.unassign(key, expectedAudio: media('a').key),
        throwsFormatException,
      );
      expect(await file.readAsBytes(), before);
      expect(await index.read(), {key: media('b').key, other: media('a').key});
    },
  );

  test(
    'same spoken cue is not a fallback; same exact shared prompt reuses',
    () async {
      final imprint = prompt('function.ocf-cog-004.function-body');
      final recall = prompt('function.ocf-cog-006.function-body');
      final prep = prompt('shared.body-comfort', words: 'Shared preparation');
      final first = PersonalTakeIndex(root);
      await Future.wait([
        first.accept(imprint, media('1')),
        first.accept(prep, media('2')),
      ]);
      final next = PersonalTakeIndex(root);
      final initial = await next.read();
      expect(initial[recall], isNull);
      expect(initial[imprint], media('1').key);
      expect(initial[prep], media('2').key);
      await next.accept(recall, media('3'));
      expect(await first.read(), {
        imprint: media('1').key,
        prep: media('2').key,
        recall: media('3').key,
      });
    },
  );

  test('editing wording, canonical version, or locale never silently reuses a take', () async {
    const key = 'shared.body-comfort';
    final accepted = await Future(() async {
      final store = PersonalTakeIndex(root);
      await store.accept(prompt(key), media('1'));
      return store.read();
    });
    expect(accepted[prompt(key, words: 'Edited wording')], isNull);
    expect(accepted[prompt(key, source: 'b')], isNull);
    expect(accepted[prompt(key, locale: 'en-GB')], isNull);
  });

  test(
    'invalid or failed replacements preserve old entries and never touch audio',
    () async {
      final key = prompt('function.ocf-cog-004.function-body');
      final store = PersonalTakeIndex(root);
      final first = media('1');
      final original = await File('${root.path}/${first.key}')
          .writeAsString('existing audio');
      await store.accept(key, first);
      await expectLater(
        store.accept(key, media('2', role: MediaRole.ambience)),
        throwsFormatException,
      );
      expect((await store.read())[key], first.key);
      await store.accept(key, media('2'));
      expect((await store.read())[key], media('2').key);
      expect(await original.readAsString(), 'existing audio');

      final file = File('${root.path}/personal-accepted-takes.json');
      await file.writeAsString('invalid existing data');
      await expectLater(store.accept(key, media('3')), throwsFormatException);
      expect(await file.readAsString(), 'invalid existing data');
    },
  );
  test('edited wording can be recovered explicitly after reopening, not auto-matched', () async {
    const resource = 'shared.body-comfort';
    const edited = 'A personal choice costs no network connection.';
    final key = prompt(resource, words: edited);
    final index = PersonalTakeIndex(root);
    await expectLater(
      index.accept(key, media('3'), wording: 'different'),
      throwsFormatException,
    );
    await index.accept(key, media('3'), wording: edited);
    final restored = await PersonalTakeIndex(root).entries();
    expect(restored[prompt(resource)], isNull);
    expect(restored[key], (audio: media('3').key, wording: edited));
    await index.accept(key, media('4'));
    expect((await index.entries())[key], (
      audio: media('4').key,
      wording: edited,
    ));
  });
}
