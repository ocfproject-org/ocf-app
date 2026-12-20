// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/local_storage.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_save_download.dart';

class _HeldTransfer extends OfficialTransfer {
  _HeldTransfer({this.cacheHit = false});
  final bool cacheHit;
  final gate = Completer<void>();
  bool closed = false;

  @override
  Future<File> pin(
    Directory root,
    OfficialAudio asset, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
    void Function(int, int)? progress,
  }) async {
    if (!cacheHit) progress?.call(1, 2);
    await gate.future;
    if (cancelled) throw const TransferCancelled();
    return File('${root.path}/recording.flac');
  }

  @override
  void close() {
    closed = true;
    super.close();
  }
}

void main() {
  testWidgets('named offline save reports Android progress and survives a route change',
      (tester) async {
    final messages = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      ManagedLibrary.channel,
      (message) async {
        messages.add(message);
        return message.method == 'startOfficialPackDownloadService' ? 'token' : null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      ManagedLibrary.channel, null,
    ));
    final completed = <String>[];
    final download = OfficialSaveDownload(
      android: true,
      onCompleted: (msg) => completed.add(msg(lookupAppLocalizations(const Locale('en')))),
    );
    addTearDown(download.dispose);
    final transfer = _HeldTransfer();
    final recording = OfficialAudio(
      assetId: 'asset-${'a' * 64}',
      title: 'Synthetic original',
      functionId: 'OCF-FND-001',
      edition: '0.3.0',
      locale: 'en-US',
      voice: 'Test voice',
      tag: 'audio-0.3.0',
      filename: 'synthetic.mp3',
      sourceCommit: 'd' * 40,
      bytes: 2,
      sha: 'b' * 64,
      manifestSha: 'c' * 64,
    );
    final route = ValueNotifier<bool>(true);
    addTearDown(route.dispose);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ListenableBuilder(
      listenable: route,
      builder: (_, _) => route.value
          ? OfficialSaveDownloadStatus(download: download)
          : const SizedBox.shrink(),
    ))));
    final task = download.save(
      Directory.systemTemp, recording, OfficialRecordingFormat.flac,
      () => transfer, lookupAppLocalizations(const Locale('en')),
    );
    await tester.pump();
    expect(find.textContaining('Synthetic original'), findsOneWidget);
    expect(download.progress, .5);
    route.value = false;
    await tester.pump();
    expect(transfer.cancelled, isFalse);
    expect(officialCacheAccess.busy, isTrue);
    expect(messages.first.arguments['title'], 'Synthetic original');
    expect(messages.any(
      (m) => m.method == 'progressOfficialPackDownloadService' &&
          m.arguments['percent'] == 50,
    ), isTrue);
    transfer.gate.complete();
    await tester.pump();
    expect(await task, isTrue);
    expect(messages.last.method, 'stopOfficialPackDownloadService');
    expect(transfer.closed, isTrue);
    expect(officialCacheAccess.busy, isFalse);
    expect(completed.single, contains('Synthetic original'));
    expect(download.status, isNull);
    final cached = _HeldTransfer(cacheHit: true)..gate.complete();
    final cacheTask = download.save(
      Directory.systemTemp, recording, OfficialRecordingFormat.flac,
      () => cached, lookupAppLocalizations(const Locale('en')),
    );
    await tester.pump();
    expect(await cacheTask, isTrue);
    expect(completed, hasLength(1));
    expect(download.status, isNull);
  });
}
