// SPDX-License-Identifier: Apache-2.0
import '../tv_text_input.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:intl/intl.dart';
import 'package:ocf_preview/audio_sources/browse_session.dart';
import 'package:ocf_preview/audio_sources/provider.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/bed_audition.dart';
import 'personal_audio_details.dart';
import 'source_trim_details.dart';

enum SourcePickAction { preview, useSession, save, saveAndUse }

/// The opened session is transferred exclusively to this route. Only explicit
/// selected actions download. The caller owns a successful independent local
/// lease/import, never the provider's staging file after this route closes.
class SourceBrowsePage<T> extends StatefulWidget {
  const SourceBrowsePage({super.key,required this.session,required this.onAction,required this.onDiscardResult,
    this.allowedRoles=const [MediaRole.signalBed,MediaRole.completeRecording,MediaRole.ambience],
    this.initialRole=MediaRole.completeRecording,this.onClose,this.allowedActions=SourcePickAction.values,this.onExistingAction,this.savedRoleForItem,this.savedDetailsForItem,this.sourceName,this.previewChanges,this.previewState,this.onStopPreview,this.preparationChanges});
  final SourceBrowseSession session;
  final String? sourceName;
  final Listenable? previewChanges;
  final ValueListenable<SourcePreparationPhase?>? preparationChanges;
  final BedAuditionState Function(SourceItem,MediaRole)? previewState;
  final VoidCallback? onStopPreview;
  final Future<T?> Function(SourceItem,SourceFile,MediaRole,SourcePickAction) onAction;
  final Future<void> Function(T) onDiscardResult;
  final Future<void> Function()? onClose;
  final Future<({bool handled,T? result})> Function(SourceItem,MediaRole,SourcePickAction)? onExistingAction;
  final MediaRole? Function(SourceItem)? savedRoleForItem;
  final Future<LocalAudio?> Function(SourceItem)? savedDetailsForItem;
  final List<SourcePickAction> allowedActions;
  final List<MediaRole> allowedRoles;
  final MediaRole initialRole;
  @override State<SourceBrowsePage<T>> createState()=>_SourceBrowsePageState<T>();
}
class _SourceBrowsePageState<T> extends State<SourceBrowsePage<T>> {
  final _path=<SourceItem>[];
  String? get _currentFolder=>_path.lastOrNull?.id;
  String get _sourceName=>widget.sourceName?.trim().isNotEmpty==true?widget.sourceName!.trim():c[0];
  final _query=TextEditingController();
  final _cancelFocus=FocusNode(debugLabel:'Sources cancel transfer');
  final _actionFocus={for(final action in SourcePickAction.values)action:FocusNode(debugLabel:'Sources ${action.name}')};
  void _tvFocus(FocusNode node){
    if(!mounted||MediaQuery.navigationModeOf(context)!=NavigationMode.directional)return;
    WidgetsBinding.instance.addPostFrameCallback((_){
      if(mounted&&!_closed&&ModalRoute.of(context)?.isCurrent==true&&node.context!=null&&node.canRequestFocus)node.requestFocus();
    });
  }

