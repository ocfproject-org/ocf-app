// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'l10n/app_localizations.dart';
import 'l10n/strings.dart';

/// A preview never borrows the session engine or modifies a selected source.
abstract interface class BedPreviewPlayer {
  PlaybackState get state;
  void play(String verifiedPath, double volume);
  void pause();
  void resume();
  void dispose();
}

class _NativeBedPreviewPlayer implements BedPreviewPlayer {
  final _engine = NativeEngine(independent: true);
  @override
  PlaybackState get state => _engine.state;
  @override
  void play(String verifiedPath, double volume) {
    _engine.setVolume(volume);
    // Play actual audio bytes, not a synthesized approximation. Limit the
    // sample to 30 seconds; natural stereo and the current OCF volume remain.
    _engine.playRecording(verifiedPath, false, 30, .1);
  }
  @override
  void pause() => _engine.pause();
  @override
  void resume() => _engine.resume();
  @override
  void dispose() {
    try {
      _engine.stop();
    } finally {
      _engine.dispose();
    }
  }
}

class BedAuditionSettings {
  const BedAuditionSettings({
    required this.canPlay,
    required this.volume,
    this.createPlayer,
  });
  final bool Function() canPlay;
  final double Function() volume;
  final BedPreviewPlayer Function()? createPlayer;
  static final _owners = Expando<BedAuditionController>();
  void stopCurrent() => _owners[this]?.stop();
  void _claim(BedAuditionController controller) {
    final old = _owners[this];
    if (old != null && old != controller) old.stop();
    _owners[this] = controller;
  }
  void _release(BedAuditionController controller) {
    if (_owners[this] == controller) _owners[this] = null;
  }
}

enum BedAuditionState { idle, checking, playing, paused, failed, blocked }

/// Owns only one independent preview engine. A cancelled or superseded
/// verifier cannot start playback; a dismissed/covered picker or an active
/// session terminates the audition, including while paused.
class BedAuditionController extends ChangeNotifier with WidgetsBindingObserver {
  BedAuditionController(this.settings, {required this.isCurrent}) {
    WidgetsBinding.instance.addObserver(this);
  }

  final BedAuditionSettings settings;
  final bool Function() isCurrent;
  BedPreviewPlayer? _player;
  Timer? _monitor;
  int _generation = 0;
  bool _disposed = false;
  Object? current;
  BedAuditionState state = BedAuditionState.idle;

  bool get _admitted => !_disposed && isCurrent() && settings.canPlay();

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  void _closePlayer() {
    _monitor?.cancel();
    _monitor = null;
    settings._release(this);
    final player = _player;
    _player = null;
    try {
      player?.dispose();
    } catch (_) {
      // A native output error cannot leave the Dart route owning the engine.
    }
  }

  void stop() {
    _generation++;
    _closePlayer();
    current = null;
    state = BedAuditionState.idle;
    _changed();
  }

  Future<void> toggle(Object key, Future<String> Function() verify) async {
    if (_disposed) return;
    if (current == key && state == BedAuditionState.checking) {
      stop();
      return;
    }
    if (current == key && (state == BedAuditionState.playing ||
        state == BedAuditionState.paused)) {
      if (!_admitted) {
        stop();
        return;
      }
      try {
        if (state == BedAuditionState.playing) {
          _player!.pause();
          state = BedAuditionState.paused;
        } else {
          _player!.resume();
          state = BedAuditionState.playing;
        }
        _changed();
      } catch (_) {
        _closePlayer();
        state = BedAuditionState.failed;
        _changed();
      }
      return;
    }
    stop();
    current = key;
    if (!_admitted) {
      state = BedAuditionState.blocked;
      _changed();
      return;
    }
    settings._claim(this);
    final token = _generation;
    state = BedAuditionState.checking;
    _changed();
    try {
      final path = await verify();
      if (_disposed || token != _generation) return;
      if (!_admitted) {
        stop();
        return;
      }
      final volume = settings.volume();
      _player = settings.createPlayer?.call() ?? _NativeBedPreviewPlayer();
      _player!.play(path, volume.isFinite ? volume.clamp(0.0, 1.0) : 0);
      state = BedAuditionState.playing;
      _changed();
      _monitor = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (!_admitted) {
          stop();
          return;
        }
        try {
          final native = _player!.state;
          if (native != PlaybackState.playing && native != PlaybackState.paused) {
            if (native == PlaybackState.failed) {
              _closePlayer();
              state = BedAuditionState.failed;
              _changed();
            } else {
              stop();
            }
          }
        } catch (_) {
          _closePlayer();
          state = BedAuditionState.failed;
          _changed();
        }
      });
    } catch (_) {
      if (_disposed || token != _generation) return;
      _closePlayer();
      state = BedAuditionState.failed;
      _changed();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) stop();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    stop();
    super.dispose();
  }
}

