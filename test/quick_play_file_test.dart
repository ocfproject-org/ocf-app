// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:ocf_preview/media.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late ManagedLibrary library;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocf-quick-play-test-');
    library = ManagedLibrary(root);
  });
  tearDown(() => root.delete(recursive: true));

  Future<double> inspect(String _) async => 4;

  test('desktop external file is never copied, imported, or deleted', () async {
    final file = await File('${root.path}/outside.wav')
        .writeAsBytes([0, 1, 42]);
    final lease = await library.quickPlayDesktopFile(
      file,
      'Outside.wav',
      inspect: inspect,
    );
    expect(lease.path, file.path);
    expect(lease.audio.seconds, 4);
    expect(await library.list(), isEmpty);
    await lease.close();
    expect(await file.readAsBytes(), [0, 1, 42]);
  });

  test(
    'Android intake stays through use and close deletes only owned copy',
    () async {
      final original = await File('${root.path}/external.wav')
          .writeAsBytes([42]);
      final intake = await Directory('${root.path}/intake').create();
      final owned = await File('${intake.path}/ocf-audio.wav')
          .writeAsBytes([42]);
      final lease = await library.quickPlayAndroidIntake({
        'path': owned.path,
        'name': 'External.wav',
      }, inspect: inspect);
      expect(await File(lease.path).readAsBytes(), [42]);
      expect(await library.list(), isEmpty);
      await Future.wait([lease.close(), lease.close()]);
      expect(await owned.exists(), isFalse);
      expect(await File(lease.path).exists(), isFalse);
      expect(await original.readAsBytes(), [42]);
    },
  );

  test('macOS selection is copied before scope release, then survives source removal', () async {
    final original = await File('${root.path}/outside.wav').writeAsBytes([4,2]);
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final events = <String>[];
    messenger.setMockMethodCallHandler(ManagedLibrary.macAudioImportChannel, (call) async {
      events.add(call.method);
      return call.method == 'pickAudio'
          ? {'path': original.path, 'name': 'Selected.wav'}
          : null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(ManagedLibrary.macAudioImportChannel, null));
    final lease = await library.withMacOSPickedAudio<QuickPlayFileLease>((file,title) =>
      library.quickPlayMacOSScopedFile(file,title,inspect: (path) async {
        expect(events, ['pickAudio']);
        expect(await File(path).readAsBytes(), [4,2]);
        return 4;
      }),
    );
    expect(events, ['pickAudio','releaseAudio']);
    expect(lease, isNotNull);
    expect(lease!.path, isNot(original.path));
    await original.delete();
    expect(await File(lease.path).readAsBytes(), [4,2]);
    expect(await library.list(), isEmpty);
    await Future.wait([lease.close(),lease.close()]);
    expect(await File(lease.path).exists(), isFalse);
  });

  test('iOS intake moves into an owned lease and cleans corrupt or abandoned copies', () async {
    final intake = await Directory('${root.path}/apple-intake').create();
    final owned = await File('${intake.path}/ocf-12345678-1234-1234-1234-123456789abc.wav').writeAsBytes([4,2]);
    final original = await File('${root.path}/source.wav').writeAsBytes([4,2]);
    final lease = await library.quickPlayIOSIntake({
      'path':owned.path, 'name':'Selected.wav',
    }, inspect: inspect);
    expect(lease, isNotNull);
    expect(await owned.exists(), isFalse);
    expect(await File(lease!.path).readAsBytes(), [4,2]);
    expect(await library.list(), isEmpty);
    await lease.close();
    expect(await File(lease.path).exists(), isFalse);
    expect(await original.readAsBytes(), [4,2]);
    await owned.writeAsBytes([0]);
    await expectLater(library.quickPlayIOSIntake({
      'path':owned.path, 'name':'Bad.wav',
    }, inspect: (_) async => 0), throwsFormatException);
    expect(await owned.exists(), isFalse);
    expect((await Directory('${root.path}/quick-play-intake').list().toList()), isEmpty);
    expect(await original.readAsBytes(), [4,2]);
  });

  test('Apple Quick Play rejects a substituted private folder without touching external data', () async {
    if (Platform.isWindows) return;
    final outside = await Directory('${root.path}/outside').create();
    final source = await File('${outside.path}/source.wav').writeAsBytes([3]);
    await Link('${root.path}/quick-play-intake').create(outside.path);
    await expectLater(library.quickPlayMacOSScopedFile(source,'Source.wav',inspect: inspect), throwsA(isA<FileSystemException>()));
    expect(await source.readAsBytes(), [3]);
    expect((await outside.list().toList()).single.path, source.path);
  });

  test('crash recovery cleans only Quick Play staging', () async {
    final quick = await Directory('${root.path}/quick-play-intake').create();
    final managed = await Directory('${root.path}/media').create();
    final abandoned = await File('${quick.path}/ocf-abandoned.wav')
        .writeAsBytes([1]);
    final original = await File('${managed.path}/ocf-saved.wav')
        .writeAsBytes([2]);
    await Link('${quick.path}/ocf-link.wav').create(original.path);
    await library.recoverAbandonedQuickPlayFiles();
    expect(await abandoned.exists(), isFalse);
    expect(await original.readAsBytes(), [2]);
    expect(await Link('${quick.path}/ocf-link.wav').exists(), isTrue);
  }, skip: Platform.isWindows);

  test(
    'Android rejects outside files and releases corrupt intake on failure',
    () async {
      final outside = await File('${root.path}/ocf-outside.wav')
          .writeAsBytes([42]);
      final intake = await Directory('${root.path}/intake').create();
      final bad = await File('${intake.path}/ocf-invalid.wav')
          .writeAsBytes([0]);
      await expectLater(
        library.quickPlayAndroidIntake({
          'path': outside.path,
          'name': 'External.wav',
        }, inspect: inspect),
        throwsA(isA<Exception>()),
      );
      await expectLater(
        library.quickPlayAndroidIntake({
          'path': bad.path,
          'name': 'Invalid.wav',
        }, inspect: (_) async => 0),
        throwsFormatException,
      );
      expect(await bad.exists(), isFalse);
      expect(await outside.readAsBytes(), [42]);
      expect(await library.list(), isEmpty);
    },
  );
}
