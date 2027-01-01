// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter/services.dart';

import 'link_review.dart';
import 'provider.dart';

/// Actual platform transport, not a simulated provider. A missing plugin or an
/// unadmitted SDK leaves this provider unavailable. Capability checks never open
/// a share. Only openReviewed's explicit confirmation may send access material.
class PlatformSourceProvider implements SourceProvider {
  PlatformSourceProvider({
    MethodChannel methods = const MethodChannel('ocf/private-audio-sources'),
    EventChannel events = const EventChannel('ocf/private-audio-sources/progress'),
  }) : _methods = methods, _events = events;

  final MethodChannel _methods;
  final EventChannel _events;
  Stream<dynamic>? _progress;
  bool _available = false;
  int _nextTransfer = 0;

  @override
  String get providerId => 'mega';

  @override
  bool get available => _available;

  @override
  SourceAccessRequirement? recognize(Uri link) =>
      const MegaFolderLinkRecognizer().recognize(link);

  Future<void> checkAvailability() async {
    _available = false;
    try {
      final value = await _invoke('capabilities');
      _available = value is Map && value['protocol'] == 1 &&
          value['available'] == true && value['provider'] == providerId;
    } on SourceException {
      // No fallbacks, account login, registration or network probing.
    }
  }

  Future<dynamic> _invoke(String method, [Map<String, Object?>? args]) async {
    try {
      return await _methods.invokeMethod<dynamic>(method, args);
    } on PlatformException catch (error) {
      throw SourceException(_failure(error.code));
    } catch (_) {
      throw const SourceException(SourceFailure.unavailable);
    }
  }

  static SourceFailure _failure(String code) => switch (code) {
    'INVALID_INPUT' => SourceFailure.invalidInput,
    'ACCESS' => SourceFailure.missingAccess,
    'REVOKED' => SourceFailure.revoked,
    'QUOTA' => SourceFailure.quota,
    'OFFLINE' => SourceFailure.offline,
    'LOW_SPACE' => SourceFailure.lowSpace,
    'CANCELLED' => SourceFailure.cancelled,
    'BUSY' => SourceFailure.busy,
    'CLOSED' => SourceFailure.closed,
    'CHANGED' => SourceFailure.changed,
    'TRANSFER' => SourceFailure.transfer,
    _ => SourceFailure.unavailable,
  };

  @override
  Future<SourceConnection> open(SourceLinkReview reviewed,
      SourceAccessInput access) async {
    if (!available) throw const SourceException(SourceFailure.unavailable);
    if (reviewed.providerId != providerId ||
        recognize(reviewed.sensitiveLink) != reviewed.requirement) {
      throw const SourceException(SourceFailure.invalidInput);
    }
    if (!access.supplies(reviewed.requirement)) {
      throw const SourceException(SourceFailure.missingAccess);
    }
    final session = await _invoke('open', {
      'link': reviewed.sensitiveLink.toString(),
      // Never let an unrelated field select the native password branch.
      'key': reviewed.requirement == SourceAccessRequirement.separateKey
          ? access.key : null,
      'password': reviewed.requirement == SourceAccessRequirement.password
          ? access.password : null,
    });
    if (session is! String || session.isEmpty) {
      throw const SourceException(SourceFailure.unavailable);
    }
    return _PlatformConnection(this, session);
  }
}

class _PlatformConnection implements SourceConnection {
  _PlatformConnection(this._provider, this._session);
  final PlatformSourceProvider _provider;
  final String _session;
  final _files = Map<SourceFile, String>.identity();
  bool _closed = false;
  _PlatformTransfer? _active;
  Future<void>? _closing;

  void _requireOpen() {
    if (_closed) throw const SourceException(SourceFailure.closed);
  }

  Future<dynamic> _call(String method, [Map<String, Object?> args = const {}]) =>
      _provider._invoke(method, {'session': _session, ...args});

