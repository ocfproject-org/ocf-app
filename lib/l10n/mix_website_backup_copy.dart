// SPDX-License-Identifier: Apache-2.0

/// Presentation only: serialized backup and working-mix data are unchanged.
class MixWebsiteBackupCopy {
  const MixWebsiteBackupCopy(this.languageTag);

  final String languageTag;

  String _pick(String english, String spanish, String portuguese, String french, String chinese) =>
      switch (languageTag) {
        'es' => spanish,
        'pt-BR' => portuguese,
        'fr' => french,
        'zh-Hans' => chinese,
        _ => english,
      };

  String web(String english) => switch (english) {
    "Website backups" => _pick(english, "Copias de seguridad del sitio web", "Backups do site", "Sauvegardes du site web", "网站备份"),
    "OCF website backups" => _pick(english, "Copias de seguridad del sitio web de OCF", "Backups do site do OCF", "Sauvegardes du site OCF", "OCF 网站备份"),
    "Bring your OCF website data into the app from a backup file. Nothing is uploaded." => _pick(english, "Importa a la app los datos del sitio web de OCF desde una copia de seguridad. No se sube nada.", "Importe os dados do site do OCF para o app a partir de um arquivo de backup. Nada é enviado.", "Importez vos données du site OCF dans l’application à partir d’un fichier de sauvegarde. Rien n’est téléversé.", "将 OCF 网站数据从备份文件导入应用。不会上传任何内容。"),
    "Choose website backup" => _pick(english, "Elegir copia de seguridad del sitio web", "Escolher backup do site", "Choisir une sauvegarde du site", "选择网站备份"),
    "Checking backup" => _pick(english, "Revisando la copia de seguridad", "Verificando backup", "Vérification de la sauvegarde", "正在检查备份"),
    "Could not import this backup. Check the file or review it again. Saved data was not replaced." => _pick(english, "No se pudo importar esta copia de seguridad. Comprueba el archivo o vuelve a revisarlo. Los datos guardados no se reemplazaron.", "Não foi possível importar este backup. Verifique o arquivo ou revise-o novamente. Os dados salvos não foram substituídos.", "Impossible d’importer cette sauvegarde. Vérifiez le fichier ou examinez-le de nouveau. Les données enregistrées n’ont pas été remplacées.", "无法导入此备份。请检查文件或再次审核。已保存的数据未被替换。"),
    "The document picker could not read the backup." => _pick(english, "El selector de documentos no pudo leer la copia de seguridad.", "O seletor de documentos não conseguiu ler o backup.", "Le sélecteur de documents n’a pas pu lire la sauvegarde.", "文件选择器无法读取备份。"),
    "Could not finish the backup action." => _pick(english, "No se pudo completar la operación de copia de seguridad.", "Não foi possível concluir a operação de backup.", "Impossible de terminer l’opération de sauvegarde.", "无法完成备份操作。"),
    "Website backup reviewed and saved on this device." => _pick(english, "Copia de seguridad del sitio web revisada y guardada en este dispositivo.", "Backup do site revisado e salvo neste dispositivo.", "Sauvegarde du site vérifiée et enregistrée sur cet appareil.", "网站备份已审核并保存在此设备上。"),
    "Official Human Plus preparation" => _pick(english, "Preparación oficial de Human Plus", "Preparação oficial do Human Plus", "Préparation officielle Human Plus", "官方 Human Plus 准备"),
    "OCF Preparation Learning" => _pick(english, "Aprendizaje de preparación de OCF", "Aprendizado da preparação do OCF", "Apprentissage de la préparation OCF", "OCF 准备学习"),
    "Unknown entry" => _pick(english, "Elemento desconocido", "Item desconhecido", "Élément inconnu", "未知条目"),
    "Private library" => _pick(english, "Biblioteca privada", "Biblioteca particular", "Bibliothèque privée", "私人媒体库"),
    "Site and audio preferences" => _pick(english, "Preferencias del sitio y del audio", "Preferências do site e de áudio", "Préférences du site et de l’audio", "网站和音频偏好设置"),
    "Smart Play settings" => _pick(english, "Ajustes de Smart Play", "Configurações do Smart Play", "Paramètres de Lecture intelligente", "智能播放设置"),
    "Site backup" => _pick(english, "Copia de seguridad del sitio", "Backup do site", "Sauvegarde du site", "网站备份"),
    "Existing items stay. A conflicting personal line is kept as a separate copy." => _pick(english, "Los elementos existentes se conservan. Si hay un conflicto con una frase personal, se guarda una copia aparte.", "Os itens existentes são mantidos. Se houver conflito com uma frase pessoal, uma cópia separada é mantida.", "Les éléments existants sont conservés. En cas de conflit, une phrase personnelle est conservée sous forme de copie distincte.", "现有项目保留。发生冲突的个人肯定语将作为独立副本保留。"),
    "Site and audio preferences are kept for review. You can apply a supported theme separately. Edition and format will not change." => _pick(english, "Las preferencias del sitio y del audio se conservan para revisarlas. Puedes aplicar por separado un tema compatible. La edición y el formato no cambiarán.", "As preferências do site e do áudio são mantidas para revisão. Você pode aplicar um tema compatível separadamente. A edição e o formato não mudarão.", "Les préférences du site et de l’audio sont conservées pour vérification. Vous pouvez appliquer séparément un thème compatible. L’édition et le format ne changeront pas.", "网站和音频偏好设置保留供审核。可以单独应用受支持的主题。版本和格式不会更改。"),
    "Web Smart Play selections are kept for review, not automatically applied to the player." => _pick(english, "Las selecciones de Smart Play del sitio se conservan para revisarlas y no se aplican automáticamente al reproductor.", "As escolhas do Smart Play do site são mantidas para revisão e não são aplicadas automaticamente ao reprodutor.", "Les choix de Lecture intelligente du site sont conservés pour vérification et ne sont pas automatiquement appliqués au lecteur.", "网站智能播放选项保留供审核，不会自动应用于播放器。"),
    "Replace conflicting copies of imported website settings" => _pick(english, "Reemplazar copias en conflicto de los ajustes importados del sitio", "Substituir cópias conflitantes das configurações importadas do site", "Remplacer les copies en conflit des réglages importés du site", "替换有冲突的已导入网站设置副本"),
    "Does not replace native audio settings or learned history." => _pick(english, "No reemplaza los ajustes de audio de la app ni el historial de aprendizaje.", "Não substitui as configurações de áudio do app nem o histórico de aprendizado.", "Ne remplace ni les réglages audio de l’application ni l’historique d’apprentissage.", "不替换原生音频设置或掌握历史。"),
    "Confirm import" => _pick(english, "Confirmar importación", "Confirmar importação", "Confirmer l’importation", "确认导入"),
    "Cancel import" => _pick(english, "Cancelar importación", "Cancelar importação", "Annuler l’importation", "取消导入"),
    "This is a backup summary. Edit your cues in Play → My Morning and your personal lines in Play → Affirmations." => _pick(english, "Este es un resumen de la copia de seguridad. Edita tus indicaciones en Reproducir → Mi mañana y tus frases personales en Reproducir → Afirmaciones.", "Este é um resumo do backup. Edite seus comandos em Reproduzir → Minha manhã e suas frases pessoais em Reproduzir → Afirmações.", "Il s’agit d’un résumé de sauvegarde. Modifiez vos consignes dans Lecture → Mon matin et vos phrases personnelles dans Lecture → Affirmations.", "这是备份摘要。在播放 → 我的早晨中编辑提示词，在播放 → 肯定语中编辑个人肯定语。"),
    "Saved website settings" => _pick(english, "Ajustes guardados del sitio web", "Configurações salvas do site", "Réglages du site enregistrés", "已保存的网站设置"),
    "This theme is saved as a preference from the website. It is not available in the app." => _pick(english, "Este tema se guarda como preferencia del sitio web. No está disponible en la app.", "Este tema foi salvo como preferência do site. Ele não está disponível no app.", "Ce thème est enregistré comme une préférence du site. Il n’est pas disponible dans l’application.", "此主题作为网站偏好设置保存，在应用中不可用。"),
    "Use this theme in the app" => _pick(english, "Usar este tema en la app", "Usar este tema no app", "Utiliser ce thème dans l’application", "在应用中使用此主题"),
    "Saved website Smart Play selections (not active in the player)" => _pick(english, "Selecciones guardadas de Smart Play del sitio web (no están activas en el reproductor)", "Escolhas salvas do Smart Play do site (não estão ativas no reprodutor)", "Choix de Lecture intelligente du site enregistrés (non actifs dans le lecteur)", "已保存的网站智能播放选项（播放器中未启用）"),
    "None" => _pick(english, "Ninguno", "Nenhum", "Aucun", "无"),
    "session settings" => _pick(english, "ajustes de sesión", "configurações das sessões", "réglages de séances", "会话设置"),
    "learned history" => _pick(english, "historial de aprendizaje", "histórico de aprendizado", "historique d’apprentissage", "掌握历史"),
    "affirmations" => _pick(english, "afirmaciones", "afirmações", "affirmations", "肯定语"),
    "Favorite" => _pick(english, "Favorito", "Favorito", "Favori", "收藏"),
    "Saved website favorite" => _pick(english, "Favorito guardado del sitio web", "Favorito salvo do site", "Favori enregistré depuis le site", "已保存的网站收藏"),
    "favorite and to-do sessions" => _pick(english, "sesiones favoritas y pendientes", "sessões favoritas e pendentes", "séances favorites et à faire", "收藏和待完成的会话"),
    "To do" => _pick(english, "Pendiente", "Pendente", "À faire", "待完成"),
    "routine cues" => _pick(english, "indicaciones de la rutina", "comandos da rotina", "consignes de routine", "流程提示词"),
    "Historical Human Plus" => _pick(english, "Human Plus histórico", "Human Plus histórico", "Human Plus historique", "历史 Human Plus"),
    "Custom cue" => _pick(english, "Indicación personalizada", "Comando personalizado", "Consigne personnalisée", "自定义提示词"),
    _ => english,
  };

