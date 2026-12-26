// SPDX-License-Identifier: Apache-2.0
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'l10n/strings.dart';
import 'level_slider.dart';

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
    this.timerHelp,
    this.mixControls,
    this.extraControls,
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
  final String? timerLabel, timerHelp;
  final Widget? mixControls, extraControls;

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final reducedMotion =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.reduceMotionOf(context);
    final expansionStyle = reducedMotion ? AnimationStyle.noAnimation : null;
    final state = preparing
        ? copy.preparingPlayback
        : paused
        ? copy.paused
        : copy.playing;
    final time = remaining < 0
        ? null
        : copy.playerRemaining(
            '${remaining ~/ 60}:${(remaining % 60).toString().padLeft(2, '0')}',
          );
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
              semanticLabel: copy.playerCover(title),
              errorBuilder: (_, _, _) => placeholder,
            ),
          );
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Fit the artwork and controls side by side only when the
          // reading column still has room at the current text size.
          final font = MediaQuery.textScalerOf(context).scale(16);
          final wide =
              constraints.maxWidth >= 720 + (font - 16).clamp(0, 48) * 5;
          final size = math.max(
            56.0,
            math.min(
              420.0,
              math.min(
                wide
                    ? (constraints.maxWidth - 72) * .32
                    : constraints.maxWidth - 48,
                constraints.maxHeight *
                    (wide
                        ? .72
                        : constraints.maxHeight < 550
                        ? .32
                        : .48),
              ),
            ),
          );
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: wide ? 1040 : 560),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(24),
                children: [
                  Flex(
                    direction: wide ? Axis.horizontal : Axis.vertical,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Flexible(
                        flex: wide ? 4 : 0,
                        child: Align(
                          child: generatedCover == null
                              ? cover(artwork, size)
                              : FutureBuilder<Uint8List?>(
                                  future: generatedCover,
                                  builder: (_, snapshot) =>
                                      cover(artwork ?? snapshot.data, size),
                                ),
                        ),
                      ),
                      SizedBox(width: wide ? 24 : 0, height: wide ? 0 : 20),
                      Flexible(
                        flex: wide ? 6 : 0,
                        fit: FlexFit.tight,
                        child: Column(
                          children: [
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
                                copy.playerElapsed(
                                  '${elapsed ~/ 60}:${(elapsed % 60).toString().padLeft(2, '0')}',
                                ),
                                textAlign: TextAlign.center,
                              ),
                            if (time != null)
                              Text(
                                time,
                                semanticsLabel: copy.playerTimer(time),
                                textAlign: TextAlign.center,
                              ),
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
                                    tooltip: paused
                                        ? copy.playerResume
                                        : copy.clipPause,
                                    icon: Icon(
                                      paused
                                          ? Icons.play_arrow_rounded
                                          : Icons.pause_rounded,
                                      semanticLabel: paused
                                          ? copy.playerResume
                                          : copy.clipPause,
                                    ),
                                    iconSize: 36,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  onPressed: onStop,
                                  tooltip: copy.stop,
                                  icon: Icon(
                                    Icons.stop_rounded,
                                    semanticLabel: copy.stop,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Semantics(
                              container: true,
                              explicitChildNodes: true,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  ExcludeSemantics(
                                    child: Tooltip(
                                      message: copy.playerVolumeHelp,
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(copy.playerVolume),
                                          ),
                                          Text(levelDisplay(volume)),
                                        ],
                                      ),
                                    ),
                                  ),
                                  LevelSlider(
                                    label: copy.playerVolume,
                                    semanticPercent: copy.playerPercentSpoken,
                                    value: volume,
                                    onChanged: onVolume,
                                  ),
                                ],
                              ),
                            ),
                            if (mixControls != null) mixControls!,
                            if (extraControls != null) extraControls!,
                            Center(
                              child: TextButton(
                                onPressed: onNewSession,
                                child: Text(copy.playerRestart),
                              ),
                            ),
                            if (details.isNotEmpty ||
                                timerLabel != null ||
                                time != null) ...[
                              const Divider(),
                              ExpansionTile(
                                expansionAnimationStyle: expansionStyle,
                                title: Text(copy.playerDetails),
                                childrenPadding: const EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  16,
                                ),
                                expandedCrossAxisAlignment:
                                    CrossAxisAlignment.stretch,
                                children: [
                                  for (final detail in details) Text(detail),
                                  if (timerLabel != null) Text(timerLabel!),
                                  if (time != null)
                                    Text(timerHelp ?? copy.playerTimerHelp),
                                ],
                              ),
                            ],
                            if (error != null)
                              Semantics(liveRegion: true, child: Text(error!)),
                          ],
                        ),
                      ),
                    ],
                  ),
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

String _spokenTime(AppLocalizations copy, double value) {
  final total = value.floor();
  final hours = total ~/ 3600;
  final minutes = (total ~/ 60) % 60;
  final seconds = total % 60;
  return [
    if (hours != 0) copy.playerHours(hours),
    if (minutes != 0) copy.playerMinutes(minutes),
    if (seconds != 0 || total == 0) copy.playerSeconds(seconds),
  ].join(' ');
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
    if (widget.seeking && !oldWidget.seeking) {
      _dragging = false;
      _preview = null;
    }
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
    final copy = ocfStrings(context);
    final value = (_preview ?? widget.position).clamp(0.0, widget.duration);
    final seek = widget.onSeek;
    return Column(
      children: [
        MergeSemantics(
          child: Semantics(
            label: copy.playerPosition,
            // A transient native seek must not remove this control from
            // keyboard focus. Block additional requests until it settles.
            child: IgnorePointer(
              ignoring: widget.seeking,
              child: Slider(
                value: value,
                max: widget.duration,
                onChangeStart: seek == null
                    ? null
                    : (_) => _dragging = !widget.seeking,
                onChanged: seek == null
                    ? null
                    : (next) {
                        if (_dragging && !widget.seeking) {
                          setState(() => _preview = next);
                        }
                      },
                onChangeEnd: seek == null
                    ? null
                    : (next) {
                        if (!_dragging || widget.seeking) return;
                        _dragging = false;
                        setState(() => _preview = null);
                        seek(next);
                      },
                semanticFormatterCallback: (v) => copy.playerPositionValue(
                  _clock(v),
                  _clock(widget.duration),
                ),
              ),
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                label: copy.playerElapsedTime(_spokenTime(copy, value)),
                child: ExcludeSemantics(child: Text(_clock(value))),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                container: true,
                label: copy.playerTotalTime(_spokenTime(copy, widget.duration)),
                child: ExcludeSemantics(
                  child: Text(
                    _clock(widget.duration),
                    textAlign: TextAlign.end,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (widget.seeking)
          Semantics(liveRegion: true, child: Text(copy.playerSeeking)),
      ],
    );
  }
}
