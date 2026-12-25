// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/apple_portable_files.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Apple portable import accepts only owned direct regular staged files; cold cleanup preserves external sources', () async {
    final root = await Directory.systemTemp.createTemp('ocf-apple-portable-');
    addTearDown(() => root.delete(recursive: true));
    final intake = await Directory('${root.path}/apple-transfer-intake')
        .create();
    const name = 'ocf-12345678-1234-1234-1234-123456789abc.zip';
    final staged = await File('${intake.path}/$name').writeAsBytes([1, 2]);
    final original = await File('${root.path}/$name').writeAsBytes([1, 2]);
    final channel =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    Map<String, String>? response;
    channel.setMockMethodCallHandler(ApplePortableFiles.channel, (call) async {
      expect(call.method, 'pickSession');
      return response;
    });
    addTearDown(
      () => channel.setMockMethodCallHandler(ApplePortableFiles.channel, null),
    );
    final api = ApplePortableFiles(root);
    expect(await api.pick(ApplePortableKind.session), isNull);
    response = {'path': staged.path, 'name': 'Session.zip'};
    expect((await api.pick(ApplePortableKind.session))!.file.path, staged.path);
    response = {'path': original.path, 'name': 'Session.zip'};
    await expectLater(
      api.pick(ApplePortableKind.session),
      throwsFormatException,
    );
    await staged.delete();
    await Link(staged.path).create(original.path);
    response = {'path': staged.path, 'name': 'Session.zip'};
    await expectLater(
      api.pick(ApplePortableKind.session),
      throwsFormatException,
    );
    await api.recoverAbandoned();
    expect(await original.readAsBytes(), [1, 2]);
    expect(await Link(staged.path).exists(), isTrue);
    await Link(staged.path).delete();
    await staged.writeAsBytes([3]);
    final unrelated = await File('${intake.path}/keep.txt')
        .writeAsString('keep');
    await api.recoverAbandoned();
    expect(await staged.exists(), isFalse);
    expect(await unrelated.readAsString(), 'keep');
  });
  test('Apple export only passes app-generated pack stage path; cancellation does not mutate source', () async {
    final root = await Directory.systemTemp.createTemp('ocf-apple-export-');
    addTearDown(() => root.delete(recursive: true));
    final parent = await Directory('${root.path}/pack-exports').create();
    final stage = await parent.createTemp('session-');
    final file = await File('${stage.path}/recipe.json').writeAsString('{}');
    final external = await File('${root.path}/outside.json')
        .writeAsString('{}');
    final api = ApplePortableFiles(root);
    final channel =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var calls = 0;
    channel.setMockMethodCallHandler(ApplePortableFiles.channel, (call) async {
      expect(call.method, 'saveSession');
      expect(call.arguments, {'path': file.path});
      return ++calls == 1;
    });
    addTearDown(
      () => channel.setMockMethodCallHandler(ApplePortableFiles.channel, null),
    );
    expect(await api.save(file), isTrue);
    expect(await api.save(file), isFalse);
    await expectLater(api.save(external), throwsFormatException);
    final alias = await Link('${stage.path}/linked.json').create(external.path);
    await expectLater(api.save(File(alias.path)), throwsFormatException);
    expect(calls, 2);
    expect(await file.readAsString(), '{}');
    expect(await external.readAsString(), '{}');
    final keep = await Directory('${parent.path}/unrelated').create();
    await api.recoverAbandoned();
    expect(await stage.exists(), isFalse);
    expect(await external.readAsString(), '{}');
    expect(await keep.exists(), isTrue);
  });
}
