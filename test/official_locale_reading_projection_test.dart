// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_locale_pack.dart';
import 'package:ocf_preview/official_locale_reading_projection.dart';
import 'package:ocf_preview/official_locale_snapshot_store.dart';

import 'official_locale_snapshot_store_test.dart' show generation;

const firstFunction = 'OCF-EXP-001';
const firstCommand = 'OCF-CMD-EXP-001-PRIMARY';
const newFunction = 'OCF-EXP-999';
const newCommand = 'OCF-CMD-EXP-999-PRIMARY';
const tags = ['en-US', 'es', 'pt-BR'];

OfficialAudio fixtureOffer({String locale = 'en-US', String edition = '0.3.0'}) =>
    OfficialAudio.fromJson({
      'assetId': 'asset-${'1' * 64}',
      'title': 'Independent English recording',
      'functionId': firstFunction,
      'tag': 'audio-$edition',
      'edition': edition,
      'locale': locale,
      'voice': 'Original voice',
      'sha256': 'c' * 64,
      'bytes': 1024,
      'filename': 'recording1.mp3',
      'sourceCommit': 'a' * 40,
      'manifestSha256': 'd' * 64,
    });

/// Synthetic pack and separately supplied Audio inventory; no publisher or
/// production descriptor is involved in this local deterministic fixture.
LocaleSnapshotInput withRecording(
  int sequence,
  OfficialAudio audio, {
  bool add = false,
  bool changeForeignTitle = false,
  String? corrupt,
}) {
  final base = generation(sequence, add: add);
  return LocaleSnapshotInput(
    sequence: base.sequence,
    coreRevision: base.coreRevision,
    audioRevision: base.audioRevision,
    packs: {
      for (final entry in base.packs.entries)
        entry.key: _pack(
          entry.key, entry.value.bytes, audio,
          changeForeignTitle: changeForeignTitle,
          corrupt: corrupt == entry.key,
        ),
    },
  );
}

({String sha256, Uint8List bytes}) _pack(
  String locale,
  Uint8List raw,
  OfficialAudio offer, {
  required bool changeForeignTitle,
  required bool corrupt,
}) {
  final data = jsonDecode(utf8.decode(raw)) as Map<String, dynamic>;
  final row = (data['functions'] as List).first as Map<String, dynamic>;
  row['audio'] = [
    {
      'assetId': offer.assetId,
      'edition': offer.edition,
      'locale': offer.locale,
    },
  ];
  if (changeForeignTitle && locale != 'en-US') {
    row['title'] = '$locale revised function 001';
  }
  final bytes = Uint8List.fromList(utf8.encode(jsonEncode(data)));
  return (
    sha256: sha256.convert(bytes).toString(),
    bytes: corrupt ? Uint8List.sublistView(bytes, 0, bytes.length - 1) : bytes,
  );
}

