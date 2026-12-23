// SPDX-License-Identifier: Apache-2.0

/// Translates editor labels without changing persisted timeline/block values.
class TimelineOptionsCopy {
  const TimelineOptionsCopy(this.language);

  final String language;

  String timelineTemplate(String title) => switch (language) {
    'es' => "Personalizada a partir de $title",
    'pt-BR' => "Personalizada a partir de $title",
    _ => "Custom based on $title",
  };

  String get timelineIntro => switch (language) {
    'es' => "Crea bloques reutilizables y añádelos en el orden que quieras. Si añades uno dos veces, se reproducirá dos veces.",
    'pt-BR' => "Crie blocos reutilizáveis e adicione-os na ordem que quiser. Se adicionar um bloco duas vezes, ele será reproduzido duas vezes.",
    _ => "Make reusable blocks, then add them in the order you want. Adding one twice plays it twice.",
  };

  String get timelineImported => switch (language) {
    'es' => "Línea de tiempo importada. Reprodúcela sin reemplazar tu borrador actual.",
    'pt-BR' => "Linha do tempo importada. Reproduza sem substituir o rascunho atual.",
    _ => "Imported timeline. Play it without replacing your current draft.",
  };

  String get timelineCustomCopy => switch (language) {
    'es' => "Copia personalizada. Al principio solo incluye los bloques de esta plantilla. Reprodúcela sin reemplazar tu borrador actual.",
    'pt-BR' => "Cópia personalizada. Começa apenas com os blocos deste modelo. Reproduza sem substituir o rascunho atual.",
    _ => "Custom copy. It starts with this template’s blocks only. Play it without replacing your current draft.",
  };

  String get timelineName => switch (language) {
    'es' => "Nombre de la línea de tiempo",
    'pt-BR' => "Nome da linha do tempo",
    _ => "Timeline name",
  };

  String get timelineLimit => switch (language) {
    'es' => "Límite de duración total (opcional)",
    'pt-BR' => "Limite de duração total (opcional)",
    _ => "Overall time limit (optional)",
  };

  String get timelineLimitExample => switch (language) {
    'es' => "Por ejemplo, 15:00",
    'pt-BR' => "Por exemplo, 15:00",
    _ => "For example 15:00",
  };

  String get timelineLimitHelp => switch (language) {
    'es' => "Déjalo en blanco para reproducir todos los bloques completos.",
    'pt-BR' => "Deixe em branco para reproduzir todos os blocos na íntegra.",
    _ => "Leave blank to play every block in full.",
  };

  String get timelineEnding => switch (language) {
    'es' => "Final",
    'pt-BR' => "Encerramento",
    _ => "Ending",
  };

  String get timelineNoSignal => switch (language) {
    'es' => "Sin señal adicional",
    'pt-BR' => "Sem sinal extra",
    _ => "No extra signal",
  };

  String get timelineLeaveAsleep => switch (language) {
    'es' => "Seguir durmiendo",
    'pt-BR' => "Permanecer dormindo",
    _ => "Leave asleep",
  };

  String get timelineWakingSignal => switch (language) {
    'es' => "Señal C1 para despertar",
    'pt-BR' => "Sinal C1 para despertar",
    _ => "Waking C1 signal",
  };

  String get timelineWakingTail => switch (language) {
    'es' => "Reproducir la señal para despertar durante los últimos",
    'pt-BR' => "Reproduzir o sinal para despertar durante os últimos",
    _ => "Play waking signal for the last",
  };

  String get timelineTimeFormat => switch (language) {
    'es' => "Segundos o minutos:segundos",
    'pt-BR' => "Segundos ou minutos:segundos",
    _ => "Seconds or minutes:seconds",
  };

  String get timelineWakingHelp => switch (language) {
    'es' => "Por ejemplo, 30 o 1:00. La señal sube y baja gradualmente dentro del último bloque que se reproduce, sin añadir tiempo ni instrucciones habladas.",
    'pt-BR' => "Por exemplo, 30 ou 1:00. O sinal aumenta e diminui gradualmente dentro do último bloco reproduzido, sem acrescentar tempo nem instruções faladas.",
    _ => "For example, 30 or 1:00. The signal fades in and out within the last playable block, without adding time. It does not add spoken instructions.",
  };

  String get timelineLegacyHelp => switch (language) {
    'es' => "Esta línea de tiempo ya tiene marcas de tiempo exactas. Consérvalas o indica una duración a partir del final.",
    'pt-BR' => "Esta linha do tempo já tem marcadores de tempo exatos. Mantenha-os ou indique uma duração a partir do fim.",
    _ => "This timeline already has exact timing markers. Keep them or switch to a duration from the end.",
  };

  String get timelineUseLastDuration => switch (language) {
    'es' => "Usar una duración dentro del último bloque",
    'pt-BR' => "Usar uma duração dentro do último bloco",
    _ => "Use last-block duration instead",
  };

  String get timelineWakingReturnComplete => switch (language) {
    'es' => "Fin del regreso al estado de vigilia",
    'pt-BR' => "Fim do retorno ao estado de vigília",
    _ => "Waking return complete",
  };

