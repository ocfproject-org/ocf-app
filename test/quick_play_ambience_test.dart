// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/quick_play_ambience.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled ambience materializes once in private cache and repairs corruption', () async {
    final sandbox = await Directory.systemTemp.createTemp('ocf-quick-cache-');
    addTearDown(() => sandbox.delete(recursive: true));
    for (final name in ['rain.flac', 'ocean-surf.flac']) {
      final asset = 'assets/ambience/$name';
      final original = await rootBundle.load(asset);
      final expected = original.buffer.asUint8List(
        original.offsetInBytes,
        original.lengthInBytes,
      );
      final path = await quickPlayAmbiencePath(sandbox, asset);
      expect(path, startsWith('${sandbox.path}/cache/quick-play-ambience/'));
      final file = File(path);
      expect(await file.readAsBytes(), expected);
      final before = (await file.stat()).modified;
      expect(await quickPlayAmbiencePath(sandbox, asset), path);
      expect((await file.stat()).modified, before);
      await file.writeAsBytes([0, 1], flush: true);
      expect(await quickPlayAmbiencePath(sandbox, asset), path);
      expect(await file.readAsBytes(), expected);
    }
    expect(await Directory('${sandbox.path}/media').exists(), isFalse);
    await expectLater(
      quickPlayAmbiencePath(sandbox, 'assets/unknown.flac'),
      throwsArgumentError,
    );
  });
}
