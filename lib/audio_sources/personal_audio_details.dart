// SPDX-License-Identifier: Apache-2.0
import '../tv_text_input.dart';
import 'package:material_ui/material_ui.dart';
import '../media.dart';
import '../l10n/library_copy.dart';
import '../l10n/strings.dart';

String personalDetailsLabel(BuildContext context)=>switch(Localizations.localeOf(context).languageCode){'es'=>'Editar detalles','pt'=>'Editar detalhes','fr'=>'Modifier les détails','zh'=>'编辑详情',_=>'Edit details'};
String personalBedsLabel(BuildContext context)=>switch(Localizations.localeOf(context).languageCode){'es'=>'Bases Focus personales','pt'=>'Bases Focus pessoais','fr'=>'Fonds Focus personnels','zh'=>'个人 Focus 声底',_=>'Personal Focus beds'};
String personalFocusLabel(BuildContext context,int level)=>switch(Localizations.localeOf(context).languageCode){'es'=>'Focus $level · personal','pt'=>'Focus $level · pessoal','fr'=>'Focus $level · personnel','zh'=>'Focus $level · 个人',_=>'Focus $level · personal'};
/// Actual storage format, not the user's title extension. Only explicit personal tags.
String? personalAudioMetadata(BuildContext context,LocalAudio? audio){
  if(audio==null||audio.role!=MediaRole.signalBed||audio.personalFocusLevel==null)return null;
  final seconds=audio.seconds.round();
  return '${libraryRoleName(ocfStrings(context),audio.role)} · ${audio.extension.toUpperCase()} · ${seconds~/60}:${(seconds%60).toString().padLeft(2,'0')} · ${personalFocusLabel(context,audio.personalFocusLevel!)}';
}
Future<({String title,int? focusLevel})?> editPersonalAudioDetails(BuildContext context,{required String title,required bool signalBed,int? focusLevel})=>showDialog<({String title,int? focusLevel})>(context:context,builder:(_)=>_Details(title:title,signalBed:signalBed,focusLevel:focusLevel));
class _Details extends StatefulWidget{
 const _Details({required this.title,required this.signalBed,this.focusLevel});
 final String title;final bool signalBed;final int? focusLevel;
 @override State<_Details> createState()=>_DetailsState();
}
class _DetailsState extends State<_Details>{
 late final _title=TextEditingController(text:widget.title.length<=120?widget.title:widget.title.substring(0,120));
 late final _level=TextEditingController(text:widget.focusLevel?.toString()??'');
 @override void dispose(){_title.dispose();_level.dispose();super.dispose();}
 @override Widget build(BuildContext context){
  final w=switch(Localizations.localeOf(context).languageCode){
   'es'=>['Nombre del audio','Nivel Focus (opcional)','Etiqueta personal, no una grabación oficial.','Cancelar','Guardar'],
   'pt'=>['Nome do áudio','Nível Focus (opcional)','Etiqueta pessoal, não uma gravação oficial.','Cancelar','Salvar'],
   'fr'=>['Nom de l’audio','Niveau Focus (facultatif)','Étiquette personnelle, pas un enregistrement officiel.','Annuler','Enregistrer'],
   'zh'=>['音频名称','Focus 级别（可选）','个人标签，并非官方录音。','取消','保存'],
   _=>['Audio name','Focus level (optional)','Personal label, not an official recording.','Cancel','Save'],
  };
  final title=_title.text.trim();final raw=_level.text.trim();final level=int.tryParse(raw);
  final valid=title.isNotEmpty&&title.length<=120&&!RegExp(r'[/\\:#\x00-\x1f\x7f]').hasMatch(title)&&(!widget.signalBed||raw.isEmpty||level!=null&&level>=1&&level<=999);
  return AlertDialog(title:Text(personalDetailsLabel(context)),scrollable:true,content:Column(mainAxisSize:MainAxisSize.min,children:[
    televisionTextField(controller:_title,maxLength:120,enableIMEPersonalizedLearning:false,decoration:InputDecoration(labelText:w[0]),onChanged:(_)=>setState((){})),
    if(widget.signalBed)televisionTextField(controller:_level,maxLength:3,keyboardType:TextInputType.number,decoration:InputDecoration(labelText:w[1],helperText:w[2],helperMaxLines:2),onChanged:(_)=>setState((){})),
  ]),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:Text(w[3])),FilledButton(onPressed:valid?()=>Navigator.pop(context,(title:title,focusLevel:widget.signalBed?level:null)):null,child:Text(w[4]))]);
 }
}