void main() {
  late Directory root;
  late OfficialAudio audio;
  late LocaleSnapshotInput bundled;
  OfficialLocaleSnapshotStore open() => OfficialLocaleSnapshotStore(
    root: root,
    bundled: bundled,
    supportedReader: 1,
    verifiedAudio: (revision, id, ref) =>
        revision == bundled.audioRevision &&
        id == audio.functionId &&
        ref.assetId == audio.assetId &&
        ref.edition == audio.edition &&
        ref.locale == audio.locale,
  );
  ({String audioRevision, OfficialAudio offer})? resolve(
    String revision, String id, LocalePackAudio ref,
  ) => revision == bundled.audioRevision &&
      id == audio.functionId &&
      ref.assetId == audio.assetId &&
      ref.edition == audio.edition &&
      ref.locale == audio.locale
      ? (audioRevision: revision, offer: audio)
      : null;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocf-reading-route-test.');
    audio = fixtureOffer();
    bundled = withRecording(1, audio);
  });
  tearDown(() => root.delete(recursive: true));

  test('captured route stays A while a coherent B adds a text-only row', () async {
    final store = open();
    final old = await store.read();
    final routesA = {
      for (final locale in tags)
        locale: OfficialLocaleReadingProjection.capture(
          old, locale: locale, resolveRecording: resolve,
        ),
    };
    final beforeEnglish = routesA['en-US']!.detail(firstFunction)!;
    await store.admit(withRecording(
      2, audio, add: true, changeForeignTitle: true,
    ));
    final coldB = await open().read();
    for (final locale in tags) {
      final a = routesA[locale]!;
      final b = OfficialLocaleReadingProjection.capture(
        coldB, locale: locale, resolveRecording: resolve,
      );
      expect(a.sequence, 1);
      expect(a.entries, hasLength(59));
      expect(a.detail(newFunction), isNull);
      expect(a.detail(firstFunction)!.title, '$locale function 001');
      expect(b.sequence, 2);
      expect(b.coreRevision, bundled.coreRevision);
      expect(b.audioRevision, bundled.audioRevision);
      expect(b.entries, hasLength(60));
      final added = b.detail(newFunction)!;
      expect(identical(added, b.search('$locale cue 999').single), isTrue);
      expect(identical(added, b.cue(newFunction, newCommand)!.detail), isTrue);
      expect(b.cue(newFunction, newCommand)!.command, added.commands.single);
      expect(added.commands.single.spokenCue, '$locale cue 999');
      expect(added.transcript.map((row) => row.text), [
        '$locale shared preparation',
        '$locale ordered transcript 999',
      ]);
      expect(added.transcript.last.commandId, newCommand);
      expect(added.hasRecordings, isFalse);
      expect(added.recordings, isEmpty);
      expect(b.cue(firstFunction, newCommand), isNull);
      final existing = b.detail(firstFunction)!;
      expect(existing.title,
          locale == 'en-US' ? '$locale function 001' : '$locale revised function 001');
      expect(existing.commands.single.id, firstCommand);
      expect(existing.recordings.single.recordingLocale, 'en-US');
      expect(existing.recordings.single.readingLocale, locale);
      expect(identical(existing.recordings.single.offer, audio), isTrue);
      expect(existing.recordings.single.offer.title, 'Independent English recording');
      expect(() => existing.recordings.clear(), throwsUnsupportedError);
      expect(() => added.commands.clear(), throwsUnsupportedError);
      expect(() => added.transcript.clear(), throwsUnsupportedError);
      if (locale == 'en-US') {
        expect(existing.title, beforeEnglish.title);
        expect(existing.commands, beforeEnglish.commands);
        expect(existing.transcript, beforeEnglish.transcript);
      }
    }
    expect(() => OfficialLocaleReadingProjection.capture(
      coldB, locale: 'pt-PT', resolveRecording: resolve,
    ), throwsArgumentError);
  });

  test('reject C and preserve exact cold B search/detail/cue/reading/offer', () async {
    final store = open();
    final b = await store.admit(withRecording(
      2, audio, add: true, changeForeignTitle: true,
    ));
    final captured = OfficialLocaleReadingProjection.capture(
      b, locale: 'es', resolveRecording: resolve,
    );
    await expectLater(store.admit(withRecording(
      3, audio, add: true, corrupt: 'pt-BR',
    )), throwsFormatException);
    final cold = OfficialLocaleReadingProjection.capture(
      await open().read(), locale: 'es', resolveRecording: resolve,
    );
    expect(cold.sequence, captured.sequence);
    final result = cold.search('revised function 001').single;
    expect(result.title, captured.detail(firstFunction)!.title);
    expect(result.transcript, captured.detail(firstFunction)!.transcript);
    expect(cold.cue(firstFunction, firstCommand)!.command,
        captured.cue(firstFunction, firstCommand)!.command);
    expect(result.recordings.single.offer.toJson(),
        captured.detail(firstFunction)!.recordings.single.offer.toJson());
  });

  test('capture fails rather than inventing or cross-joining Audio evidence', () async {
    final snapshot = await open().read();
    for (final resolver in <ResolveLocaleReadingRecording>[
      (_, _, _) => null,
      (_, _, _) => (audioRevision: 'f' * 40, offer: audio),
      (revision, _, _) => (
        audioRevision: revision, offer: fixtureOffer(locale: 'es'),
      ),
      (revision, _, _) => (
        audioRevision: revision, offer: fixtureOffer(edition: '0.2.0'),
      ),
    ]) {
      expect(() => OfficialLocaleReadingProjection.capture(
        snapshot, locale: 'es', resolveRecording: resolver,
      ), throwsFormatException);
    }
    var calls = 0;
    final captured = OfficialLocaleReadingProjection.capture(
      snapshot,
      locale: 'es',
      resolveRecording: (revision, id, ref) {
        calls++;
        return resolve(revision, id, ref);
      },
    );
    expect(calls, 1);
    expect(captured.entries.length, 59);
    expect(captured.search('es cue 001').single.recordings.single.offer, audio);
    captured.detail(firstFunction);
    captured.cue(firstFunction, firstCommand);
    expect(calls, 1);
  });
}