  /// Preserve platform detail in the established English UI, but do not
  /// leak an English platform error into an explicitly localized screen.
  String pickerFailure(String? detail) =>
      languageTag == 'es' || languageTag == 'pt-BR' || languageTag == 'fr' || languageTag == 'zh-Hans'
      ? web('The document picker could not read the backup.')
      : detail ?? web('The document picker could not read the backup.');

  String _theme(Object? name) => switch (name) {
    'system' => _pick('system', 'Sistema', 'Sistema', "Système", "跟随系统"),
    'light' => _pick('light', 'Claro', 'Claro', "Clair", "浅色"),
    'dark' => _pick('dark', 'Oscuro', 'Escuro', "Sombre", "深色"),
    'black' => _pick('black', 'Negro', 'Preto', "Noir", "黑色"),
    _ => name.toString(),
  };

  String savedPreferences(Object? theme, Object? edition, Object? format) {
    final shownTheme = _theme(theme);
    final shownEdition = edition == 'latest'
        ? _pick('latest', 'Más reciente', 'Mais recente', "dernière version", "最新版本")
        : edition.toString();
    return _pick(
      'Theme: $shownTheme · Edition: $shownEdition · Format: $format',
      'Tema: $shownTheme · Edición: $shownEdition · Formato: $format',
      'Tema: $shownTheme · Edição: $shownEdition · Formato: $format',
      "Thème : $shownTheme · Édition : $shownEdition · Format : $format", "主题：$shownTheme · 版本：$shownEdition · 格式：$format",
    );
  }

