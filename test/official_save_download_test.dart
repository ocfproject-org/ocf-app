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

OfficialAudio _offer(String id) => OfficialAudio(
  assetId: 'asset-${id * 64}',
  title: 'Recording $id',
  functionId: 'OCF-FND-001',
  edition: '0.3.0',
  locale: 'en-US',
  voice: 'Test',
  tag: 'audio-0.3.0',
  filename: '$id.mp3',
  sourceCommit: 'd' * 40,
  bytes: 2,
  sha: id * 64,
  manifestSha: 'c' * 64,
);

void main() {
  testWidgets('distinct saves drain FIFO once, duplicates join, and cache clear stays locked', (tester) async {
    final copy = lookupAppLocalizations(const Locale('en'));
    final root = Directory.systemTemp;
    const format = OfficialRecordingFormat.mp3;
    final starts = <String>[];
    final completed = <String>[];
    final download = OfficialSaveDownload(
      android: false,
      onCompleted: (message) => completed.add(message(copy)),
    );
    addTearDown(download.dispose);
    final first = _offer('a'), second = _offer('b'), third = _offer('c');
    final a = _HeldTransfer(), b = _HeldTransfer(), c = _HeldTransfer();
    Future<bool> start(OfficialAudio offer, _HeldTransfer held) => download.save(
      root, offer, format, () {
        starts.add(offer.assetId);
        return held;
      }, copy,
    );
    final one = start(first, a);
    final two = start(second, b);
    final duplicate = start(second, c);
    final three = start(third, c);
    expect(identical(duplicate, two), isTrue);
    expect(download.waitingCount, 2);
    expect(download.title, first.title);
    expect(download.isRequested(root, first, format), isTrue);
    expect(download.isWaiting(root, second, format), isTrue);
    expect(starts, [first.assetId]);
    await expectLater(officialCacheAccess.clear(() async {}), throwsA(isA<Exception>()));
    a.gate.complete();
    await tester.pump();
    expect(await one, isTrue);
    expect(starts, [first.assetId, second.assetId]);
    expect(download.waitingCount, 1);
    expect(a.closed, isTrue);
    expect(completed.single, contains(first.title));
    download.cancel();
    b.gate.complete();
    await tester.pump();
    expect(await two, isFalse);
    expect(await duplicate, isFalse);
    expect(starts, [first.assetId, second.assetId, third.assetId]);
    expect(officialCacheAccess.busy, isTrue);
    expect(b.closed, isTrue);
    c.gate.complete();
    await tester.pump();
    expect(await three, isTrue);
    expect(officialCacheAccess.busy, isFalse);
    expect(completed.map((s) => s.split(':').first), [first.title, third.title]);
    expect(download.completedRevision, 3);
  });

  testWidgets('next Android save joins foreground service before old token stops', (tester) async {
    final messages = <MethodCall>[];
    final channel = tester.binding.defaultBinaryMessenger;
    channel.setMockMethodCallHandler(ManagedLibrary.channel, (call) async {
      messages.add(call);
      if (call.method == 'startOfficialPackDownloadService') {
        return call.arguments['title'];
      }
      return null;
    });
    addTearDown(() => channel.setMockMethodCallHandler(ManagedLibrary.channel, null));
    final copy = lookupAppLocalizations(const Locale('en'));
    final download = OfficialSaveDownload(android: true);
    addTearDown(download.dispose);
    final a = _HeldTransfer();
    final b = _HeldTransfer();
    final one = download.save(Directory.systemTemp, _offer('a'), OfficialRecordingFormat.mp3, () => a, copy);
    final two = download.save(Directory.systemTemp, _offer('b'), OfficialRecordingFormat.mp3, () => b, copy);
    await tester.pump();
    final portuguese = lookupAppLocalizations(const Locale('pt', 'BR'));
    download.updateNotificationCopy(portuguese);
    await tester.pump();
    expect(messages.last.arguments['status'], portuguese.officialStatusDownloading('MP3'));
    a.gate.complete();
    await tester.pump();
    expect(await one, isTrue);
    final lifecycle = messages.where((call) =>
      call.method.startsWith('start') || call.method.startsWith('stop')).toList();
    expect(lifecycle.map((call) => call.arguments['title'] ?? call.arguments['token']),
      ['Recording a', 'Recording b', 'Recording a']);
    expect(lifecycle[1].arguments['status'], portuguese.officialStatusCheckRelease('MP3'));
    b.gate.complete();
    await tester.pump();
    expect(await two, isTrue);
    expect(messages.last.arguments['token'], 'Recording b');
  });

  testWidgets('disposing cancels only the live worker and resolves queued jobs', (tester) async {
    final copy = lookupAppLocalizations(const Locale('en'));
    final download = OfficialSaveDownload(android: false);
    final a = _HeldTransfer();
    final active = download.save(Directory.systemTemp, _offer('a'), OfficialRecordingFormat.mp3, () => a, copy);
    final queued = download.save(Directory.systemTemp, _offer('b'), OfficialRecordingFormat.mp3,
      () => throw StateError('disposed request may not run'), copy);
    download.dispose();
    expect(a.cancelled, isTrue);
    expect(await queued, isFalse);
    a.gate.complete();
    await tester.pump();
    expect(await active, isFalse);
    expect(officialCacheAccess.busy, isFalse);
  });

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
    final spanish = lookupAppLocalizations(const Locale('es'));
    download.updateNotificationCopy(spanish);
    await tester.pump();
    expect(messages.last.method, 'progressOfficialPackDownloadService');
    expect(messages.last.arguments['token'], 'token');
    expect(messages.last.arguments['status'], spanish.officialStatusDownloading('FLAC'));
    expect(messages.last.arguments['percent'], 50);
    expect(messages.where((m) => m.method == 'startOfficialPackDownloadService'), hasLength(1));
    final sent = messages.length;
    download.updateNotificationCopy(spanish);
    await tester.pump();
    expect(messages.length, sent);
    final portuguese = lookupAppLocalizations(const Locale('pt', 'BR'));
    download.updateNotificationCopy(portuguese);
    await tester.pump();
    expect(messages.last.arguments['status'], portuguese.officialStatusDownloading('FLAC'));
    expect(messages.last.arguments['percent'], 50);
    download.updateNotificationCopy(lookupAppLocalizations(const Locale('en')));
    await tester.pump();
    expect(messages.last.arguments['status'], lookupAppLocalizations(const Locale('en')).officialStatusDownloading('FLAC'));
    expect(messages.last.arguments['percent'], 50);
    expect(transfer.cancelled, isFalse);
    transfer.gate.complete();
    await tester.pump();
    expect(await task, isTrue);
    expect(messages.last.method, 'stopOfficialPackDownloadService');
    expect(transfer.closed, isTrue);
    expect(officialCacheAccess.busy, isFalse);
    expect(completed.single, contains('Synthetic original'));
    expect(download.status, isNull);
    final stopped = messages.length;
    download.updateNotificationCopy(portuguese);
    await tester.pump();
    expect(messages.length, stopped);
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