  String get timelineCloserStarts => switch (language) {
    'es' => "Inicio de la primera palabra del cierre",
    'pt-BR' => "Início da primeira palavra do encerramento",
    _ => "First closer word starts",
  };

  String get timelineCloserEnds => switch (language) {
    'es' => "Fin de la última palabra del cierre",
    'pt-BR' => "Fim da última palavra do encerramento",
    _ => "Last closer word ends",
  };

  String get timelineMarkerExample => switch (language) {
    'es' => "Por ejemplo, 1:35",
    'pt-BR' => "Por exemplo, 1:35",
    _ => "For example 1:35",
  };

  String get timelinePortability => switch (language) {
    'es' => "Exportar línea de tiempo o elegir portada",
    'pt-BR' => "Exportar linha do tempo ou escolher capa",
    _ => "Export timeline or choose cover",
  };

  String get timelineOrder => switch (language) {
    'es' => "Orden de reproducción",
    'pt-BR' => "Ordem de reprodução",
    _ => "Play order",
  };

  String get timelineSetLevels => switch (language) {
    'es' => "Ajustar niveles de la línea de tiempo",
    'pt-BR' => "Ajustar níveis da linha do tempo",
    _ => "Set timeline levels",
  };

  String get timelineNoBlocks => switch (language) {
    'es' => "No hay bloques en la cola. Crea uno o elígelo en tu biblioteca.",
    'pt-BR' => "A fila está vazia. Crie um bloco ou escolha um na biblioteca.",
    _ => "Nothing is queued. Create a block or choose one from your library.",
  };

  String timelineTotal(String duration) => switch (language) {
    'es' => "Total antes del límite de tiempo: $duration",
    'pt-BR' => "Total antes do limite de tempo: $duration",
    _ => "Total before time limit: $duration",
  };

  String timelineNumberedBlock(int number, String title) => switch (language) {
    'es' => "$number. $title",
    'pt-BR' => "$number. $title",
    _ => "$number. $title",
  };

  String timelineMoveUp(int number) => switch (language) {
    'es' => "Subir el bloque $number",
    'pt-BR' => "Mover o bloco $number para cima",
    _ => "Move block $number up",
  };

  String timelineMoveDown(int number) => switch (language) {
    'es' => "Bajar el bloque $number",
    'pt-BR' => "Mover o bloco $number para baixo",
    _ => "Move block $number down",
  };

  String timelineEditBlock(int number) => switch (language) {
    'es' => "Editar bloque $number",
    'pt-BR' => "Editar bloco $number",
    _ => "Edit block $number",
  };

  String timelineRemoveBlock(int number) => switch (language) {
    'es' => "Quitar bloque $number",
    'pt-BR' => "Remover bloco $number",
    _ => "Remove block $number",
  };

  String get timelineReusable => switch (language) {
    'es' => "Bloques reutilizables",
    'pt-BR' => "Blocos reutilizáveis",
    _ => "Reusable building blocks",
  };

  String get timelineSavedStay => switch (language) {
    'es' => "Los bloques guardados permanecen en tu biblioteca hasta que elijas uno.",
    'pt-BR' => "Os blocos salvos ficam na biblioteca até você escolher um.",
    _ => "Saved blocks stay in your library until you choose one.",
  };

  String get timelineEditsLocal => switch (language) {
    'es' => "Los cambios de aquí no modifican los bloques que ya añadiste a la línea de tiempo.",
    'pt-BR' => "Alterações aqui não modificam os blocos que você já adicionou à linha do tempo.",
    _ => "Edits here do not change blocks already added to your timeline.",
  };

  String get timelineBrowseSaved => switch (language) {
    'es' => "Explorar bloques guardados",
    'pt-BR' => "Explorar blocos salvos",
    _ => "Browse saved blocks",
  };

  String get timelineNewBlock => switch (language) {
    'es' => "Nuevo bloque",
    'pt-BR' => "Novo bloco",
    _ => "New building block",
  };

  String get timelineNoMedia => switch (language) {
    'es' => "Elige un fondo sonoro oficial de Focus en un bloque nuevo o añade audio local a tu biblioteca.",
    'pt-BR' => "Escolha um fundo sonoro oficial de Focus em um novo bloco ou adicione áudio local à sua biblioteca.",
    _ => "Choose an official Focus bed in a new block, or add local audio to your Library.",
  };

  String timelineEditSaved(String title) => switch (language) {
    'es' => "Editar bloque guardado $title",
    'pt-BR' => "Editar bloco salvo $title",
    _ => "Edit saved block $title",
  };

  String timelineAddedNumber(String title, int number) => switch (language) {
    'es' => "Se añadió $title como bloque $number.",
    'pt-BR' => "$title foi adicionado como bloco $number.",
    _ => "Added $title as block $number.",
  };

  String timelineAddSaved(String title) => switch (language) {
    'es' => "Añadir $title al orden de reproducción",
    'pt-BR' => "Adicionar $title à ordem de reprodução",
    _ => "Add $title to play order",
  };

  String timelineRemoveSaved(String title) => switch (language) {
    'es' => "Quitar el bloque guardado $title",
    'pt-BR' => "Remover o bloco salvo $title",
    _ => "Remove saved $title",
  };
}
