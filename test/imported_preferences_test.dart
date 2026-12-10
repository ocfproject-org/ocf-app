// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/imported_learning.dart';
import 'package:ocf_preview/imported_smart.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/smart.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
  final offers = OfficialAudio.browse(
    File('test/fixtures/web-migration/published-catalog-excerpt.json')
        .readAsBytesSync(),
  );
  OfficialAudio at(String id, String edition) => offers.firstWhere(
    (row) => row.functionId == id && row.edition == edition,
  );
  const comfort = 'OCF-BOD-003';
  final latest = at(comfort, '0.3.0');
  final old = at(comfort, '0.2.0');
  JsonObject mark(OfficialAudio offer, {bool flac = false, String? subject}) {
    final asset = flac
        ? offer.flacSibling!
        : (id: offer.assetId, sha: offer.sha);
    return {
      'subject': subject ?? offer.functionId,
      'recording': {
        'tag': offer.tag,
        'edition': offer.edition,
        'locale': offer.locale,
        'voice': offer.stableVoiceId,
        'source_commit': 'a' * 40,
        'assets': [
          {
            'format': flac ? 'flac' : 'mp3',
            'id': asset.id,
            'sha256': asset.sha,
          },
        ],
      },
    };
  }

  test('exact identity crosses known formats, not display names or render provenance', () {
    expect(latest.stableVoiceId, 'mike-original');
    expect(latest.voice, isNot(latest.stableVoiceId));
    expect(latest.sourceCommit, isNot('a' * 40));
    for (final flac in [false, true]) {
      final learned = ImportedLearning({
        'records': [mark(latest, flac: flac)],
      });
      expect(
        learned.labelsFor(offers)[latest.assetId],
        LearnedLabel.exactRecording,
      );
      expect(
        learned.labelsFor(offers)[old.assetId],
        LearnedLabel.anotherEdition,
      );
    }
  });

  test('older recording, guide and external preparation never badge current edition', () {
    final prep = at(preparationLearningId, '0.3.0');
    final guideOnly = at('OCF-FND-004', '0.3.0');
    final learning = ImportedLearning({
      'records': [
        mark(old),
        {
          'subject': guideOnly.functionId,
          'recording': null,
          'guide': {'locale': 'en-US'},
        },
        {'subject': 'preparation:human-plus', 'recording': null},
      ],
    });
    final labels = learning.labelsFor(offers);
    expect(learning.externalPreparation, isTrue);
    expect(labels[prep.assetId], isNull);
    expect(labels[latest.assetId], LearnedLabel.anotherEdition);
    expect(labels[guideOnly.assetId], LearnedLabel.guide);
    final ocf = ImportedLearning({
      'records': [mark(prep, subject: 'preparation:ocf')],
    });
    expect(ocf.externalPreparation, isFalse);
    expect(ocf.labelsFor(offers)[prep.assetId], LearnedLabel.exactRecording);
  });

  test(
    'checksum, subject, locale, tag and exact catalog membership are required',
    () {
      for (final extra in [
        {
          'assets': [
            {'format': 'mp3', 'id': latest.assetId, 'sha256': '0' * 64},
          ],
        },
        {'locale': 'en-GB'},
        {'tag': 'audio-0.2.0'},
        {'edition': '0.2.0'},
      ]) {
        final record = mark(latest);
        (record['recording'] as JsonObject).addAll(extra);
        expect(
          ImportedLearning({
            'records': [record],
          }).labelsFor(offers),
          isEmpty,
        );
      }
      expect(
        ImportedLearning({
          'records': [mark(latest, subject: 'OCF-FND-004')],
        }).labelsFor(offers),
        isEmpty,
      );
      final wrongVoice = mark(latest, flac: true);
      (wrongVoice['recording'] as JsonObject)['voice'] = 'another-voice';
      expect(
        ImportedLearning({
          'records': [wrongVoice],
        }).labelsFor(offers),
        isEmpty,
      );
    },
  );

  test('browse chooses learned edition and respects function-wide flags', () {
    final prep = at(preparationLearningId, '0.3.0');
    final history = ImportedLearning({
      'records': [mark(old)],
      'flags': [
        {'subject': comfort, 'kind': 'todo'},
        {'subject': 'preparation:ocf', 'kind': 'favorite'},
      ],
    });
    final labels = history.labelsFor(offers);
    OfficialAudio? pick(
      OfficialBrowseFilter filter,
      List<OfficialAudio> rows,
    ) => filter.pick(rows, labels, history);
    expect(pick(OfficialBrowseFilter.learned, [latest, old]), old);
    expect(pick(OfficialBrowseFilter.unlearned, [latest, old]), latest);
    expect(pick(OfficialBrowseFilter.todo, [latest, old]), latest);
    expect(pick(OfficialBrowseFilter.favorite, [latest, old]), isNull);
    expect(pick(OfficialBrowseFilter.favorite, [prep]), prep);
    final latestHistory = ImportedLearning({
      'records': [mark(latest)],
    });
    expect(
      OfficialBrowseFilter.unlearned.pick(
        [latest, old],
        latestHistory.labelsFor(offers),
        latestHistory,
      ),
      isNull,
    );
  });

  test(
    'native recording marks stay exact, survive restore and are reversible',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-native-mark-');
      addTearDown(() => root.delete(recursive: true));
      final source = WebBackupStore(
        await Directory('${root.path}/source').create(),
      );
      final target = WebBackupStore(
        await Directory('${root.path}/target').create(),
      );
      await Future.wait([
        source.setRecordingLearned(latest, true),
        source.setRecordingLearned(latest, true),
        source.setBrowseFlag(latest.functionId, 'todo', true),
      ]);
      await target.setRecordingLearned(old, true);
      final incoming = await source.load();
      expect(nativeLearnedRows(incoming), [nativeLearningMark(latest)]);
      expect(incoming['records'], isEmpty);
      final local = ImportedLearning(incoming);
      expect(
        local.labelsFor(offers)[latest.assetId],
        LearnedLabel.exactRecording,
      );
      expect(local.labelsFor(offers)[old.assetId], LearnedLabel.anotherEdition);
      await target.applyNativeRestore(
        await target.reviewNativeRestore(incoming),
      );
      final merged = ImportedLearning(await target.load());
      expect(merged.hasNativeMark(old), isTrue);
      expect(merged.hasNativeMark(latest), isTrue);
      expect(merged.hasFlag(latest, 'todo'), isTrue);
      await target.applyNativeRestore(
        await target.reviewNativeRestore(incoming),
      );
      expect(nativeLearnedRows(await target.load()), hasLength(2));
      await target.setRecordingLearned(latest, false);
      final after = ImportedLearning(await target.load());
      expect(after.hasNativeMark(latest), isFalse);
      expect(after.hasNativeMark(old), isTrue);
      expect(after.hasFlag(latest, 'todo'), isTrue);
      expect(
        after.labelsFor(offers)[latest.assetId],
        LearnedLabel.anotherEdition,
      );
    },
  );

  test(
    'verified full listens mark only the exact edition, even with counts off',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'ocf-learn-on-finish-',
      );
      addTearDown(() => root.delete(recursive: true));
      final store = WebBackupStore(root);
      const first = '10000000000000000000000000000001';
      const repeat = '10000000000000000000000000000002';
      const revoked = '10000000000000000000000000000003';
      await store.completeOfficialPlayback(old, eventId: first);
      var data = ImportedLearning(await WebBackupStore(root).load());
      expect(data.hasNativeMark(old), isTrue);
      expect(data.hasNativeMark(latest), isFalse);
      expect(data.completedPractices(old), 0);
      expect(
        data.labelsFor(offers)[latest.assetId],
        LearnedLabel.anotherEdition,
      );

      await store.setPracticeCounting(true);
      final consent = nativePracticeConsent(await store.load())!;
      await Future.wait([
        store.completeOfficialPlayback(
          latest,
          eventId: repeat,
          consent: consent,
        ),
        store.completeOfficialPlayback(
          latest,
          eventId: repeat,
          consent: consent,
        ),
      ]);
      data = ImportedLearning(await store.load());
      expect(data.hasNativeMark(latest), isTrue);
      expect(data.completedPractices(latest), 1);
      expect(nativeLearnedRows(await store.load()), hasLength(2));

      await store.setPracticeCounting(false);
      await store.setRecordingLearned(old, false);
      expect(ImportedLearning(await store.load()).hasNativeMark(old), isFalse);
      await store.completeOfficialPlayback(
        old,
        eventId: revoked,
        consent: consent,
      );
      data = ImportedLearning(await store.load());
      expect(data.hasNativeMark(old), isTrue);
      expect(data.completedPractices(old), 0);
      expect(data.completedPractices(latest), 1);
    },
  );

  test('opt-in counts real event IDs independently of learned marks', () async {
    final root = await Directory.systemTemp.createTemp('ocf-native-practice-');
    addTearDown(() => root.delete(recursive: true));
    final store = WebBackupStore(
      await Directory('${root.path}/local').create(),
    );
    final target = WebBackupStore(
      await Directory('${root.path}/target').create(),
    );
    const first = '00000000000000000000000000000001';
    const repeat = '00000000000000000000000000000002';
    const oldSession = '00000000000000000000000000000003';
    await store.setRecordingLearned(latest, true);
    await store.recordPracticeCompletion(
      latest,
      eventId: first,
      consent: first,
    );
    expect(nativePracticeEvents(await store.load()), isEmpty);
    await store.setPracticeCounting(true);
    final consent = nativePracticeConsent(await store.load())!;
    await Future.wait([
      store.recordPracticeCompletion(latest, eventId: first, consent: consent),
      store.recordPracticeCompletion(latest, eventId: first, consent: consent),
      store.recordPracticeCompletion(latest, eventId: repeat, consent: consent),
    ]);
    final data = await store.load();
    final practice = ImportedLearning(data);
    expect(practice.completedPractices(latest), 2);
    expect(practice.completedPractices(old), 0);
    expect(practice.hasNativeMark(latest), isTrue);
    expect(practice.showsPracticeFilters, isTrue);
    OfficialAudio? pick(OfficialBrowseFilter filter) =>
        filter.pick([latest, old], practice.labelsFor(offers), practice);
    expect(pick(OfficialBrowseFilter.repeated), latest);
    expect(pick(OfficialBrowseFilter.completedOnce), isNull);
    expect(pick(OfficialBrowseFilter.noCompletions), isNull);
    expect(ImportedLearning(null).showsPracticeFilters, isFalse);
    await expectLater(
      store.recordPracticeCompletion(old, eventId: first, consent: consent),
      throwsFormatException,
    );
    await store.setPracticeCounting(false);
    await store.setPracticeCounting(true);
    expect(nativePracticeConsent(await store.load()), isNot(consent));
    await store.recordPracticeCompletion(
      latest,
      eventId: oldSession,
      consent: consent,
    );
    expect(ImportedLearning(await store.load()).completedPractices(latest), 2);
    final restored = await target.applyNativeRestore(
      await target.reviewNativeRestore(data),
    );
    expect(restored.added, 3);
    final repeated = await target.applyNativeRestore(
      await target.reviewNativeRestore(data),
    );
    expect(repeated.added, 0);
    final backup = await target.load();
    expect(nativePracticeConsent(backup), isNull);
    expect(ImportedLearning(backup).completedPractices(latest), 2);
    expect(
      () => WebBackup.fromNativeLibrary({
        ...data,
        'nativePracticeEvents': [
          nativePracticeEvents(data).first,
          nativePracticeEvents(data).first,
        ],
      }),
      throwsFormatException,
    );
  });

  test('website exact session choice wins over default and native registry limits apply', () {
    final controls = [
      const SmartControl('preparation', 'Box', 'full', ['reminder']),
      const SmartControl('relaxation', 'Relaxation', 'full', ['short']),
      const SmartControl('resonant-tuning', 'Tuning', 'off', [
        'full',
        'reminder',
      ]),
      const SmartControl('return', 'Return', 'full', ['short']),
    ];
    final data = <String, Object?>{
      'default': {'mode': 'experienced', 'choices': <String, Object?>{}},
      'sessions': {
        'ocf-bod-003-030': {
          'mode': 'advanced',
          'choices': {'preparation': 'reminder', 'resonant-tuning': 'off'},
        },
        'ocf-fnd-004-020': {
          'mode': 'advanced',
          'choices': {'preparation': 'reminder'},
        },
      },
    };
    final actual = resolveImportedSmart(data, latest, controls)!;
    expect(actual.sessionSpecific, true);
    expect(actual.choices, {'preparation': 'reminder'});
    final fallback = resolveImportedSmart(
      data,
      at('OCF-FND-004', '0.3.0'),
      controls,
    )!;
    expect(fallback.sessionSpecific, false);
    expect(fallback.choices, {'relaxation': 'short', 'return': 'short'});
    expect(resolveImportedSmart(data, old, controls), isNull);
    expect(
      resolveImportedSmart(data, at(preparationLearningId, '0.3.0'), controls),
      isNull,
    );
    (data['sessions'] as JsonObject)['ocf-bod-003-030'] = {
      'mode': 'standard',
      'choices': <String, Object?>{},
    };
    expect(resolveImportedSmart(data, latest, controls)?.choices, isEmpty);
  });
}
