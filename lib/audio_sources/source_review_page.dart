// SPDX-License-Identifier: Apache-2.0
import '../tv_text_input.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/audio_sources/link_review.dart';
import 'package:ocf_preview/audio_sources/provider.dart';
import 'package:ocf_preview/audio_sources/source_privacy_copy.dart';

/// Ephemeral handoff only. No serialization, logs, restoration or provider IO.
class ReviewedSourceAccess {
  const ReviewedSourceAccess(this.review, this.access);
  final SourceLinkReview review;
  final SourceAccessInput access;
  @override String toString() => 'ReviewedSourceAccess(<redacted>)';
}

/// The caller supplies the actual browse route and protected bookmark store.
/// Nothing is opened or saved on paste or local review. This page is never an
/// admission gate; the normal app may only expose it after private capability.
class SourceReviewPage extends StatefulWidget {
  const SourceReviewPage({super.key, required this.registry,
    required this.onBrowse, required this.onSave, this.relink=false});
  final bool relink;
  final SourceProviderRegistry registry;
  final Future<void> Function(ReviewedSourceAccess) onBrowse;
  final Future<void> Function(List<ReviewedSourceAccess>) onSave;
  @override State<SourceReviewPage> createState() => _SourceReviewPageState();
}

class _ReviewRow {
  _ReviewRow(this.review) : label=TextEditingController(text: review.label ?? ''),
    access=TextEditingController();
  final SourceLinkReview review;
  final TextEditingController label, access;
  bool selected=true;
  ReviewedSourceAccess value() {
    review.label=label.text.trim().isEmpty ? null : label.text.trim();
    return ReviewedSourceAccess(review, switch(review.requirement) {
      SourceAccessRequirement.embeddedKey => const SourceAccessInput(),
      SourceAccessRequirement.separateKey => SourceAccessInput(key: access.text.trim()),
      SourceAccessRequirement.password => SourceAccessInput(password: access.text),
    });
  }
  void dispose() { label.clear(); access.clear(); label.dispose(); access.dispose(); }
}

