// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/audio_sources/browse_session.dart';
import 'package:ocf_preview/audio_sources/link_review.dart';
import 'package:ocf_preview/audio_sources/provider.dart';

const _file = SourceItem(id: 'file', revision: '1', name: 'Synthetic stereo',
    folder: false, bytes: 8);
const _folder = SourceItem(id: 'folder', revision: '1', name: 'Synthetic folder',
    folder: true);

class _Transfer implements SourceTransfer {
  final result = Completer<SourceFile>();
  int cancellations = 0;
  @override
  Stream<SourceProgress> get progress => Stream.fromIterable([
    const SourceProgress(0, 8), const SourceProgress(8, 8),
  ]);
  @override
  Future<SourceFile> get completed => result.future;
  @override
  Future<void> cancel() async {
    cancellations++;
    if (!result.isCompleted) {
      result.completeError(const SourceException(SourceFailure.cancelled));
    }
  }
}

class _Connection implements SourceConnection {
  List<SourceItem> items = [_folder, _file];
  SourceFailure? failure;
  int lists = 0;
  int refreshes = 0;
  int transfers = 0;
  int closes = 0;
  final disposed = <SourceFile>[];
  final transferStarted = Completer<void>();
  final pending = _Transfer();
  @override
  Future<List<SourceItem>> listChildren(String? parentId) async {
    lists++;
    if (failure != null) throw SourceException(failure!);
    return items;
  }
  @override
  Future<void> refresh() async { refreshes++; }
  @override
  Future<SourceTransfer> transfer(SourceItem selected) async {
    transfers++;
    if (failure != null) throw SourceException(failure!);
    if (!transferStarted.isCompleted) transferStarted.complete();
    return pending;
  }
  @override
  Future<void> close() async { closes++; }
  @override
  Future<void> disposeUnclaimed(SourceFile file) async { disposed.add(file); }
}

class _Provider implements SourceProvider {
  _Provider(this.providerId);
  @override
  final String providerId;
  @override
  bool available = true;
  int opens = 0;
  final connection = _Connection();
  @override
  SourceAccessRequirement? recognize(Uri link) =>
      link.host == '$providerId.invalid' && link.path == '/folder'
          ? SourceAccessRequirement.separateKey : null;
  @override
  Future<SourceConnection> open(SourceLinkReview reviewed,
      SourceAccessInput access) async {
    opens++;
    return connection;
  }
}

Matcher _fails(SourceFailure failure) => throwsA(isA<SourceException>()
    .having((e) => e.failure, 'safe failure', failure));

