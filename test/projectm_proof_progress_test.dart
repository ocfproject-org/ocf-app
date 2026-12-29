// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'support/projectm_proof_progress.dart';

void main() {
  test('proof progress atomically records bounded actual stage and rejects invalid/stale state', () {
    final root = Directory.systemTemp.createTempSync('ocf-proof-progress-test-');
    addTearDown(() => root.deleteSync(recursive: true));
    final source = List.filled(40,'a').join();
    final progress = ProjectMProofProgress(root,source);
    final file = File('${root.path}/$projectmProgressName');
    progress.mark('dart-entry');
    Map<String,dynamic> read() => jsonDecode(file.readAsStringSync()) as Map<String,dynamic>;
    expect(read()['mode'],'unknown'); expect(read()['source'],source);
    progress.mark('library-ready',mode:'first');
    progress.mark('catalog',ordinal:1,accepted:1,catalogPhase:'select');
    expect(read()['step'],3);expect(read()['ordinal'],1);expect(read()['accepted'],1);
    expect(read()['runtimeQualified'],isFalse);
    expect(file.lengthSync(),lessThan(1024));
    expect(File('${file.path}.next').existsSync(),isFalse);
    final before=file.readAsStringSync();
    expect(() => progress.mark('bogus'),throwsStateError);
    expect(() => progress.mark('catalog',ordinal:2,accepted:3,catalogPhase:'select'),throwsStateError);
    expect(() => progress.mark('library-ready',mode:'cold'),throwsStateError);
    expect(file.readAsStringSync(),before);
    expect(() => ProjectMProofProgress(root,source),throwsStateError);
    progress.mark('catalog',ordinal:551,accepted:552,catalogPhase:'complete');
    progress.mark('first-receipt');
    expect(read()['stage'],'first-receipt');expect(read()['ordinal'],isNull);
  });
}
