// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/macos_original_pack_store.dart';

void main() {
  test(
    'motion consent is explicit/durable, not inferred from cached bytes',
    () async {
      final testRoot = await Directory.systemTemp.createTemp(
        'ocf-mac-original-test-',
      );
      addTearDown(() => testRoot.delete(recursive: true));
      final root = Directory('${testRoot.path}/profile');
      final store = MacOSOriginalPackStore(root);
      expect(await store.motionAccepted(), isFalse);
      expect(await store.openCached(), isNull);
      await expectLater(store.acquire(), throwsStateError);
      expect(await root.exists(), isFalse);

      await Directory('${root.path}/.milkdrop-ocf-original-v1')
          .create(recursive: true);
      expect(await store.motionAccepted(), isFalse);
      expect(await store.openCached(), isNull);
      await expectLater(store.acquire(), throwsStateError);
      await store.acceptMotion();
      final restarted = MacOSOriginalPackStore(root);
      expect(await restarted.motionAccepted(), isTrue);
      await expectLater(restarted.openCached(), throwsFormatException);
      expect(
        await root.list().any(
          (item) =>
              item.path.contains('.consent-') &&
              !item.path.endsWith('.original-motion-consent-v1'),
        ),
        isFalse,
      );
    },
  );
}