  late MediaRole _role;
  SourceItem? _selected;
  SourceProgress? _progress;
  StreamSubscription<SourceProgress>? _progressSub;
  bool _busy=false,_transferring=false,_closed=false,_confirming=false;
  bool _listing=false,_checkingExisting=false,_transferStarted=false,_cancelling=false,_cancelledNotice=false;
  SourceFailure? _error;
  bool _loaded=false;
  static const _listingCopy=<String,List<String>>{
    'en':['Loading folder…','This folder returned no items. Tap Refresh to try again.','No matching items.','Could not load this folder. Check access or network and tap Refresh.'],
    'es':['Cargando carpeta…','Esta carpeta no devolvió elementos. Pulsa Actualizar para intentarlo de nuevo.','No hay coincidencias.','No se pudo cargar esta carpeta. Comprueba el acceso o la conexión y pulsa Actualizar.'],
    'pt':['Carregando pasta…','Esta pasta não retornou itens. Toque em Atualizar para tentar novamente.','Nenhum item correspondente.','Não foi possível carregar esta pasta. Verifique o acesso ou a conexão e toque em Atualizar.'],
    'fr':['Chargement du dossier…','Ce dossier ne contient aucun élément retourné. Touchez Actualiser pour réessayer.','Aucun résultat.','Impossible de charger ce dossier. Vérifiez l’accès ou la connexion, puis touchez Actualiser.'],
    'zh':['正在加载文件夹…','此文件夹未返回项目。请点击刷新重试。','没有匹配的项目。','无法加载此文件夹。请检查访问权限或网络，然后点击刷新。'],
  };
  List<String> get listingCopy=>_listingCopy[Localizations.localeOf(context).languageCode]??_listingCopy['en']!;
  static const _copy=<String,List<String>>{
    'en':['Browse sources','Search loaded folders','Refresh','Parent folder','New','Changed','Downloaded','Unavailable','Signal bed','Complete recording','Ambience','Preview selected','Use this session','Save to Library','Save and use','Cancel transfer','Could not complete the action.','Nothing has been selected.','Select audio role','Transfer complete','Mono or unknown channel count. Binaural beds should be stereo. Continue anyway?','Continue','Cancel'],
    'es':['Explorar fuentes','Buscar en carpetas cargadas','Actualizar','Carpeta superior','Nuevo','Modificado','Descargado','No disponible','Base de señales','Grabación completa','Ambiente','Previsualizar selección','Usar en esta sesión','Guardar en Biblioteca','Guardar y usar','Cancelar transferencia','No se pudo completar la acción.','No hay ninguna selección.','Seleccionar función del audio','Transferencia completa','Audio mono o número de canales desconocido. Las bases binaurales deben ser estéreo. ¿Continuar?','Continuar','Cancelar'],
    'pt':['Navegar nas fontes','Buscar nas pastas carregadas','Atualizar','Pasta superior','Novo','Alterado','Baixado','Indisponível','Base de sinais','Gravação completa','Ambiente','Ouvir prévia','Usar nesta sessão','Salvar na Biblioteca','Salvar e usar','Cancelar transferência','Não foi possível concluir a ação.','Nenhum item selecionado.','Selecionar função do áudio','Transferência concluída','Áudio mono ou número de canais desconhecido. As bases binaurais devem ser estéreo. Continuar?','Continuar','Cancelar'],
    'fr':['Parcourir les sources','Rechercher dans les dossiers chargés','Actualiser','Dossier parent','Nouveau','Modifié','Téléchargé','Indisponible','Fond de signaux','Enregistrement complet','Ambiance','Écouter un aperçu','Utiliser pour cette séance','Enregistrer dans la bibliothèque','Enregistrer et utiliser','Annuler le transfert','Impossible de terminer cette action.','Aucune sélection.','Choisir le rôle audio','Transfert terminé','Audio mono ou nombre de canaux inconnu. Les fonds binauraux doivent être stéréo. Continuer ?','Continuer','Annuler'],
    'zh':['浏览来源','搜索已加载的文件夹','刷新','上一级文件夹','新增','已更改','已下载','不可用','信号底音','完整录音','环境音','试听所选音频','用于本次练习','保存到音频库','保存并使用','取消传输','无法完成操作。','尚未选择任何项目。','选择音频用途','传输完成','音频为单声道或声道数未知。双耳节拍底音应为立体声。是否继续？','继续','取消'],
  };
  String get _roleConflict=>switch(Localizations.localeOf(context).languageCode){
    'es'=>'Este audio ya está guardado con otra función. No se modificó.',
    'pt'=>'Este áudio já está salvo com outra função. Não foi alterado.',
    'fr'=>'Cet audio est déjà enregistré avec un autre rôle. Il n’a pas été modifié.',
    'zh'=>'此音频已按其他用途保存，未进行更改。',
    _=>'This audio is already saved with a different role. It was not changed.',
  };
  List<String> get c=>_copy[Localizations.localeOf(context).languageCode]??_copy['en']!;
  static const _previewCopy=<String,List<String>>{
    'en':['Pause preview','Resume preview','Stop preview','Playing preview (up to 30 seconds)','Preview paused','Checking audio…','Could not play this preview. Check the audio output.','Stop current playback before previewing.'],
    'es':['Pausar vista previa','Reanudar vista previa','Detener vista previa','Reproduciendo la vista previa (hasta 30 segundos)','Vista previa en pausa','Comprobando audio…','No se pudo reproducir la vista previa. Comprueba la salida de audio.','Detén la reproducción actual antes de escuchar la vista previa.'],
    'pt':['Pausar prévia','Retomar prévia','Parar prévia','Reproduzindo prévia (até 30 segundos)','Prévia pausada','Verificando áudio…','Não foi possível reproduzir a prévia. Confira a saída de áudio.','Pare a reprodução atual antes de ouvir a prévia.'],
    'fr':['Mettre l’aperçu en pause','Reprendre l’aperçu','Arrêter l’aperçu','Lecture de l’aperçu (jusqu’à 30 secondes)','Aperçu en pause','Vérification de l’audio…','Impossible de lire cet aperçu. Vérifiez la sortie audio.','Arrêtez la lecture en cours avant de lancer l’aperçu.'],
    'zh':['暂停试听','继续试听','停止试听','正在试听（最长30秒）','试听已暂停','正在检查音频…','无法试听。请检查音频输出。','试听前请停止当前播放。'],
  };
  List<String> get _previewWords=>_previewCopy[Localizations.localeOf(context).languageCode]??_previewCopy['en']!;
  static const _progressCopy=<String,List<String>>{
    'en':['Checking selected audio…','Connecting to source…','Downloading audio…','Download received. Checking file…','Preparing audio…','Copying audio to private storage…','Decoding audio…','Saving audio to Library…','Starting audio preview…','Preparing audio for this session…','Cancelling transfer…','Transfer cancelled. Your selection is kept.','Received'],
    'es':['Comprobando el audio seleccionado…','Conectando con la fuente…','Descargando audio…','Descarga recibida. Comprobando el archivo…','Preparando audio…','Copiando audio al almacenamiento privado…','Decodificando audio…','Guardando audio en la Biblioteca…','Iniciando la vista previa de audio…','Preparando audio para esta sesión…','Cancelando transferencia…','Transferencia cancelada. Se conserva tu selección.','Recibido'],
    'pt':['Verificando o áudio selecionado…','Conectando à fonte…','Baixando áudio…','Download recebido. Verificando o arquivo…','Preparando áudio…','Copiando áudio para o armazenamento privado…','Decodificando áudio…','Salvando áudio na Biblioteca…','Iniciando a prévia de áudio…','Preparando áudio para esta sessão…','Cancelando transferência…','Transferência cancelada. Sua seleção foi mantida.','Recebido'],
    'fr':['Vérification de l’audio sélectionné…','Connexion à la source…','Téléchargement de l’audio…','Téléchargement reçu. Vérification du fichier…','Préparation de l’audio…','Copie de l’audio dans le stockage privé…','Décodage de l’audio…','Enregistrement de l’audio dans la bibliothèque…','Démarrage de l’aperçu audio…','Préparation de l’audio pour cette séance…','Annulation du transfert…','Transfert annulé. Votre sélection est conservée.','Reçu'],
    'zh':['正在检查所选音频…','正在连接到来源…','正在下载音频…','下载已接收，正在检查文件…','正在准备音频…','正在将音频复制到私有存储…','正在解码音频…','正在将音频保存到音频库…','正在开始音频试听…','正在为本次练习准备音频…','正在取消传输…','传输已取消。已保留您的选择。','已接收'],
  };
  List<String> get _progressWords=>_progressCopy[Localizations.localeOf(context).languageCode]??_progressCopy['en']!;

