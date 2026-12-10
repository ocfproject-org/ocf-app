// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/native_backup_snapshot.dart';
import 'package:ocf_preview/portable_store_access.dart';
import 'package:ocf_preview/smart_choice_store.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/welcome.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
  late Directory scratch, root, other;
  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('ocf-portable-access-');
    root = await Directory('${scratch.path}/main').create();
    other = await Directory('${scratch.path}/other').create();
  });
  tearDown(() => scratch.delete(recursive: true));

  test(
    'exclusive operation denies access to its root from outside the lease',
    () async {
      final start = Completer<void>(), finish = Completer<void>();
      final result = PortableStoreAccess.exclusive(root, () async {
        expect((await WebBackupStore(root).load())['schema'], 1);
        // Even the owner cannot enter a normal store mutator in this lease.
        await expectLater(
          PortableStoreAccess.write(root, () async {}),
          throwsA(isA<PortableStoreBusy>()),
        );
        start.complete();
        await finish.future;
      });
      await start.future;
      try {
        await expectLater(
          WebBackupStore(root).load(),
          throwsA(isA<PortableStoreBusy>()),
        );
        await expectLater(
          PortableStoreAccess.write(root, () async {}),
          throwsA(isA<PortableStoreBusy>()),
        );
        await expectLater(
          PortableStoreAccess.exclusive(root, () async {}),
          throwsA(isA<PortableStoreBusy>()),
        );
        expect((await WebBackupStore(other).load())['schema'], 1);
      } finally {
        finish.complete();
        await result;
      }
      expect((await WebBackupStore(root).load())['schema'], 1);
    },
  );

  test(
    'an existing write blocks backup until it leaves, including after failure',
    () async {
      final start = Completer<void>(), finish = Completer<void>();
      final write = PortableStoreAccess.write(root, () async {
        start.complete();
        await finish.future;
        throw const FormatException('fixture failed');
      });
      final checked = expectLater(write, throwsFormatException);
      await start.future;
      try {
        await expectLater(
          PortableStoreAccess.exclusive(root, () async {}),
          throwsA(isA<PortableStoreBusy>()),
        );
        expect((await WebBackupStore(root).load())['schema'], 1);
      } finally {
        finish.complete();
        await checked;
      }
      await expectLater(
        PortableStoreAccess.exclusive(root, () async {
          throw const FormatException('second fixture failed');
        }),
        throwsFormatException,
      );
      expect(
        await PortableStoreAccess.exclusive(root, () async => 'free'),
        'free',
      );
    },
  );
  test(
    'portable settings allow internal reads but exclude overlapping writes',
    () async {
      final appearance = LocalAppearanceStore(root: root);
      final welcome = LocalWelcomeStore(root: root);
      final timeline = TimelineStore(root);
      final smart = SmartChoiceStore(root, 'asset-${'a' * 64}');
      final mix = MixDraft()..master = .25;
      final saved = SessionTimeline(title: 'Original', blocks: []);
      await appearance.save(ThemeMode.dark);
      await welcome.dismiss();
      await timeline.write(saved, []);
      await smart.save({'tuning': 'reminder'});
      await mix.save(root);
      final busy = throwsA(isA<PortableStoreBusy>());
      final entered = Completer<void>(), finish = Completer<void>();
      final exclusive = PortableStoreAccess.exclusive(root, () async {
        entered.complete();
        await finish.future;
        expect(await appearance.load(), ThemeMode.dark);
        expect(await welcome.isDismissed(), isTrue);
        expect((await timeline.read()).timeline.title, saved.title);
        expect(await smart.load(), {'tuning': 'reminder'});
        expect((await MixDraft.load(root))!.master, .25);
        await expectLater(appearance.save(ThemeMode.light), busy);
        await expectLater(welcome.dismiss(), busy);
        await expectLater(
          timeline.write(SessionTimeline(title: 'New', blocks: []), []),
          busy,
        );
        await expectLater(smart.save({'tuning': 'off'}), busy);
        await expectLater(MixDraft().save(root), busy);
      });
      await entered.future;
      try {
        await expectLater(appearance.load(), busy);
        await expectLater(welcome.isDismissed(), busy);
        await expectLater(timeline.read(), busy);
        await expectLater(smart.load(), busy);
        await expectLater(MixDraft.load(root), busy);
      } finally {
        finish.complete();
        await exclusive;
      }
      expect(await smart.load(), {'tuning': 'reminder'});
      await smart.save({'tuning': 'off'});
      expect(await smart.load(), {'tuning': 'off'});
    },
  );

  test(
    'capture itself takes the exclusive lease before creating staging',
    () async {
      final appearance = LocalAppearanceStore(root: root);
      await appearance.save(ThemeMode.dark);
      await PortableStoreAccess.write(root, () async {
        await expectLater(
          NativeBackupSnapshot.capture(source: root, workParent: other),
          throwsA(isA<PortableStoreBusy>()),
        );
        expect(await other.list().isEmpty, isTrue);
      });
      final snapshot = await NativeBackupSnapshot.capture(
        source: root,
        workParent: other,
      );
      final captured = File('${snapshot.stage.path}/appearance-v1.txt');
      expect(await captured.readAsString(), 'dark\n');
      await appearance.save(ThemeMode.light);
      expect(await captured.readAsString(), 'dark\n');
      expect(await appearance.load(), ThemeMode.light);
    },
  );
}
