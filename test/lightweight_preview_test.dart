// SPDX-License-Identifier: Apache-2.0
// Optional review contact sheet and accelerated walkthrough.
// Emits a preview only with OCF_LIGHT_PREVIEW pointing at an empty directory.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/energy_ball_cycle.dart';
import 'package:ocf_preview/energy_bar_labs.dart';
import 'package:ocf_preview/light_box_labs.dart';
import 'package:ocf_preview/lightweight_art.dart';
import 'package:ocf_preview/paths_model.dart';
import 'package:ocf_preview/paths_surface.dart';
import 'package:ocf_preview/visual_energy_scene.dart';
import 'package:ocf_preview/visual_energy_scene_settings.dart';
import 'package:ocf_preview/visual_practice_modules.dart';

const _ink = Color(0xff060d1d);
const _paper = Color(0xffe8eeff);
const _aqua = Color(0xff8ddfd1);
const _names = [
  'Seven chakra centers',
  'REBAL',
  'Energy Ball',
  'Energy Conversion Box',
  'Standing',
  'Lying down',
  'Energy Bar Tool',
  'Focus 15 to 21',
  'Combined fields',
];
const _centers = [
  'Root',
  'Sacral',
  'Solar plexus',
  'Heart',
  'Throat',
  'Third eye',
  'Crown',
];

void _type(
  Canvas c,
  String text,
  double x,
  double y,
  double size, {
  Color color = _paper,
  double tracking = 0,
  bool centered = false,
}) {
  final type = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: 'Roboto',
        letterSpacing: tracking,
        fontSize: size,
        color: color,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  type.paint(c, Offset(x - (centered ? type.width / 2 : 0), y));
  type.dispose();
}

void _practice(Canvas c, Size size, int item, double time) {
  final progress = (time / 14).clamp(0.0, 1.0);
  if (item == 2) {
    final sample = EnergyBallCycle.atFraction(progress);
    practiceSphere(
      c,
      size,
      hue: const Color(0xffffce75),
      expansion: sample.expansion,
      turn: time / 20,
      density: .5,
      fullRadius: .395,
      withdrawn: sample.phase == EnergyBallPhase.withdrawn,
      transparent: false,
      visible: true,
    );
  } else if (item == 3) {
    final (stage, t) = switch (time) {
      < 1.0 => (BoxStage.ready, 0.0),
      < 4.0 => (BoxStage.opened, (time - 1) / 3),
      < 8.5 => (BoxStage.placed, ((time - 4) / 4.5).clamp(0.0, 1.0)),
      < 11.5 => (BoxStage.closed, (time - 8.5) / 3),
      _ => (BoxStage.away, ((time - 11.5) / 2.5).clamp(0.0, 1.0)),
    };
    LightweightBoxPainter(
      const BoxChoices(),
      stage,
      AlwaysStoppedAnimation(t),
    ).paint(c, size);
  } else if (item == 6) {
    LightweightBarPainter(
      lesson: EnergyBarLesson(),
      seconds: 34,
    ).paint(c, size);
  } else if (item == 7) {
    final clock = LightBoxClock();
    clock.seek(4.5 * clock.pacing.seconds / 7);
    LightweightFlightPainter(clock: clock, reduced: false).paint(c, size);
  } else {
    final pose = switch (item) {
      4 => HumanoidPose.standing,
      5 => HumanoidPose.supine,
      _ => HumanoidPose.seated,
    };
    final active = (time ~/ 2).clamp(0, 6);
    paintPracticeScene(
      c,
      size,
      settings: EnergySceneSettings(quality: SceneQuality.simple, pose: pose),
      phase: time / 12,
      field: item == 1 || item == 8,
      fieldColor: item == 8 ? const Color(0xffc7a6ff) : _aqua,
      clockwise: false,
      extent: 1,
      vortices: item == 1
          ? const []
          : [
              for (int i = 0; i < 7; i++)
                EnergyVortex(
                  index: i,
                  color: chakraSpectrum[i],
                  label: _centers[i],
                  active: i == active,
                ),
            ],
    );
  }
}

