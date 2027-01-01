// SPDX-License-Identifier: Apache-2.0
import 'provider.dart';

enum SourceItemState { unchanged, added, changed, downloaded, unavailable }

class IndexedSourceItem {
  const IndexedSourceItem(this.item, this.state);
  final SourceItem item;
  final SourceItemState state;

  @override
  String toString() => 'IndexedSourceItem(<redacted>)';
}

/// In-memory private browsing state. No timers, preloads, recursive requests or
/// implicit transfer. Each parent retains its last successful listing on error.
/// Persistent encrypted bookmarks/index storage is a separate platform concern.
class SourceBrowseSession {
  SourceBrowseSession(this._connection,{
    Map<String?,List<SourceItem>> initialCache=const {},
    this.onListing,
    Set<({String id,String revision})> savedRevisions=const {},
  }) {
    _savedRevisions.addAll(savedRevisions);
    for(final entry in initialCache.entries){
      _indexes[entry.key]=List.unmodifiable(entry.value.map((i)=>IndexedSourceItem(i,_saved(i)?SourceItemState.downloaded:SourceItemState.unchanged)));
    }
  }
  /// Optional encrypted bookmark cache sink. Never a network request.
  final Future<void> Function(String? parent,List<SourceItem> items)? onListing;
  bool _cacheWriteFailed=false;
  bool get cacheWriteFailed=>_cacheWriteFailed;
  final SourceConnection _connection;
  final _indexes = <String?, List<IndexedSourceItem>>{};
  final _downloaded = <String, String>{};
  final _savedRevisions=<({String id,String revision})>{};
  bool _saved(SourceItem i)=>_savedRevisions.contains((id:i.id,revision:i.revision));
  final _files = <String, SourceFile>{};
  SourceItem? _selection;
  SourceTransfer? _transfer;
  bool _busy = false;
  bool _closed = false;
  int _generation = 0;

  SourceItem? get selection => _selection;

  /// A retained completed receipt can prepare immediately without a transfer.
  bool hasDownloaded(SourceItem item) =>
      _downloaded[item.id] == item.revision && _files.containsKey(item.id);

  bool hasCached(String? parentId) => _indexes.containsKey(parentId);

  List<IndexedSourceItem> cached(String? parentId) =>
      _indexes[parentId] ?? const [];

  List<IndexedSourceItem> searchCached(String query) {
    final needle = query.trim().toLowerCase();
    final result = <String, IndexedSourceItem>{};
    for (final index in _indexes.values) {
      for (final row in index) {
        if (row.item.name.toLowerCase().contains(needle)) {
          result[row.item.id] = row;
        }
      }
    }
    return List.unmodifiable(result.values);
  }

  /// Reconstruct the actual known root-to-folder path even when the user
  /// enters a folder from the search across previously loaded directories.
  /// Never query the provider or persist extra data for the breadcrumb.
  List<SourceItem>? folderPath(String id) {
    final visited=<String>{};
    final pending=<({String? parent,List<SourceItem> path})>[(parent:null,path:const [])];
    while(pending.isNotEmpty) {
      final entry=pending.removeLast();
      for(final row in cached(entry.parent)) {
        final item=row.item;
        if(!item.folder || row.state==SourceItemState.unavailable || !visited.add(item.id))continue;
        final next=[...entry.path,item];
        if(item.id==id)return next;
        pending.add((parent:item.id,path:next));
      }
    }
    return null;
  }

  void _requireOpen() {
    if (_closed) throw const SourceException(SourceFailure.closed);
  }

