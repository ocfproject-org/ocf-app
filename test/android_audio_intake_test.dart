// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';

void main() {
  late Directory scratch, root, intake;
  late ManagedLibrary library;

  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('ocf-saf-alias-');
    root = await Directory('${scratch.path}/canonical/files')
        .create(recursive: true);
    intake = await Directory('${root.path}/intake').create();
    await Link('${scratch.path}/alias').create(root.parent.path);
    library = ManagedLibrary(Directory(await root.resolveSymbolicLinks()));
  });
  tearDown(() => scratch.delete(recursive: true));

  test(
    'system picker alias stays readable in trim and cleans up afterwards',
    () async {
      final copy = await File('${intake.path}/ocf-selected.flac')
          .writeAsString('staged');
      final original = await File('${scratch.path}/original.flac')
          .writeAsString('original');
      final alias = '${scratch.path}/alias/files/intake/ocf-selected.flac';
      expect(alias.startsWith('${library.root.path}/intake/'), isFalse);
      final output = await library.withAndroidIntakeAudio(
        {'path': alias, 'name': 'original.flac'},
        (file, title) async {
          expect(file.path, await copy.resolveSymbolicLinks());
          expect(title, 'original.flac');
          expect(await file.readAsString(), 'staged');
          return 'editor opened';
        },
      );
      expect(output, 'editor opened');
      expect(await copy.exists(), isFalse);
      expect(await original.readAsString(), 'original');
    },
    skip: Platform.isWindows,
  );

  test('rejects outside paths, nested paths and a symlink in intake', () async {
    final outside = await File('${scratch.path}/ocf-outside.wav')
        .writeAsString('original');
    final nested = await Directory('${intake.path}/nested').create();
    final nestedFile = await File('${nested.path}/ocf-nested.wav')
        .writeAsString('nested');
    final link = await Link('${intake.path}/ocf-link.wav').create(outside.path);
    for (final path in [outside.path, nestedFile.path, link.path]) {
      await expectLater(
        library.withAndroidIntakeAudio({
          'path': path,
          'name': 'original.wav',
        }, (_, _) async => fail('Invalid intake file reached the editor')),
        throwsFormatException,
      );
    }
    expect(await outside.readAsString(), 'original');
    expect(await nestedFile.readAsString(), 'nested');
    expect(await link.exists(), isTrue);
  }, skip: Platform.isWindows);

  test('a failed audio probe removes only the temporary copy', () async {
    final copy = await File('${intake.path}/ocf-bad.wav')
        .writeAsString('invalid');
    await expectLater(
      library.withAndroidIntakeAudio({
        'path': copy.path,
        'name': 'bad.wav',
      }, (_, _) async => throw const FormatException('decode failed')),
      throwsFormatException,
    );
    expect(await copy.exists(), isFalse);
  }, skip: Platform.isWindows);
}
