// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/audio_sources/source_actions.dart';
import 'package:ocf_preview/audio_sources/source_browse_page.dart';
import 'package:ocf_preview/audio_sources/provider.dart';
import 'package:ocf_preview/bed_audition.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/native_backup_snapshot.dart';
import 'package:ocf_preview/audio_sources/private_assets.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/session_zip.dart';
import 'package:ocf_preview/mix.dart';
Uint8List stereoFixture(){const frames=48000;final data=ByteData(44+frames*4);void tag(int o,String s)=>data.buffer.asUint8List(o,4).setAll(0,ascii.encode(s));tag(0,'RIFF');data.setUint32(4,data.lengthInBytes-8,Endian.little);tag(8,'WAVE');tag(12,'fmt ');data.setUint32(16,16,Endian.little);data.setUint16(20,1,Endian.little);data.setUint16(22,2,Endian.little);data.setUint32(24,frames,Endian.little);data.setUint32(28,frames*4,Endian.little);data.setUint16(32,4,Endian.little);data.setUint16(34,16,Endian.little);tag(36,'data');data.setUint32(40,frames*4,Endian.little);for(var i=0;i<frames;i++){data.setInt16(44+i*4,i%110,Endian.little);data.setInt16(46+i*4,-(i%73),Endian.little);}return data.buffer.asUint8List();}
class Preview implements BedPreviewPlayer{PlaybackState _state=PlaybackState.stopped;String? path;@override PlaybackState get state=>_state;@override void play(String verifiedPath,double volume){path=verifiedPath;_state=PlaybackState.playing;}@override void pause(){_state=PlaybackState.paused;}@override void resume(){_state=PlaybackState.playing;}@override void dispose(){_state=PlaybackState.stopped;}}
void main(){TestWidgetsFlutterBinding.ensureInitialized();final admitted=Platform.isLinux&&Platform.environment['OCF_VERIFY_PRIVATE_SOURCE_ACTIONS']=='1';
 test('private audition, offline save-and-use, conflict preservation and temporary ownership',()async{
 final root=await Directory.systemTemp.createTemp('ocf-source-actions-');addTearDown(()=>root.delete(recursive:true));final library=ManagedLibrary(root);final raw=await File('${root.path}/selected.wav').writeAsBytes(stereoFixture());final file=SourceFile(raw.path,await raw.length(),channels:2);final item=SourceItem(id:'opaque',revision:'rev',name:'Synthetic.wav',folder:false,bytes:file.bytes);final preview=Preview();var saved=0;final a=SourceActions(library,BedAuditionSettings(canPlay:()=>true,volume:()=>.5,createPlayer:()=>preview),onSaved:()async{saved++;});addTearDown(a.dispose);
 expect(await a.handle(item,file,MediaRole.signalBed,SourcePickAction.preview),isNull);expect(preview.state,PlaybackState.playing);final leasePath=preview.path!;expect(leasePath,isNot(raw.path));await raw.delete();expect(await File(leasePath).exists(),isTrue);expect(await library.list(),isEmpty);
 final result=await a.handle(item,file,MediaRole.signalBed,SourcePickAction.saveAndUse) as LocalAudio;expect(result.role,MediaRole.signalBed);expect(saved,1);expect(await File(leasePath).exists(),isFalse);expect(await File(library.pathOf(result)).readAsBytes(),stereoFixture());final offline=await a.handleExisting(result,MediaRole.signalBed,SourcePickAction.useSession) as LocalAudio;expect(offline.key,result.key);expect(offline.role,MediaRole.signalBed);
  expect(result.title, 'Synthetic.wav');
  expect(await File('${library.pathOf(result)}.json').readAsString(), isNot(contains(raw.path)));
  expect(await PrivateSourceAssets.read(root), {result.key});
  final work=await Directory('${root.path}/backup-work').create();
  final snapshot=await NativeBackupSnapshot.capture(source:root,workParent:work);
  expect(snapshot.inventory.entries.keys,containsAll(['media/${result.key}','media/${result.key}.json']));
  await snapshot.inventory.verifyStage(snapshot.stage);
  // Export the listener's explicitly saved media, not the source bookmark,
  // credentials, remote path, cache or provenance marker.
  final mix=MixDraft()..timer=300;
  mix.files[0]=result.key;
  mix.repeats[0]=true;
  final recipe=PackRecipe('Synthetic local session',mix,[result],{result.key});
  final zip=File('${root.path}/export.zip');
  await SessionPack.export(zip,recipe,library,zip:true);
  final extracted=await Directory('${root.path}/export-check').create();
  expect(SessionZip.extract(zip,extracted),{'session.json','media/${result.key}'});
  expect(await File('${extracted.path}/media/${result.key}').readAsBytes(),stereoFixture());
  final manifest=await File('${extracted.path}/session.json').readAsString();
  for(final secret in [item.id,item.revision,'private-source-assets','sensitiveLink','password']){
    expect(manifest,isNot(contains('"$secret"')));
  }
  await raw.writeAsBytes(stereoFixture());await expectLater(a.handle(item,file,MediaRole.ambience,SourcePickAction.save),throwsA(isA<SourceException>().having((e)=>e.failure,'role',SourceFailure.roleConflict)));expect((await library.list()).single.role,MediaRole.signalBed);await a.closeBrowse();
 LocalAudio? recorded;final lease=await a.handle(item,file,MediaRole.signalBed,SourcePickAction.useSession,onStored:(audio)async{recorded=audio;}) as QuickPlayFileLease;await recordPrivateSourceKeep(lease,result);expect(recorded?.key,result.key);await a.closeBrowse();expect(await File(lease.path).exists(),isTrue);expect(lease.rolePinned,isTrue);await lease.close();expect(await File(lease.path).exists(),isFalse);
  },skip:!admitted);
  test('keep session lease uses the same private import and backup boundary',()async{
    final root=await Directory.systemTemp.createTemp('ocf-source-keep-');
    addTearDown(()=>root.delete(recursive:true));
    final library=ManagedLibrary(root);
    final raw=await File('${root.path}/selected.wav').writeAsBytes(stereoFixture());
    final receipt=SourceFile(raw.path,await raw.length(),channels:2);
    final lease=await library.quickPlaySourceReceipt(receipt,'Synthetic secret title.wav',MediaRole.signalBed);
    addTearDown(lease.close);
    await raw.delete();
    final saved=await library.importQuickPlayLease(lease,MediaRole.signalBed);
    expect(saved.title,'Synthetic secret title.wav');
    expect(await File(lease.path).exists(),isTrue);
    expect(await library.importQuickPlayLease(lease,MediaRole.signalBed),isA<LocalAudio>().having((a)=>a.key,'same local identity',saved.key));
    final work=await Directory('${root.path}/backup-work').create();
    final snapshot=await NativeBackupSnapshot.capture(source:root,workParent:work);
    expect(snapshot.inventory.entries.keys,containsAll(['media/${saved.key}','media/${saved.key}.json']));
    expect(await File(library.pathOf(saved)).readAsBytes(),stereoFixture());
    expect((await library.importFile(File(lease.path),'Synthetic local.wav',MediaRole.signalBed)).key,saved.key);
  },skip:!admitted);
  test('source duplicate keeps ordinary managed title and role without a new copy',()async{
    final root=await Directory.systemTemp.createTemp('ocf-source-duplicate-');
    addTearDown(()=>root.delete(recursive:true));
    final library=ManagedLibrary(root);
    final raw=await File('${root.path}/selected.wav').writeAsBytes(stereoFixture());
    final local=await library.importFile(raw,'Synthetic local.wav',MediaRole.signalBed);
    final before=await File('${library.pathOf(local)}.json').readAsString();
    final lease=await library.quickPlaySourceReceipt(SourceFile(raw.path,await raw.length()),
      'Synthetic provider.wav',MediaRole.signalBed);
    addTearDown(lease.close);
    final reused=await library.importQuickPlayLease(lease,MediaRole.signalBed);
    expect(reused.key,local.key);expect(reused.role,local.role);
    expect(await PrivateSourceAssets.read(root),isEmpty);
    expect(await File('${library.pathOf(local)}.json').readAsString(),before);
    final work=await Directory('${root.path}/backup-work').create();
    final snapshot=await NativeBackupSnapshot.capture(source:root,workParent:work);
    expect(snapshot.inventory.entries.keys,contains('media/${local.key}'));
    await snapshot.inventory.verifyStage(snapshot.stage);
  },skip:!admitted);
  test('trimmed Sources filenames reflect the actual FLAC format and retain Focus metadata',()async{
    final root=await Directory.systemTemp.createTemp('ocf-source-excerpt-');
    addTearDown(()=>root.delete(recursive:true));
    final library=ManagedLibrary(root);
    final raw=await File('${root.path}/selected.wav').writeAsBytes(stereoFixture());
    final lease=await library.quickPlaySourceReceipt(SourceFile(raw.path,await raw.length(),channels:2),'Synthetic.wav',MediaRole.signalBed);
    addTearDown(lease.close);
    final excerpt=await library.importPrivateSourceExcerpt(lease:lease,range:const SourceTrimRange(0,.5),title:'Synthetic.wav',role:MediaRole.signalBed,personalFocusLevel:23);
    expect(excerpt.extension,'flac');expect(excerpt.title,'Synthetic.flac');expect(excerpt.seconds,.5);expect(excerpt.personalFocusLevel,23);
    expect(await raw.readAsBytes(),stereoFixture());
    final same=await library.importPrivateSourceExcerpt(lease:lease,range:const SourceTrimRange(0,.5),title:'Synthetic.wav',role:MediaRole.signalBed,personalFocusLevel:23);
    expect(same.key,excerpt.key);expect((await library.list()).single.title,'Synthetic.flac');
  },skip:!admitted);

}
