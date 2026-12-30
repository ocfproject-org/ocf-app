// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

/// One route-owned native seek at a time. The newest committed target wins;
/// a busy native worker is backpressure, not a playback failure.
class VisualAudioSeekQueue {
  double? _desired;
  bool _submitted = false;

  void request(double seconds) => _desired = seconds;

  /// Returns true only for an actual rejected/failed request. A native seek
  /// can fail asynchronously without changing the audio transport state.
  bool poll(int status, bool Function(double) submit) {
    if (status == 1) return false; // OCF_SEEK_PENDING
    if (_submitted) {
      _submitted = false;
      if (status == 2) {
        // OCF_SEEK_FAILED
        _desired = null;
        return true;
      }
    }
    final desired = _desired;
    if (desired == null) return false;
    try {
      if (submit(desired)) {
        _desired = null;
        _submitted = true;
      }
      return false;
    } catch (_) {
      _desired = null;
      return true;
    }
  }

  /// Call before a new audio session, on stop and on route disposal, so no
  /// queued target can be applied to a replacement session.
  void reset() {
    _desired = null;
    _submitted = false;
  }
}

/// Preserve drag preview without publishing it as a real native position.
/// Keyboard/remote/accessibility callbacks without a drag still commit.
class VisualAudioPositionSlider extends StatefulWidget {
  const VisualAudioPositionSlider({
    super.key,
    this.sliderKey,
    this.focusNode,
    required this.position,
    required this.duration,
    required this.onSeek,
    this.showLabel = true,
  });
  final Key? sliderKey;
  final FocusNode? focusNode;
  final double position, duration;
  final ValueChanged<double> onSeek;
  final bool showLabel;

  @override
  State<VisualAudioPositionSlider> createState() =>
      _VisualAudioPositionSliderState();
}

class _VisualAudioPositionSliderState extends State<VisualAudioPositionSlider> {
  double? _preview;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final value = (_preview ?? widget.position).clamp(0.0, widget.duration);
    return Slider(
      key: widget.sliderKey,
      focusNode: widget.focusNode,
      value: value,
      max: widget.duration,
      label: widget.showLabel ? '${value.toStringAsFixed(1)} s' : null,
      onChangeStart: (value) => setState(() {
        _dragging = true;
        _preview = value;
      }),
      onChanged: (value) {
        if (_dragging) {
          setState(() => _preview = value);
        } else {
          widget.onSeek(value);
        }
      },
      onChangeEnd: (value) {
        if (!_dragging) return;
        setState(() {
          _dragging = false;
          _preview = null;
        });
        widget.onSeek(value);
      },
    );
  }
}
