// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/desktop_data_root.dart';

void main() {
  late Directory sandbox;
  late Directory standard;
  late Directory control;
  late Directory destination;
  late Directory crossDevice;
  late File session;
  late File independent;

  DesktopDataRoot process() => DesktopDataRoot(
    standard,
    control,
    (dir) async => dir.create(recursive: true),
  );

  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('ocf-data-tests-');
    standard = Directory('${sandbox.path}/default');
    control = Directory('${sandbox.path}/bootstrap');
    crossDevice = await Directory('/dev/shm').createTemp('ocf-copy-tests-');
    destination = crossDevice;
    session = File('${standard.path}/session-timeline.json');
    await standard.create();
    await session.writeAsString('saved session');
    independent = await File('${destination.path}/previous-export.zip')
        .writeAsString('independent export');
  });

  tearDown(() async {
    await sandbox.delete(recursive: true);
    await crossDevice.delete(recursive: true);
  });

  test(
    'cross-filesystem verified copy preserves intentional data and source',
    () async {
      final first = process();
      expect((await first.open()).path, standard.path);
      const fixture = {
        'welcome-v1-dismissed': 'dismissed',
        'appearance.json': 'dark',
        'personal-accepted-takes.json': 'accepted',
        'smart-play-preferences.json': 'guided',
        'session-packs/hash/media/audio.flac': 'portable-saved-audio',
        'official-offline/known/audio.flac': 'kept offline',
        'media/reusable.wav': 'accepted voice take',
      };
      for (final entry in fixture.entries) {
        final file = File('${standard.path}/${entry.key}');
        await file.parent.create(recursive: true);
        await file.writeAsString(entry.value);
      }
      final next = await first.schedule(standard, destination.path);
      expect(await Directory(next).exists(), isFalse);
      // The source must reflect changes made after choosing a folder.
      await session.writeAsString('latest edits');
      final second = process();
      expect((await second.open()).path, next);
      expect(second.previousPath, standard.path);
      for (final entry in fixture.entries) {
        expect(await File('$next/${entry.key}').readAsString(), entry.value);
        expect(
          await File('${standard.path}/${entry.key}').readAsString(),
          entry.value,
        );
      }
      expect(await session.readAsString(), 'latest edits');
      expect(
        await File('$next/session-timeline.json').readAsString(),
        'latest edits',
      );
      expect(await independent.readAsString(), 'independent export');
      expect((await process().open()).path, next);
      final folder = Directory(next).parent;
      await folder.rename('${folder.path}-disconnected');
      await expectLater(process().open(), throwsA(isA<FormatException>()));
      expect(await session.readAsString(), 'latest edits');
    },
    skip: !Platform.isLinux,
  );

  test(
    'interrupted staging and cancelled switch never activate partial data',
    () async {
      final first = process();
      await first.open();
      final next = await first.schedule(standard, destination.path);
      final reserve = Directory(next).parent;
      final interrupted = await Directory(
        '${reserve.path}/.ocf-copy-interrupted',
      ).create();
      await File('${interrupted.path}/partial').writeAsString('corrupt');
      final missing = await reserve.rename('${reserve.path}-hidden');
      final second = process();
      expect((await second.open()).path, standard.path);
      expect(second.pendingPath, next);
      expect(second.startupNotice, contains('Could not switch'));
      expect(await session.readAsString(), 'saved session');
      await missing.rename(reserve.path);
      await second.cancel();
      expect((await process().open()).path, standard.path);
      expect(await Directory(next).exists(), isFalse);
      expect(
        await File('${interrupted.path}/partial').readAsString(),
        'corrupt',
      );
      expect(await independent.readAsString(), 'independent export');
    },
    skip: !Platform.isLinux,
  );

  test(
    'symlink in library and choosing a nested folder both fail safely',
    () async {
      final previous = process();
      await previous.open();
      final child = await Directory('${standard.path}/media').create();
      final alias = await Link('${sandbox.path}/alias').create(child.path);
      await expectLater(
        previous.schedule(standard, alias.path),
        throwsFormatException,
      );
      await Link('${child.path}/danger').create(independent.path);
      final next = await previous.schedule(standard, destination.path);
      final after = process();
      expect((await after.open()).path, standard.path);
      expect(after.pendingPath, next);
      expect(await Directory(next).exists(), isFalse);
      expect(await independent.readAsString(), 'independent export');
    },
    skip: !Platform.isLinux,
  );
}