Future<Uint8List> _render(double t, {bool movie = false}) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  final width = movie ? 960 : 1440, height = movie ? 1144 : 2240;
  c.drawColor(_ink, BlendMode.src);
  final columns = movie ? 2 : 3;
  const edge = 450.0;
  _type(c, 'OCF   /   LABS', 22, 27, 23, color: _aqua, tracking: 3);
  _type(
    c,
    movie ? 'Lightweight practices' : 'Lightweight visual practices',
    movie ? 291 : 304,
    16,
    38,
  );
  for (var i = 0; i < columns * columns; i++) {
    final x = 15.0 + i % columns * 480, y = 88.0 + i ~/ columns * 522;
    c.save();
    c.translate(x, y);
    c.clipRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, edge, edge),
        const Radius.circular(18),
      ),
    );
    _practice(c, const Size.square(edge), i, t);
    c.restore();
    _type(c, _names[i], x + edge / 2, y + 461, 25, centered: true);
  }
  if (!movie) {
    const labels = [
      'Ocean surf',
      'Beach',
      'Forest',
      'Meadow',
      'Cave',
      'Passage',
      'Waterfall',
      'Aurora',
    ];
    for (final scene in PathsScene.values) {
      final i = scene.index;
      final x = 15.0 + i % 4 * 360, y = 1652.0 + i ~/ 4 * 294;
      c.save();
      c.translate(x, y);
      c.clipRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(0, 0, 330, 234),
          const Radius.circular(16),
        ),
      );
      PathsLandscapePainter(
        scene,
        null,
        scene == PathsScene.falls,
      ).paint(c, const Size(330, 234));
      c.restore();
      _type(c, labels[i], x + 165, y + 240, 22, centered: true);
    }
  }
  final picture = rec.endRecording();
  final image = await picture.toImage(width, height);
  try {
    final data = await image.toByteData(
      format: movie ? ui.ImageByteFormat.rawRgba : ui.ImageByteFormat.png,
    );
    return data!.buffer.asUint8List();
  } finally {
    picture.dispose();
    image.dispose();
  }
}

void main() {
  testWidgets(
    'optional sheet and silent film from the same lightweight painters',
    (tester) async {
      final output = Platform.environment['OCF_LIGHT_PREVIEW'];
      if (output == null) return;
      await tester.runAsync(() async {
        final folder = Directory(output);
        expect(await folder.list().isEmpty, isTrue);
        final font = File(
          Platform.environment['OCF_LIGHT_FONT'] ??
              '/usr/share/fonts/truetype/open-sans/OpenSans-Semibold.ttf',
        );
        final family = FontLoader('Roboto')
          ..addFont(
            Future.value(ByteData.sublistView(await font.readAsBytes())),
          );
        await family.load();
        for (final pose in HumanoidPose.values) {
          final plate = PracticePlate.watch(pose);
          await plate.load();
          expect(plate.ready, isTrue);
        }
        await File('$output/practices.png').writeAsBytes(await _render(6.6));
        if (Platform.environment['OCF_LIGHT_VIDEO'] != '1') return;
        final writer = await Process.start('ffmpeg', [
          '-nostdin',
          '-v',
          'error',
          '-f',
          'rawvideo',
          '-pix_fmt',
          'rgba',
          '-s:v',
          '960x1144',
          '-r',
          '24',
          '-i',
          'pipe:0',
          '-an',
          '-c:v',
          'libx264',
          '-preset',
          'veryfast',
          '-crf',
          '16',
          '-pix_fmt',
          'yuv420p',
          '-movflags',
          '+faststart',
          '-n',
          '$output/practices.mp4',
        ]);
        final errors = writer.stderr
            .transform(const SystemEncoding().decoder)
            .join();
        final messages = writer.stdout.drain<void>();
        try {
          for (var i = 0; i < 14 * 24; i++) {
            writer.stdin.add(await _render(i / 24, movie: true));
            await writer.stdin.flush();
          }
        } finally {
          await writer.stdin.close();
        }
        await messages;
        expect(await writer.exitCode, 0, reason: await errors);
      });
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );
}
