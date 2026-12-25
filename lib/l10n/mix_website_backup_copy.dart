// SPDX-License-Identifier: Apache-2.0

/// Presentation only: serialized backup and working-mix data are unchanged.
class MixWebsiteBackupCopy {
  const MixWebsiteBackupCopy(this.languageTag);

  final String languageTag;

  String _pick(String english, String spanish, String portuguese, String french) =>
      switch (languageTag) {
        'es' => spanish,
        'pt-BR' => portuguese,
        'fr' => french,
        _ => english,
      };

  String web(String english) => switch (english) {
    "Website backups" => _pick(english, "Copias de seguridad del sitio web", "Backups do site", "Sauvegardes du site web"),
    "OCF website backups" => _pick(english, "Copias de seguridad del sitio web de OCF", "Backups do site do OCF", "Sauvegardes du site OCF"),
    "Bring your OCF website data into the app from a backup file. Nothing is uploaded." => _pick(english, "Importa a la app los datos del sitio web de OCF desde una copia de seguridad. No se sube nada.", "Importe os dados do site do OCF para o app a partir de um arquivo de backup. Nada é enviado.", "Importez vos données du site OCF dans l’application à partir d’un fichier de sauvegarde. Rien n’est téléversé."),
    "Choose website backup" => _pick(english, "Elegir copia de seguridad del sitio web", "Escolher backup do site", "Choisir une sauvegarde du site"),
    "Checking backup" => _pick(english, "Revisando la copia de seguridad", "Verificando backup", "Vérification de la sauvegarde"),
    "Could not import this backup. Check the file or review it again. Saved data was not replaced." => _pick(english, "No se pudo importar esta copia de seguridad. Comprueba el archivo o vuelve a revisarlo. Los datos guardados no se reemplazaron.", "Não foi possível importar este backup. Verifique o arquivo ou revise-o novamente. Os dados salvos não foram substituídos.", "Impossible d’importer cette sauvegarde. Vérifiez le fichier ou examinez-le de nouveau. Les données enregistrées n’ont pas été remplacées."),
    "The document picker could not read the backup." => _pick(english, "El selector de documentos no pudo leer la copia de seguridad.", "O seletor de documentos não conseguiu ler o backup.", "Le sélecteur de documents n’a pas pu lire la sauvegarde."),
    "Could not finish the backup action." => _pick(english, "No se pudo completar la operación de copia de seguridad.", "Não foi possível concluir a operação de backup.", "Impossible de terminer l’opération de sauvegarde."),
    "Website backup reviewed and saved on this device." => _pick(english, "Copia de seguridad del sitio web revisada y guardada en este dispositivo.", "Backup do site revisado e salvo neste dispositivo.", "Sauvegarde du site vérifiée et enregistrée sur cet appareil."),
    "Official Human Plus preparation" => _pick(english, "Preparación oficial de Human Plus", "Preparação oficial do Human Plus", "Préparation officielle Human Plus"),
    "OCF Preparation Learning" => _pick(english, "Aprendizaje de preparación de OCF", "Aprendizado da preparação do OCF", "Apprentissage de la préparation OCF"),
    "Unknown entry" => _pick(english, "Elemento desconocido", "Item desconhecido", "Élément inconnu"),
    "Private library" => _pick(english, "Biblioteca privada", "Biblioteca particular", "Bibliothèque privée"),
    "Site and audio preferences" => _pick(english, "Preferencias del sitio y del audio", "Preferências do site e de áudio", "Préférences du site et de l’audio"),
    "Smart Play settings" => _pick(english, "Ajustes de Smart Play", "Configurações do Smart Play", "Paramètres de Lecture intelligente"),
    "Site backup" => _pick(english, "Copia de seguridad del sitio", "Backup do site", "Sauvegarde du site"),
    "Existing items stay. A conflicting personal line is kept as a separate copy." => _pick(english, "Los elementos existentes se conservan. Si hay un conflicto con una frase personal, se guarda una copia aparte.", "Os itens existentes são mantidos. Se houver conflito com uma frase pessoal, uma cópia separada é mantida.", "Les éléments existants sont conservés. En cas de conflit, une phrase personnelle est conservée sous forme de copie distincte."),
    "Site and audio preferences are kept for review. You can apply a supported theme separately. Edition and format will not change." => _pick(english, "Las preferencias del sitio y del audio se conservan para revisarlas. Puedes aplicar por separado un tema compatible. La edición y el formato no cambiarán.", "As preferências do site e do áudio são mantidas para revisão. Você pode aplicar um tema compatível separadamente. A edição e o formato não mudarão.", "Les préférences du site et de l’audio sont conservées pour vérification. Vous pouvez appliquer séparément un thème compatible. L’édition et le format ne changeront pas."),
    "Web Smart Play selections are kept for review, not automatically applied to the player." => _pick(english, "Las selecciones de Smart Play del sitio se conservan para revisarlas y no se aplican automáticamente al reproductor.", "As escolhas do Smart Play do site são mantidas para revisão e não são aplicadas automaticamente ao reprodutor.", "Les choix de Lecture intelligente du site sont conservés pour vérification et ne sont pas automatiquement appliqués au lecteur."),
    "Replace conflicting copies of imported website settings" => _pick(english, "Reemplazar copias en conflicto de los ajustes importados del sitio", "Substituir cópias conflitantes das configurações importadas do site", "Remplacer les copies en conflit des réglages importés du site"),
    "Does not replace native audio settings or learned history." => _pick(english, "No reemplaza los ajustes de audio de la app ni el historial de aprendizaje.", "Não substitui as configurações de áudio do app nem o histórico de aprendizado.", "Ne remplace ni les réglages audio de l’application ni l’historique d’apprentissage."),
    "Confirm import" => _pick(english, "Confirmar importación", "Confirmar importação", "Confirmer l’importation"),
    "Cancel import" => _pick(english, "Cancelar importación", "Cancelar importação", "Annuler l’importation"),
    "This is a backup summary. Edit your cues in Play → My Morning and your personal lines in Play → Affirmations." => _pick(english, "Este es un resumen de la copia de seguridad. Edita tus indicaciones en Reproducir → Mi mañana y tus frases personales en Reproducir → Afirmaciones.", "Este é um resumo do backup. Edite seus comandos em Reproduzir → Minha manhã e suas frases pessoais em Reproduzir → Afirmações.", "Il s’agit d’un résumé de sauvegarde. Modifiez vos consignes dans Lecture → Mon matin et vos phrases personnelles dans Lecture → Affirmations."),
    "Saved website settings" => _pick(english, "Ajustes guardados del sitio web", "Configurações salvas do site", "Réglages du site enregistrés"),
    "This theme is saved as a preference from the website. It is not available in the app." => _pick(english, "Este tema se guarda como preferencia del sitio web. No está disponible en la app.", "Este tema foi salvo como preferência do site. Ele não está disponível no app.", "Ce thème est enregistré comme une préférence du site. Il n’est pas disponible dans l’application."),
    "Use this theme in the app" => _pick(english, "Usar este tema en la app", "Usar este tema no app", "Utiliser ce thème dans l’application"),
    "Saved website Smart Play selections (not active in the player)" => _pick(english, "Selecciones guardadas de Smart Play del sitio web (no están activas en el reproductor)", "Escolhas salvas do Smart Play do site (não estão ativas no reprodutor)", "Choix de Lecture intelligente du site enregistrés (non actifs dans le lecteur)"),
    "None" => _pick(english, "Ninguno", "Nenhum", "Aucun"),
    "session settings" => _pick(english, "ajustes de sesión", "configurações das sessões", "réglages de séances"),
    "learned history" => _pick(english, "historial de aprendizaje", "histórico de aprendizado", "historique d’apprentissage"),
    "affirmations" => _pick(english, "afirmaciones", "afirmações", "affirmations"),
    "Favorite" => _pick(english, "Favorito", "Favorito", "Favori"),
    "Saved website favorite" => _pick(english, "Favorito guardado del sitio web", "Favorito salvo do site", "Favori enregistré depuis le site"),
    "favorite and to-do sessions" => _pick(english, "sesiones favoritas y pendientes", "sessões favoritas e pendentes", "séances favorites et à faire"),
    "To do" => _pick(english, "Pendiente", "Pendente", "À faire"),
    "routine cues" => _pick(english, "indicaciones de la rutina", "comandos da rotina", "consignes de routine"),
    "Historical Human Plus" => _pick(english, "Human Plus histórico", "Human Plus histórico", "Human Plus historique"),
    "Custom cue" => _pick(english, "Indicación personalizada", "Comando personalizado", "Consigne personnalisée"),
    _ => english,
  };

