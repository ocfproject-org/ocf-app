// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

/// The native renderer keeps its texture and GPU ownership. This screen sets
/// its presentation policy; it never starts, pauses, or changes the audio.
typedef LabsVisualState = ({bool animate, bool keepScreenOn});

class LabsProjectMViewer extends StatefulWidget {
  const LabsProjectMViewer({
    super.key,
    required this.texture,
    required this.audioPlaying,
    required this.onStateChanged,
    required this.exitLabel,
    required this.pauseLabel,
    required this.resumeLabel,
    required this.reducedMotionLabel,
  });

  final Widget texture;
  final ValueListenable<bool> audioPlaying;
  final ValueChanged<LabsVisualState> onStateChanged;
  final String exitLabel, pauseLabel, resumeLabel, reducedMotionLabel;

  @override
  State<LabsProjectMViewer> createState() => _LabsProjectMViewerState();
}

class _LabsProjectMViewerState extends State<LabsProjectMViewer>
    with WidgetsBindingObserver {
  bool _foreground = true;
  bool _reduced = false;
  bool _held = false;
  LabsVisualState? _sent;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
    widget.audioPlaying.addListener(_sync);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.reduceMotionOf(context);
    _sync();
  }

  @override
  void didUpdateWidget(covariant LabsProjectMViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audioPlaying != widget.audioPlaying) {
      oldWidget.audioPlaying.removeListener(_sync);
      widget.audioPlaying.addListener(_sync);
    }
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  void _sync() {
    final playing = _foreground && widget.audioPlaying.value;
    final next = (
      animate: playing && !_reduced && !_held,
      keepScreenOn: playing,
    );
    if (_sent == next) return;
    _sent = next;
    widget.onStateChanged(next);
  }

  @override
  void dispose() {
    widget.audioPlaying.removeListener(_sync);
    WidgetsBinding.instance.removeObserver(this);
    if (_sent != (animate: false, keepScreenOn: false)) {
      widget.onStateChanged((animate: false, keepScreenOn: false));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff0e1320),
    body: Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(child: widget.texture),
        SafeArea(
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  IconButton.filledTonal(
                    tooltip: widget.exitLabel,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.fullscreen_exit),
                  ),
                  if (_reduced)
                    Chip(label: Text(widget.reducedMotionLabel))
                  else
                    IconButton.filledTonal(
                      tooltip: _held ? widget.resumeLabel : widget.pauseLabel,
                      onPressed: () {
                        setState(() => _held = !_held);
                        _sync();
                      },
                      icon: Icon(_held ? Icons.play_arrow : Icons.pause),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
