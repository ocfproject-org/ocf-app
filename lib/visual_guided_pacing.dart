// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'portable_store_access.dart';
import 'tv_text_input.dart';

enum GuidedPracticeScene { energyBar, stillwater, cueExample, energyBall, rebal, centers, conversionBox, focusFlight, conversionBox3D }

class GuidedPracticePacing {
  const GuidedPracticePacing({this.seconds = 600, this.loop = true});
  static const minSeconds = 60;
  static const maxSeconds = 3600;
  final int seconds;
  final bool loop;
  GuidedPracticePacing copyWith({int? seconds, bool? loop}) =>
      GuidedPracticePacing(seconds: seconds ?? this.seconds, loop: loop ?? this.loop);
  static GuidedPracticePacing decode(String raw) {
    try {
      final v = jsonDecode(raw);
      if (v is Map<String, dynamic> && v.length == 3 && v['schema'] == 1) {
        final seconds = v['seconds'];
        final loop = v['loop'];
        if (seconds is int && seconds >= minSeconds && seconds <= maxSeconds && loop is bool) {
          return GuidedPracticePacing(seconds: seconds, loop: loop);
        }
      }
    } catch (_) {}
    return const GuidedPracticePacing();
  }

  String encode() => jsonEncode({'schema': 1, 'seconds': seconds, 'loop': loop});
}

/// Separate, bounded per-practice files leave existing appearance/audio settings intact.
class GuidedPracticePacingStore {
  const GuidedPracticePacingStore(this.root, this.scene);
  final Directory root;
  final GuidedPracticeScene scene;
  File get _file => File('${root.path}/labs-paced-${scene.name}-v1.json');

  Future<GuidedPracticePacing> load() async => PortableStoreAccess.read(root, () async {
    if (await FileSystemEntity.type(_file.path, followLinks: false) !=
        FileSystemEntityType.file || await _file.length() > 256) {
      return const GuidedPracticePacing();
    }
    return GuidedPracticePacing.decode(await _file.readAsString());
  });

  Future<void> save(GuidedPracticePacing pacing) => PortableStoreAccess.write(root, () async {
    if (pacing.seconds < GuidedPracticePacing.minSeconds || pacing.seconds > GuidedPracticePacing.maxSeconds) {
      throw ArgumentError.value(pacing.seconds, 'seconds');
    }
    final type = await FileSystemEntity.type(_file.path, followLinks: false);
    if (type != FileSystemEntityType.file && type != FileSystemEntityType.notFound) {
      throw const FileSystemException('Practice pacing destination unavailable');
    }
    final stage = await root.createTemp('.labs-paced-');
    try {
      final file = await File('${stage.path}/settings').writeAsString(pacing.encode(), flush: true);
      await file.rename(_file.path);
    } finally {
      await stage.delete(recursive: true);
    }
  });
}

String pacingCopy(BuildContext context, String en, String es, String pt, String fr, String zh) =>
    switch (Localizations.localeOf(context).languageCode) {
      'es' => es, 'pt' => pt, 'fr' => fr, 'zh' => zh, _ => en,
    };

String practiceClock(double seconds) {
  final s = seconds.floor().clamp(0, 3600);
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

Future<GuidedPracticePacing?> showPracticePacing(BuildContext context, GuidedPracticePacing value, {int minMinutes = 1}) async {
  final controller = TextEditingController(text: (value.seconds / 60).toStringAsFixed(value.seconds % 60 == 0 ? 0 : 2));
  var loop = value.loop;
  try {
    return await showDialog<GuidedPracticePacing>(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, setState) {
        String t(String en, String es, String pt, String fr, String zh) =>
            pacingCopy(context, en, es, pt, fr, zh);
        final minutes = double.tryParse(controller.text.replaceAll(',', '.'));
        final seconds = minutes != null && minutes.isFinite && minutes >= minMinutes && minutes <= 60
            ? (minutes * 60).round() : null;
        return AlertDialog(
          title: Text(t('Practice pacing', 'Ritmo de práctica', 'Ritmo da prática', 'Rythme de pratique', '练习节奏')),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(t('Choose the time for one complete visual cycle. Repeat returns to its beginning; audio is not automatically repeated.',
                'Elige el tiempo de un ciclo visual completo. Repetir vuelve al inicio; el audio no se repite automáticamente.',
                'Escolha o tempo de um ciclo visual completo. Repetir volta ao início; o áudio não se repete automaticamente.',
                'Choisissez la durée d’un cycle visuel complet. La répétition revient au début ; le son ne se répète pas automatiquement.',
                '选择一个完整视觉循环的时长。循环返回开始；音频不会自动重复。')),
            Wrap(spacing: 6, children: [for (final min in [5, 10, 15, 20, 30])
              ChoiceChip(label: Text('$min min'), selected: seconds == min * 60, onSelected: (_) {
                setState(() => controller.text = '$min');
              })]),
            televisionTextField(controller: controller, key: const Key('practice-pacing-minutes'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: t('Custom minutes ($minMinutes–60)', 'Minutos ($minMinutes–60)', 'Minutos ($minMinutes–60)', 'Minutes ($minMinutes–60)', '自定义分钟数（$minMinutes–60）'))),
            SwitchListTile(
              key: const Key('practice-pacing-repeat'),
              title: Text(t('Repeat visual cycle', 'Repetir ciclo visual', 'Repetir ciclo visual', 'Répéter le cycle visuel', '重复视觉循环')),
              value: loop, onChanged: (v) => setState(() => loop = v)),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(MaterialLocalizations.of(context).cancelButtonLabel)),
            FilledButton(key: const Key('practice-pacing-save'), onPressed: seconds == null ? null :
              () => Navigator.pop(context, GuidedPracticePacing(seconds: seconds, loop: loop)),
              child: Text(MaterialLocalizations.of(context).okButtonLabel)),
          ],
        );
      }),
    );
  } finally { controller.dispose(); }
}

class PracticePacingButton extends StatelessWidget {
  const PracticePacingButton({super.key, required this.pacing, required this.onPressed});
  final GuidedPracticePacing pacing;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    key: const Key('practice-pacing'),
    onPressed: onPressed,
    icon: Icon(pacing.loop ? Icons.repeat : Icons.timer_outlined),
    label: Text('${pacingCopy(context, 'Practice pacing', 'Ritmo de práctica', 'Ritmo da prática', 'Rythme de pratique', '练习节奏')} · ${practiceClock(pacing.seconds.toDouble())}'),
  );
}

class PracticePacingIcon extends StatelessWidget {
  const PracticePacingIcon({super.key, required this.pacing, required this.onPressed});
  final GuidedPracticePacing pacing;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => IconButton(
    key: const Key('practice-pacing'),
    tooltip: '${pacingCopy(context, 'Practice pacing', 'Ritmo de práctica', 'Ritmo da prática', 'Rythme de pratique', '练习节奏')} · ${practiceClock(pacing.seconds.toDouble())}',
    onPressed: onPressed,
    icon: Icon(pacing.loop ? Icons.repeat : Icons.timer_outlined),
  );
}

/// Actual elapsed position in one guided cycle; never changes the audio clock.
double visualCyclePosition(double elapsedSeconds, GuidedPracticePacing pace) {
  if (!elapsedSeconds.isFinite || elapsedSeconds <= 0) return 0;
  return pace.loop ? elapsedSeconds % pace.seconds :
      elapsedSeconds.clamp(0, pace.seconds).toDouble();
}
