// SPDX-License-Identifier: Apache-2.0
import 'l10n/app_localizations.dart';
import 'l10n/app_localizations_en.dart';
import 'l10n/strings.dart';

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

typedef ClipViewport = ({double low, double high});

ClipViewport clipViewportForGesture({
  required double duration,
  required ClipViewport original,
  required double initialFraction,
  required double focalFraction,
  required double scale,
}) {
  final originalSpan = original.high - original.low;
  final span = (originalSpan / scale).clamp(math.min(.25, duration), duration);
  final anchor = original.low + originalSpan * initialFraction;
  final low = (anchor - span * focalFraction).clamp(0.0, duration - span);
  return (low: low, high: low + span);
}

class ClipGraph extends StatefulWidget {
  const ClipGraph({
    super.key,
    required this.low,
    this.height = 208,
    required this.high,
    required this.start,
    required this.end,
    required this.playhead,
    required this.columns,
    required this.bands,
    required this.values,
    required this.onPlay,
    required this.onStart,
    required this.onEnd,
    this.duration,
    this.onViewportChanged,
    this.onViewportEnd,
    this.valueLow,
    this.valueHigh,
  });
  final double low, high, start, end, playhead, height;
  final int columns, bands;
  final Float32List? values;
  final ValueChanged<double>? onPlay, onStart, onEnd;
  final double? duration, valueLow, valueHigh;
  final ValueChanged<ClipViewport>? onViewportChanged;
  final VoidCallback? onViewportEnd;

  @override
  State<ClipGraph> createState() => _ClipGraphState();
}

