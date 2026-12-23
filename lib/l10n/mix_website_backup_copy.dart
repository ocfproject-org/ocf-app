// SPDX-License-Identifier: Apache-2.0

/// Presentation only: serialized backup and working-mix data are unchanged.
class MixWebsiteBackupCopy {
  const MixWebsiteBackupCopy(this.languageTag);

  final String languageTag;

  String _pick(String english, String spanish, String portuguese) =>
      switch (languageTag) {
        'es' => spanish,
        'pt-BR' => portuguese,
        _ => english,
      };

  String get workingMixSaved => _pick(
    "Mix saved on this device.",
    "Mezcla guardada en este dispositivo.",
    "Mixagem salva neste dispositivo.",
  );

  String get workingMixTimingInvalid => _pick(
    "Check the spoken clip timing before saving.",
    "Revisa los tiempos del fragmento de voz antes de guardar.",
    "Confira os tempos do trecho de voz antes de salvar.",
  );

  String get workingMixSaveFailed => _pick(
    "Could not save the mix.",
    "No se pudo guardar la mezcla.",
    "Não foi possível salvar a mixagem.",
  );

  String mixer(String english) => switch (english) {
    "Recorded bed or complete recording" => _pick(english, "Fondo sonoro grabado o grabación completa", "Fundo sonoro gravado ou gravação completa"),
    "Spoken clip" => _pick(english, "Clip de voz", "Clipe de voz"),
    "Generated noise" => _pick(english, "Ruido generado", "Ruído gerado"),
    "Off" => _pick(english, "Desactivado", "Desativado"),
    "Missing source" => _pick(english, "Falta la fuente", "Fonte ausente"),
    "Repeat after gap" => _pick(english, "Repetir tras una pausa", "Repetir após um intervalo"),
    "Loop whole file" => _pick(english, "Repetir el archivo completo", "Repetir o arquivo inteiro"),
    "Crossfade ambience loop" => _pick(english, "Fundido cruzado del bucle de ambiente", "Fusão gradual no loop de ambiente"),
    "Blend up to 0.2 seconds at each wrap." => _pick(english, "Mezcla hasta 0,2 segundos al reiniciar el bucle.", "Mistura até 0,2 segundo ao reiniciar o loop."),
    "First spoken clip after (seconds)" => _pick(english, "Primer clip de voz después de (segundos)", "Primeiro clipe de voz após (segundos)"),
    "Gap after the clip ends (seconds)" => _pick(english, "Pausa tras el final del clip (segundos)", "Intervalo após o fim do clipe (segundos)"),
    "0 to 86,400 seconds" => _pick(english, "De 0 a 86.400 segundos", "De 0 a 86.400 segundos"),
    "Enter valid seconds." => _pick(english, "Introduce una cantidad de segundos válida.", "Digite uma quantidade válida de segundos."),
    "Add files above and choose a source for each layer. Complete recordings are not split into stems." => _pick(english, "Añade archivos arriba y elige una fuente para cada capa. Las grabaciones completas no se separan en pistas.", "Adicione arquivos acima e escolha uma fonte para cada camada. Gravações completas não são separadas em faixas."),
    "Layer levels apply to the next custom mix you play." => _pick(english, "Los niveles de las capas se aplican a la próxima mezcla personalizada que reproduzcas.", "Os níveis das camadas serão aplicados à próxima mixagem personalizada que você reproduzir."),
    "Layer levels update the playing mix and your draft." => _pick(english, "Los niveles de las capas actualizan la mezcla que se está reproduciendo y tu borrador.", "Os níveis das camadas atualizam a mixagem em reprodução e seu rascunho."),
    "Save mix on this device" => _pick(english, "Guardar mezcla en este dispositivo", "Salvar mixagem neste dispositivo"),
    "white" => _pick(english, "blanco", "branco"),
    "pink" => _pick(english, "rosa", "rosa"),
    "brown" => _pick(english, "marrón", "marrom"),
    _ => english,
  };