  String smartMode(Object? mode) => switch (mode) {
    'standard' => _pick('standard', 'Estándar', 'Padrão', "Standard", "标准"),
    'full' => _pick('full', 'Completo', 'Completo', "Complet", "完整"),
    'experienced' => _pick('experienced', 'Con experiencia', 'Experiente', "Avec expérience", "有经验"),
    'advanced' => _pick('advanced', 'Avanzado', 'Avançado', "Avancé", "高级"),
    _ => mode.toString(),
  };

  String smartDefault(Object? mode) {
    final shown = mode == null ? web('None') : smartMode(mode);
    return _pick('Default: $shown', 'Predeterminado: $shown', 'Padrão: $shown', "Par défaut : $shown", "默认：$shown");
  }

  String guideReference(String locale, String fingerprint) => _pick(
    'Guide · $locale · $fingerprint',
    'Guía · $locale · $fingerprint',
    'Guia · $locale · $fingerprint',
      "Guide · $locale · $fingerprint", "指南 · $locale · $fingerprint",
  );

  String section(bool hide, String name, int count) => hide
    ? _pick(
      "Hide $name ($count)",
      "Ocultar $name ($count)",
      "Ocultar $name ($count)",
      "Masquer $name ($count)", "隐藏 $name（$count）",
    )
    : _pick(
      "Show $name ($count)",
      "Mostrar $name ($count)",
      "Mostrar $name ($count)",
      "Afficher $name ($count)", "显示 $name（$count）",
    );

