// SPDX-License-Identifier: Apache-2.0
import 'app_localizations.dart';
import 'language_store.dart';

/// Presentation-only words for stable Smart Play and Farfield registry IDs.
/// Never use a localized label as a storage, recording, or catalog key.
class PlaybackCopy {
  const PlaybackCopy(this.core);

  final AppLocalizations core;

  String _pick(String en, String es, String ptBr) {
    final tag = core.localeName.replaceAll('_', '-');
    if (tag == OcfLanguage.spanish.locale!.toLanguageTag()) return es;
    if (tag == OcfLanguage.brazilianPortuguese.locale!.toLanguageTag()) {
      return ptBr;
    }
    return en;
  }

  String get localOff => _pick('Off', 'Desactivado', 'Desativado');
  AppLocalizations get _mixCopy =>
      switch (core.localeName.replaceAll('_', '-')) {
        'en' || 'es' || 'pt-BR' => core,
        _ => lookupAppLocalizations(OcfLanguage.english.locale!),
      };
  String get localSource => _mixCopy.mixUiSource;
  String get localGenerated => _mixCopy.mixUiGenerated;
  String get localPlay => _pick('Play', 'Reproducir', 'Reproduzir');
  String get localSleepTimer =>
      _pick('Sleep timer', 'Temporizador de sueño', 'Temporizador de sono');
  String get localNoiseColor =>
      _pick('Sound type', 'Tipo de sonido', 'Tipo de som');

  /// Preserve the setup's exact timer choices and any imported durations.
  String localTimerChoice(int seconds) => switch (seconds) {
    0 => localOff,
    10 => _pick(
      '10 seconds (test)',
      '10 segundos (prueba)',
      '10 segundos (teste)',
    ),
    60 || 300 || 900 || 1800 => core.playerMinutes(seconds ~/ 60),
    3600 || 10800 || 28800 => core.playerHours(seconds ~/ 3600),
    _ => _pick(
      '$seconds seconds',
      core.playerSeconds(seconds),
      core.playerSeconds(seconds),
    ),
  };

  String smartTitle(String title) =>
      _pick('Smart Play: $title', 'Smart Play: $title', 'Smart Play: $title');

  String get smartInstructions => _pick(
    'Choose only the sections you want to change. Smart Play combines the original and shared clips on this device. The first play downloads the required audio.',
    'Elige solo las secciones que quieras cambiar. Smart Play combina los fragmentos originales y compartidos en este dispositivo. La primera reproducción descarga el audio necesario.',
    'Escolha apenas as seções que deseja alterar. O Smart Play combina os trechos originais e compartilhados neste dispositivo. Na primeira reprodução, ele baixa o áudio necessário.',
  );

