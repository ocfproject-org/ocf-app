// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/diagnostic_screenshot.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_page.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel=MethodChannel('org.ocfproject.ocf.preview/files');
  test('website selected bytes return a review only, retain exact Unicode and reject oversized data', () async {
    final root=await Directory.systemTemp.createTemp('ocf-apple-small-');
    addTearDown(() => root.delete(recursive:true));
    final store=WebBackupStore(root);
    final original=File('test/fixtures/web-migration/private-library-v5.json').readAsBytesSync();
    Uint8List? response=original;
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel,(call) async {
      expect(call.method,'pickWebBackup'); expect(call.arguments,isNull); return response;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel,null));
    final data=await pickWebBackup(nativeChannel:channel);
    expect(data!.payload,WebBackup.parse(utf8.decode(original)).payload);
    await store.preview(data);
    expect((await store.load())['records'],isEmpty);
    response=null;
    expect(await pickWebBackup(nativeChannel:channel),isNull);
    response=Uint8List(WebBackup.maxBytes+1);
    await expectLater(pickWebBackup(nativeChannel:channel),throwsFormatException);
    expect((await store.load())['records'],isEmpty);
  });
  test('diagnostic screenshot picker returns memory bytes only, no auto share and bounded rejection', () async {
    Uint8List? response=Uint8List.fromList([1,2,3]);
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel,(call) async {
      expect(call.method,'pickDiagnosticsScreenshot'); expect(call.arguments,isNull); return response;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel,null));
    final selected=await pickDiagnosticScreenshot(nativeChannel:channel);
    expect(selected,[1,2,3]);
    await expectLater(decodeDiagnosticScreenshot(selected!),throwsFormatException);
    response=null;
    expect(await pickDiagnosticScreenshot(nativeChannel:channel),isNull);
    response=Uint8List(8*1024*1024+1);
    await expectLater(pickDiagnosticScreenshot(nativeChannel:channel),throwsFormatException);
  });
}