  /// Preserve platform detail in the established English UI, but do not
  /// leak an English platform error into an explicitly localized screen.
  String pickerFailure(String? detail) =>
      languageTag == 'es' || languageTag == 'pt-BR' || languageTag == 'fr'
      ? web('The document picker could not read the backup.')
      : detail ?? web('The document picker could not read the backup.');

  String _theme(Object? name) => switch (name) {
    'system' => _pick('system', 'Sistema', 'Sistema', "Système"),
    'light' => _pick('light', 'Claro', 'Claro', "Clair"),
    'dark' => _pick('dark', 'Oscuro', 'Escuro', "Sombre"),
    'black' => _pick('black', 'Negro', 'Preto', "Noir"),
    _ => name.toString(),
  };

  String savedPreferences(Object? theme, Object? edition, Object? format) {
    final shownTheme = _theme(theme);
    final shownEdition = edition == 'latest'
        ? _pick('latest', 'Más reciente', 'Mais recente', "dernière version")
        : edition.toString();
    return _pick(
      'Theme: $shownTheme · Edition: $shownEdition · Format: $format',
      'Tema: $shownTheme · Edición: $shownEdition · Formato: $format',
      'Tema: $shownTheme · Edição: $shownEdition · Formato: $format',
      "Thème : $shownTheme · Édition : $shownEdition · Format : $format",
    );
  }

