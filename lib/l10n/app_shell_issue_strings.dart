// SPDX-License-Identifier: Apache-2.0
import '../app_shell_issue.dart';
import 'app_localizations.dart';

/// Localization is resolved at the point of display, including after
/// startup and when a saved message stays on screen during a locale change.
String? appShellFeedback(AppLocalizations copy, Object? feedback) {
  if (feedback == null || feedback is String) return feedback as String?;
  final issue = feedback as AppShellIssue;
  final path = issue.path;
  return switch (copy.localeName.replaceAll('_', '-')) {
    'es' => switch (issue.kind) {
      AppShellIssueKind.nativeAudioUnavailable =>
        'El audio nativo no está disponible en esta compilación.',
      AppShellIssueKind.welcomeChoiceNotSaved =>
        'No se pudo guardar tu elección. Inténtalo de nuevo.',
      AppShellIssueKind.personalLearnedWriteFailed =>
        'No se pudo guardar el progreso de aprendizaje de esta función.',
      AppShellIssueKind.officialLearnedWriteFailed => 'No se pudo marcar como aprendida en este dispositivo la grabación completada.',
      AppShellIssueKind.storageInUse => 'El almacenamiento de OCF ya está abierto en otra ventana. Usa esa ventana o ciérrala primero.',
      AppShellIssueKind.storageOpenFailed =>
        'No se pudo abrir el almacenamiento local de audio.',
      AppShellIssueKind.dataLocationUnreadable =>
        'No se puede leer el registro de ubicación de datos de la app.',
      AppShellIssueKind.dataFolderUnavailable =>
        'La carpeta de datos de la app no está disponible: $path. Vuelve a conectar su unidad y reinicia OCF.',
      AppShellIssueKind.dataFolderCopied =>
        'Se copiaron los datos de la app. La carpeta anterior se conservó en $path.',
      AppShellIssueKind.workingMixTimingInvalid => copy.workingMixTimingInvalid,
      AppShellIssueKind.workingMixSaveFailed => copy.workingMixSaveFailed,
      AppShellIssueKind.dataFolderSwitchFailed =>
        'No se pudo cambiar la carpeta de datos de la app. OCF sigue usando $path. Comprueba el destino y reinicia la app o cancela el cambio.',
    },
    'pt-BR' => switch (issue.kind) {
      AppShellIssueKind.nativeAudioUnavailable =>
        'O áudio nativo não está disponível nesta compilação.',
      AppShellIssueKind.welcomeChoiceNotSaved =>
        'Não foi possível salvar sua escolha. Tente de novo.',
      AppShellIssueKind.personalLearnedWriteFailed =>
        'Não foi possível salvar o progresso de aprendizado desta função.',
      AppShellIssueKind.officialLearnedWriteFailed => 'Não foi possível marcar a gravação concluída como aprendida neste dispositivo.',
      AppShellIssueKind.storageInUse => 'O armazenamento do OCF já está aberto em outra janela. Use essa janela ou feche-a primeiro.',
      AppShellIssueKind.storageOpenFailed =>
        'Não foi possível abrir o armazenamento local de áudio.',
      AppShellIssueKind.dataLocationUnreadable =>
        'Não foi possível ler o registro de localização dos dados do app.',
      AppShellIssueKind.dataFolderUnavailable =>
        'A pasta de dados do app não está disponível: $path. Reconecte a unidade e reinicie o OCF.',
      AppShellIssueKind.dataFolderCopied =>
        'Os dados do app foram copiados. A pasta anterior foi mantida em $path.',
      AppShellIssueKind.workingMixTimingInvalid => copy.workingMixTimingInvalid,
      AppShellIssueKind.workingMixSaveFailed => copy.workingMixSaveFailed,
      AppShellIssueKind.dataFolderSwitchFailed =>
        'Não foi possível mudar a pasta de dados do app. O OCF continua usando $path. Confira o destino e reinicie o app ou cancele a alteração.',
    },
    _ => issue.english,
  };
}
