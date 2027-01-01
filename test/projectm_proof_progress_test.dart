// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'support/projectm_proof_progress.dart';

void main() {
  test('timing preserves real call return/error and writes fixed aggregates only at checkpoint', () async {
    final root=Directory.systemTemp.createTempSync('ocf-proof-timing-test-');
    addTearDown(() => root.deleteSync(recursive:true));
    final progress=ProjectMProofProgress(root,List.filled(40,'b').join());
    progress.mark('library-ready',mode:'first');
    final file=File('${root.path}/$projectmProgressName');
    final before=file.readAsStringSync();
    var calls=0;
    expect(await progress.timeCatalogCall('frame',() async {calls++;return 7;}),7);
    await expectLater(progress.timeCatalogCall('pcm',() async {calls++;throw StateError('test error');}),throwsStateError);
    expect(calls,2);
    expect(file.readAsStringSync(),before);
    progress.mark('catalog',ordinal:0,accepted:0,catalogPhase:'select');
    final timing=(jsonDecode(file.readAsStringSync()) as Map)['catalogTiming'] as Map;
    final frame=timing['frame'] as List;
    expect(frame.length,9);expect(frame[0],1);expect(frame.sublist(2).fold<int>(0,(sum,n)=>sum+(n as int)),1);
    expect(timing['pcm'],List.filled(9,0));
    expect(file.lengthSync(),lessThan(2048));
  });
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
