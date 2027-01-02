// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';

const _desktopBuild = bool.fromEnvironment('OCF_DESKTOP_AUDIO_SOURCES');
bool get desktopSourceTransportEnabled =>
    _desktopBuild && (Platform.isLinux || Platform.isWindows);
final _transport = _DesktopSourceTransport();
MethodChannel get desktopSourceMethods => _SourceMethods(_transport, false);
EventChannel get desktopSourceEvents => _SourceEvents(_transport);
MethodChannel get desktopBookmarkMethods => _SourceMethods(_transport, true);

typedef _InvokeNative = Pointer<Utf8> Function(
  Pointer<Utf8>,
  Pointer<Utf8>,
  Pointer<Utf8>,
  Pointer<Utf8>,
  Pointer<Utf8>,
  Pointer<Uint8>,
  UintPtr,
);
typedef _InvokeDart = Pointer<Utf8> Function(
  Pointer<Utf8>,
  Pointer<Utf8>,
  Pointer<Utf8>,
  Pointer<Utf8>,
  Pointer<Utf8>,
  Pointer<Uint8>,
  int,
);
typedef _FreeNative = Void Function(Pointer<Utf8>);
typedef _FreeDart = void Function(Pointer<Utf8>);
const _failureCodes = {
  'INVALID_INPUT',
  'ACCESS',
  'REVOKED',
  'QUOTA',
  'OFFLINE',
  'LOW_SPACE',
  'CANCELLED',
  'BUSY',
  'CLOSED',
  'CHANGED',
  'TRANSFER',
  'UNAVAILABLE',
};

String _libraryPath() {
  final directory = File(Platform.resolvedExecutable).parent.path;
  return Platform.isWindows
      ? '$directory\\ocf_desktop_audio_sources.dll'
      : '$directory/lib/libocf_desktop_audio_sources.so';
}

// The real packaged executable's adjacent native library is the only source.
// Credentials stay in process and native operations run off Flutter's UI isolate.
Map<String, dynamic> _nativeCall(
  String method,
  List<String?> args,
  Uint8List? bytes,
) {
  final library = DynamicLibrary.open(_libraryPath());
  final invoke = library.lookupFunction<_InvokeNative, _InvokeDart>(
    'ocf_sources_invoke',
  );
  final free = library.lookupFunction<_FreeNative, _FreeDart>(
    'ocf_sources_free_response',
  );
  final pointers = <Pointer<Utf8>>[];
  Pointer<Uint8> raw = nullptr;
  Pointer<Utf8> output = nullptr;
  Pointer<Utf8> input(String? value) {
    if (value == null) return nullptr;
    if (value.contains('\u0000')) throw const FormatException('Invalid input');
    final pointer = value.toNativeUtf8(allocator: calloc);
    pointers.add(pointer);
    return pointer;
  }

  try {
    if (bytes != null && bytes.isNotEmpty) {
      raw = calloc<Uint8>(bytes.length);
      raw.asTypedList(bytes.length).setAll(0, bytes);
    }
    output = invoke(
      input(method),
      input(args[0]),
      input(args[1]),
      input(args[2]),
      input(args[3]),
      raw,
      bytes?.length ?? 0,
    );
    if (output == nullptr) throw const FormatException('Unavailable');
    final result = jsonDecode(output.toDartString());
    if (result is! Map<String, dynamic>)
      throw const FormatException('Unavailable');
    return result;
  } finally {
    if (output != nullptr) free(output);
    if (raw != nullptr) {
      raw.asTypedList(bytes!.length).fillRange(0, bytes.length, 0);
      calloc.free(raw);
    }
    for (final pointer in pointers) {
      pointer
          .cast<Uint8>()
          .asTypedList(pointer.length)
          .fillRange(0, pointer.length, 0);
      calloc.free(pointer);
    }
  }
}