  String get smartLoading => _pick(
    'Loading available Smart Play options…',
    'Cargando las opciones disponibles de Smart Play…',
    'Carregando as opções disponíveis do Smart Play…',
  );
  String get smartEmpty => _pick(
    'No published Smart Play edits for this session.',
    'No hay opciones publicadas de Smart Play para esta sesión.',
    'Não há opções publicadas de Smart Play para esta sessão.',
  );
  String get smartVerifyFailed => _pick(
    'Could not verify Smart Play options. If using an offline edition, check its download. Original playback is unchanged.',
    'No se pudieron verificar las opciones de Smart Play. Si usas una edición sin conexión, comprueba su descarga. La reproducción original no cambió.',
    'Não foi possível verificar as opções do Smart Play. Se estiver usando uma edição offline, confira o download. A reprodução original não foi alterada.',
  );
  String get smartChecking => _pick(
    'Checking selected audio…',
    'Comprobando el audio seleccionado…',
    'Verificando o áudio selecionado…',
  );
  String get smartOriginalVerification => _pick(
    'Verifying original audio…',
    'Verificando el audio original…',
    'Verificando o áudio original…',
  );
  String smartVerifySource(String key) => _pick(
    'Verifying $key…',
    'Verificando ${sharedSource(key)}…',
    'Verificando ${sharedSource(key)}…',
  );
  String get smartAssembly => _pick(
    'Putting your selected sections together…',
    'Uniendo las secciones seleccionadas…',
    'Reunindo as seções selecionadas…',
  );
  String get smartCancelled => _pick(
    'Cancelled. Original audio is unchanged.',
    'Se canceló la operación. El audio original no cambió.',
    'Operação cancelada. O áudio original não foi alterado.',
  );
  String get smartPrepareFailed => _pick(
    'Could not prepare Smart Play. Original audio is unchanged.',
    'No se pudo preparar Smart Play. El audio original no cambió.',
    'Não foi possível preparar o Smart Play. O áudio original não foi alterado.',
  );
  String get smartWebsiteOriginal => _pick(
    'The website selection uses the original recording. Go back to play it.',
    'La selección del sitio web usa la grabación original. Vuelve atrás para reproducirla.',
    'A seleção do site usa a gravação original. Volte para reproduzi-la.',
  );
  String get smartWebsiteReview => _pick(
    'Website choices loaded for review. Play to use them.',
    'Se cargaron las opciones del sitio web para que las revises. Reproduce la sesión para usarlas.',
    'As opções do site foram carregadas para você revisar. Reproduza a sessão para usá-las.',
  );
  String get smartImportSession => _pick(
    'Use imported choices for this session',
    'Usar las opciones importadas para esta sesión',
    'Usar as opções importadas para esta sessão',
  );
  String get smartImportDefault => _pick(
    'Use imported website default',
    'Usar la preferencia importada del sitio web',
    'Usar a preferência importada do site',
  );
  String get smartRemember => _pick(
    'Remember these choices for this session',
    'Recordar estas opciones para esta sesión',
    'Lembrar estas opções para esta sessão',
  );
  String get smartPlaySelection => _pick(
    'Play with these choices',
    'Reproducir con estas opciones',
    'Reproduzir com estas opções',
  );
  String get smartChooseChange => _pick(
    'To use Smart Play, change at least one section. For the original recording, go back.',
    'Para usar Smart Play, cambia al menos una sección. Vuelve atrás para reproducir la grabación original.',
    'Para usar o Smart Play, altere pelo menos uma seção. Volte para reproduzir a gravação original.',
  );
  String get smartRetry => _pick(
    'Retry loading Smart Play options',
    'Volver a cargar las opciones de Smart Play',
    'Tentar carregar as opções do Smart Play novamente',
  );

  String smartOriginal(String option) {
    final name = smartOption(option);
    return _pick('Original ($name)', 'Original ($name)', 'Original ($name)');
  }

  String smartControl(String id, {required String english}) => switch (id) {
    'preparation' => _pick(
      english,
      'Caja de transmutación',
      'Caixa de transmutação',
    ),
    'relaxation' => _pick(english, 'Relajación', 'Relaxamento'),
    'resonant-tuning' => _pick(
      english,
      'Afinación resonante',
      'Sintonia ressonante',
    ),
    'energy-ball' => _pick(english, 'Bola de energía', 'Bola de energia'),
    'affirmation' => _pick(english, 'Afirmación', 'Afirmação'),
    'return' => _pick(english, 'Retorno a la vigilia', 'Retorno à vigília'),
    _ => english,
  };

  String smartOption(String value) {
    final english = smartSlugLabel(value);
    return switch (value) {
      'full' => _pick(english, 'Versión completa', 'Versão completa'),
      'short' => _pick(english, 'Versión breve', 'Versão curta'),
      'off' || 'skip' => _pick(english, 'Omitir', 'Pular'),
      'reminder' => _pick(english, 'Recordatorio', 'Lembrete'),
      _ => english,
    };
  }

  String sharedSource(String id) {
    final english = smartSlugLabel(id.replaceAll('-', ' '));
    for (final known in [
      'preparation',
      'relaxation',
      'resonant-tuning',
      'energy-ball',
      'affirmation',
      'return',
    ]) {
      if (!id.startsWith('$known-')) continue;
      final control = smartControl(known, english: smartSlugLabel(known));
      final option = smartOption(id.substring(known.length + 1));
      return _pick(english, '$control · $option', '$control · $option');
    }
    return english;
  }

