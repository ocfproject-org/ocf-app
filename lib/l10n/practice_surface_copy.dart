// SPDX-License-Identifier: Apache-2.0
import '../reality_practice.dart';
import 'app_localizations.dart';

/// Text at the practice/recording boundaries that is not authored content.
/// Catalog IDs, personal wording and user-supplied recording titles stay exact.
class PracticeSurfaceCopy {
  const PracticeSurfaceCopy(this.core);

  final AppLocalizations core;
  String get _tag => core.localeName.replaceAll('_', '-');
  bool get hasLocalizedCopy => _tag == 'es' || _tag == 'pt-BR';

  String _pick(String en, String es, String ptBr) => switch (_tag) {
    'es' => es,
    'pt-BR' => ptBr,
    _ => en,
  };

  String get dreamingQuestion =>
      _pick('Am I dreaming?', '¿Estoy soñando?', 'Será que estou sonhando?');

  String get realityIntro => _pick(
    'Pause and notice what you actually observe. Try a check only when it is safe to stop and pay attention.',
    'Haz una pausa y fíjate en lo que realmente observas. Prueba solo cuando sea seguro parar y prestar atención.',
    'Faça uma pausa e perceba o que você realmente observa. Só faça um teste quando for seguro parar e prestar atenção.',
  );

  String get realityOpenSettings => _pick(
    'Choose check and reminders',
    'Elegir prueba y recordatorios',
    'Escolher teste e lembretes',
  );
  String get realityHabit =>
      _pick('Build the habit', 'Adquirir el hábito', 'Criar o hábito');
  String get realityOther => _pick(
    'Other checks to try',
    'Otras pruebas para intentar',
    'Outros testes para experimentar',
  );

  List<(String, String)> get realityTips => [
    (
      _pick(
        realityHabitHeading,
        'Usa los momentos extraños como señal',
        'Use momentos estranhos como sinal',
      ),
      _pick(
        realityHabitTip,
        'Cuando algo te parezca extraño, detente y haz una prueba aunque tengas la certeza de estar despierto. Un recordatorio es otra oportunidad para practicar; la meta es acordarte sin él. Busca un resultado inesperado en lugar de dar por hecho que una sola prueba demuestra algo.',
        'Quando algo parecer estranho, pare e faça um teste mesmo que tenha certeza de que está acordado. Um lembrete é mais uma oportunidade para praticar; o objetivo é lembrar do teste sem ele. Procure um resultado inesperado em vez de presumir que um único teste prova alguma coisa.',
      ),
    ),
    (
      _pick(
        realityFlightHeading,
        'Un techo como señal mental',
        'Um teto como sinal mental',
      ),
      _pick(
        realityFlightTip,
        'Cuando veas un techo, quédate en el suelo e imagina que flotas hacia él. Es solo un ejercicio mental: no saltes, no subas a ningún sitio ni te acerques a un borde. Repetirlo puede ayudarte a recordar esta misma prueba en un sueño.',
        'Quando notar um telhado ou teto, permaneça no chão e imagine que está flutuando em direção a ele. É só um exercício mental: não pule, não suba em nada nem se aproxime de uma borda. Repetir o exercício pode ajudar você a lembrar do mesmo teste em um sonho.',
      ),
    ),
    (
      _pick(
        realityNightmareHeading,
        'Cuando un mal sueño te resulta familiar',
        'Quando um pesadelo parece familiar',
      ),
      _pick(
        realityNightmareTip,
        'Una pesadilla recurrente o una escena imposible pueden ser una señal para preguntarte si estás soñando. Si tomas conciencia de que sueñas y te sientes preparado, intenta cambiar un detalle pequeño o imaginar un lugar más tranquilo. No tienes que quedarte en una escena que te asuste, y darte cuenta de que sueñas no garantiza que puedas controlarla.',
        'Um pesadelo recorrente ou uma cena impossível podem ser um sinal para se perguntar se você está sonhando. Se perceber que está sonhando e se sentir à vontade, tente mudar um pequeno detalhe ou imaginar um lugar mais tranquilo. Você não precisa permanecer em uma cena assustadora, e perceber que está sonhando não garante o controle.',
      ),
    ),
  ];

