// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show Listenable,ValueListenable,ValueNotifier;
import 'package:ocf_preview/audio_sources/provider.dart';
import 'package:ocf_preview/audio_sources/source_browse_page.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/bed_audition.dart';

// In-memory only: retains the explicitly saved bookmark revision when a
// temporary source is later explicitly kept. No provider metadata is written
// to a LocalAudio, favorite, backup or playback recipe.
final _pendingSourceKeep=Expando<Future<void> Function(LocalAudio)>();
Future<void> recordPrivateSourceKeep(QuickPlayFileLease lease,LocalAudio saved)async{
  final record=_pendingSourceKeep[lease];if(record==null)return;
  // A transient Quick Play item deliberately has an empty digest; compare the actual local bytes once imported.
  if(saved.role!=lease.audio.role||saved.extension!=lease.audio.extension)throw const SourceException(SourceFailure.roleConflict);
  final file=File(lease.path);if(await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.file||(await sha256.bind(file.openRead()).first).toString()!=saved.sha256)throw const SourceException(SourceFailure.changed);
  try{await record(saved);_pendingSourceKeep[lease]=null;}on SourceException catch(e){if(e.failure!=SourceFailure.invalidInput)rethrow;_pendingSourceKeep[lease]=null;}
}

/// The same selected provider receipt is copied into the existing app-owned
/// Quick Play lease once. Preview, save and use operate on that lease, never
/// on a remote path; no provider access or second network transfer is possible.
class SourceActions {
  SourceActions(this.library,this.settings,{required this.onSaved,this.managedOnly=false}){
    _audition=BedAuditionController(settings,isCurrent:()=>!_disposed);
  }
  final ManagedLibrary library;
  final BedAuditionSettings settings;
  final Future<void> Function() onSaved;
  final bool managedOnly;
  late final BedAuditionController _audition;
  QuickPlayFileLease? _held;
  String? _selectedPath;
  MediaRole? _role;
  bool _disposed=false;
  final _preparation=ValueNotifier<SourcePreparationPhase?>(null);
  ValueListenable<SourcePreparationPhase?> get preparationChanges=>_preparation;
  void _stage(SourcePreparationPhase? phase){if(!_disposed)_preparation.value=phase;}
  ({String id,String revision,MediaRole role})? _previewItem;
  Listenable get previewChanges=>_audition;
  BedAuditionState previewState(SourceItem item,MediaRole role)=>
      _previewItem==(id:item.id,revision:item.revision,role:role)?_audition.state:BedAuditionState.idle;
  void stopPreview(){_previewItem=null;if(!_disposed)_audition.stop();}
  void _markPreview(SourceItem? item,MediaRole role){
    _previewItem=item==null?null:(id:item.id,revision:item.revision,role:role);
  }
  List<SourcePickAction> get allowedActions=>managedOnly?const [SourcePickAction.preview,SourcePickAction.save,SourcePickAction.saveAndUse]:SourcePickAction.values;
  Future<void> discard(Object result)async{if(result is QuickPlayFileLease)await result.close();}
  Future<void> closeBrowse()async{
    stopPreview();final previous=_held;_held=null;_selectedPath=null;_role=null;await previous?.close();
  }
  Future<void> dispose()async{if(_disposed)return;await closeBrowse();_disposed=true;_preparation.dispose();_audition.dispose();}
  Future<Object?> handleExisting(LocalAudio audio,MediaRole role,SourcePickAction action,{SourceItem? item})async{
    if(_disposed||!allowedActions.contains(action)||!library.isStandalone(audio))throw const SourceException(SourceFailure.closed);
    _stage(SourcePreparationPhase.checking);
    try {
    if(audio.role!=role)throw const SourceException(SourceFailure.roleConflict);
    final file=File(library.pathOf(audio));if(await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.file|| (await sha256.bind(file.openRead()).first).toString()!=audio.sha256)throw const SourceException(SourceFailure.changed);
    if(item?.personalTrim!=null&&(action==SourcePickAction.save||action==SourcePickAction.saveAndUse)){
      var excerpt=await library.importPrivateSourceExcerpt(source:audio,range:item!.personalTrim!,
        title:item.personalTitle??audio.title,role:role,
        personalFocusLevel:role==MediaRole.signalBed?(item.personalDetailsEdited?item.personalFocusLevel:audio.personalFocusLevel):null,onStage:_stage);
      if(excerpt.role!=role)throw const SourceException(SourceFailure.roleConflict);
      if(item.personalDetailsEdited&&excerpt.personalFocusLevel!=item.personalFocusLevel)excerpt=await library.updatePersonalDetails(excerpt,item.personalTitle??excerpt.title,item.personalFocusLevel);
      await onSaved();
      if(action==SourcePickAction.save)return null;
      _stage(SourcePreparationPhase.preparingSession);await closeBrowse();return excerpt;
    }
    // An explicitly edited selection may adjust local metadata; a previous
    // generic private title is upgraded when the same source is reopened.
    if(item!=null&&(item.personalDetailsEdited||audio.title=='Private audio.${audio.extension}')){
      final name=item.personalTitle??item.name;
      if(name.length<=120&&name.trim().isNotEmpty&&!RegExp(r'[/\\:#\x00-\x1f\x7f]').hasMatch(name)) {
        _stage(SourcePreparationPhase.saving);
        audio=await library.updatePersonalDetails(audio,name,item.personalDetailsEdited?item.personalFocusLevel:audio.personalFocusLevel);
        await onSaved();
      }
    }
    if(action==SourcePickAction.preview){_stage(SourcePreparationPhase.startingAudio);_markPreview(item,role);await _audition.toggle(audio.key,()async=>file.path);if(_audition.state==BedAuditionState.failed||_audition.state==BedAuditionState.blocked)throw const SourceException(SourceFailure.unavailable);return null;}
    if(action==SourcePickAction.save)return null;
    _stage(SourcePreparationPhase.preparingSession);await closeBrowse();return audio;
    } finally { _stage(null); }
  }
  Future<Object?> handle(SourceItem item,SourceFile file,MediaRole role,SourcePickAction action,{Future<void> Function(LocalAudio)? onStored})async{
    if(_disposed||!allowedActions.contains(action))throw const SourceException(SourceFailure.closed);
    _stage(SourcePreparationPhase.checking);
    try {
    final localTitle=(item.personalTitle??item.name).trim();
    final localFocus=role==MediaRole.signalBed?item.personalFocusLevel:null;
    if(_held==null||_selectedPath!=file.privatePath||role!=_role||_held!.audio.title!=localTitle||_held!.audio.personalFocusLevel!=localFocus){
      await closeBrowse();final lease=await library.quickPlaySourceReceipt(file,item.name,role,displayTitle:localTitle,personalFocusLevel:localFocus,personalDetailsEdited:item.personalDetailsEdited,onStage:_stage);
      if(_disposed){await lease.close();throw const SourceException(SourceFailure.closed);}
      _held=lease;_selectedPath=file.privatePath;_role=role;
    }
    final lease=_held!;
    switch(action){
      case SourcePickAction.preview:
        _stage(SourcePreparationPhase.startingAudio);
        _markPreview(item,role);await _audition.toggle(lease,()async=>lease.path);
        if(_audition.state==BedAuditionState.failed||_audition.state==BedAuditionState.blocked)throw const SourceException(SourceFailure.unavailable);
        return null;
      case SourcePickAction.useSession:
        _stage(SourcePreparationPhase.preparingSession);
        if(onStored!=null)_pendingSourceKeep[lease]=onStored;stopPreview();_held=null;_selectedPath=null;_role=null;return lease;
      case SourcePickAction.save:
      case SourcePickAction.saveAndUse:
        if(item.personalTrim!=null){
          var excerpt=await library.importPrivateSourceExcerpt(lease:lease,range:item.personalTrim!,
            title:localTitle,role:role,personalFocusLevel:localFocus,onStage:_stage);
          if(excerpt.role!=role)throw const SourceException(SourceFailure.roleConflict);
          if(item.personalDetailsEdited&&excerpt.personalFocusLevel!=localFocus)excerpt=await library.updatePersonalDetails(excerpt,localTitle,localFocus);
          await onSaved();
          if(action==SourcePickAction.save)return null;
          _stage(SourcePreparationPhase.preparingSession);await closeBrowse();return excerpt;
        }
        _stage(SourcePreparationPhase.saving);
        var stored=await library.importQuickPlayLease(lease,role);
        if(stored.role!=role)throw const SourceException(SourceFailure.roleConflict);
        if((item.personalDetailsEdited||stored.title=='Private audio.${stored.extension}')&&localTitle.length<=120&&
            (stored.title!=localTitle||stored.personalFocusLevel!=localFocus)){
          stored=await library.updatePersonalDetails(stored,localTitle,item.personalDetailsEdited?localFocus:stored.personalFocusLevel);
        }
        await onStored?.call(stored);
        await onSaved();
        if(action==SourcePickAction.save)return null;
        _stage(SourcePreparationPhase.preparingSession);await closeBrowse();return stored;
    }
    } finally { _stage(null); }
  }
}
