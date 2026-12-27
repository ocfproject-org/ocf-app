// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'l10n/app_localizations.dart';
import 'l10n/strings.dart';
import 'listening_help.dart';
import 'stereo_check_access.dart';

enum StereoChannel {
  left('assets/starter/stereo-check-left.wav'),
  right('assets/starter/stereo-check-right.wav');

  const StereoChannel(this.asset);
  final String asset;
}

abstract interface class StereoCheckAudio {
  Future<bool> play(StereoChannel side, {required bool Function() canStart});
  void stop();
  void dispose();
}

/// With the current -18 dBFS assets, this caps the active channel at -27 dBFS.
double stereoCheckVolume(double appVolume) =>
    appVolume.isFinite ? appVolume.clamp(0.0, 0.35) : 0.0;

/// Use a locally owned engine, not the session engine or Android MediaSession.
/// The assets can be replaced with authorized spoken labels, as long as each
/// clip remains a stereo file with digital silence on the opposite channel.
final class NativeStereoCheckAudio implements StereoCheckAudio {
  NativeStereoCheckAudio({required this.volume});

  final double Function() volume;
  NativeEngine? _engine;
  Directory? _temporary;
  int _generation = 0;
  bool _disposed = false;

  @override
  Future<bool> play(
    StereoChannel side, {
    required bool Function() canStart,
  }) async {
    if (_disposed || !canStart()) return false;
    stop();
    final ticket = _generation;
    final data = await rootBundle.load(side.asset);
    if (_disposed || ticket != _generation || !canStart()) return false;
    Directory? staged;
    try {
      final folder = staged = await Directory.systemTemp.createTemp(
        'ocf-stereo-check-',
      );
      final file = await File('${folder.path}/${side.name}.wav').writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      if (_disposed || ticket != _generation || !canStart()) return false;
      final engine = _engine ??= NativeEngine(independent: true);
      engine.setVolume(stereoCheckVolume(volume()));
      engine.playRecording(file.path, false, 0, 0);
      _temporary = folder;
      staged = null;
      return true;
    } finally {
      final unused = staged;
      if (unused != null) await _discard(unused);
    }
  }

  static Future<void> _discard(Directory folder) async {
    try {
      await folder.delete(recursive: true);
    } on FileSystemException {
      // The assets are public test tones; a cleanup error must not hide
      // the playback result or prevent the user leaving this screen.
    }
  }

  @override
  void stop() {
    ++_generation;
    _engine?.stop();
    final previous = _temporary;
    _temporary = null;
    if (previous != null) unawaited(_discard(previous));
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    try {
      stop();
    } finally {
      _engine?.dispose();
      _engine = null;
    }
  }
}

class StereoCheckPage extends StatefulWidget {
  const StereoCheckPage({
    super.key,
    required this.audio,
    required this.canPlay,
    this.access,
    this.onToneStarted,
  });

  final StereoCheckAudio audio;
  final bool Function() canPlay;
  final ValueListenable<StereoCheckAccess>? access;
  final ValueChanged<StereoChannel>? onToneStarted;

  @override
  State<StereoCheckPage> createState() => _StereoCheckPageState();
}

class _StereoCheckPageState extends State<StereoCheckPage>
    with WidgetsBindingObserver {
  bool _loading = false;
  bool _hasStarted = false;
  bool _foreground = true;
  int _generation = 0;
  String Function(AppLocalizations)? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.access?.addListener(_accessChanged);
  }

  void _accessChanged() {
    if (!mounted) return;
    if (widget.access?.value != StereoCheckAccess.ready && (_loading || _hasStarted)) {
      _stop(); // Only the independent stereo test, never the main session.
    } else {
      setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant StereoCheckPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.access != widget.access) {
      oldWidget.access?.removeListener(_accessChanged);
      widget.access?.addListener(_accessChanged);
      if (widget.access != null &&
          widget.access!.value != StereoCheckAccess.ready &&
          (_loading || _hasStarted)) {
        _stop();
      }
    }
  }

  bool _canStart() =>
      mounted &&
      _foreground &&
      (ModalRoute.of(context)?.isCurrent ?? false) &&
      widget.canPlay();

  Future<void> _play(StereoChannel side) async {
    if (_loading) return;
    if (!_canStart()) {
      setState(() => _status = (l10n) => l10n.stereoCheckBusy);
      return;
    }
    final ticket = ++_generation;
    setState(() {
      _loading = true;
      _status = null;
    });
    try {
      final started = await widget.audio.play(side, canStart: _canStart);
      if (!mounted || ticket != _generation) return;
      if (started) widget.onToneStarted?.call(side);
      setState(() {
        _hasStarted = started;
        _status = (l10n) => !started
            ? l10n.stereoCheckNotStarted
            : switch (side) {
                StereoChannel.left => l10n.stereoCheckLeftSent,
                StereoChannel.right => l10n.stereoCheckRightSent,
              };
      });
    } catch (_) {
      if (!mounted || ticket != _generation) return;
      setState(() {
        _hasStarted = false;
        _status = (l10n) => l10n.stereoCheckFailed;
      });
    } finally {
      if (mounted && ticket == _generation) setState(() => _loading = false);
    }
  }

  void _stop({String Function(AppLocalizations)? status}) {
    ++_generation;
    widget.audio.stop();
    setState(() {
      _loading = false;
      _hasStarted = false;
      _status = status;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground && (_hasStarted || _loading)) _stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.access?.removeListener(_accessChanged);
    widget.audio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ocfStrings(context);
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          ++_generation;
          widget.audio.stop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.stereoCheckTitle),
          actions: [AppHelpButton(AppHelpTopic.stereo, beforeOpen: _stop)],
          leading: IconButton(
            tooltip: l10n.stereoCheckBack,
            icon: Icon(
              Icons.adaptive.arrow_back,
              semanticLabel: l10n.stereoCheckBack,
            ),
            onPressed: () => Navigator.maybePop(context),
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 300),
                          child: IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              // These are physical positions, not reading order.
                              textDirection: TextDirection.ltr,
                              children: [
                                for (final side in StereoChannel.values) ...[
                                  if (side == StereoChannel.right)
                                    const SizedBox(width: 12),
                                  Expanded(
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(0, 48),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 8,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                      onPressed: _loading || (widget.access != null && widget.access!.value != StereoCheckAccess.ready)
                                          ? null
                                          : () => _play(side),
                                      child: Text(switch (side) {
                                        StereoChannel.left =>
                                          l10n.stereoCheckPlayLeft,
                                        StereoChannel.right =>
                                          l10n.stereoCheckPlayRight,
                                      }, textAlign: TextAlign.center),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (_loading || _hasStarted)
                        Center(
                          child: TextButton(
                            onPressed: () => _stop(
                              status: (l10n) => l10n.stereoCheckStopped,
                            ),
                            child: Text(l10n.stereoCheckStop),
                          ),
                        ),
                      if (widget.access case final access?) StereoCheckAccessNotice(access: access.value),
                      if (_status case final status?)
                        Semantics(liveRegion: true, child: Text(status(l10n))),
                      const SizedBox(height: 20),
                      Text(l10n.stereoCheckInstructions),
                      const SizedBox(height: 12),
                      Text(l10n.stereoCheckTroubleshooting),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
