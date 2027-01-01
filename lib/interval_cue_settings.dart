// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'audio_source_roles.dart';
import 'audio_source_chooser.dart';
import 'l10n/strings.dart';
import 'l10n/library_copy.dart';
import 'library_action_issue.dart';
import 'media.dart';
import 'timeline.dart';

/// The same optional editor is used by ordinary blocks, linked placements,
/// journey holds and Quick Play. No timer or playback is started by editing.
class IntervalCueSettings extends StatefulWidget {
  const IntervalCueSettings({
    super.key,
    required this.value,
    required this.media,
    required this.onChanged,
    this.onImport,
    this.acceptedTakeKeys = const {},
    this.enabled = true,
  });
  final IntervalFocusCue? value;
  final Iterable<LocalAudio> media;
  final ValueChanged<IntervalFocusCue?> onChanged;
  final Future<LocalAudio?> Function()? onImport;
  final Set<String> acceptedTakeKeys;
  final bool enabled;
  @override
  State<IntervalCueSettings> createState() => _IntervalCueSettingsState();
}

class IntervalCueWords {
  IntervalCueWords(BuildContext context)
    : locale = ocfStrings(context).localeName.replaceAll('_', '-') == 'zh-Hans'
        ? 'zh-Hans'
        : ocfStrings(context).localeName.split('_').first.split('-').first;
  final String locale;
  String get title => _t(
    'Interval reminder',
    'Recordatorio periódico',
    'Lembrete periódico',
    'Rappel périodique', "间隔提醒",
  );
  String get help => _t(
    'Optional gentle sound after each interval of actual playback. Pausing stops the clock; seeking does not replay missed reminders. The last cue stays within the bed block.',
    'Sonido suave opcional tras cada intervalo de reproducción real. La pausa detiene el reloj; cambiar de posición no repite recordatorios omitidos. El último sonido queda dentro del bloque.',
    'Som suave opcional após cada intervalo de reprodução real. A pausa para o relógio; mudar de posição não repete lembretes perdidos. O último som fica dentro do bloco.',
    'Son doux facultatif après chaque intervalle de lecture réelle. La pause arrête le compteur ; un déplacement ne rejoue pas les rappels manqués. Le dernier son reste dans le bloc.', "每隔一段实际播放时间发出可选的柔和声音。暂停会停止计时；跳转不会补播错过的提醒。最后一次提示保留在带声底的区块内。",
  );
  String get sound => _t(
    'Reminder sound',
    'Sonido del recordatorio',
    'Som do lembrete',
    'Son du rappel', "提醒声音",
  );
  String get minutes => _t(
    'Interval (minutes)',
    'Intervalo (minutos)',
    'Intervalo (minutos)',
    'Intervalle (minutes)', "间隔（分钟）",
  );
  String get volume => _t(
    'Reminder level',
    'Nivel del recordatorio',
    'Nível do lembrete',
    'Niveau du rappel', "提醒音量",
  );
  String get gong => _t('Gong', 'Gong', 'Gongo', 'Gong', "锣声");
  String get chime => _t('Chime', 'Campanilla', 'Sino', 'Carillon', "风铃音");
  String get file => _t(
    'Choose short audio file (add to Library)',
    'Elegir archivo breve (añadir a la Biblioteca)',
    'Escolher áudio curto (adicionar à Biblioteca)',
    'Choisir un fichier court (ajouter à la bibliothèque)', "选择简短音频文件（添加到媒体库）",
  );
  String get missing => _t(
    'Restore selected reminder sound',
    'Restaura el sonido del recordatorio',
    'Restaure o som do lembrete',
    'Restaurer le son sélectionné', "恢复选定的提醒声音",
  );
  String get short => _t(
    'Choose a sound no longer than 8 seconds. Choose file adds audio to Library.',
    'Elige un sonido de hasta 8 segundos. Elegir archivo añade audio a la Biblioteca.',
    'Escolha um som de até 8 segundos. Escolher arquivo adiciona o áudio à Biblioteca.',
    'Choisissez un son de 8 secondes maximum. Choisir un fichier ajoute le son à la bibliothèque.', "请选择不超过 8 秒的声音。选择文件会将音频添加到媒体库。",
  );
  String get failed => _t(
    'Could not open reminder sound.',
    'No se pudo abrir el sonido.',
    'Não foi possível abrir o som.',
    'Impossible d’ouvrir le son.', "无法打开提醒声音。",
  );
  String get removeBedConflict => _t(
    'Turn off the reminder overrides on occurrences of this block before removing its sound bed.',
    'Desactiva los recordatorios personalizados de las apariciones de este bloque antes de quitar su base sonora.',
    'Desative os lembretes personalizados das ocorrências deste bloco antes de remover sua base sonora.',
    'Désactivez les rappels personnalisés des occurrences de ce bloc avant de retirer son fond sonore.', "移除此区块的声底前，请先关闭其各实例中的提醒覆盖设置。",
  );
  String get override => _t(
    'Override reminder for this occurrence',
    'Personalizar recordatorio de esta aparición',
    'Personalizar lembrete desta ocorrência',
    'Personnaliser le rappel de cette occurrence', "为此实例覆盖提醒设置",
  );
  String _t(String en, String es, String pt, String fr, String zh) => switch (locale) {
    'es' => es,
    'pt' => pt,
    'fr' => fr,
    'zh-Hans' => zh,
    _ => en,
  };
}