class _DesktopSourceTransport {
  final progress = StreamController<dynamic>.broadcast();
  // Keep the exact native library resident for the process so independent
  // worker isolates share one real session registry and its transfer lease.
  DynamicLibrary? _residentLibrary;
  Future<Object?> call(
    String method,
    List<String?> args, [
    Uint8List? bytes,
  ]) async {
    try {
      _residentLibrary ??= DynamicLibrary.open(_libraryPath());
      final response = await Isolate.run(
        () => _nativeCall(method, args, bytes),
      );
      final error = response['error'];
      if (error != null)
        throw PlatformException(
          code: error is String && _failureCodes.contains(error)
              ? error
              : 'UNAVAILABLE',
        );
      if (!response.containsKey('value'))
        throw PlatformException(code: 'UNAVAILABLE');
      return response['value'];
    } on PlatformException {
      rethrow;
    } catch (_) {
      throw PlatformException(code: 'UNAVAILABLE');
    }
  }

  Future<Object?> download(List<String?> args) async {
    bool polling = false, finished = false;
    final timer = Timer.periodic(const Duration(milliseconds: 250), (_) async {
      if (polling || finished) return;
      polling = true;
      try {
        final event = await call('progress', [args[0], args[3], null, null]);
        if (!finished && event is Map) progress.add(event);
      } catch (_) {
      } finally {
        polling = false;
      }
    });
    try {
      return await call('download', args);
    } finally {
      finished = true;
      timer.cancel();
    }
  }
}

class _SourceMethods extends MethodChannel {
  _SourceMethods(this.transport, this.bookmark)
    : super(
        bookmark
            ? 'ocf/private-audio-source-bookmarks'
            : 'ocf/private-audio-sources',
      );
  final _DesktopSourceTransport transport;
  final bool bookmark;
  static Uint8List _unhex(Object value) {
    if (value is! String ||
        value.length.isOdd ||
        value.length > 2 * (4 * 1024 * 1024 + 52))
      throw PlatformException(code: 'UNAVAILABLE');
    final result = Uint8List(value.length ~/ 2);
    for (var i = 0; i < result.length; i++) {
      final byte = int.tryParse(value.substring(2 * i, 2 * i + 2), radix: 16);
      if (byte == null) throw PlatformException(code: 'UNAVAILABLE');
      result[i] = byte;
    }
    return result;
  }

  @override
  Future<T?> invokeMethod<T>(String method, [dynamic arguments]) async {
    final args = <String?>[null, null, null, null];
    Uint8List? bytes;
    try {
      if (bookmark) {
        if (method == 'replace') {
          if (arguments is! Uint8List)
            throw PlatformException(code: 'INVALID_INPUT');
          bytes = arguments;
        } else if (method == 'sealBackup' || method == 'openBackup') {
          if (arguments is! Map ||
              arguments['password'] is! String ||
              arguments['bytes'] is! Uint8List)
            throw PlatformException(code: 'INVALID_INPUT');
          args[0] = arguments['password'] as String;
          bytes = arguments['bytes'] as Uint8List;
        } else if (method != 'read')
          throw PlatformException(code: 'INVALID_INPUT');
      } else if (method != 'capabilities') {
        if (arguments is! Map) throw PlatformException(code: 'INVALID_INPUT');
        final keys = switch (method) {
          'open' => ['link', 'key', 'password'],
          'list' => ['session', 'parent'],
          'refresh' || 'close' => ['session'],
          'download' => ['session', 'item', 'revision', 'transfer'],
          'cancel' => ['session', 'transfer'],
          'dispose' => ['session', 'token'],
          _ => throw PlatformException(code: 'INVALID_INPUT'),
        };
        for (var i = 0; i < keys.length; i++) {
          final value = arguments[keys[i]];
          if (value != null && value is! String)
            throw PlatformException(code: 'INVALID_INPUT');
          args[i] = value as String?;
        }
      }
      final value = method == 'download' && !bookmark
          ? await transport.download(args)
          : await transport.call(method, args, bytes);
      if (bookmark &&
          value != null &&
          (method == 'read' ||
              method == 'sealBackup' ||
              method == 'openBackup'))
        return _unhex(value) as T?;
      return value as T?;
    } on PlatformException {
      rethrow;
    } catch (_) {
      throw PlatformException(code: 'UNAVAILABLE');
    }
  }
}

class _SourceEvents extends EventChannel {
  _SourceEvents(this.transport) : super('ocf/private-audio-sources/progress');
  final _DesktopSourceTransport transport;
  @override
  Stream<dynamic> receiveBroadcastStream([dynamic arguments]) =>
      transport.progress.stream;
}
