// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/imported_learning.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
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
