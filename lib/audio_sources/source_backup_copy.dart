// SPDX-License-Identifier: Apache-2.0
import '../tv_text_input.dart';
import 'package:material_ui/material_ui.dart';

/// Localized, private-Preview backup wording. No provider names or user data
/// enter the copy or diagnostic messages.
typedef SourceBackupCopy = ({
  String title, String help, String password, String confirm,
  String unlock, String pending, String included, String invalid,
  String restored, String action,
});

SourceBackupCopy sourceBackupCopy(BuildContext context) =>
    switch (Localizations.localeOf(context).languageCode) {
      'es' => (title:'Proteger fuentes guardadas',help:'Usa una contraseña de al menos 12 caracteres. La necesitarás para restaurar tus fuentes en otro dispositivo. No se puede recuperar.',password:'Contraseña de la copia',confirm:'Repite la contraseña',unlock:'Desbloquear y restaurar fuentes',pending:'Hay fuentes cifradas pendientes de restaurar. Desbloquéalas aquí; tus fuentes actuales no se modificarán.',included:'Incluye las fuentes guardadas protegidas por contraseña al seleccionar Ajustes.',invalid:'No se pudieron desbloquear las fuentes. Comprueba la contraseña; la copia cifrada está intacta.',restored:'Fuentes restauradas sin reemplazar las existentes.',action:'Continuar'),
      'pt' => (title:'Proteger fontes salvas',help:'Use uma senha de pelo menos 12 caracteres. Você precisará dela para restaurar suas fontes em outro dispositivo. Não é possível recuperá-la.',password:'Senha do backup',confirm:'Repita a senha',unlock:'Desbloquear e restaurar fontes',pending:'Há fontes criptografadas aguardando restauração. Desbloqueie-as aqui; suas fontes atuais não serão alteradas.',included:'Inclui as fontes salvas protegidas por senha ao selecionar Configurações.',invalid:'Não foi possível desbloquear as fontes. Verifique a senha; a cópia criptografada permanece intacta.',restored:'Fontes restauradas sem substituir as existentes.',action:'Continuar'),
      'fr' => (title:'Protéger les sources enregistrées',help:'Utilisez un mot de passe d’au moins 12 caractères. Il sera nécessaire pour restaurer vos sources sur un autre appareil. Il ne peut pas être récupéré.',password:'Mot de passe de sauvegarde',confirm:'Répéter le mot de passe',unlock:'Déverrouiller et restaurer les sources',pending:'Des sources chiffrées attendent d’être restaurées. Déverrouillez-les ici ; vos sources actuelles ne seront pas modifiées.',included:'Les sources enregistrées sont protégées par mot de passe lorsque Réglages est sélectionné.',invalid:'Impossible de déverrouiller les sources. Vérifiez le mot de passe ; la copie chiffrée reste intacte.',restored:'Sources restaurées sans remplacer les sources existantes.',action:'Continuer'),
      'zh' => (title:'保护已保存的来源',help:'请使用至少 12 个字符的密码。在另一台设备上恢复来源时需要此密码。密码无法找回。',password:'备份密码',confirm:'再次输入密码',unlock:'解锁并恢复来源',pending:'有加密来源等待恢复。请在此解锁；现有来源不会被修改。',included:'选择设置时包含受密码保护的已保存来源。',invalid:'无法解锁来源。请检查密码；加密副本保持不变。',restored:'来源已恢复，未替换现有来源。',action:'继续'),
      _ => (title:'Protect saved Sources',help:'Use a password of at least 12 characters. You will need it to restore your Sources on another device. It cannot be recovered.',password:'Backup password',confirm:'Repeat password',unlock:'Unlock and restore Sources',pending:'An encrypted Sources backup is waiting to be restored. Unlock it here; your existing Sources will not be replaced.',included:'Saved Sources are password-protected when Settings is selected.',invalid:'Could not unlock Sources. Check the password; the encrypted copy is intact.',restored:'Sources restored without replacing existing Sources.',action:'Continue'),
    };

Future<String?> promptSourceBackupPassword(BuildContext context,{required bool creating}) =>
    showDialog<String>(context:context,builder:(_)=>_SourceBackupPasswordDialog(creating:creating));

class _SourceBackupPasswordDialog extends StatefulWidget {
  const _SourceBackupPasswordDialog({required this.creating});
  final bool creating;
  @override State<_SourceBackupPasswordDialog> createState()=>_SourceBackupPasswordDialogState();
}

class _SourceBackupPasswordDialogState extends State<_SourceBackupPasswordDialog> {
  final _password=TextEditingController(), _confirm=TextEditingController();
  bool get _valid=>_password.text.length>=12&&_password.text.length<=256&&
      (!widget.creating||_password.text==_confirm.text);
  @override void dispose(){_password.clear();_confirm.clear();_password.dispose();_confirm.dispose();super.dispose();}
  @override Widget build(BuildContext context){
    final copy=sourceBackupCopy(context);
    Widget field(TextEditingController controller,String name)=>televisionTextField(
      controller:controller,obscureText:true,autocorrect:false,enableSuggestions:false,
      maxLength:256,decoration:InputDecoration(labelText:name),onChanged:(_)=>setState((){}));
    return AlertDialog(title:Text(widget.creating?copy.title:copy.unlock),scrollable:true,
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        if(widget.creating)Text(copy.help),
        field(_password,copy.password),if(widget.creating)field(_confirm,copy.confirm)]),
      actions:[TextButton(onPressed:()=>Navigator.pop(context),child:Text(MaterialLocalizations.of(context).cancelButtonLabel)),
        FilledButton(onPressed:_valid?()=>Navigator.pop(context,_password.text):null,child:Text(copy.action))]);
  }
}