  @override
  Future<List<SourceItem>> listChildren(String? parentId) async {
    _requireOpen();
    final value = await _call('list', {'parent': parentId});
    _requireOpen();
    if (value is! List) throw const SourceException(SourceFailure.unavailable);
    final items = <SourceItem>[];
    final ids = <String>{};
    for (final row in value) {
      if (row is! Map || row['id'] is! String ||
          (row['id'] as String).isEmpty || !ids.add(row['id'] as String) ||
          row['revision'] is! String || (row['revision'] as String).isEmpty ||
          row['name'] is! String || row['folder'] is! bool ||
          row['bytes'] is! int || (row['bytes'] as int) < 0) {
        throw const SourceException(SourceFailure.unavailable);
      }
      items.add(SourceItem(id: row['id'] as String,
          revision: row['revision'] as String, name: row['name'] as String,
          folder: row['folder'] as bool, bytes: row['bytes'] as int));
    }
    return List.unmodifiable(items);
  }

  @override
  Future<void> refresh() async {
    _requireOpen();
    await _call('refresh');
    _requireOpen();
  }

  @override
  Future<SourceTransfer> transfer(SourceItem selected) async {
    _requireOpen();
    if (_active != null) throw const SourceException(SourceFailure.busy);
    if (selected.folder || selected.id.isEmpty || selected.revision.isEmpty) {
      throw const SourceException(SourceFailure.invalidInput);
    }
    final id = '${++_provider._nextTransfer}';
    final transfer = _PlatformTransfer(() async {
      await _call('cancel', {'transfer': id});
    });
    _active = transfer;
    final events = _provider._progress ??=
        _provider._events.receiveBroadcastStream();
    final subscription = events.listen((dynamic event) {
      if (event is Map && event['session'] == _session &&
          event['transfer'] == id && event['received'] is int &&
          event['total'] is int) {
        final received = event['received'] as int;
        final total = event['total'] as int;
        if (received >= 0 && total >= received) {
          transfer._progress.add(SourceProgress(received, total));
        }
      }
    }, onError: (Object _) {
      // Progress is advisory. The method result is the terminal authority.
      // Never forward platform stream messages or details.
    });
    // Attach both success and failure handlers immediately: a fast native
    // failure must not become an unhandled Future while the caller is awaiting
    // this transfer handle.
    unawaited(_finish(transfer, selected, id, subscription));
    return transfer;
  }

  Future<void> _finish(_PlatformTransfer transfer, SourceItem selected,
      String id, StreamSubscription<dynamic> subscription) async {
    try {
      final result = await _call('download', {
        'item': selected.id, 'revision': selected.revision, 'transfer': id,
      });
      if (result is! Map || result['token'] is! String ||
          (result['token'] as String).isEmpty || result['path'] is! String ||
          (result['path'] as String).isEmpty || result['bytes'] is! int ||
          (result['bytes'] as int) < 0) {
        throw const SourceException(SourceFailure.transfer);
      }
      final rawChannels=result['channels'];
      final file = SourceFile(result['path'] as String, result['bytes'] as int,
          channels:rawChannels is int && rawChannels>0 && rawChannels<=32?rawChannels:null);
      _files[file] = result['token'] as String;
      if (_closed || transfer._cancelled) {
        await disposeUnclaimed(file);
        throw const SourceException(SourceFailure.cancelled);
      }
      transfer._result.complete(file);
    } on SourceException catch (error) {
      transfer._result.completeError(error);
    } catch (_) {
      transfer._result.completeError(const SourceException(SourceFailure.transfer));
    } finally {
      _active = null;
      await subscription.cancel();
      await transfer._progress.close();
    }
  }

  @override
  Future<void> disposeUnclaimed(SourceFile file) async {
    final token = _files[file];
    if (token == null) return;
    await _call('dispose', {'token': token});
    _files.remove(file);
  }

  @override
  Future<void> close() {
    _closed = true;
    return _closing ??= _close();
  }

  Future<void> _close() async {
    await _call('close');
    _files.clear();
  }
}

class _PlatformTransfer implements SourceTransfer {
  _PlatformTransfer(this._cancel) {
    // The caller can receive the handle after a native terminal result. Install
    // an error listener now without changing the Future returned to the caller.
    unawaited(_result.future.then<void>((_) {}, onError: (Object _) {}));
  }
  final Future<void> Function() _cancel;
  final _result = Completer<SourceFile>();
  final _progress = StreamController<SourceProgress>.broadcast();
  bool _cancelled = false;
  Future<void>? _cancelling;

  @override
  Stream<SourceProgress> get progress => _progress.stream;
  @override
  Future<SourceFile> get completed => _result.future;
  @override
  Future<void> cancel() {
    _cancelled = true;
    return _cancelling ??= _cancel();
  }
}
