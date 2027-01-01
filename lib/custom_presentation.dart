// SPDX-License-Identifier: Apache-2.0
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'l10n/app_localizations.dart';
import 'l10n/playback_copy.dart';
import 'media.dart';
import 'mix.dart';
import 'session_artwork.dart';
import 'timeline.dart';

typedef _LayerLabel = String Function(PlaybackCopy?);

class CustomPresentation {
  CustomPresentation._(
    this.title,
    this._layerLabels,
    this.timerSeconds, {
    this.isTimeline = false,
  });

  final String title;
  final List<_LayerLabel> _layerLabels;
  List<String> get layers => layersFor(null);
  List<String> layersFor(AppLocalizations? copy) {
    final words = copy == null ? null : PlaybackCopy(copy);
    return List.unmodifiable(_layerLabels.map((label) => label(words)));
  }

  final int timerSeconds;
  final bool isTimeline;

  factory CustomPresentation.fromMix(
    String title,
    MixDraft mix,
    List<LocalAudio?> resolved,
    int timerSeconds,
  ) {
    const labels = ['Background', 'Tone track', 'Voice'];
    _LayerLabel description(
      int lane,
      String label,
      String Function(PlaybackCopy?) source,
    ) {
      final quiet = mix.gain(lane) == 0;
      final repeat = lane < 3 && mix.repeats[lane];
      return (copy) =>
          '${copy?.mixLayer(label) ?? label}: ${source(copy)}'
          '${quiet ? (copy?.mutedSuffix ?? ' (muted)') : ''}'
          '${repeat ? (copy?.repeatSuffix ?? ' · loops') : ''}';
    }

    return CustomPresentation._(
      title,
      List.unmodifiable([
        for (var i = 0; i < labels.length; i++)
          if (resolved[i] case final audio?)
            description(i, labels[i], (_) => audio.title),
        if (RealtimeFocusAudio.available[mix.liveBackground] case final live?)
          description(3, 'Ambience', (_) => live.title),
        if (mix.noise case final noise?)
          description(
            3,
            noise.isNatural ? 'Ambience' : 'Noise',
            (copy) =>
                copy?.noiseSource(noise.name) ??
                (noise.name == 'sweepingPink'
                    ? 'Slow stereo-sweeping pink noise'
                    : noise.isFieldRecording
                    ? switch (noise.name) {
                        'rainFieldV1' => 'Rain (field recording, stereo)',
                        'oceanFieldV1' => 'Ocean (field recording, stereo)',
                        'seaFieldV1' => 'Sea (field recording, mono)',
                        _ => noise.name,
                      }
                    : noise.isNatural
                    ? noise.name
                    : '${noise.name} noise'),
          ),
      ]),
      timerSeconds,
    );
  }

  factory CustomPresentation.fromTimeline(
    SessionTimeline timeline,
    List<int> frames,
  ) => CustomPresentation._(
    timeline.title,
    List.unmodifiable([
      for (final (i, block) in timeline.blocks.indexed)
        (PlaybackCopy? copy) =>
            '${i + 1}. ${block.title} · ${frames[i] ~/ timelineRate}s'
            '${block.focusLevel == null ? '' : ' · Focus ${block.focusLevel}'}'
            '${(block.sweepToNext || block.userSweepDirection != null) ? ' · ${copy?.stereoSweep ?? 'Stereo sweep out'}' : ''}',
    ]),
    (timeline.limitFrames / timelineRate).ceil(),
    isTimeline: true,
  );

  String get coverSubtitle =>
      '${_layerLabels.length} ${isTimeline ? 'building block' : 'audio layer'}${_layerLabels.length == 1 ? '' : 's'}';

  String? get timerLabel {
    if (timerSeconds <= 0) return null;
    final minutes = timerSeconds ~/ 60;
    final seconds = (timerSeconds % 60).toString().padLeft(2, '0');
    return '${isTimeline ? 'Overall time limit' : 'Sleep timer'}: $minutes:$seconds';
  }

  /// Render locally; the resulting image can also be embedded in an export.
  Future<Uint8List?> makeCover({AppLocalizations? copy}) async {
    final words = copy == null ? null : PlaybackCopy(copy);
    const size = 512.0;
    const purple = ui.Color(0xffc1adff);
    const mint = ui.Color(0xff51d6e9);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final rect = ui.Rect.fromLTWH(0, 0, size, size);
    canvas.drawRect(
      rect,
      ui.Paint()
        ..shader = ui.Gradient.linear(
          ui.Offset.zero,
          const ui.Offset(size, size),
          const [ui.Color(0xff142955), ui.Color(0xff211838)],
        ),
    );
    for (var i = 0; i < 4; i++) {
      final lane = i;
      if (lane >= _layerLabels.length) break;
      final y = 112.0 + (lane * 30);
      final path = ui.Path()
        ..moveTo(46, y)
        ..cubicTo(159, y - 80, 350, y + 58, 467, y - 12);
      canvas.drawPath(
        path,
        ui.Paint()
          ..color = lane.isEven ? mint : purple
          ..strokeWidth = 3.5
          ..style = ui.PaintingStyle.stroke,
      );
    }

    void text(
      String value,
      double y,
      double fontSize,
      ui.Color color,
      int lines,
    ) {
      final para =
          (ui.ParagraphBuilder(
                  ui.ParagraphStyle(
                    maxLines: lines,
                    ellipsis: '…',
                    fontSize: fontSize,
                    fontWeight: ui.FontWeight.w600,
                  ),
                )
                ..pushStyle(ui.TextStyle(color: color))
                ..addText(value))
              .build()
            ..layout(const ui.ParagraphConstraints(width: 424));
      canvas.drawParagraph(para, ui.Offset(44, y));
    }

    text(words?.coverHeading ?? 'OCF  /  CUSTOM SESSION', 48, 21, mint, 1);
    text(title, 263, 50, const ui.Color(0xfff4f7ff), 2);
    text(
      words?.coverCount(isTimeline, _layerLabels.length) ?? coverSubtitle,
      426,
      23,
      purple,
      1,
    );
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(size.toInt(), size.toInt());
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data == null ? null : portablePngFromEncodedPixels(data);
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }
}