class _ClipGraphState extends State<ClipGraph> {
  AppLocalizations _s = AppLocalizationsEn();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _s = ocfStrings(context);
  }

  ClipViewport? _original;
  double _initialFraction = 0, _scaleAtRebase = 1;
  int _pointerCount = 0;

  void _startViewport(ScaleStartDetails details, double width) {
    _original = (low: widget.low, high: widget.high);
    _initialFraction = details.localFocalPoint.dx / width;
    _pointerCount = details.pointerCount;
    _scaleAtRebase = 1;
  }

  void _updateViewport(ScaleUpdateDetails details, double width) {
    final original = _original;
    final duration = widget.duration;
    if (original == null || duration == null || details.scale <= 0) return;
    final focalFraction = details.localFocalPoint.dx / width;
    // Adding or lifting a finger moves the centroid. Re-anchor rather than
    // interpreting that change as a jump in the viewed time.
    if (_pointerCount != details.pointerCount) {
      _pointerCount = details.pointerCount;
      _original = (low: widget.low, high: widget.high);
      _initialFraction = focalFraction;
      _scaleAtRebase = details.scale;
      return;
    }
    widget.onViewportChanged?.call(
      clipViewportForGesture(
        duration: duration,
        original: original,
        initialFraction: _initialFraction,
        focalFraction: focalFraction,
        scale: details.scale / _scaleAtRebase,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final low = widget.low, high = widget.high;
    final onPlay = widget.onPlay;
    final canMove = widget.duration != null && widget.onViewportChanged != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final span = high - low;
        double x(double seconds) => (seconds - low) / span * width;
        return SizedBox(
          height: widget.height,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onScaleStart: canMove
                      ? (d) => _startViewport(d, width)
                      : null,
                  onScaleUpdate: canMove
                      ? (d) => _updateViewport(d, width)
                      : null,
                  onScaleEnd: canMove
                      ? (_) {
                          _original = null;
                          widget.onViewportEnd?.call();
                        }
                      : null,
                  onTapUp: onPlay == null
                      ? null
                      : (point) {
                          onPlay(
                            (low + point.localPosition.dx / width * span).clamp(
                              low,
                              high,
                            ),
                          );
                        },
                  child: CustomPaint(
                    painter: _Chart(
                      low,
                      high,
                      widget.start,
                      widget.end,
                      widget.playhead,
                      widget.columns,
                      widget.bands,
                      widget.values,
                      colors,
                      widget.valueLow ?? low,
                      widget.valueHigh ?? high,
                    ),
                  ),
                ),
              ),
              for (final (value, change, isStart) in [
                (widget.start, widget.onStart, true),
                (widget.end, widget.onEnd, false),
              ])
                if (value >= low && value <= high)
                  Positioned(
                    left: (x(value) - 24).clamp(
                      0.0,
                      width > 48 ? width - 48 : 0,
                    ),
                    top: isStart ? 0 : null,
                    bottom: isStart ? null : 0,
                    width: 48,
                    height: 48,
                    child: Tooltip(
                      message: isStart
                          ? _s.trimGraphDragStart
                          : _s.trimGraphDragEnd,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        excludeFromSemantics: true,
                        onHorizontalDragUpdate: change == null
                            ? null
                            : (d) {
                                final box =
                                    context.findRenderObject() as RenderBox;
                                final dx = box
                                    .globalToLocal(d.globalPosition)
                                    .dx;
                                change(
                                  (low + dx / width * span).clamp(low, high),
                                );
                              },
                        child: Align(
                          alignment: isStart
                              ? Alignment.topCenter
                              : Alignment.bottomCenter,
                          child: Icon(
                            isStart ? Icons.arrow_right : Icons.arrow_left,
                            color: colors.primary,
                            size: 30,
                          ),
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}

class _Chart extends CustomPainter {
  _Chart(
    this.low,
    this.high,
    this.start,
    this.end,
    this.playhead,
    this.columns,
    this.bands,
    this.values,
    this.colors,
    this.valueLow,
    this.valueHigh,
  );
  final double low, high, start, end, playhead, valueLow, valueHigh;
  final int columns, bands;
  final Float32List? values;
  final ColorScheme colors;

  static final _palette = [
    for (var i = 0; i <= 128; i++)
      Color.lerp(const Color(0xff101627), const Color(0xffffc45c), i / 128)!,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);
    canvas.drawRect(rect, paint..color = colors.surfaceContainerHighest);
    final width = size.width * (valueHigh - valueLow) / (high - low);
    final dx = width / columns;
    final first = ((low - valueLow) / (valueHigh - valueLow) * columns)
        .floor()
        .clamp(0, columns);
    final last = ((high - valueLow) / (valueHigh - valueLow) * columns)
        .ceil()
        .clamp(0, columns);
    canvas.save();
    canvas.translate((valueLow - low) / (high - low) * size.width, 0);
    final data = values;
    if (bands > 0 && data != null) {
      final dy = size.height / bands;
      for (var x = first; x < last; x++) {
        for (var b = 0; b < bands; b++) {
          paint.color =
              _palette[(data[x * bands + b] * 128).round().clamp(0, 128)];
          canvas.drawRect(
            Rect.fromLTWH(x * dx, (bands - b - 1) * dy, dx + .25, dy + .25),
            paint,
          );
        }
      }
    } else if (data != null) {
      paint.color = colors.onSurfaceVariant;
      paint.strokeWidth = dx.clamp(1, 4);
      for (var col = first; col < last; col++) {
        for (var ch = 0; ch < 2; ch++) {
          final middle = size.height * (ch * .5 + .25);
          final peak = data[col * 2 + ch] * size.height * .23;
          final x = (col + .5) * dx;
          canvas.drawLine(
            Offset(x, middle - peak),
            Offset(x, middle + peak),
            paint,
          );
        }
      }
    }
    canvas.restore();
    double horizontal(double t) => (t - low) / (high - low) * size.width;
    final x1 = horizontal(start), x2 = horizontal(end);
    canvas.drawRect(
      Rect.fromLTRB(x1, 0, x2, size.height),
      paint..color = colors.primary.withValues(alpha: .19),
    );
    paint.color = colors.primary;
    paint.strokeWidth = 2;
    canvas.drawLine(Offset(x1, 0), Offset(x1, size.height), paint);
    canvas.drawLine(Offset(x2, 0), Offset(x2, size.height), paint);
    final x3 = horizontal(playhead);
    paint.color = colors.error;
    canvas.drawLine(Offset(x3, 0), Offset(x3, size.height), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _Chart old) =>
      old.low != low ||
      old.high != high ||
      old.start != start ||
      old.end != end ||
      old.playhead != playhead ||
      old.bands != bands ||
      old.columns != columns ||
      old.valueLow != valueLow ||
      old.valueHigh != valueHigh ||
      old.values != values ||
      old.colors != colors;
}
