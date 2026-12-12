// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/imported_learning.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
  test('clear one Personal Function credit without altering other data or earned marks', () async {
    final root = await Directory.systemTemp.createTemp(
      'ocf-clear-personal-learned-',
    );
    addTearDown(() => root.delete(recursive: true));
    final store = WebBackupStore(root);
    final offers = OfficialAudio.browse(
      File('assets/catalog/catalog.json').readAsBytesSync(),
    );
    final chosen = offers.firstWhere((offer) => !offer.isPreparation);
    final other = offers.firstWhere(
      (offer) => !offer.isPreparation && offer.functionId != chosen.functionId,
    );
    final imported = WebBackup.parse(
      File('test/fixtures/web-migration/private-library-v5.json')
          .readAsStringSync(),
    );
    final beforeBackup = imported.payload;
    await store.apply(await store.preview(imported));
    await store.completePersonalFunction(chosen.functionId);
    await store.completePersonalFunction(other.functionId);
    await store.setRecordingLearned(chosen, true);
    await store.setPracticeCounting(true);
    final consent = nativePracticeConsent(await store.load())!;
    await store.recordPracticeCompletion(
      chosen,
      eventId: 'a' * 32,
      consent: consent,
    );
    await store.setMorningPin('b' * 64, true);
    final session = File('${root.path}/session-timeline.json')
      ..writeAsStringSync('private synthetic session');
    final before = await store.load();
    final beforeBytes = await File('${root.path}/website-library.json')
        .readAsBytes();

    await expectLater(
      store.clearPersonalFunctionLearned('not-an-ocf-id'),
      throwsFormatException,
    );
    expect(
      await File('${root.path}/website-library.json').readAsBytes(),
      beforeBytes,
    );

    await store.clearPersonalFunctionLearned(chosen.functionId);
    final after = await store.load();
    expect(after, {
      ...before,
      'nativePersonalLearned': [other.functionId],
    });
    final learned = ImportedLearning(after);
    final labels = learned.labelsFor(offers);
    expect(learned.hasPersonalMark(chosen.functionId), isFalse);
    expect(learned.hasNativeMark(chosen), isTrue);
    expect(learned.completedPractices(chosen), 1);
    expect(labels[chosen.assetId], LearnedLabel.exactRecording);
    expect(labels[other.assetId], LearnedLabel.personalFunction);
    expect(after['records'], beforeBackup['records']);
    expect(await session.readAsString(), 'private synthetic session');

    await store.setRecordingLearned(chosen, false);
    final without = ImportedLearning(await store.load());
    expect(
      OfficialBrowseFilter.unlearned.includes(
        chosen,
        without.labelsFor(offers),
        without,
      ),
      isTrue,
    );
    await store.clearPersonalFunctionLearned(other.functionId);
    final cleared = await store.load();
    expect(cleared.containsKey('nativePersonalLearned'), isFalse);
    await store.clearPersonalFunctionLearned(other.functionId);
    expect(await store.load(), cleared);
  });

  test('only the matching function appears learned, without an official mark', () {
    final offers = OfficialAudio.browse(
      File('assets/catalog/catalog.json').readAsBytesSync(),
    );
    final practiced = offers.firstWhere((row) => !row.isPreparation);
    final other = offers.firstWhere((row) => row.functionId != practiced.functionId);
    final learning = ImportedLearning({'nativePersonalLearned': [practiced.functionId]});
    final labels = learning.labelsFor(offers);
    expect(labels[practiced.assetId], LearnedLabel.personalFunction);
    expect(learning.hasNativeMark(practiced), isFalse);
    expect(learning.completedPractices(practiced), 0);
    expect(OfficialBrowseFilter.learned.includes(practiced, labels, learning), isTrue);
    expect(OfficialBrowseFilter.unlearned.includes(practiced, labels, learning), isFalse);
    expect(OfficialBrowseFilter.unlearned.includes(other, labels, learning), isTrue);
  });

  test('personal function progress persists and merges without official marks',
      () async {
    final dir = await Directory.systemTemp.createTemp('ocf-personal-learning-');
    addTearDown(() => dir.delete(recursive: true));
    final first = WebBackupStore(await Directory('${dir.path}/first').create());
    final second = WebBackupStore(await Directory('${dir.path}/second').create());
    await first.completePersonalFunction('OCF-BOD-001');
    await first.completePersonalFunction('OCF-BOD-001');
    final source = await WebBackupStore(first.root).load();
    expect(nativePersonalLearnedIds(source), {'OCF-BOD-001'});
    expect(nativeLearnedRows(source), isEmpty);
    expect(nativePracticeEvents(source), isEmpty);
    await second.completePersonalFunction('OCF-BOD-002');
    final review = await second.reviewNativeRestore(source);
    await second.applyNativeRestore(review);
    expect(nativePersonalLearnedIds(await second.load()),
        {'OCF-BOD-001', 'OCF-BOD-002'});
    await expectLater(second.completePersonalFunction('user-recording.wav'),
        throwsFormatException);
  });
}
