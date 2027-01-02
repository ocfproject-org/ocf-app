// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/audio_sources/platform_provider.dart';
import 'package:ocf_preview/audio_sources/desktop_source_transport.dart';
import 'package:ocf_preview/audio_sources/provider.dart';
import 'package:ocf_preview/audio_sources/source_actions.dart';
import 'package:ocf_preview/audio_sources/source_bookmarks.dart';
import 'package:ocf_preview/audio_sources/source_browse_page.dart';
import 'package:ocf_preview/audio_sources/sources_page.dart';
import 'package:ocf_preview/bed_audition.dart';
import 'package:ocf_preview/media.dart';

const _privateSourcesBuild=bool.fromEnvironment('OCF_PRIVATE_AUDIO_SOURCES') || bool.fromEnvironment('OCF_PUBLIC_AUDIO_SOURCES');
// A separately qualified native Apple SDK build enables the same reviewed
// Sources picker. Missing/unmarked Apple transport never inherits Android's
// compile flag or provider availability.
const _appleSourcesBuild=bool.fromEnvironment('OCF_APPLE_AUDIO_SOURCES');
bool get privateSourcePickerEnabled=>!kIsWeb&&((_privateSourcesBuild&&Platform.isAndroid)||desktopSourceTransportEnabled||(_appleSourcesBuild&&(Platform.isIOS||Platform.isMacOS)));
const _roles={MediaRole.completeRecording,MediaRole.signalBed,MediaRole.ambience};
bool privateSourceRolesEligible(Iterable<MediaRole> roles)=>privateSourcePickerEnabled&&roles.any(_roles.contains);
final _privateProvider=desktopSourceTransportEnabled?PlatformSourceProvider(methods:desktopSourceMethods,events:desktopSourceEvents):PlatformSourceProvider();
final _privateRegistry=SourceProviderRegistry([_privateProvider]);
final _privateTransport=desktopSourceTransportEnabled?PlatformSourceBookmarkTransport(channel:desktopBookmarkMethods):const PlatformSourceBookmarkTransport();
final _privateBookmarks=SourceBookmarkStore(_privateTransport,_privateRegistry);
Future<bool> privateSourceBackupAvailable() async=>privateSourcePickerEnabled&&(await _privateBookmarks.list()).isNotEmpty;
Future<Uint8List?> capturePrivateSourceBackup(String password)async=>privateSourcePickerEnabled?_privateBookmarks.portableBackup(_privateTransport,password):null;
Future<int> restorePrivateSourceBackup(Uint8List encrypted,String password)async{
  if(!privateSourcePickerEnabled)throw const SourceException(SourceFailure.unavailable);
  return _privateBookmarks.restorePortableBackup(_privateTransport,encrypted,password);
}


/// One shared registry and protected store, opened only from an explicit user
/// selection. Managed consumers only receive a durable LocalAudio, never an
/// unclaimed provider file or remote recipe link.
Future<Object?> openPrivateSourcePicker(BuildContext context,ManagedLibrary library,{
  required Iterable<MediaRole> roles,BedAuditionSettings? audition,
  required Future<void> Function() onSaved,bool managedOnly=false,
})async{
  final allowed=roles.where(_roles.contains).toSet().toList();if(!privateSourcePickerEnabled||allowed.isEmpty)return null;
  await _privateProvider.checkAvailability();if(!context.mounted)return null;
  final actions=SourceActions(library,audition??BedAuditionSettings(canPlay:()=>false,volume:()=>0),onSaved:onSaved,managedOnly:managedOnly);
  Future<LocalAudio?> savedDetails(SourceBookmark saved,SourceItem item)async{
    final current=(await _privateBookmarks.list()).where((b)=>b.id==saved.id).firstOrNull;
    final stored=current?.downloads.where((d)=>d.matches(item)).firstOrNull;
    if(stored==null)return null;
    final audio=await library.readStandaloneByKey(stored.audioKey);
    if(audio!=null&&audio.role!=stored.role)throw const SourceException(SourceFailure.roleConflict);
    return audio;
  }
  try{return await Navigator.of(context).push<Object>(MaterialPageRoute(settings:const RouteSettings(name:'library/private-sources'),builder:(_)=>SourcesPage<Object>(registry:_privateRegistry,store:_privateBookmarks,allowedRoles:allowed,initialRole:allowed.first,onAction:actions.handle,onBookmarkAction:(saved,item,file,role,action)=>actions.handle(item,file,role,action,onStored:saved==null?null:(audio)=>_privateBookmarks.saveDownload(saved.id,item,audio)),availableSaved:(saved)async{final by={for(final a in await library.inspect())a.key:a};return saved.downloads.where((d)=>by[d.audioKey]?.role==d.role).toList();},savedDetailsForItem:savedDetails,onExistingAction:(saved,item,role,action)async{final audio=await savedDetails(saved,item);if(audio==null)return (handled:false,result:null);return (handled:true,result:await actions.handleExisting(audio,role,action,item:item));},onDiscardResult:actions.discard,onBrowseClose:actions.closeBrowse,previewChanges:actions.previewChanges,previewState:actions.previewState,onStopPreview:actions.stopPreview,preparationChanges:actions.preparationChanges,allowedActions:actions.allowedActions.where((a)=>audition!=null||a!=SourcePickAction.preview).toList())));}
  finally{await actions.dispose();}
}
Future<LocalAudio?> pickManagedPrivateSource(BuildContext context,ManagedLibrary library,Iterable<MediaRole> roles,{BedAuditionSettings? audition,Future<void> Function()? onSaved,bool Function(LocalAudio)? accepts})async{
  final result=await openPrivateSourcePicker(context,library,roles:roles,audition:audition,onSaved:onSaved??()async{},managedOnly:true);
  if(result==null)return null;
  if(result is! LocalAudio||!roles.contains(result.role)||!library.isStandalone(result)||accepts?.call(result)==false)throw const SourceException(SourceFailure.roleConflict);
  return result;
}