void main() {
  test('reopened nested index retains identities, revisions and saved state without transfer', () async {
    // Synthetic values follow the native share-root:node identity contract.
    const folder = SourceItem(id:'1234:5678',revision:'folder-1',name:'Synthetic folder',folder:true);
    const saved = SourceItem(id:'1234:abcd',revision:'file-1',name:'Synthetic.wav',folder:false,bytes:8);
    const changed = SourceItem(id:'1234:abcd',revision:'file-2',name:'Synthetic.wav',folder:false,bytes:12);
    final firstConnection = _Connection()..items=[folder];
    final first = SourceBrowseSession(firstConnection);
    await first.list(null);
    firstConnection.items=[saved];
    await first.list(folder.id);
    final persisted = <String?,List<SourceItem>>{
      null:first.cached(null).map((row)=>row.item).toList(),
      folder.id:first.cached(folder.id).map((row)=>row.item).toList(),
    };
    await first.close();
    final connection = _Connection()..items=[folder];
    final reopened = SourceBrowseSession(connection,initialCache:persisted,
      savedRevisions:{(id:saved.id,revision:saved.revision)});
    expect((await reopened.list(null)).single.state,SourceItemState.unchanged);
    connection.items=[saved];
    expect((await reopened.list(folder.id)).single.state,SourceItemState.downloaded);
    connection.items=[changed];
    expect((await reopened.list(folder.id,refresh:true)).single.state,SourceItemState.changed);
    expect(connection.transfers,0);
    expect(firstConnection.transfers,0);
    await reopened.close();
  });
  test('two providers: paste is local, reviewed access is explicit', () async {
    final first = _Provider('first');
    final second = _Provider('second');
    final registry = SourceProviderRegistry([first, second]);
    final rows = registry.review('https://first.invalid/folder\n'
        'https://second.invalid/folder');
    expect(rows, hasLength(2));
    expect(first.opens + second.opens, 0);
    await expectLater(registry.openReviewed(rows.last,
        const SourceAccessInput(password: 'synthetic')),
        _fails(SourceFailure.missingAccess));
    expect(second.opens, 0);
    await registry.openReviewed(rows.last,
        const SourceAccessInput(key: 'synthetic'));
    expect(first.opens, 0);
    expect(second.opens, 1);
    expect(second.connection.transfers, 0);
    second.available = false;
    await expectLater(registry.openReviewed(rows.last,
        const SourceAccessInput(key: 'synthetic')),
        _fails(SourceFailure.unavailable));
  });

  test('registry rejects duplicate adapters', () {
    expect(() => SourceProviderRegistry([_Provider('one'), _Provider('one')]),
        throwsArgumentError);
  });

  test('nested cached search and manual refresh never transfer', () async {
    final connection = _Connection();
    final session = SourceBrowseSession(connection);
    await session.list(null);
    await session.list('folder');
    expect(session.searchCached('STEREO').single.item.id, 'file');
    expect(connection.lists, 2);
    expect(connection.refreshes, 0);
    expect(connection.transfers, 0);
    session.select(_file);
    connection.items = [const SourceItem(id: 'file', revision: '2',
        name: 'Synthetic changed', folder: false)];
    final rows = await session.list(null, refresh: true);
    expect(rows.first.state, SourceItemState.changed);
    expect(rows.last.state, SourceItemState.unavailable);
    expect(session.selection, same(_file));
    connection.failure = SourceFailure.offline;
    await expectLater(session.list(null, refresh: true),
        _fails(SourceFailure.offline));
    expect(session.cached(null), same(rows));
    expect(connection.transfers, 0);
  });

  test('invalid selection and folder transfer are refused locally', () async {
    final connection = _Connection();
    final session = SourceBrowseSession(connection);
    await expectLater(session.downloadSelected(), _fails(SourceFailure.invalidInput));
    await session.list(null);
    expect(() => session.select(_folder), _fails(SourceFailure.invalidInput));
    expect(connection.transfers, 0);
  });

  test('completed selection is reused offline without a second transfer', () async {
    final connection = _Connection();
    final session = SourceBrowseSession(connection);
    await session.list(null);
    session.select(_file);
    final result = session.downloadSelected();
    await connection.transferStarted.future;
    connection.pending.result.complete(const SourceFile('/synthetic/private', 8));
    final file = await result;
    connection.failure = SourceFailure.offline;
    expect(await session.downloadSelected(), same(file));
    expect(connection.transfers, 1);
    expect(file.toString(), 'SourceFile(<redacted>)');
  });

  test('single transfer, cancellation and progress preserve selection', () async {
    final connection = _Connection();
    final session = SourceBrowseSession(connection);
    await session.list(null);
    session.select(_file);
    final started = Completer<void>();
    final result = session.downloadSelected(onStarted: (_) => started.complete());
    final cancelled = expectLater(result, _fails(SourceFailure.cancelled));
    await started.future;
    await expectLater(session.downloadSelected(), _fails(SourceFailure.busy));
    expect(await connection.pending.progress.map((p) => p.received).toList(), [0, 8]);
    await session.cancel();
    await cancelled;
    expect(session.selection, same(_file));
    expect(connection.pending.cancellations, 1);
  });

  for (final closing in [false, true]) {
    test('completed file disposed when ${closing ? 'close' : 'cancel'} wins handoff', () async {
      final connection = _Connection();
      final session = SourceBrowseSession(connection);
      await session.list(null);
      session.select(_file);
      final started = Completer<void>();
      final result = session.downloadSelected(onStarted: (_) => started.complete());
      final rejected = expectLater(result, _fails(SourceFailure.cancelled));
      await started.future;
      const file = SourceFile('/synthetic/private', 8);
      connection.pending.result.complete(file);
      // Change generation synchronously, before the completion continuation.
      await (closing ? session.close() : session.cancel());
      await rejected;
      expect(connection.disposed, [same(file)]);
      expect(connection.transfers, 1);
    });
  }

  test('close does not dispose a file already handed to its owner', () async {
    final connection = _Connection();
    final session = SourceBrowseSession(connection);
    await session.list(null);
    session.select(_file);
    final result = session.downloadSelected();
    await connection.transferStarted.future;
    connection.pending.result.complete(const SourceFile('/synthetic/private', 8));
    await result;
    await session.close();
    expect(connection.disposed, isEmpty);
  });

  for (final failure in [SourceFailure.quota, SourceFailure.lowSpace,
    SourceFailure.revoked]) {
    test('${failure.name} preserves selection and another session', () async {
      final connection = _Connection();
      final session = SourceBrowseSession(connection);
      final independent = SourceBrowseSession(_Connection());
      await session.list(null);
      session.select(_file);
      connection.failure = failure;
      await expectLater(session.downloadSelected(), _fails(failure));
      expect(session.selection, same(_file));
      expect(await independent.list(null), hasLength(2));
    });
  }

  test('malformed index cannot replace last successful index', () async {
    final connection = _Connection();
    final session = SourceBrowseSession(connection);
    final previous = await session.list(null);
    connection.items = [_file, _file];
    await expectLater(session.list(null), _fails(SourceFailure.invalidInput));
    expect(session.cached(null), same(previous));
    await session.close();
    await session.close();
    expect(connection.closes, 1);
    expect(session.cached(null), isEmpty);
    await expectLater(session.list(null), _fails(SourceFailure.closed));
  });
}