class _SourceReviewPageState extends State<SourceReviewPage> {
  final _paste=TextEditingController();
  List<_ReviewRow> _rows=[];
  bool _busy=false;
  bool _error=false;
  SourceFailure? _failure;
  bool _empty=false;
  // Same field order in all five admitted locales. No fallback within them.
  static const _copy=<String,List<String>>{
    'en':['Sources','Paste folder links','Review links','Label','Folder key','Share password','Browse once','Save selected sources','No supported folder links found.','Could not complete the action. Check access and try again.','Select source','Provide the required access value.','Link review stays on this device. Audio is not downloaded during browsing.'],
    'es':['Fuentes','Pegar enlaces de carpetas','Revisar enlaces','Etiqueta','Clave de carpeta','Contraseña del enlace','Explorar una vez','Guardar fuentes seleccionadas','No se encontraron enlaces de carpetas compatibles.','No se pudo completar la acción. Comprueba el acceso e inténtalo de nuevo.','Seleccionar fuente','Introduce el dato de acceso requerido.','La revisión de enlaces permanece en este dispositivo. No se descarga audio al explorar.'],
    'pt':['Fontes','Colar links de pastas','Revisar links','Rótulo','Chave da pasta','Senha do compartilhamento','Navegar uma vez','Salvar fontes selecionadas','Nenhum link de pasta compatível foi encontrado.','Não foi possível concluir a ação. Verifique o acesso e tente novamente.','Selecionar fonte','Informe o dado de acesso necessário.','A revisão dos links fica neste dispositivo. Nenhum áudio é baixado durante a navegação.'],
    'fr':['Sources','Coller les liens de dossiers','Vérifier les liens','Libellé','Clé du dossier','Mot de passe du partage','Parcourir une fois','Enregistrer les sources sélectionnées','Aucun lien de dossier compatible trouvé.','Impossible de terminer cette action. Vérifiez l’accès et réessayez.','Sélectionner la source','Renseignez la donnée d’accès requise.','La vérification des liens reste sur cet appareil. Aucun audio n’est téléchargé pendant la navigation.'],
    'zh':['来源','粘贴文件夹链接','检查链接','标签','文件夹密钥','共享密码','仅浏览一次','保存所选来源','未找到受支持的文件夹链接。','无法完成操作。请检查访问权限后重试。','选择来源','请输入所需的访问凭据。','链接检查仅在此设备上进行。浏览时不会下载音频。'],
  };
  List<String> get copy=>_copy[Localizations.localeOf(context).languageCode] ?? _copy['en']!;
  @override void dispose() {
    _paste.clear(); _paste.dispose();
    for(final row in _rows) { row.dispose(); }
    super.dispose();
  }
  void _review() {
    if(_busy)return;
    final reviewed=widget.registry.reviewOffline(_paste.text);
    final old=_rows;
    setState((){_rows=reviewed.map(_ReviewRow.new).toList(); _empty=_rows.isEmpty; _error=false;});
    // Old fields may still be mounted until the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) { for(final row in old) {row.dispose();} });
    _paste.clear();
  }
  bool _missing=false;
  Future<void> _perform(List<_ReviewRow> rows, {required bool save}) async {
    if(_busy||rows.isEmpty||widget.relink&&rows.length!=1)return;
    final selected=rows.map((r)=>r.value()).toList(growable:false);
    if(selected.any((r)=>!r.access.supplies(r.review.requirement))) {
      setState((){_missing=true;_error=false;});return;
    }
    setState((){_busy=true;_error=false;_missing=false;_failure=null;});
    try {
      if(save) {await widget.onSave(List.unmodifiable(selected));}
      else {await widget.onBrowse(selected.single);}
      if(mounted&&save) {
        setState((){for(final row in rows){row.selected=false;row.access.clear();}});
      }
    } on SourceException catch(e) {if(mounted)setState((){_error=true;_failure=e.failure;});}
    catch(_) {if(mounted)setState(()=>_error=true);}
    finally {if(mounted)setState(()=>_busy=false);}
  }
  @override Widget build(BuildContext context) {
    final c=copy;
    return Scaffold(appBar:AppBar(title:Text(c[0])),body:ListView(padding:const EdgeInsets.all(16),children:[
      Text(c[12]),
      Text(sourcePrivacyNotice(Localizations.localeOf(context).languageCode)),
      televisionTextField(controller:_paste, enabled:!_busy,maxLines:4,
        enableSuggestions:false,autocorrect:false,enableIMEPersonalizedLearning:false,decoration:InputDecoration(labelText:c[1])),
      FilledButton(onPressed:_busy?null:_review,child:Text(c[2])),
      if(_empty)Text(c[8]),
      if(_missing)Semantics(liveRegion:true,child:Text(c[11])),
      if(_error)Semantics(liveRegion:true,child:Text(_failure==null?c[9]:'${c[9]} (${_failure!.name})')),
      for(final row in _rows) Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[
        CheckboxListTile(value:row.selected,title:Text(c[10]),onChanged:_busy?null:(v)=>setState(()=>row.selected=v??false)),
        Text('${row.review.providerId} · ${_rows.indexOf(row)+1}'),
        televisionTextField(controller:row.label,enabled:!_busy,enableIMEPersonalizedLearning:false,decoration:InputDecoration(labelText:c[3])),
        if(row.review.requirement!=SourceAccessRequirement.embeddedKey)
          televisionTextField(controller:row.access,enabled:!_busy,obscureText:true,enableSuggestions:false,autocorrect:false,enableIMEPersonalizedLearning:false,
            decoration:InputDecoration(labelText:row.review.requirement==SourceAccessRequirement.separateKey?c[4]:c[5])),
        if(!widget.relink)OutlinedButton(onPressed:_busy?null:()=>_perform([row],save:false),child:Text(c[6])),
      ]))),
      if(_rows.isNotEmpty)FilledButton(onPressed:_busy||!_rows.any((r)=>r.selected)||widget.relink&&_rows.where((r)=>r.selected).length!=1?null:
        ()=>_perform(_rows.where((r)=>r.selected).toList(),save:true),child:Text(c[7])),
      if(_busy)const LinearProgressIndicator(),
    ]));
  }
}