/// Localized copy for the shared picker. These additions are intentionally
/// isolated from generated localization files shared by other editor changes.
class BedAuditionCopy {
  const BedAuditionCopy(this.copy,{this.libraryAudio=false});
  final bool libraryAudio;
  final AppLocalizations copy;
  String _text(String en, String es, String pt, String fr, String zh) =>
      switch (copy.localeName.split(RegExp('[-_]')).first) {
        'es' => es, 'pt' => pt, 'fr' => fr, 'zh' => zh, _ => en,
      };
  String get play => libraryAudio?_text('Preview audio (up to 30 seconds)','Escuchar audio (hasta 30 segundos)','Ouvir áudio (até 30 segundos)','Écouter l’audio (jusqu’à 30 secondes)','试听音频（最长 30 秒）'):_text('Preview saved bed (up to 30 seconds)', 'Escuchar fondo guardado (hasta 30 segundos)',
      'Ouvir base salva (até 30 segundos)', 'Écouter le fond enregistré (jusqu’à 30 secondes)', '试听已保存的声底（最长 30 秒）');
  String get checking => libraryAudio?_text('Verifying saved audio…','Verificando audio guardado…','Verificando áudio salvo…','Vérification de l’audio enregistré…','正在验证已保存音频…'):_text('Verifying saved bed…', 'Verificando el fondo guardado…',
      'Verificando a base salva…', 'Vérification du fond enregistré…', '正在验证已保存的声底…');
  String get blocked => libraryAudio?_text('Stop current playback before previewing.','Detén la reproducción actual antes de escuchar.','Pare a reprodução atual antes de ouvir.','Arrêtez la lecture en cours avant l’aperçu.','试听前请停止当前播放。'):_text('Stop current playback before previewing a bed.', 'Detén la reproducción actual antes de escuchar un fondo.',
      'Pare a reprodução atual antes de ouvir uma base.', 'Arrêtez la lecture en cours avant d’écouter un fond.', '试听声底前请停止当前播放。');
  String get failed => libraryAudio?_text('Could not verify or play this recording.','No se pudo verificar o reproducir esta grabación.','Não foi possível verificar ou reproduzir esta gravação.','Impossible de vérifier ou de lire cet enregistrement.','无法验证或播放此录音。'):_text('Could not verify or play the saved bed. Check the file and audio output.', 'No se pudo verificar o reproducir el fondo guardado. Comprueba el archivo y la salida de audio.',
      'Não foi possível verificar ou reproduzir a base salva. Confira o arquivo e a saída de áudio.', 'Impossible de vérifier ou de lire le fond enregistré. Vérifiez le fichier et la sortie audio.', '无法验证或播放已保存的声底。请检查文件及音频输出。');
  String get help => _text(
    'In a saved Focus bed picker, tap Preview saved bed to hear up to 30 seconds of the actual file at the current OCF volume. Pause, resume or stop the sample. Tap the bed row separately to choose it. Preview does not save a session, start the main player, or download audio; leaving the picker stops the sample.',
    'En el selector de fondos Focus guardados, toca Escuchar fondo guardado para oír hasta 30 segundos del archivo real al volumen actual de OCF. Pausa, reanuda o detén la muestra. Toca por separado la fila del fondo para elegirlo. La muestra no guarda una sesión, inicia el reproductor principal ni descarga audio; al salir del selector, se detiene.',
    'No seletor de bases Focus salvas, toque em Ouvir base salva para ouvir até 30 segundos do arquivo real no volume atual do OCF. Pause, retome ou pare a amostra. Toque separadamente na linha da base para escolhê-la. A amostra não salva uma sessão, inicia o player principal nem baixa áudio; ao sair do seletor, ela para.',
    'Dans le sélecteur des fonds Focus enregistrés, touchez Écouter le fond enregistré pour entendre jusqu’à 30 secondes du fichier réel au volume actuel d’OCF. Mettez en pause, reprenez ou arrêtez l’extrait. Touchez séparément la ligne du fond pour le choisir. L’extrait ne sauvegarde pas de séance, ne lance pas le lecteur principal et ne télécharge rien ; il s’arrête en quittant le sélecteur.',
    '在已保存的 Focus 声底选择器中，点按“试听已保存的声底”，即可按当前 OCF 音量试听实际文件，最长 30 秒。可以暂停、继续或停止试听。单独点按声底所在的行即可将其选中。试听不会保存练习、启动主播放器或下载音频；离开选择器即停止试听。');
  String get selecting => _text('Verifying selected saved bed…', 'Verificando el fondo guardado seleccionado…',
      'Verificando a base salva selecionada…', 'Vérification du fond enregistré sélectionné…', '正在验证所选的已保存声底…');
}

class BedAuditionControl extends StatelessWidget {
  const BedAuditionControl({
    super.key, required this.controller, required this.identity,
    required this.verify, this.enabled = true,this.libraryAudio=false,
  });
  final BedAuditionController controller;
  final Object identity;
  final Future<String> Function() verify;
  final bool enabled;
  final bool libraryAudio;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final copy = ocfStrings(context);
      final words = BedAuditionCopy(copy,libraryAudio:libraryAudio);
      final active = controller.current == identity;
      final state = active ? controller.state : BedAuditionState.idle;
      final (IconData icon, String label) = switch (state) {
        BedAuditionState.playing => (Icons.pause, copy.recPauseAudition),
        BedAuditionState.paused => (Icons.play_arrow, copy.recResumeAudition),
        BedAuditionState.checking => (Icons.close, copy.cancel),
        _ => (Icons.play_arrow, words.play),
      };
      final status = switch (state) {
        BedAuditionState.checking => words.checking,
        BedAuditionState.failed => words.failed,
        BedAuditionState.blocked => words.blocked,
        _ => null,
      };
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: enabled ? () => unawaited(controller.toggle(identity, verify)) : null,
                icon: Icon(icon),
                label: Text(label),
              ),
              if (state == BedAuditionState.playing || state == BedAuditionState.paused)
                TextButton.icon(
                  onPressed: controller.stop,
                  icon: const Icon(Icons.stop),
                  label: Text(copy.recStopAudition),
                ),
            ],
          ),
          if (status != null) Semantics(liveRegion: true, child: Text(status)),
        ],
      );
    },
  );
}