  String smartMode(Object? mode) => switch (mode) {
    'standard' => _pick('standard', 'Estándar', 'Padrão', "Standard"),
    'full' => _pick('full', 'Completo', 'Completo', "Complet"),
    'experienced' => _pick('experienced', 'Con experiencia', 'Experiente', "Avec expérience"),
    'advanced' => _pick('advanced', 'Avanzado', 'Avançado', "Avancé"),
    _ => mode.toString(),
  };

  String smartDefault(Object? mode) {
    final shown = mode == null ? web('None') : smartMode(mode);
    return _pick('Default: $shown', 'Predeterminado: $shown', 'Padrão: $shown', "Par défaut : $shown");
  }

  String guideReference(String locale, String fingerprint) => _pick(
    'Guide · $locale · $fingerprint',
    'Guía · $locale · $fingerprint',
    'Guia · $locale · $fingerprint',
      "Guide · $locale · $fingerprint",
  );

  String section(bool hide, String name, int count) => hide
    ? _pick(
      "Hide $name ($count)",
      "Ocultar $name ($count)",
      "Ocultar $name ($count)",
      "Masquer $name ($count)",
    )
    : _pick(
      "Show $name ($count)",
      "Mostrar $name ($count)",
      "Mostrar $name ($count)",
      "Afficher $name ($count)",
    );

  String counts(int added, int duplicates, int conflicts) => _pick(
      "$added new · $duplicates already saved · $conflicts conflicts",
      "$added nuevos · $duplicates ya guardados · $conflicts conflictos",
      "$added novos · $duplicates já salvos · $conflicts conflitos",
      "$added nouveaux · $duplicates déjà enregistrés · $conflicts conflits",
  );

  String category(String id) => switch (id) {
    'letting-go' => _pick(id, 'Soltar y creencias', 'Desapego e crenças', "Lâcher prise et croyances"),
    'self-kindness' => _pick(
      id,
      'Amabilidad contigo y respeto al cuerpo',
      'Gentileza consigo e respeito ao corpo',
      "Bienveillance envers soi et respect du corps",
    ),
    'confidence' => _pick(
      id,
      'Confianza y límites',
      'Confiança e limites',
      "Confiance et limites",
    ),
    'calm' => _pick(id, 'Calma y estabilidad', 'Calma e equilíbrio', "Calme et stabilité"),
    'purpose' => _pick(id, 'Propósito y valores', 'Propósito e valores', "Objectifs et valeurs"),
    'gratitude' => _pick(
      id,
      'Gratitud y oportunidades',
      'Gratidão e oportunidades',
      "Gratitude et possibilités",
    ),
    'connection' => _pick(id, 'Amor y amistad', 'Amor e amizade', "Amour et amitié"),
    'creativity' => _pick(id, 'Creatividad', 'Criatividade', "Créativité"),
    'follow-through' => _pick(
      id,
      'Motivación y constancia',
      'Motivação e perseverança',
      "Motivation et persévérance",
    ),
    'learning' => _pick(
      id,
      'Aprendizaje y concentración',
      'Aprendizado e foco',
      "Apprentissage et concentration",
    ),
    'work' => _pick(
      id,
      'Trabajo y colaboración',
      'Trabalho e colaboração',
      "Travail et collaboration",
    ),
    'perspective' => _pick(
      id,
      'Perspectiva y decisiones cotidianas',
      'Perspectiva e escolhas do dia a dia',
      "Perspective et choix quotidiens",
    ),
    _ => id,
  };
}