  String web(String english) => switch (english) {
    "Website backups" => _pick(english, "Copias de seguridad del sitio web", "Backups do site"),
    "OCF website backups" => _pick(english, "Copias de seguridad del sitio web de OCF", "Backups do site do OCF"),
    "Bring your OCF website data into the app from a backup file. Nothing is uploaded." => _pick(english, "Importa a la app los datos del sitio web de OCF desde una copia de seguridad. No se sube nada.", "Importe os dados do site do OCF para o app a partir de um arquivo de backup. Nada é enviado."),
    "Choose website backup" => _pick(english, "Elegir copia de seguridad del sitio web", "Escolher backup do site"),
    "Checking backup" => _pick(english, "Revisando la copia de seguridad", "Verificando backup"),
    "Could not import this backup. Check the file or review it again. Saved data was not replaced." => _pick(english, "No se pudo importar esta copia de seguridad. Comprueba el archivo o vuelve a revisarlo. Los datos guardados no se reemplazaron.", "Não foi possível importar este backup. Verifique o arquivo ou revise-o novamente. Os dados salvos não foram substituídos."),
    "The document picker could not read the backup." => _pick(english, "El selector de documentos no pudo leer la copia de seguridad.", "O seletor de documentos não conseguiu ler o backup."),
    "Could not finish the backup action." => _pick(english, "No se pudo completar la operación de copia de seguridad.", "Não foi possível concluir a operação de backup."),
    "Website backup reviewed and saved on this device." => _pick(english, "Copia de seguridad del sitio web revisada y guardada en este dispositivo.", "Backup do site revisado e salvo neste dispositivo."),
    "Official Human Plus preparation" => _pick(english, "Preparación oficial de Human Plus", "Preparação oficial do Human Plus"),
    "OCF Preparation Learning" => _pick(english, "Aprendizaje de preparación de OCF", "Aprendizado da preparação do OCF"),
    "Unknown entry" => _pick(english, "Elemento desconocido", "Item desconhecido"),
    "Private library" => _pick(english, "Biblioteca privada", "Biblioteca particular"),
    "Site and audio preferences" => _pick(english, "Preferencias del sitio y del audio", "Preferências do site e de áudio"),
    "Smart Play settings" => _pick(english, "Ajustes de Smart Play", "Configurações do Smart Play"),
    "Site backup" => _pick(english, "Copia de seguridad del sitio", "Backup do site"),
    "Existing items stay. A conflicting personal line is kept as a separate copy." => _pick(english, "Los elementos existentes se conservan. Si hay un conflicto con una frase personal, se guarda una copia aparte.", "Os itens existentes são mantidos. Se houver conflito com uma frase pessoal, uma cópia separada é mantida."),
    "Site and audio preferences are kept for review. You can apply a supported theme separately. Edition and format will not change." => _pick(english, "Las preferencias del sitio y del audio se conservan para revisarlas. Puedes aplicar por separado un tema compatible. La edición y el formato no cambiarán.", "As preferências do site e do áudio são mantidas para revisão. Você pode aplicar um tema compatível separadamente. A edição e o formato não mudarão."),
    "Web Smart Play selections are kept for review, not automatically applied to the player." => _pick(english, "Las selecciones de Smart Play del sitio se conservan para revisarlas y no se aplican automáticamente al reproductor.", "As escolhas do Smart Play do site são mantidas para revisão e não são aplicadas automaticamente ao reprodutor."),
    "Replace conflicting copies of imported website settings" => _pick(english, "Reemplazar copias en conflicto de los ajustes importados del sitio", "Substituir cópias conflitantes das configurações importadas do site"),
    "Does not replace native audio settings or learned history." => _pick(english, "No reemplaza los ajustes de audio de la app ni el historial de aprendizaje.", "Não substitui as configurações de áudio do app nem o histórico de aprendizado."),
    "Confirm import" => _pick(english, "Confirmar importación", "Confirmar importação"),
    "Cancel import" => _pick(english, "Cancelar importación", "Cancelar importação"),
    "This is a backup summary. Edit your cues in Play → My Morning and your personal lines in Play → Affirmations." => _pick(english, "Este es un resumen de la copia de seguridad. Edita tus indicaciones en Reproducir → Mi mañana y tus frases personales en Reproducir → Afirmaciones.", "Este é um resumo do backup. Edite seus comandos em Reproduzir → Minha manhã e suas frases pessoais em Reproduzir → Afirmações."),
    "Saved website settings" => _pick(english, "Ajustes guardados del sitio web", "Configurações salvas do site"),
    "This theme is saved as a preference from the website. It is not available in the app." => _pick(english, "Este tema se guarda como preferencia del sitio web. No está disponible en la app.", "Este tema foi salvo como preferência do site. Ele não está disponível no app."),
    "Use this theme in the app" => _pick(english, "Usar este tema en la app", "Usar este tema no app"),
    "Saved website Smart Play selections (not active in the player)" => _pick(english, "Selecciones guardadas de Smart Play del sitio web (no están activas en el reproductor)", "Escolhas salvas do Smart Play do site (não estão ativas no reprodutor)"),
    "None" => _pick(english, "Ninguno", "Nenhum"),
    "session settings" => _pick(english, "ajustes de sesión", "configurações das sessões"),
    "learned history" => _pick(english, "historial de aprendizaje", "histórico de aprendizado"),
    "affirmations" => _pick(english, "afirmaciones", "afirmações"),
    "Favorite" => _pick(english, "Favorito", "Favorito"),
    "Saved website favorite" => _pick(english, "Favorito guardado del sitio web", "Favorito salvo do site"),
    "favorite and to-do sessions" => _pick(english, "sesiones favoritas y pendientes", "sessões favoritas e pendentes"),
    "To do" => _pick(english, "Pendiente", "Pendente"),
    "routine cues" => _pick(english, "indicaciones de la rutina", "comandos da rotina"),
    "Historical Human Plus" => _pick(english, "Human Plus histórico", "Human Plus histórico"),
    "Custom cue" => _pick(english, "Indicación personalizada", "Comando personalizado"),
    _ => english,
  };