class _IntervalCueSettingsState extends State<IntervalCueSettings> {
  bool _busy = false;
  String? _error;
  bool _eligible(LocalAudio item) =>
      item.seconds <= IntervalFocusCue.maxSeconds &&
      item.seconds > 0 &&
      !isScriptedTake(item, acceptedTakeKeys: widget.acceptedTakeKeys);
  IntervalFocusCue _with({
    int? minutes,
    double? gain,
    IntervalCueKind? kind,
    String? audio,
  }) {
    final current = widget.value;
    final k = kind ?? current?.kind ?? IntervalCueKind.gong;
    return IntervalFocusCue(
      minutes: minutes ?? current?.minutes ?? 5,
      kind: k,
      audioKey: k == IntervalCueKind.audioFile
          ? audio ?? current?.audioKey
          : null,
      gain: gain ?? current?.gain ?? .35,
    );
  }

  Future<AudioSourceChoice<String>?> _pick() async {
    if (_busy || widget.onImport == null) return null;
    final words = IntervalCueWords(context);
    setState(() => _busy = true);
    try {
      final item = await widget.onImport!();
      if (!mounted || item == null) return null;
      if (!_eligible(item)) {
        setState(() => _error = words.short);
        return null;
      }
      setState(() => _error = null);
      return AudioSourceChoice(
        'audio:${item.key}',
        item.title,
        AudioSourceKind.file,
      );
    } on LibraryActionException catch (error) {
      if (mounted)
        setState(
          () => _error = libraryActionMessage(ocfStrings(context), error),
        );
      return null;
    } catch (_) {
      if (mounted) setState(() => _error = words.failed);
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = IntervalCueWords(context), value = widget.value;
    final enabled = widget.enabled && !_busy;
    final items = {
      for (final item in widget.media)
        if (_eligible(item)) item.key: item.title,
    };
    final chosen = value?.kind == IntervalCueKind.audioFile
        ? 'audio:${value?.audioKey}'
        : value?.kind.name ?? 'gong';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(w.title),
          subtitle: value == null ? null : Text(w.help),
          value: value != null,
          onChanged: enabled
              ? (on) {
                  setState(() => _error = null);
                  widget.onChanged(on ? _with() : null);
                }
              : null,
        ),
        if (value != null) ...[
          AudioSourceChooser<String>(
            key: const ValueKey('interval-cue-source'),
            liveValue: (audio) => 'audio:${audio.key}',
            label: w.sound,
            selection: AudioSourceChoice(
              chosen,
              value.audioKey != null
                  ? RealtimeFocusAudio.available[value.audioKey]?.title ?? items[value.audioKey] ?? w.missing
                  : value.kind == IntervalCueKind.chime
                  ? w.chime
                  : w.gong,
              RealtimeFocusAudio.known(value.audioKey)
                  ? AudioSourceKind.live
                  : value.audioKey != null
                  ? AudioSourceKind.library
                  : AudioSourceKind.preset,
            ),
            libraryChoices: [
              for (final item in items.entries)
                AudioSourceChoice(
                  'audio:${item.key}',
                  item.value,
                  AudioSourceKind.library,
                ),
            ],
            presetChoices: [
              AudioSourceChoice('gong', w.gong, AudioSourceKind.preset),
              AudioSourceChoice('chime', w.chime, AudioSourceKind.preset),
            ],
            chooseFile: widget.onImport == null ? null : _pick,
            enabled: widget.enabled,
            onChanged: (choice) {
              if (choice == null) return;
              setState(() => _error = null);
              final selected = choice.value;
              widget.onChanged(
                selected.startsWith('audio:')
                    ? _with(
                        kind: IntervalCueKind.audioFile,
                        audio: selected.substring(6),
                      )
                    : _with(kind: IntervalCueKind.values.byName(selected)),
              );
            },
          ),
          Text(w.short),
          DropdownButtonFormField<int>(
            key: ValueKey('interval-minutes-${value.minutes}'),
            initialValue: value.minutes,
            isExpanded: true,
            decoration: InputDecoration(labelText: w.minutes),
            items: [
              for (var n = 1; n <= 60; n++)
                DropdownMenuItem(value: n, child: Text('$n')),
            ],
            onChanged: enabled
                ? (n) {
                    if (n != null) widget.onChanged(_with(minutes: n));
                  }
                : null,
          ),
          Text('${w.volume}: ${(value.gain * 100).round()}%'),
          Slider(
            value: value.gain,
            divisions: 100,
            label: '${(value.gain * 100).round()}%',
            onChanged: enabled ? (n) => widget.onChanged(_with(gain: n)) : null,
          ),
          if (_busy) const LinearProgressIndicator(),
        ],
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }
}