  String _byteCount(int bytes) {
    const units=['B','KiB','MiB','GiB','TiB'];
    var value=bytes.toDouble();var unit=0;
    while(value>=1024&&unit<units.length-1){value/=1024;unit++;}
    final format=NumberFormat.decimalPattern(Localizations.localeOf(context).languageCode)..maximumFractionDigits=unit==0?0:1;
    return '${format.format(value)} ${units[unit]}';
  }

  /// Only the live provider transfer may show byte progress. A full byte count
  /// is not a completed/verified receipt, much less a prepared or playing file.
  Widget _operationProgress(){
    final w=_progressWords;String label;String? detail;double? ratio;
    final p=_progress;
    if(_listing){label=listingCopy[0];}
    else if(_transferring){
      if(_cancelling){label=w[10];}
      else if(!_transferStarted){label=w[1];}
      else {
        final total=p?.total;
        final known=p!=null&&p.received>=0&&total!=null&&total>0&&p.received<=total;
        if(known){
          final percent=(p.received*100)~/total;
          final formatted=NumberFormat.percentPattern(Localizations.localeOf(context).languageCode).format(percent/100);
          detail='$formatted · ${_byteCount(p.received)} / ${_byteCount(total)}';
          // At 100% bytes the SDK may still be checking data/finishing the receipt.
          label=p.received==total?w[3]:w[2];
          if(p.received<total)ratio=p.received/total;
        }else{
          label=w[2];
          if(p!=null&&p.received>=0)detail='${w[12]}: ${_byteCount(p.received)}';
        }
      }
    }else{
      label=switch(widget.preparationChanges?.value){
        SourcePreparationPhase.checking=>w[0],
        SourcePreparationPhase.copying=>w[5],
        SourcePreparationPhase.decoding=>w[6],
        SourcePreparationPhase.saving=>w[7],
        SourcePreparationPhase.startingAudio=>w[8],
        SourcePreparationPhase.preparingSession=>w[9],
        SourcePreparationPhase.trimming=>sourceTrimWords(context)[12],
        SourcePreparationPhase.trimmingWav=>sourceTrimWords(context)[19],
        null=>_checkingExisting?w[0]:w[4],
      };
    }
    return Padding(padding:const EdgeInsets.fromLTRB(12,4,12,6),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Semantics(liveRegion:true,child:Text(label)),
      if(detail!=null)Text(detail),
      const SizedBox(height:4),
      LinearProgressIndicator(value:ratio,semanticsLabel:label),
    ]));
  }

  Future<void> _cancelTransfer() async {
    if(!_busy||!_transferring||_cancelling)return;
    setState((){_cancelling=true;_progress=null;});
    try {await widget.session.cancel();}
    catch(_){if(mounted&&_transferring)setState((){_error=SourceFailure.transfer;_cancelling=false;});}
  }

  void _previewChanged(){if(mounted)setState((){});}
  @override void initState(){super.initState();widget.previewChanges?.addListener(_previewChanged);widget.preparationChanges?.addListener(_previewChanged);assert(widget.allowedRoles.contains(widget.initialRole));_role=widget.initialRole;WidgetsBinding.instance.addPostFrameCallback((_) {if(mounted)unawaited(_load(null));});}
  Future<void> _load(String? parent,{bool refresh=false,SourceItem? enter})async{
    if(_busy||_closed)return;setState((){_busy=true;_listing=true;_error=null;_cancelledNotice=false;});
    try{await widget.session.list(parent,refresh:refresh);if(mounted)setState(()=>_loaded=true);if(mounted&&enter!=null){setState(()=>_enter(enter));}}
    on SourceException catch(e){if(mounted)setState((){_error=e.failure;if(enter!=null&&widget.session.hasCached(parent)){_enter(enter);}});}
    catch(_){if(mounted)setState(()=>_error=SourceFailure.unavailable);}
    finally{if(mounted)setState((){_busy=false;_listing=false;});}
  }
  void _enter(SourceItem folder){
    widget.onStopPreview?.call();
    final path=widget.session.folderPath(folder.id);
    if(path!=null) {_path..clear()..addAll(path);}
    else {_path.add(folder);}
    _query.clear();_selected=null;_cancelledNotice=false;
  }
  void _ancestor(int depth){
    if(_busy||depth<0||depth>=_path.length)return;
    widget.onStopPreview?.call();setState((){_path.removeRange(depth,_path.length);_query.clear();_selected=null;_cancelledNotice=false;});
  }
  void _parent(){if(_path.isNotEmpty)_ancestor(_path.length-1);}
  Widget _breadcrumbs(){
    Widget segment(String name)=>ConstrainedBox(constraints:const BoxConstraints(maxWidth:280),child:Text(name,maxLines:1,overflow:TextOverflow.ellipsis));
    return Padding(padding:const EdgeInsets.symmetric(horizontal:12),child:Align(alignment:Alignment.centerLeft,
      child:SingleChildScrollView(scrollDirection:Axis.horizontal,reverse:true,child:Row(mainAxisSize:MainAxisSize.min,children:[
        TextButton(onPressed:_busy?null:()=>_ancestor(0),child:segment(_sourceName)),
        for(var i=0;i<_path.length;i++) ...[
          const Icon(Icons.chevron_right,size:18),
          if(i==_path.length-1)Padding(padding:const EdgeInsets.symmetric(horizontal:8),child:Semantics(selected:true,child:segment(_path[i].name)))
          else TextButton(onPressed:_busy?null:()=>_ancestor(i+1),child:segment(_path[i].name)),
        ],
      ]))));
  }
  String _state(SourceItemState state)=>switch(state){SourceItemState.added=>c[4],SourceItemState.changed=>c[5],SourceItemState.downloaded=>c[6],SourceItemState.unavailable=>c[7],SourceItemState.unchanged=>''};
  int _selectionEpoch=0;
  Future<void> _selectAudio(SourceItem item)async{
    if(_selected?.id==item.id&&_selected?.revision==item.revision)return;
    final epoch=++_selectionEpoch;
    if(_selected?.id!=item.id||_selected?.revision!=item.revision)widget.onStopPreview?.call();
    setState((){_selected=item;_cancelledNotice=false;final savedRole=widget.savedRoleForItem?.call(item);if(savedRole!=null&&widget.allowedRoles.contains(savedRole))_role=savedRole;});
    final lookup=widget.savedDetailsForItem;
    if(lookup==null)return;
    // The bookmark maps only to a local content key. Hydrate title/tag from
    // that actual durable record, not remote metadata, and only while idle.
    setState((){_busy=true;_checkingExisting=true;});
    try{
      final saved=await lookup(item);
      if(mounted&&epoch==_selectionEpoch&&saved!=null&&_selected?.id==item.id&&_selected?.revision==item.revision&&widget.allowedRoles.contains(saved.role)){
        setState((){_role=saved.role;_selected=item.withSavedPersonalDetails(saved.title,saved.personalFocusLevel);});
      }
    }catch(_){/* The selected remote row still remains actionable. */}
    finally{if(mounted&&epoch==_selectionEpoch)setState((){_busy=false;_checkingExisting=false;});}
  }
  Future<void> _editDetails()async{
    final item=_selected;if(item==null||_busy)return;widget.onStopPreview?.call();
    final details=await editPersonalAudioDetails(context,title:item.personalTitle??item.name,signalBed:_role==MediaRole.signalBed,focusLevel:item.personalFocusLevel);
    if(!mounted||details==null||_selected?.id!=item.id)return;
    setState(()=>_selected=item.withPersonalDetails(details.title,details.focusLevel));
  }
  Future<void> _editTrim()async{
    final item=_selected;if(item==null||_busy)return;
    final choice=await editSourceTrim(context,item.personalTrim,sourceBytes:item.bytes);
    if(!mounted||choice==null||_selected?.id!=item.id||_selected?.revision!=item.revision)return;
    setState(()=>_selected=_selected!.withPersonalTrim(choice.range));
  }
  String _roleLabel(MediaRole r)=>switch(r){MediaRole.signalBed=>c[8],MediaRole.completeRecording=>c[9],MediaRole.ambience=>c[10],_=>c[9]};
  Future<void> _action(SourcePickAction action)async{
    final selected=_selected;if(selected==null||_busy||_closed)return;
    final item=(action==SourcePickAction.save||action==SourcePickAction.saveAndUse)?selected:selected.withPersonalTrim(null);
    setState((){_busy=true;_checkingExisting=true;_transferring=false;_transferStarted=false;_cancelling=false;_cancelledNotice=false;_error=null;_progress=null;});
    try{
      final saved=await widget.onExistingAction?.call(item,_role,action);
      if(saved?.handled==true){final result=saved!.result;if(result!=null){if(mounted&&!_closed){setState(()=>_busy=false);Navigator.of(context).pop<T>(result);}else{await widget.onDiscardResult(result);}}return;}
      if(!mounted||_closed)return;
      widget.session.select(item);
      setState((){_checkingExisting=false;_transferring=!widget.session.hasDownloaded(item);});
      if(_transferring)_tvFocus(_cancelFocus);
      final file=await widget.session.downloadSelected(onStarted:(transfer){
        if(mounted&&_transferring)setState(()=>_transferStarted=true);
        _progressSub=transfer.progress.listen((v){if(mounted&&_transferring&&!_cancelling)setState(()=>_progress=v);});
      });
      if(!mounted||_closed)return;
      // Retire network progress before any confirmation, copy, full-file
      // decode/inspection or local playback preparation can begin.
      final completedProgress=_progressSub;_progressSub=null;
      setState((){_transferring=false;_transferStarted=false;_cancelling=false;_progress=null;});
      if(completedProgress!=null)unawaited(completedProgress.cancel().catchError((Object _){}));
      if(_role==MediaRole.signalBed&&file.channels!=2){
        setState(()=>_confirming=true);
        final confirm=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
          content:Text(c[20]),actions:[TextButton(onPressed:()=>Navigator.of(ctx).pop(false),child:Text(c[22])),
            FilledButton(onPressed:()=>Navigator.of(ctx).pop(true),child:Text(c[21]))]));
        if(mounted)setState(()=>_confirming=false);
        if(confirm!=true||!mounted||_closed)return;
      }
      final result=await widget.onAction(item,file,_role,action);
      if(result!=null){if(mounted&&!_closed){setState(()=>_busy=false);Navigator.of(context).pop<T>(result);}else{await widget.onDiscardResult(result);}}
    } on SourceException catch(e){if(mounted)setState((){if(e.failure==SourceFailure.cancelled){_cancelledNotice=true;_error=null;}else{_error=e.failure;}});}
      catch(_){if(mounted)setState(()=>_error=SourceFailure.transfer);}
    finally{final progress=_progressSub;_progressSub=null;if(mounted)setState((){_busy=false;_transferring=false;_transferStarted=false;_checkingExisting=false;_cancelling=false;_progress=null;});if(progress!=null)unawaited(progress.cancel().catchError((Object _){}));
      if(mounted)_tvFocus(_actionFocus[action]!);}
  }
  Future<void> _close()async{if(_closed)return;_closed=true;final progress=_progressSub;_progressSub=null;if(progress!=null)unawaited(progress.cancel().catchError((Object _){}));try{await widget.onClose?.call();}catch(_){/* cleanup continues */}try{await widget.session.close();}catch(_){/* closed private error only */}}
  @override void dispose(){widget.previewChanges?.removeListener(_previewChanged);widget.preparationChanges?.removeListener(_previewChanged);_query.dispose();_cancelFocus.dispose();for(final node in _actionFocus.values)node.dispose();unawaited(_close());super.dispose();}
  @override Widget build(BuildContext context){
    final query=_query.text.trim();final rows=query.isEmpty?widget.session.cached(_currentFolder):widget.session.searchCached(query);
    final audition=_selected==null?BedAuditionState.idle:widget.previewState?.call(_selected!,_role)??BedAuditionState.idle;
    final previewLabel=switch(audition){BedAuditionState.playing=>_previewWords[0],BedAuditionState.paused=>_previewWords[1],_=>c[11]};
    final previewStatus=switch(audition){BedAuditionState.playing=>_previewWords[3],BedAuditionState.paused=>_previewWords[4],BedAuditionState.checking=>_previewWords[5],BedAuditionState.failed=>_previewWords[6],BedAuditionState.blocked=>_previewWords[7],_=>null};
    return PopScope(canPop:!_busy,child:Scaffold(appBar:AppBar(title:Text(_sourceName,overflow:TextOverflow.ellipsis)),body:SafeArea(child:Column(children:[
      if(_path.isNotEmpty)_breadcrumbs(),
      Padding(padding:const EdgeInsets.all(12),child:televisionTextField(controller:_query,enabled:!_busy,enableIMEPersonalizedLearning:false,decoration:InputDecoration(labelText:c[1]),onChanged:(_)=>setState((){}))),
      Wrap(children:[if(_path.isNotEmpty)TextButton(onPressed:_busy?null:_parent,child:Text(c[3])),TextButton(onPressed:_busy?null:()=>_load(_currentFolder,refresh:true),child:Text(c[2]))]),
      if(_error!=null)Semantics(liveRegion:true,child:Text(_error==SourceFailure.roleConflict?_roleConflict:_error==SourceFailure.invalidTrimRange?sourceTrimWords(context)[10]:_error==SourceFailure.trimFailed?sourceTrimWords(context)[11]:'${c[16]} (${_error!.name})')),
      if(_busy&&!_confirming)_operationProgress(),
      if(!_busy&&_cancelledNotice)Semantics(liveRegion:true,child:Text(_progressWords[11])),
      if(!_busy&&_selected==null&&rows.isEmpty)Padding(padding:const EdgeInsets.all(16),child:Semantics(liveRegion:true,child:Text(_error!=null?listingCopy[3]:query.isNotEmpty?listingCopy[2]:_loaded?listingCopy[1]:listingCopy[0]))),
      if(_transferring)TextButton(focusNode:_cancelFocus,onPressed:_cancelling?null:_cancelTransfer,child:Text(c[15])),
      Expanded(child:LayoutBuilder(builder:(context,constraints){
        final tv=MediaQuery.navigationModeOf(context)==NavigationMode.directional;
        final rowsWidget=ListView(children:[for(final row in rows)ListTile(
        enabled:!_busy&&row.state!=SourceItemState.unavailable,
        selected:_selected?.id==row.item.id&&_selected?.revision==row.item.revision,
        leading:Icon(row.item.folder?Icons.folder_outlined:Icons.audiotrack),title:Text(row.item.name),
        subtitle:_state(row.state).isEmpty?null:Text(_state(row.state)),
        onTap:row.state==SourceItemState.unavailable||_busy?null:(){if(row.item.folder)unawaited(_load(row.item.id,enter:row.item));else {unawaited(_selectAudio(row.item));}},
      )]);
        final details=_selected==null?null:Padding(padding:const EdgeInsets.all(8),child:Column(children:[
        Text(_selected!.personalTitle??_selected!.name),
        if(_role==MediaRole.signalBed&&_selected!.personalFocusLevel!=null)Text(personalFocusLabel(context,_selected!.personalFocusLevel!)),
        Wrap(children:[TextButton(onPressed:_busy?null:_editDetails,child:Text(personalDetailsLabel(context))),
        if(!_busy&&(widget.allowedActions.contains(SourcePickAction.save)||widget.allowedActions.contains(SourcePickAction.saveAndUse)))
          TextButton(onPressed:_busy?null:_editTrim,child:Text(_selected!.personalTrim==null?sourceTrimWords(context)[0]:'${sourceTrimWords(context)[0]} · ${_selected!.personalTrim!.start}s – ${_selected!.personalTrim!.end}s')),
        ]), Text(c[18]),
        Wrap(children:[for(final role in widget.allowedRoles)ChoiceChip(label:Text(_roleLabel(role)),selected:_role==role,onSelected:_busy?null:(v){if(v&&_role!=role){widget.onStopPreview?.call();setState((){_role=role;if(role!=MediaRole.signalBed&&_selected?.personalFocusLevel!=null)_selected=_selected!.withPersonalDetails(_selected!.personalTitle??_selected!.name,null);});}})]),
        if(previewStatus!=null)Semantics(liveRegion:true,child:Text(previewStatus)),
        Wrap(spacing:6,children:[for(final a in widget.allowedActions)OutlinedButton(focusNode:_actionFocus[a],onPressed:_busy?null:()=>_action(a),child:Text(a==SourcePickAction.preview?previewLabel:_selected!.personalTrim!=null&&a==SourcePickAction.save?sourceTrimWords(context)[1]:_selected!.personalTrim!=null&&a==SourcePickAction.saveAndUse?sourceTrimWords(context)[2]:c[11+a.index])),
          if(audition==BedAuditionState.playing||audition==BedAuditionState.paused)OutlinedButton(onPressed:_busy?null:widget.onStopPreview,child:Text(_previewWords[2])),]),
      ]));
        if(tv && constraints.maxWidth>=560){
          return Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Expanded(flex:3,child:Padding(padding:const EdgeInsets.symmetric(horizontal:8),child:rowsWidget)),
            if(details!=null)const VerticalDivider(width:16),
            if(details!=null)Expanded(flex:2,child:SingleChildScrollView(padding:const EdgeInsets.symmetric(horizontal:6,vertical:4),child:details)),
          ]);
        }
        return Column(children:[Expanded(child:rowsWidget),if(details!=null)details]);
      })),
    ]))));
  }
}