  /// Preserve platform detail in the established English UI, but do not
  /// leak an English platform error into an explicitly localized screen.
  String pickerFailure(String? detail) =>
      languageTag == 'es' || languageTag == 'pt-BR'
      ? web('The document picker could not read the backup.')
      : detail ?? web('The document picker could not read the backup.');

  String _theme(Object? name) => switch (name) {
    'system' => _pick('system', 'Sistema', 'Sistema'),
    'light' => _pick('light', 'Claro', 'Claro'),
    'dark' => _pick('dark', 'Oscuro', 'Escuro'),
    'black' => _pick('black', 'Negro', 'Preto'),
    _ => name.toString(),
  };

  String savedPreferences(Object? theme, Object? edition, Object? format) {
    final shownTheme = _theme(theme);
    final shownEdition = edition == 'latest'
        ? _pick('latest', 'Más reciente', 'Mais recente')
        : edition.toString();
    return _pick(
      'Theme: $shownTheme · Edition: $shownEdition · Format: $format',
      'Tema: $shownTheme · Edición: $shownEdition · Formato: $format',
      'Tema: $shownTheme · Edição: $shownEdition · Formato: $format',
    );
  }

  String smartMode(Object? mode) => switch (mode) {
    'standard' => _pick('standard', 'Estándar', 'Padrão'),
    'full' => _pick('full', 'Completo', 'Completo'),
    'experienced' => _pick('experienced', 'Con experiencia', 'Experiente'),
    'advanced' => _pick('advanced', 'Avanzado', 'Avançado'),
    _ => mode.toString(),
  };

  String smartDefault(Object? mode) {
    final shown = mode == null ? web('None') : smartMode(mode);
    return _pick('Default: $shown', 'Predeterminado: $shown', 'Padrão: $shown');
  }

  String guideReference(String locale, String fingerprint) => _pick(
    'Guide · $locale · $fingerprint',
    'Guía · $locale · $fingerprint',
    'Guia · $locale · $fingerprint',
  );

  String section(bool hide, String name, int count) => hide
    ? _pick(
      "Hide $name ($count)",
      "Ocultar $name ($count)",
      "Ocultar $name ($count)",
    )
    : _pick(
      "Show $name ($count)",
      "Mostrar $name ($count)",
      "Mostrar $name ($count)",
    );

  String counts(int added, int duplicates, int conflicts) => _pick(
      "$added new · $duplicates already saved · $conflicts conflicts",
      "$added nuevos · $duplicates ya guardados · $conflicts conflictos",
      "$added novos · $duplicates já salvos · $conflicts conflitos",
  );

  String category(String id) => switch (id) {
    'letting-go' => _pick(id, 'Soltar y creencias', 'Desapego e crenças'),
    'self-kindness' => _pick(
      id,
      'Amabilidad contigo y respeto al cuerpo',
      'Gentileza consigo e respeito ao corpo',
    ),
    'confidence' => _pick(
      id,
      'Confianza y límites',
      'Confiança e limites',
    ),
    'calm' => _pick(id, 'Calma y estabilidad', 'Calma e equilíbrio'),
    'purpose' => _pick(id, 'Propósito y valores', 'Propósito e valores'),
    'gratitude' => _pick(
      id,
      'Gratitud y oportunidades',
      'Gratidão e oportunidades',
    ),
    'connection' => _pick(id, 'Amor y amistad', 'Amor e amizade'),
    'creativity' => _pick(id, 'Creatividad', 'Criatividade'),
    'follow-through' => _pick(
      id,
      'Motivación y constancia',
      'Motivação e perseverança',
    ),
    'learning' => _pick(
      id,
      'Aprendizaje y concentración',
      'Aprendizado e foco',
    ),
    'work' => _pick(
      id,
      'Trabajo y colaboración',
      'Trabalho e colaboração',
    ),
    'perspective' => _pick(
      id,
      'Perspectiva y decisiones cotidianas',
      'Perspectiva e escolhas do dia a dia',
    ),
    _ => id,
  };
}
