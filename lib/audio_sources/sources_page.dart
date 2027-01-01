// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:ocf_preview/audio_sources/browse_session.dart';
import 'package:ocf_preview/audio_sources/provider.dart';
import 'package:ocf_preview/audio_sources/source_privacy_copy.dart';
import 'package:ocf_preview/audio_sources/source_bookmarks.dart';
import 'package:ocf_preview/audio_sources/source_browse_page.dart';
import 'package:ocf_preview/audio_sources/source_review_page.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/bed_audition.dart';

/// Private source hub shared by Library and audio selection. Merely opening
/// this page reads encrypted local bookmarks, never opens a remote connection.
/// The selected action is owned by the actual caller's existing local importer.
class SourcesPage<T> extends StatefulWidget {
  const SourcesPage({super.key,required this.registry,required this.store,
    required this.onAction,required this.onDiscardResult,
    this.allowedRoles=const [MediaRole.completeRecording,MediaRole.signalBed,MediaRole.ambience],
    this.initialRole=MediaRole.completeRecording,this.onBrowseClose,this.allowedActions=SourcePickAction.values,this.onBookmarkAction,this.availableSaved,this.savedDetailsForItem,this.onExistingAction,this.previewChanges,this.previewState,this.onStopPreview,this.preparationChanges});
  final SourceProviderRegistry registry;
  final SourceBookmarkStore store;
  final Future<T?> Function(SourceItem,SourceFile,MediaRole,SourcePickAction) onAction;
  final Future<void> Function(T) onDiscardResult;
  final Future<void> Function()? onBrowseClose;
  final Listenable? previewChanges;
  final ValueListenable<SourcePreparationPhase?>? preparationChanges;
  final BedAuditionState Function(SourceItem,MediaRole)? previewState;
  final VoidCallback? onStopPreview;
  final Future<T?> Function(SourceBookmark?,SourceItem,SourceFile,MediaRole,SourcePickAction)? onBookmarkAction;
  final Future<List<SourceSavedAsset>> Function(SourceBookmark)? availableSaved;
  final Future<LocalAudio?> Function(SourceBookmark,SourceItem)? savedDetailsForItem;
  final Future<({bool handled,T? result})> Function(SourceBookmark,SourceItem,MediaRole,SourcePickAction)? onExistingAction;
  final List<SourcePickAction> allowedActions;
  final List<MediaRole> allowedRoles;
  final MediaRole initialRole;
  @override State<SourcesPage<T>> createState()=>_SourcesPageState<T>();
}
class _SourcesPageState<T> extends State<SourcesPage<T>> {
  bool _busy=false,_error=false;
  List<SourceBookmark> _rows=[];
  static const _copy=<String,List<String>>{
    'en':['Sources','Add sources','No saved sources. Add a folder link to begin.','Browse','Relink','Remove','Remove this saved source? Imported audio is retained.','Cancel','Could not complete the action.','Cached listing available','No cached listing'],
    'es':['Fuentes','Añadir fuentes','No hay fuentes guardadas. Añade un enlace de carpeta.','Explorar','Volver a vincular','Eliminar','¿Eliminar esta fuente guardada? Se conserva el audio importado.','Cancelar','No se pudo completar la acción.','Lista en caché disponible','Sin lista en caché'],
    'pt':['Fontes','Adicionar fontes','Nenhuma fonte salva. Adicione um link de pasta.','Navegar','Vincular novamente','Remover','Remover esta fonte salva? O áudio importado será mantido.','Cancelar','Não foi possível concluir a ação.','Lista em cache disponível','Sem lista em cache'],
    'fr':['Sources','Ajouter des sources','Aucune source enregistrée. Ajoutez un lien de dossier.','Parcourir','Relier','Supprimer','Supprimer cette source enregistrée ? Les fichiers importés sont conservés.','Annuler','Impossible de terminer cette action.','Liste en cache disponible','Aucune liste en cache'],
    'zh':['来源','添加来源','没有已保存来源。请先添加文件夹链接。','浏览','重新关联','移除','移除此已保存来源？已导入的音频会保留。','取消','无法完成操作。','有缓存列表','无缓存列表'],
  };
  List<String> get c=>_copy[Localizations.localeOf(context).languageCode]??_copy['en']!;
  @override void initState(){super.initState();_reload();}
  Future<void> _reload()async{
    if(mounted)setState(()=>_busy=true);
    try{final rows=await widget.store.list();if(mounted)setState((){_rows=rows;_error=false;});}
    catch(_){if(mounted)setState(()=>_error=true);}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<T?> _browse(BuildContext ctx,ReviewedSourceAccess input,{SourceBookmark? saved})async{
    SourceConnection connection;
    try{connection=await widget.registry.openReviewed(input.review,input.access);}
    on SourceException{if(saved==null||saved.cache.isEmpty)rethrow;connection=_OfflineSourceConnection();}
    if(!ctx.mounted){await connection.close();return null;}
    List<SourceSavedAsset> available;try{available=saved==null?const <SourceSavedAsset>[]:await widget.availableSaved?.call(saved)??const <SourceSavedAsset>[];}catch(_){await connection.close();rethrow;}
    if(!ctx.mounted){await connection.close();return null;}
    final session=SourceBrowseSession(connection,initialCache:saved?.cache??const {},savedRevisions:{for(final d in available)(id:d.itemId,revision:d.revision)},
      onListing:saved==null?null:(parent,items)=>widget.store.saveCache(saved.id,parent,items));
    return Navigator.of(ctx).push<T>(MaterialPageRoute(builder:(_)=>SourceBrowsePage<T>(session:session,sourceName:input.review.label?.trim().isNotEmpty==true?input.review.label!.trim():input.review.providerId.toUpperCase(),
      onAction:(item,file,role,action)=>widget.onBookmarkAction==null?widget.onAction(item,file,role,action):widget.onBookmarkAction!(saved,item,file,role,action),onExistingAction:saved==null||widget.onExistingAction==null?null:(item,role,action)=>widget.onExistingAction!(saved,item,role,action),savedRoleForItem:(item)=>available.where((d)=>d.matches(item)).firstOrNull?.role,savedDetailsForItem:saved==null||widget.savedDetailsForItem==null?null:(item)=>widget.savedDetailsForItem!(saved,item),onDiscardResult:widget.onDiscardResult,allowedRoles:widget.allowedRoles,initialRole:widget.initialRole,onClose:widget.onBrowseClose,allowedActions:widget.allowedActions,previewChanges:widget.previewChanges,previewState:widget.previewState,onStopPreview:widget.onStopPreview,preparationChanges:widget.preparationChanges)));
  }
  Future<void> _finish(T? result)async{
    if(result==null){if(mounted)await _reload();return;}
    if(mounted){setState(()=>_busy=false);Navigator.of(context).pop<T>(result);}else{await widget.onDiscardResult(result);}
  }
  Future<void> _open(SourceBookmark item)async{
    if(_busy)return;setState(()=>_busy=true);
    try{await _finish(await _browse(context,ReviewedSourceAccess(item.review,item.access),saved:item));}
    catch(_){if(mounted)setState(()=>_error=true);}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _review({SourceBookmark? relink})async{
    if(_busy)return;setState(()=>_busy=true);
    try{
      final result=await Navigator.of(context).push<T>(MaterialPageRoute(builder:(reviewContext)=>SourceReviewPage(
        registry:widget.registry,relink:relink!=null,
        onBrowse:(input)async{final picked=await _browse(reviewContext,input);if(picked!=null){if(reviewContext.mounted){Navigator.of(reviewContext).pop<T>(picked);}else{await widget.onDiscardResult(picked);}}},
        onSave:(rows)async{if(relink==null){await widget.store.saveSelected(rows);if(reviewContext.mounted)Navigator.of(reviewContext).pop();}else{if(rows.length!=1)throw const SourceException(SourceFailure.invalidInput);await widget.store.relink(relink.id,rows.single);if(reviewContext.mounted)Navigator.of(reviewContext).pop();}},
      )));
      await _finish(result);
    }catch(_){if(mounted)setState(()=>_error=true);}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _remove(SourceBookmark item)async{
    if(_busy)return;final accepted=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(content:Text(c[6]),actions:[TextButton(onPressed:()=>Navigator.of(ctx).pop(false),child:Text(c[7])),FilledButton(onPressed:()=>Navigator.of(ctx).pop(true),child:Text(c[5]))]));if(accepted!=true||!mounted)return;
    setState(()=>_busy=true);try{await widget.store.remove(item.id);await _reload();}catch(_){if(mounted)setState(()=>_error=true);}finally{if(mounted)setState(()=>_busy=false);}
  }
  @override Widget build(BuildContext context)=>PopScope(canPop:!_busy,child:Scaffold(appBar:AppBar(title:Text(c[0])),body:ListView(padding:const EdgeInsets.all(16),children:[
    Text(sourcePrivacyNotice(Localizations.localeOf(context).languageCode)),
    FilledButton(onPressed:_busy?null:()=>_review(),child:Text(c[1])),if(_busy)const LinearProgressIndicator(),if(_error)Semantics(liveRegion:true,child:Text(c[8])),if(_rows.isEmpty&&!_busy)Text(c[2]),
    for(final item in _rows)Card(child:Column(children:[ListTile(title:Text(item.review.label??item.review.providerId),subtitle:Text(item.cache.isEmpty?c[10]:c[9])),Wrap(children:[TextButton(onPressed:_busy?null:()=>_open(item),child:Text(c[3])),TextButton(onPressed:_busy?null:()=>_review(relink:item),child:Text(c[4])),TextButton(onPressed:_busy?null:()=>_remove(item),child:Text(c[5]))])])),
  ])));
}
/// Cached index only. No provider request or transfer may occur via this adapter.
class _OfflineSourceConnection implements SourceConnection {
  @override Future<List<SourceItem>> listChildren(String? parentId)async=>throw const SourceException(SourceFailure.offline);
  @override Future<void> refresh()async=>throw const SourceException(SourceFailure.offline);
  @override Future<SourceTransfer> transfer(SourceItem selected)async=>throw const SourceException(SourceFailure.offline);
  @override Future<void> disposeUnclaimed(SourceFile file)async{}
  @override Future<void> close()async{}
}