  String counts(int added, int duplicates, int conflicts) => _pick(
      "$added new · $duplicates already saved · $conflicts conflicts",
      "$added nuevos · $duplicates ya guardados · $conflicts conflictos",
      "$added novos · $duplicates já salvos · $conflicts conflitos",
      "$added nouveaux · $duplicates déjà enregistrés · $conflicts conflits", "新增 $added · 已保存 $duplicates · 冲突 $conflicts",
  );

  String category(String id) => switch (id) {
    'letting-go' => _pick(id, 'Soltar y creencias', 'Desapego e crenças', "Lâcher prise et croyances", "放下与信念"),
    'self-kindness' => _pick(
      id,
      'Amabilidad contigo y respeto al cuerpo',
      'Gentileza consigo e respeito ao corpo',
      "Bienveillance envers soi et respect du corps", "善待自己与尊重身体",
    ),
    'confidence' => _pick(
      id,
      'Confianza y límites',
      'Confiança e limites',
      "Confiance et limites", "自信与界限",
    ),
    'calm' => _pick(id, 'Calma y estabilidad', 'Calma e equilíbrio', "Calme et stabilité", "平静与稳定"),
    'purpose' => _pick(id, 'Propósito y valores', 'Propósito e valores', "Objectifs et valeurs", "目标与价值观"),
    'gratitude' => _pick(
      id,
      'Gratitud y oportunidades',
      'Gratidão e oportunidades',
      "Gratitude et possibilités", "感恩与机遇",
    ),
    'connection' => _pick(id, 'Amor y amistad', 'Amor e amizade', "Amour et amitié", "爱与友谊"),
    'creativity' => _pick(id, 'Creatividad', 'Criatividade', "Créativité", "创造力"),
    'follow-through' => _pick(
      id,
      'Motivación y constancia',
      'Motivação e perseverança',
      "Motivation et persévérance", "动力与坚持行动",
    ),
    'learning' => _pick(
      id,
      'Aprendizaje y concentración',
      'Aprendizado e foco',
      "Apprentissage et concentration", "学习与专注",
    ),
    'work' => _pick(
      id,
      'Trabajo y colaboración',
      'Trabalho e colaboração',
      "Travail et collaboration", "工作与团队协作",
    ),
    'perspective' => _pick(
      id,
      'Perspectiva y decisiones cotidianas',
      'Perspectiva e escolhas do dia a dia',
      "Perspective et choix quotidiens", "视角与日常选择",
    ),
    _ => id,
  };
}