  String focusPreset(String id, String english) => switch (id) {
    'alert' => _pick(english, 'Alerta', 'Alerta'),
    'attention' => _pick(english, 'Atención', 'Atenção'),
    'concentration' => _pick(english, 'Concentración', 'Concentração'),
    'relaxation' => _pick(english, 'Relajación', 'Relaxamento'),
    'focus-11-gamma-pink' => _pick(
      english,
      'Focus 11 · Gamma y ruido rosa',
      'Focus 11 · Gama e ruído rosa',
    ),
    'focus-11-older-flac' => _pick(
      english,
      'Focus 11 · Perfiles experimentales anteriores',
      'Focus 11 · Perfis experimentais anteriores',
    ),
    'focus-10-mss' ||
    'focus-12-mss' ||
    'focus-15-mss' ||
    'focus-21-mss' => _pick(
      english,
      'Focus ${id.split('-')[1]} · Variante MSS',
      'Focus ${id.split('-')[1]} · Variante MSS',
    ),
    'wake-beta' => _pick(
      english,
      'Beta de vigilia · Extensión estable',
      'Beta de vigília · Extensão estável',
    ),
    _ => english,
  };

  String playbackMode(String mode) {
    const basedOn = 'Custom · based on ';
    return switch (mode) {
      'Quick Play' => core.quickPlay,
      'Custom mix' => core.customMix,
      'Local audio' => core.playerLocal,
      'Saved custom mix' => core.playerSavedMix,
      'Custom timeline' => core.playerTimeline,
      'Original recording' => core.playerOriginal,
      final value when value.startsWith(basedOn) => core.playerBasedOn(
        value.substring(basedOn.length),
      ),
      _ => mode,
    };
  }

  String get generatedNoise => _pick(
    'Generated stereo noise',
    'Ruido estéreo generado',
    'Ruído estéreo gerado',
  );
  String get transportFailed => _pick(
    'Could not control playback. Try again.',
    'No se pudo controlar la reproducción. Inténtalo de nuevo.',
    'Não foi possível controlar a reprodução. Tente novamente.',
  );
  String playbackError(String english) =>
      _pick(english, transportFailed, transportFailed);
  String mixLayer(String kind) => switch (kind) {
    'Background' => _pick(kind, 'Fondo', 'Fundo'),
    'Tone track' => _pick(kind, 'Pista de tonos', 'Faixa de tons'),
    'Voice' => _pick(kind, 'Voz', 'Voz'),
    'Noise' => _pick(kind, 'Ruido', 'Ruído'),
    'Ambience' => _pick(kind, 'Ambiente', 'Ambiente'),
    _ => kind,
  };
  String noiseSource(String name) => switch (name) {
    'pink' => _pick('pink noise', core.quickPinkNoise, core.quickPinkNoise),
    'sweepingPink' => core.quickSweepingPinkNoise,
    'brown' => _pick('brown noise', core.quickBrownNoise, core.quickBrownNoise),
    'white' => _pick('white noise', core.quickWhiteNoise, core.quickWhiteNoise),
    'rain' => core.quickRain,
    'ocean' => core.quickOcean,
    'rainFieldV1' => core.quickRainField,
    'oceanFieldV1' => core.quickOceanField,
    'seaFieldV1' => core.quickSeaField,
    _ => '$name noise',
  };
  String get mutedSuffix => _pick(' (muted)', ' (silenciado)', ' (silenciado)');
  String get repeatSuffix =>
      _pick(' · loops', ' · se repite', ' · em repetição');
  String get stereoSweep => _pick(
    'Stereo sweep out',
    'Barrido estéreo de salida',
    'Varredura estéreo de saída',
  );
  String get coverHeading => _pick(
    'OCF  /  CUSTOM SESSION',
    'OCF  /  SESIÓN PERSONALIZADA',
    'OCF  /  SESSÃO PERSONALIZADA',
  );
  String coverCount(bool timeline, int count) => timeline
      ? _pick(
          '$count building block${count == 1 ? '' : 's'}',
          '$count bloque${count == 1 ? '' : 's'}',
          '$count bloco${count == 1 ? '' : 's'}',
        )
      : _pick(
          '$count audio layer${count == 1 ? '' : 's'}',
          '$count capa${count == 1 ? '' : 's'} de audio',
          '$count camada${count == 1 ? '' : 's'} de áudio',
        );
}

String smartSlugLabel(String value) => value.isEmpty
    ? value
    : '${value[0].toUpperCase()}${value.substring(1).replaceAll('-', ' ')}';