  String morningCueGroup(String group) => switch (group) {
    'OCF · current guide' =>
      _pick(group, 'OCF · guía actual', 'OCF · guia atual'),
    'OCF · learned guide' =>
      _pick(group, 'OCF · guía aprendida', 'OCF · guia aprendido'),
    'OCF · favorite function' =>
      _pick(group, 'OCF · función favorita', 'OCF · função favorita'),
    'Original Human Plus · Project-recorded · Inglés' =>
      'Human Plus original · Grabado por el proyecto · Inglés',
    'Original Human Plus · Archive command corroborated · Inglés' =>
      'Human Plus original · Comando corroborado en el archivo · Inglés',
    'Original Human Plus · Project-recorded · Inglês' =>
      'Human Plus original · Gravado pelo projeto · Inglês',
    'Original Human Plus · Archive command corroborated · Inglês' =>
      'Human Plus original · Comando confirmado no arquivo · Inglês',
    _ => group,
  };

  String category(String id, String fallback) => switch (id) {
    'letting-go' => _pick(fallback, 'Soltar y creencias', 'Desapego e crenças'),
    'self-kindness' => _pick(
      fallback,
      'Amabilidad contigo y respeto al cuerpo',
      'Gentileza consigo e respeito ao corpo',
    ),
    'confidence' => _pick(
      fallback,
      'Confianza y límites',
      'Confiança e limites',
    ),
    'calm' => _pick(fallback, 'Calma y estabilidad', 'Calma e equilíbrio'),
    'purpose' => _pick(fallback, 'Propósito y valores', 'Propósito e valores'),
    'gratitude' => _pick(
      fallback,
      'Gratitud y oportunidades',
      'Gratidão e oportunidades',
    ),
    'connection' => _pick(fallback, 'Amor y amistad', 'Amor e amizade'),
    'creativity' => _pick(fallback, 'Creatividad', 'Criatividade'),
    'follow-through' => _pick(
      fallback,
      'Motivación y constancia',
      'Motivação e perseverança',
    ),
    'learning' => _pick(
      fallback,
      'Aprendizaje y concentración',
      'Aprendizado e foco',
    ),
    'work' => _pick(
      fallback,
      'Trabajo y colaboración',
      'Trabalho e colaboração',
    ),
    'perspective' => _pick(
      fallback,
      'Perspectiva y decisiones cotidianas',
      'Perspectiva e escolhas do dia a dia',
    ),
    _ => fallback,
  };

  String affirmationEditorError(String message) {
    if (!hasLocalizedCopy) return message;
    return switch (message) {
      'Enter an affirmation from 1 to 500 characters and a valid category.' =>
        _pick(
          message,
          'Escribe una afirmación de entre 1 y 500 caracteres y elige una categoría válida.',
          'Digite uma afirmação de 1 a 500 caracteres e escolha uma categoria válida.',
        ),
      'The personal affirmation library is full.' => _pick(
        message,
        'La biblioteca de afirmaciones personales está llena.',
        'A biblioteca de afirmações pessoais está cheia.',
      ),
      'This affirmation no longer exists.' => _pick(
        message,
        'Esta afirmación ya no existe.',
        'Esta afirmação não existe mais.',
      ),
      _ => core.prSaveFailed,
    };
  }

  String trackError(String message) {
    if (!hasLocalizedCopy) return message;
    if (message == core.atChooseVoiceAndBed ||
        message == core.affirmationRecorderEmptyMorning)
      return message;
    return switch (message) {
      'Choose an affirmation recording.' => core.atChooseVoiceAndBed,
      'Choose a sound bed or ambience recording.' => core.atChooseVoiceAndBed,
      'Use a name between 1 and 120 characters.' => core.pfInvalidName,
      'Set audio levels between zero and 100%.' => core.pfInvalidLevels,
      _ => core.atFailed,
    };
  }

  String get trackSavedNotPinned => _pick(
    'Track saved, but it could not be pinned. You can add it from My Morning.',
    'La pista se guardó, pero no se pudo fijar. Puedes añadirla desde Mi mañana.',
    'A faixa foi salva, mas não foi possível fixá-la. Você pode adicioná-la em Minha manhã.',
  );

  String morningSaveError(String message) {
    if (!hasLocalizedCopy) return message;
    return switch (message) {
      'Your routine changed elsewhere. Reopen the editor before saving.' =>
        _pick(
          message,
          'Tu rutina cambió en otro lugar. Vuelve a abrir el editor antes de guardar.',
          'Sua rotina foi alterada em outro lugar. Abra o editor novamente antes de salvar.',
        ),
      'Your morning affirmations changed elsewhere. Reopen the editor before saving.' =>
        _pick(
          message,
          'Tus afirmaciones de la mañana cambiaron en otro lugar. Vuelve a abrir el editor antes de guardar.',
          'Suas afirmações da manhã foram alteradas em outro lugar. Abra o editor novamente antes de salvar.',
        ),
      _ => core.mrSaveError,
    };
  }
}
