// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/personal_takes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('macOS managed picker keeps scope through the awaited operation', () async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final events = <String>[];
    Map<String, String>? response;
    messenger.setMockMethodCallHandler(ManagedLibrary.macAudioImportChannel, (call) async {
      events.add(call.method);
      if (call.method == 'pickAudio') return response;
      expect(call.method, 'releaseAudio');
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(ManagedLibrary.macAudioImportChannel, null));
    final library = ManagedLibrary(Directory.systemTemp);
    expect(await library.withMacOSPickedAudio<String>((_, __) async => fail('cancelled')), isNull);
    expect(events, ['pickAudio']);
    events.clear();
    response = {'path': '/selected/fixture.wav', 'name': 'fixture.wav'};
    final result = await library.withMacOSPickedAudio<String>((file, title) async {
      expect(file.path, '/selected/fixture.wav');
      expect(title, 'fixture.wav');
      await Future<void>.delayed(Duration.zero);
      expect(events, ['pickAudio']);
      return 'managed';
    });
    expect(result, 'managed');
    expect(events, ['pickAudio', 'releaseAudio']);
    events.clear();
    await expectLater(library.withMacOSPickedAudio<String>((_, __) async {
      throw StateError('fixture copy failed');
    }), throwsStateError);
    expect(events, ['pickAudio', 'releaseAudio']);
    events.clear();
    response = {'path': 'relative.wav', 'name': 'relative.wav'};
    await expectLater(library.withMacOSPickedAudio<String>((_, __) async => fail('invalid path')), throwsFormatException);
    expect(events, ['pickAudio', 'releaseAudio']);
  });
  test('iOS provider intake stays private and always removes only its owned file', () async {
    final root = await Directory.systemTemp.createTemp('ocf-ios-intake-test-');
    addTearDown(() => root.delete(recursive: true));
    final library = ManagedLibrary(root);
    final intake = await Directory('${root.path}/apple-intake').create();
    final source = await File('${root.path}/external.wav').writeAsBytes([1,2,3]);
    const name = 'ocf-12345678-1234-1234-1234-123456789abc.wav';
    final staged = File('${intake.path}/$name');
    await staged.writeAsBytes([1,2,3]);
    final result = await library.withIOSIntakeAudio<String>(
      {'path': staged.path, 'name': 'selected.wav'}, (file, title) async {
        expect(title, 'selected.wav');
        expect(await file.readAsBytes(), [1,2,3]);
        expect(await staged.exists(), isTrue);
        return 'committed';
      },
    );
    expect(result, 'committed');
    expect(await staged.exists(), isFalse);
    await staged.writeAsBytes([1,2,3]);
    await expectLater(library.withIOSIntakeAudio<String>(
      {'path': staged.path, 'name': 'selected.wav'}, (_, __) async => throw StateError('copy failed'),
    ), throwsStateError);
    expect(await staged.exists(), isFalse);
    final outside = await File('${root.path}/$name').writeAsBytes([4,5,6]);
    await expectLater(library.withIOSIntakeAudio<String>(
      {'path': outside.path, 'name': 'selected.wav'}, (_, __) async => fail('outside scope'),
    ), throwsFormatException);
    final link = await Link(staged.path).create(source.path);
    await expectLater(library.withIOSIntakeAudio<String>(
      {'path': link.path, 'name': 'selected.wav'}, (_, __) async => fail('symbolic link'),
    ), throwsFormatException);
    await library.recoverAbandonedIOSIntake();
    expect(await source.readAsBytes(), [1,2,3]);
    expect(await outside.readAsBytes(), [4,5,6]);
    expect(await link.exists(), isTrue);
    await link.delete();
    await staged.writeAsBytes([7]);
    final unrelated = await File('${intake.path}/keep.txt').writeAsString('unrelated');
    await library.recoverAbandonedIOSIntake();
    expect(await staged.exists(), isFalse);
    expect(await unrelated.readAsString(), 'unrelated');
  });

  test('recognizes ordinary and redirected absolute Windows AppData paths', () {
    expect(
      windowsAppDataDirectory(r'C:\Users\Mike\AppData\Local'),
      r'C:\Users\Mike\AppData\Local\OCF Preview',
    );
    expect(windowsAppDataDirectory('D:/OCF Data/'), r'D:\OCF Data\OCF Preview');
    expect(
      windowsAppDataDirectory(r'\\server\share\folder'),
      r'\\server\share\folder\OCF Preview',
    );
    for (final path in [
      null,
      '',
      r'C:relative',
      r'\relative',
      r'\\server',
      r'\\.\C:',
      r'\\?\C:\Data',
    ]) {
      expect(windowsAppDataDirectory(path), isNull, reason: path);
    }
  });

  test(
    'renaming preserves audio identity, role, provenance and managed scope',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-rename-test-');
      addTearDown(() => root.delete(recursive: true));
      final library = ManagedLibrary(root);
      final media = await Directory('${root.path}/media').create();
      final bytes = [1, 2, 3];
      final item = LocalAudio(
        sha256.convert(bytes).toString(),
        'wav',
        'Before',
        MediaRole.signalBed,
        5,
        'Keep note',
        null,
        MediaOrigin.excerpt,
      );
      final audio = File('${media.path}/${item.key}');
      await audio.writeAsBytes(bytes);
      await File('${audio.path}.json').writeAsString(jsonEncode(item.toJson()));
      final renamed = await library.rename(item, '  My Bed  ');
      expect(renamed.key, item.key);
      expect(await audio.readAsBytes(), bytes);
      final reloaded = (await library.list()).single;
      expect(reloaded.title, 'My Bed');
      expect(reloaded.note, item.note);
      expect(reloaded.role, item.role);
      expect(reloaded.origin, MediaOrigin.excerpt);
      await expectLater(library.rename(item, ' '), throwsFormatException);
      await expectLater(
        library.rename(
          item.atPath('${root.path}/session-packs/media/${item.key}'),
          'No',
        ),
        throwsFormatException,
      );
      expect((await library.list()).single.title, 'My Bed');
    },
  );

  final fixtures = Platform.environment['OCF_MEDIA_FIXTURES'];
  test(
    'Managed storage preserves originals and survives source removal',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'ocf-managed-media-test-',
      );
      try {
        final sourceDir = await Directory('${root.path}/source').create();
        final library = ManagedLibrary(Directory('${root.path}/library'));
        for (final format in ManagedLibrary.formats) {
          final original = await File('$fixtures/test.$format')
              .copy('${sourceDir.path}/example.$format');
          final hash = (await sha256.bind(original.openRead()).first)
              .toString();
          final item = await library.importFile(
            original,
            'Test.$format',
            MediaRole.completeRecording,
          );
          expect(item.sha256, hash);
          expect(item.seconds, closeTo(1, .09));
          final duplicate = await library.importFile(
            original,
            'Other.$format',
            MediaRole.narration,
          );
          expect(duplicate.title, 'Test.$format');
          expect(duplicate.role, MediaRole.completeRecording);
          await original.delete();
          expect(
            (await sha256.bind(File(library.pathOf(item)).openRead()).first)
                .toString(),
            hash,
          );
        }
        final reopened = await ManagedLibrary(library.root).list();
        expect(reopened.length, 3);
        await expectLater(
          library.importFile(
            File('$fixtures/bad.wav'),
            'Bad.wav',
            MediaRole.ambience,
          ),
          throwsFormatException,
        );
        expect((await library.list()).length, 3);
      } finally {
        await root.delete(recursive: true);
      }
    },
    skip: fixtures == null
        ? 'Run with the native library and synthetic fixtures.'
        : false,
  );
  test(
    'guided acceptance failure leaves the verified draft and prior voice intact',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'ocf-recording-stage-',
      );
      addTearDown(() => root.delete(recursive: true));
      final library = ManagedLibrary(root);
      final index = PersonalTakeIndex(root);
      final prompt = personalPrompt(
        resource: 'hplus.shared.body-comfort',
        locale: 'en-US',
        sourceRevision: 'a' * 64,
        wording: 'Person reads the prompt',
      );
      final folder = await Directory('${root.path}/recording-drafts/take-1')
          .create(recursive: true);
      final draft = await File('$fixtures/test.wav')
          .copy('${folder.path}/original.wav');
      final original = await sha256.bind(draft.openRead()).first;
      final previous = LocalAudio(
        'd' * 64,
        'wav',
        'Previous',
        MediaRole.narration,
        1.0,
      );
      await index.accept(prompt, previous);
      final fresh = await library.saveRecording(
        draft,
        'Personal opener',
        MediaRole.narration,
        null,
        preserveDraft: true,
      );
      expect(await sha256.bind(draft.openRead()).first, original);
      expect((await index.read())[prompt], previous.key);
      expect(
        await sha256.bind(File(library.pathOf(fresh)).openRead()).first,
        original,
      );
      await index.accept(prompt, fresh);
      expect((await PersonalTakeIndex(root).read())[prompt], fresh.key);
      expect(await draft.exists(), isTrue);
    },
    skip: fixtures == null
        ? 'Run with the native library and synthetic fixtures.'
        : false,
  );
}
