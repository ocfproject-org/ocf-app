// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/personal_takes.dart';

void main() {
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