  Future<List<IndexedSourceItem>> list(String? parentId,
      {bool refresh = false}) async {
    _requireOpen();
    if (_busy) throw const SourceException(SourceFailure.busy);
    _busy = true;
    try {
      if (refresh) await _connection.refresh();
      _requireOpen();
      final items = await _connection.listChildren(parentId);
      _requireOpen();
      final old = {for (final row in cached(parentId)) row.item.id: row.item};
      final ids = <String>{};
      final rows = <IndexedSourceItem>[];
      for (final item in items) {
        if (item.id.isEmpty || item.revision.isEmpty || !ids.add(item.id) ||
            (item.bytes != null && item.bytes! < 0)) {
          throw const SourceException(SourceFailure.invalidInput);
        }
        final previous = old[item.id];
        final state = _downloaded[item.id] == item.revision || _saved(item)
            ? SourceItemState.downloaded
            : previous == null ? SourceItemState.added
            : previous.revision != item.revision ? SourceItemState.changed
            : SourceItemState.unchanged;
        rows.add(IndexedSourceItem(item, state));
      }
      for (final previous in old.values) {
        if (!ids.contains(previous.id)) {
          rows.add(IndexedSourceItem(previous, SourceItemState.unavailable));
        }
      }
      final updated=_indexes[parentId] = List<IndexedSourceItem>.unmodifiable(rows);
      if(onListing!=null){
        try{await onListing!(parentId,List<SourceItem>.unmodifiable(items));_cacheWriteFailed=false;}
        catch(_){_cacheWriteFailed=true;}
      }
      _requireOpen();return updated;
    } on SourceException {
      rethrow;
    } catch (_) {
      throw const SourceException(SourceFailure.unavailable);
    } finally {
      _busy = false;
    }
  }

  void select(SourceItem item) {
    _requireOpen();
    if (_transfer != null || _starting) {
      throw const SourceException(SourceFailure.busy);
    }
    final known = _indexes.values.expand((rows) => rows).any((row) =>
        row.item.id == item.id && row.item.revision == item.revision &&
        row.state != SourceItemState.unavailable && !row.item.folder);
    if (!known) throw const SourceException(SourceFailure.invalidInput);
    _selection = item;
  }

  bool _starting = false;

  /// A completed selection is reused without contacting the provider again.
  /// The owner must retain its private file until playback/import relinquishes
  /// ownership; this session never deletes a playing or imported file.
  Future<SourceFile> downloadSelected({
    void Function(SourceTransfer transfer)? onStarted,
  }) async {
    _requireOpen();
    if (_starting || _transfer != null) {
      throw const SourceException(SourceFailure.busy);
    }
    final item = _selection;
    if (item == null) throw const SourceException(SourceFailure.invalidInput);
    if (_downloaded[item.id] == item.revision) return _files[item.id]!;
    final generation = _generation;
    _starting = true;
    try {
      final transfer = await _connection.transfer(item);
      _transfer = transfer;
      if (_closed || generation != _generation) {
        // Subscribe before cancel can synchronously fail the receipt future.
        // A terminal success may already be queued when cancel is requested.
        final discarded=_discardCompletion(transfer);
        try {
          await transfer.cancel();
        } finally {
          await discarded;
        }
        throw const SourceException(SourceFailure.cancelled);
      }
      try {
        onStarted?.call(transfer);
      } catch (_) {
        final discarded=_discardCompletion(transfer);
        try {
          await transfer.cancel();
        } finally {
          await discarded;
        }
        throw const SourceException(SourceFailure.transfer);
      }
      final file = await transfer.completed;
      if (_closed || generation != _generation) {
        await _connection.disposeUnclaimed(file);
        throw const SourceException(SourceFailure.cancelled);
      }
      _downloaded[item.id] = item.revision;
      _files[item.id] = file;
      // Update the local cache immediately; never require another refresh or
      // provider listing simply to show that an explicit transfer completed.
      for(final entry in _indexes.entries.toList(growable:false)){
        _indexes[entry.key]=List.unmodifiable(entry.value.map((row)=>
            row.item.id==item.id&&row.item.revision==item.revision
                ? IndexedSourceItem(row.item,SourceItemState.downloaded):row));
      }
      return file;
    } on SourceException {
      rethrow;
    } catch (_) {
      throw const SourceException(SourceFailure.transfer);
    } finally {
      _starting = false;
      _transfer = null;
    }
  }

  Future<void> _discardCompletion(SourceTransfer transfer) async {
    SourceFile file;
    try {
      file = await transfer.completed;
    } catch (_) {
      return; // Failed transfers clean their partial files at the native layer.
    }
    await _connection.disposeUnclaimed(file);
  }

  Future<void> cancel() async {
    _generation++;
    try {
      await _transfer?.cancel();
    } catch (_) {
      throw const SourceException(SourceFailure.transfer);
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      await cancel();
    } finally {
      _indexes.clear();
      _downloaded.clear();
      _files.clear();
      _selection = null;
      try {
        await _connection.close();
      } catch (_) {
        throw const SourceException(SourceFailure.unavailable);
      }
    }
  }
}
