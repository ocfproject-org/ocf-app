// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/audio_sources/browse_session.dart';
import 'package:ocf_preview/audio_sources/link_review.dart';
import 'package:ocf_preview/audio_sources/platform_provider.dart';
import 'package:ocf_preview/audio_sources/provider.dart';

// Synthetic transport responses only. These tests do not exercise an SDK share,
// native compilation, account-free access, or installed Android behavior.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const methods = MethodChannel('test/private-sources');
  const eventMethods = MethodChannel('test/private-sources/progress');
  const events = EventChannel('test/private-sources/progress');
  const item = SourceItem(id: 'synthetic-item', revision: 'synthetic-revision',
      name: 'Synthetic stereo', folder: false, bytes: 8);
  const link = 'https://mega.nz/folder/AAAAAAAA#AAAAAAAAAAAAAAAAAAAAAA';
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late PlatformSourceProvider provider;
  late List<MethodCall> calls;
  late Future<Object?> Function(MethodCall) reply;

  Map<String, Object> receipt() => {
    'token': 'synthetic-token', 'path': '/synthetic-private/selected.audio', 'bytes': 8,
  };

  Matcher failure(SourceFailure value) => isA<SourceException>()
      .having((e) => e.failure, 'closed failure vocabulary', value);

  Future<SourceConnection> open([String input = link,
      SourceAccessInput access = const SourceAccessInput()]) async {
    await provider.checkAvailability();
    final registry = SourceProviderRegistry([provider]);
    return registry.openReviewed(registry.review(input).single, access);
  }

  setUp(() {
    calls = [];
    provider = PlatformSourceProvider(methods: methods, events: events);
    reply = (call) async => switch (call.method) {
      'capabilities' => {'protocol': 1, 'provider': 'mega', 'available': true},
      'open' => 'synthetic-session',
      'list' => [
        {'id': item.id, 'revision': item.revision, 'name': item.name,
          'folder': false, 'bytes': item.bytes},
      ],
      'download' => receipt(),
      _ => null,
    };
    messenger.setMockMethodCallHandler(methods, (call) async {
      calls.add(call);
      return reply(call);
    });
    messenger.setMockMethodCallHandler(eventMethods, (_) async => null);
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(methods, null);
    messenger.setMockMethodCallHandler(eventMethods, null);
  });

  test('missing plugin and malformed admission fail closed without opening', () async {
    expect(provider.available, isFalse);
    messenger.setMockMethodCallHandler(methods, null);
    await provider.checkAvailability();
    expect(provider.available, isFalse);
    for (final response in [null, true, {'available': true},
      {'protocol': 2, 'provider': 'mega', 'available': true},
      {'protocol': 1, 'provider': 'other', 'available': true}]) {
      messenger.setMockMethodCallHandler(methods, (_) async => response);
      await provider.checkAvailability();
      expect(provider.available, isFalse);
    }
    expect(calls, isEmpty);
  });

  test('recognition and review never invoke a platform open', () async {
    await provider.checkAvailability();
    final reviews = SourceProviderRegistry([provider]).review('Synthetic\n$link');
    expect(reviews.single.label, 'Synthetic');
    expect(calls.map((c) => c.method), ['capabilities']);
  });

  test('missing key is rejected locally and password is a distinct field', () async {
    await expectLater(open('https://mega.nz/folder/AAAAAAAA',
        const SourceAccessInput(password: 'synthetic-password')),
        throwsA(failure(SourceFailure.missingAccess)));
    expect(calls.where((c) => c.method == 'open'), isEmpty);
    final connection = await open('https://mega.nz/#P!synthetic',
        const SourceAccessInput(key: 'synthetic-unused', password: 'synthetic-password'));
    final arguments = calls.last.arguments as Map;
    expect(arguments['password'], 'synthetic-password');
    expect(arguments['key'], isNull);
    await connection.close();
  });

  test('embedded key never forwards an unrelated password', () async {
    final connection = await open(link,
        const SourceAccessInput(password: 'synthetic-unused', key: 'synthetic-unused'));
    final arguments = calls.last.arguments as Map;
    expect(arguments['password'], isNull);
    expect(arguments['key'], isNull);
    await connection.close();
  });

  test('nested list and refresh do not fetch audio; completed selection reuses file', () async {
    final connection = await open();
    final browse = SourceBrowseSession(connection);
    await browse.list('synthetic-parent', refresh: true);
    expect(calls.last.arguments['parent'], 'synthetic-parent');
    expect(calls.where((c) => c.method == 'download'), isEmpty);
    browse.select(item);
    final first = await browse.downloadSelected();
    expect(identical(first, await browse.downloadSelected()), isTrue);
    expect(calls.where((c) => c.method == 'download').length, 1);
    await browse.close();
  });

  test('disposal uses receipt identity, never a caller-supplied path', () async {
    final connection = await open();
    final file = await (await connection.transfer(item)).completed;
    await connection.disposeUnclaimed(SourceFile(file.privatePath, file.bytes));
    expect(calls.where((c) => c.method == 'dispose'), isEmpty);
    await connection.disposeUnclaimed(file);
    await connection.disposeUnclaimed(file);
    final disposals = calls.where((c) => c.method == 'dispose').toList();
    expect(disposals.length, 1);
    expect(disposals.single.arguments, {
      'session': 'synthetic-session', 'token': 'synthetic-token',
    });
    await connection.close();
  });

  for (final close in [false, true]) {
    test('${close ? 'close' : 'cancel'} before terminal handoff disposes the receipt', () async {
      final normal = reply;
      final pending = Completer<Object?>();
      final started = Completer<void>();
      reply = (call) {
        if (call.method != 'download') return normal(call);
        started.complete();
        return pending.future;
      };
      final connection = await open();
      final transfer = await connection.transfer(item);
      await started.future;
      final terminal = expectLater(transfer.completed,
          throwsA(failure(SourceFailure.cancelled)));
      // Queue success at the platform boundary but cancel before Dart observes it.
      pending.complete(receipt());
      if (close) {
        await connection.close();
      } else {
        await transfer.cancel();
      }
      await terminal;
      expect(calls.where((c) => c.method == 'dispose').length, 1);
      await connection.close();
    });
  }

  test('only one transfer starts and a folder cannot be downloaded', () async {
    final normal = reply;
    final pending = Completer<Object?>();
    reply = (call) => call.method == 'download' ? pending.future : normal(call);
    final connection = await open();
    await expectLater(connection.transfer(const SourceItem(id: 'folder',
        revision: '1', name: 'Synthetic folder', folder: true)),
        throwsA(failure(SourceFailure.invalidInput)));
    final transfer = await connection.transfer(item);
    await expectLater(connection.transfer(item), throwsA(failure(SourceFailure.busy)));
    pending.complete(receipt());
    await transfer.completed;
    await connection.close();
  });

  test('progress is scoped to the active session and transfer, without polling', () async {
    final normal = reply;
    final pending = Completer<Object?>();
    final listening = Completer<void>();
    messenger.setMockMethodCallHandler(eventMethods, (call) async {
      if (call.method == 'listen' && !listening.isCompleted) listening.complete();
      return null;
    });
    reply = (call) => call.method == 'download' ? pending.future : normal(call);
    final connection = await open();
    final transfer = await connection.transfer(item);
    final received = <int>[];
    final observed = Completer<void>();
    final subscription = transfer.progress.listen((event) {
      received.add(event.received);
      if (!observed.isCompleted) observed.complete();
    });
    await listening.future;
    final download = calls.singleWhere((c) => c.method == 'download');
    final transferId = download.arguments['transfer'];
    Future<void> send(String session, Object? id, int bytes) async {
      await messenger.handlePlatformMessage(eventMethods.name,
          const StandardMethodCodec().encodeSuccessEnvelope({
            'session': session, 'transfer': id, 'received': bytes, 'total': 8,
          }), (_) {});
    }
    await send('other-session', transferId, 1);
    await send('synthetic-session', 'other-transfer', 2);
    await send('synthetic-session', transferId, -1);
    await send('synthetic-session', transferId, 9);
    await send('synthetic-session', transferId, 4);
    await observed.future;
    expect(received, [4]);
    expect(calls.map((c) => c.method), ['capabilities', 'open', 'download']);
    pending.complete(receipt());
    await transfer.completed;
    await subscription.cancel();
    await connection.close();
  });

  for (final entry in {
    'QUOTA': SourceFailure.quota, 'REVOKED': SourceFailure.revoked,
    'OFFLINE': SourceFailure.offline, 'LOW_SPACE': SourceFailure.lowSpace,
    'ACCESS': SourceFailure.missingAccess, 'unexpected': SourceFailure.unavailable,
  }.entries) {
    test('${entry.key} maps without platform details', () async {
      final normal = reply;
      reply = (call) async {
        if (call.method == 'download') {
          throw PlatformException(code: entry.key, message: 'synthetic-private-message',
              details: {'private': 'synthetic-private-detail'});
        }
        return normal(call);
      };
      final connection = await open();
      final transfer = await connection.transfer(item);
      await expectLater(transfer.completed, throwsA(allOf(failure(entry.value),
          predicate<Object>((e) => !e.toString().contains('synthetic-private')))));
      await connection.close();
    });
  }

  test('malformed index cannot enter the browse cache', () async {
    final normal = reply;
    reply = (call) async => call.method == 'list'
        ? [{'id': 'synthetic', 'bytes': -1}] : await normal(call);
    final connection = await open();
    final browse = SourceBrowseSession(connection);
    await expectLater(browse.list(null), throwsA(failure(SourceFailure.unavailable)));
    expect(browse.cached(null), isEmpty);
    await browse.close();
  });
}
