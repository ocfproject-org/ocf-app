// SPDX-License-Identifier: Apache-2.0
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

/// The focused player is separate from edit/setup forms; it does not own the
/// engine or a second playback state.
class NowPlayingPanel extends StatelessWidget {
  const NowPlayingPanel({
    super.key,
    required this.title,
    required this.mode,
    required this.paused,
    required this.preparing,
    required this.remaining,
    required this.volume,
    required this.onVolume,
    required this.onToggle,
    required this.onStop,
    required this.onNewSession,
    this.error,
    this.elapsed = -1,
    this.position = -1,
    this.duration = -1,
    this.seeking = false,
    this.onSeek,
    this.artwork,
    this.generatedCover,
    this.details = const [],
    this.timerLabel,
  });

  final String title, mode;
  final bool paused, preparing;
  final int remaining, elapsed;
  final double position, duration;
  final bool seeking;
  final ValueChanged<double>? onSeek;
  final double volume;
  final ValueChanged<double> onVolume;
  final VoidCallback? onToggle, onStop, onNewSession;
  final String? error;
  final Uint8List? artwork;
  final Future<Uint8List?>? generatedCover;
  final List<String> details;
  final String? timerLabel;

  @override
  Widget build(BuildContext context) {
    final state = preparing
        ? 'Preparing playback'
        : paused
        ? 'Paused'
        : 'Playing';
    final time = remaining < 0
        ? null
        : '${remaining ~/ 60}:${(remaining % 60).toString().padLeft(2, '0')} remaining';
    final placeholder = Icon(
      paused ? Icons.pause_circle_outline : Icons.music_note,
      size: 56,
      color: Theme.of(context).colorScheme.primary,
    );
    Widget cover(Uint8List? bytes, double size) => bytes == null
        ? placeholder
        : ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.memory(
              bytes,
              width: size,
              height: size,
              fit: BoxFit.contain,
              cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                  .round()
                  .clamp(1, 1400),
              semanticLabel: 'Cover artwork for $title',
              errorBuilder: (_, _, _) => placeholder,
            ),
          );
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = math.max(
            56.0,
            math.min(
              420.0,
              math.min(
                constraints.maxWidth - 48,
                constraints.maxHeight *
                    (constraints.maxHeight < 550 ? .32 : .48),
              ),
            ),
          );
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(24),
                children: [
                  Align(
                    child: generatedCover == null
                        ? cover(artwork, size)
                        : FutureBuilder<Uint8List?>(
                            future: generatedCover,
                            builder: (_, snapshot) =>
                                cover(artwork ?? snapshot.data, size),
                          ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  Text(mode, textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  Semantics(
                    liveRegion: true,
                    child: Text(state, textAlign: TextAlign.center),
                  ),
                  if (duration > 0 && position >= 0)
                    _SeekBar(
                      position: position,
                      duration: duration,
                      seeking: seeking,
                      onSeek: onSeek,
                    )
                  else if (elapsed >= 0)
                    Text(
                      'Elapsed: ${elapsed ~/ 60}:${(elapsed % 60).toString().padLeft(2, '0')}',
                      textAlign: TextAlign.center,
                    ),
                  if (time != null) Text(time, textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(width: 56),
                      SizedBox.square(
                        dimension: 72,
                        child: IconButton.filled(
                          autofocus: true,
                          onPressed: onToggle,
                          tooltip: paused ? 'Resume' : 'Pause',
                          icon: Icon(
                            paused
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                          ),
                          iconSize: 36,
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: onStop,
                        tooltip: 'Stop',
                        icon: const Icon(Icons.stop_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ExpansionTile(
                    leading: Icon(
                      volume == 0 ? Icons.volume_off : Icons.volume_up,
                    ),
                    title: Text(
                      volume == 0
                          ? 'Volume: Muted (0%)'
                          : 'Volume: ${(volume * 100).round()}%',
                    ),
                    children: [
                      Semantics(
                        label: 'Output volume',
                        child: Slider(
                          value: volume,
                          onChanged: onVolume,
                          semanticFormatterCallback: (v) =>
                              '${(v * 100).round()} percent',
                        ),
                      ),
                    ],
                  ),
                  Center(
                    child: TextButton(
                      onPressed: onNewSession,
                      child: const Text('Stop and set up a new session'),
                    ),
                  ),
                  if (details.isNotEmpty || timerLabel != null) ...[
                    const Divider(),
                    ExpansionTile(
                      title: const Text('Session details'),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final detail in details) Text(detail),
                        if (timerLabel != null) Text(timerLabel!),
                      ],
                    ),
                  ],
                  if (error != null)
                    Semantics(liveRegion: true, child: Text(error!)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

String _clock(double value) {
  final seconds = value.floor();
  final minutes = (seconds ~/ 60) % 60;
  final tail = (seconds % 60).toString().padLeft(2, '0');
  if (seconds < 3600) return '$minutes:$tail';
  return '${seconds ~/ 3600}:${minutes.toString().padLeft(2, '0')}:$tail';
}

class _SeekBar extends StatefulWidget {
  const _SeekBar({
    required this.position,
    required this.duration,
    required this.seeking,
    required this.onSeek,
  });

  final double position, duration;
  final bool seeking;
  final ValueChanged<double>? onSeek;

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  double? _preview;
  bool _dragging = false;

  @override
  void didUpdateWidget(_SeekBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.seeking && !widget.seeking) ||
        (!_dragging &&
            !widget.seeking &&
            oldWidget.position != widget.position &&
            _preview != null)) {
      _preview = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = (_preview ?? widget.position).clamp(0.0, widget.duration);
    final seek = widget.onSeek;
    return Column(
      children: [
        Semantics(
          label: 'Playback position',
          child: Slider(
            value: value,
            max: widget.duration,
            onChangeStart: seek == null ? null : (_) => _dragging = true,
            onChanged: seek == null
                ? null
                : (next) {
                    if (_dragging) setState(() => _preview = next);
                  },
            onChangeEnd: seek == null
                ? null
                : (next) {
                    _dragging = false;
                    setState(() => _preview = null);
                    seek(next);
                  },
            semanticFormatterCallback: (v) =>
                '${_clock(v)} of ${_clock(widget.duration)}',
          ),
        ),
        Row(
          children: [
            Expanded(child: Text(_clock(value))),
            const SizedBox(width: 8),
            Expanded(
              child: Text(_clock(widget.duration), textAlign: TextAlign.end),
            ),
          ],
        ),
        if (widget.seeking)
          Semantics(liveRegion: true, child: const Text('Seeking…')),
      ],
    );
  }
}
