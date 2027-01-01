// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:ocf_preview/audio_sources/link_review.dart';
import 'package:ocf_preview/audio_sources/provider.dart';
import 'package:ocf_preview/audio_sources/source_review_page.dart';
import 'package:ocf_preview/media.dart';

/// Only the Android no-backup AES-GCM private store implements this transport.
/// It never uses the ordinary app preferences, Library, diagnostics or exports.
abstract interface class SourceBookmarkTransport {
  Future<Uint8List?> read();
  Future<void> replace(Uint8List bytes);
}
/// Authenticated portable envelope. The only production implementation stays
/// in the private Android platform channel; tests use synthetic fixtures.
abstract interface class SourceBackupCipher {
  Future<Uint8List> seal(Uint8List bytes,String password);
  Future<Uint8List> open(Uint8List bytes,String password);
}
class PlatformSourceBookmarkTransport implements SourceBookmarkTransport, SourceBackupCipher {
  const PlatformSourceBookmarkTransport({this.channel=const MethodChannel('ocf/private-audio-source-bookmarks')});
  final MethodChannel channel;
  @override Future<Uint8List?> read()async {
    try {return await channel.invokeMethod<Uint8List>('read');}
    catch(_){throw const SourceException(SourceFailure.unavailable);}
  }
  @override Future<void> replace(Uint8List bytes)async {
    try {await channel.invokeMethod<void>('replace',bytes);}
    catch(_){throw const SourceException(SourceFailure.unavailable);}
  }
  Future<Uint8List> _backup(String method,Uint8List bytes,String password)async {
    try {
      final result=await channel.invokeMethod<Uint8List>(method,{'bytes':bytes,'password':password});
      if(result==null||result.isEmpty)throw const SourceException(SourceFailure.invalidInput);
      return result;
    }catch(_){throw const SourceException(SourceFailure.invalidInput);}
  }
  @override Future<Uint8List> seal(Uint8List bytes,String password)=>_backup('sealBackup',bytes,password);
  @override Future<Uint8List> open(Uint8List bytes,String password)=>_backup('openBackup',bytes,password);
}
/// Durable private pointer to an exact imported revision, never a remote recipe.
class SourceSavedAsset {
  const SourceSavedAsset(this.itemId,this.revision,this.audioKey,this.role);
  final String itemId,revision,audioKey;
  final MediaRole role;
  bool matches(SourceItem item)=>itemId==item.id&&revision==item.revision;
  @override String toString()=>'SourceSavedAsset(<redacted>)';
}
class SourceBookmark {
  const SourceBookmark._(this.id,this.review,this.access,this.cache,[this.downloads=const []]);
  final String id;
  final SourceLinkReview review;
  final SourceAccessInput access;
  final Map<String?,List<SourceItem>> cache;
  final List<SourceSavedAsset> downloads;
  @override String toString()=>'SourceBookmark(<redacted>)';
}
/// Serializes one encrypted aggregate atomically; no per-source side files.
/// The UI receives only in-memory objects. Loading, editing and caching never
/// performs network IO; the explicit Browse action owns provider access.
class SourceBookmarkStore {
  SourceBookmarkStore(this.transport,this.registry);
  final SourceBookmarkTransport transport;
  final SourceProviderRegistry registry;
  Future<void> _queue=Future.value();
  static const _maxBytes=4*1024*1024;
  static const _maxBookmarks=100;
  static const _maxRows=10000;
  static final _id=RegExp(r'^[a-f0-9]{32}$');
  Future<T> _serial<T>(Future<T> Function() operation){
    final work=_queue.then((_)=>operation());
    _queue=work.then<void>((_){},onError:(Object _){});
    return work;
  }
  static String _newId(){final r=Random.secure();return List.generate(16,(_)=>r.nextInt(256).toRadixString(16).padLeft(2,'0')).join();}
  SourceBookmark _row(Object? raw){
    if(raw is! Map||raw['id'] is! String||!_id.hasMatch(raw['id'] as String)||raw['link'] is! String||raw['provider'] is! String||
        !(raw['label']==null||raw['label'] is String)||!(raw['key']==null||raw['key'] is String)||!(raw['password']==null||raw['password'] is String)||raw['cache'] is! List)throw const SourceException(SourceFailure.invalidInput);
    final list=registry.reviewOffline(raw['link'] as String);if(list.length!=1||list.single.providerId!=raw['provider'])throw const SourceException(SourceFailure.unavailable);
    final review=list.single;review.label=raw['label'] as String?;
    final access=SourceAccessInput(key:raw['key'] as String?,password:raw['password'] as String?);
    if(!access.supplies(review.requirement)||
       (review.requirement!=SourceAccessRequirement.separateKey&&access.key!=null)||
       (review.requirement!=SourceAccessRequirement.password&&access.password!=null))throw const SourceException(SourceFailure.invalidInput);
    final cache=<String?,List<SourceItem>>{};var count=0;
    for(final bucket in raw['cache'] as List){
      if(bucket is! Map||!(bucket['parent']==null||bucket['parent'] is String)||bucket['items'] is! List||cache.containsKey(bucket['parent']))throw const SourceException(SourceFailure.invalidInput);
      final ids=<String>{};final items=<SourceItem>[];
      for(final x in bucket['items'] as List){
        if(x is! Map||x['id'] is! String||x['revision'] is! String||x['name'] is! String||x['folder'] is! bool||!(x['bytes']==null||x['bytes'] is int&&(x['bytes'] as int)>=0)||!ids.add(x['id'] as String)||++count>_maxRows)throw const SourceException(SourceFailure.invalidInput);
        items.add(SourceItem(id:x['id'] as String,revision:x['revision'] as String,name:x['name'] as String,folder:x['folder'] as bool,bytes:x['bytes'] as int?));
      }
      cache[bucket['parent'] as String?]=List.unmodifiable(items);
    }
    final downloads=<SourceSavedAsset>[];final seen=<({String id,String rev})>{};
    final input=raw['downloads']??const <Object>[];if(input is! List||input.length>_maxRows)throw const SourceException(SourceFailure.invalidInput);
    for(final row in input){if(row is! Map||row['item'] is! String||row['revision'] is! String||row['audio'] is! String||row['role'] is! String||!RegExp(r'^[a-f0-9]{64}\.(wav|flac|mp3)$').hasMatch(row['audio'] as String)||!seen.add((id:row['item'] as String,rev:row['revision'] as String)))throw const SourceException(SourceFailure.invalidInput);
      final role=MediaRole.values.where((v)=>v.name==row['role']).firstOrNull;if(!{MediaRole.signalBed,MediaRole.ambience,MediaRole.completeRecording}.contains(role))throw const SourceException(SourceFailure.invalidInput);downloads.add(SourceSavedAsset(row['item'] as String,row['revision'] as String,row['audio'] as String,role!));}
    return SourceBookmark._(raw['id'] as String,review,access,Map.unmodifiable(cache),List.unmodifiable(downloads));
  }
  Map<String,Object?> _encode(SourceBookmark row)=>{'id':row.id,'provider':row.review.providerId,'label':row.review.label,
    'link':row.review.sensitiveLink.toString(),'key':row.access.key,'password':row.access.password,
    'downloads':[for(final d in row.downloads){'item':d.itemId,'revision':d.revision,'audio':d.audioKey,'role':d.role.name}],
    'cache':[for(final e in row.cache.entries){'parent':e.key,'items':[for(final i in e.value){'id':i.id,'revision':i.revision,'name':i.name,'folder':i.folder,'bytes':i.bytes}]}]};
  Future<List<SourceBookmark>> _load()async{
    final raw=await transport.read();if(raw==null)return [];
    return _decode(raw);
  }
  List<SourceBookmark> _decode(Uint8List raw){
    if(raw.length>_maxBytes)throw const SourceException(SourceFailure.invalidInput);
    try{final data=jsonDecode(utf8.decode(raw));if(data is! Map||data['version']!=1||data['rows'] is! List||(data['rows'] as List).length>_maxBookmarks)throw const SourceException(SourceFailure.invalidInput);
      final result=(data['rows'] as List).map(_row).toList();if(result.map((r)=>r.id).toSet().length!=result.length)throw const SourceException(SourceFailure.invalidInput);return result;
    }on SourceException{rethrow;}catch(_){throw const SourceException(SourceFailure.invalidInput);}
  }
  Future<void> _write(List<SourceBookmark> rows)async{
    if(rows.length>_maxBookmarks)throw const SourceException(SourceFailure.lowSpace);
    final encoded=rows.map(_encode).toList();for(final value in encoded){_row(value);}
    final bytes=Uint8List.fromList(utf8.encode(jsonEncode({'version':1,'rows':encoded})));if(bytes.length>_maxBytes)throw const SourceException(SourceFailure.lowSpace);await transport.replace(bytes);
  }
  Future<List<SourceBookmark>> list()=>_serial(()async=>List.unmodifiable(await _load()));
  /// No cached remote listing is exported; the selected bookmarks and exact
  /// saved audio revision bindings are inside a password-encrypted envelope.
  /// The existing device store and all local audio remain immutable.
  Future<Uint8List?> portableBackup(SourceBackupCipher cipher,String password)=>_serial(()async{
    final rows=await _load();if(rows.isEmpty)return null;
    final plain=Uint8List.fromList(utf8.encode(jsonEncode({'version':1,'rows':[for(final row in rows){..._encode(row),'cache':const <Object>[]}]})));
    if(plain.length>_maxBytes)throw const SourceException(SourceFailure.lowSpace);
    try{return await cipher.seal(plain,password);}finally{plain.fillRange(0,plain.length,0);}
  });
  /// Decrypt only in memory, validate every row before any changes, and merge
  /// additively. Existing saved access and exact revision choices win.
  Future<int> restorePortableBackup(SourceBackupCipher cipher,Uint8List envelope,String password)=>_serial(()async{
    final plain=await cipher.open(envelope,password);
    try{
      final incoming=_decode(plain);
      final current=await _load();
      var added=0,changed=false;
      for(final row in incoming){
        final at=current.indexWhere((r)=>r.review.providerId==row.review.providerId&&r.review.sensitiveLink==row.review.sensitiveLink);
        if(at>=0){
          final existing=current[at];
          // Never overwrite access, labels or a pinned revision binding.
          if(existing.access.key!=row.access.key||existing.access.password!=row.access.password)continue;
          final downloads=[...existing.downloads];
          for(final d in row.downloads){
            if(!downloads.any((old)=>old.itemId==d.itemId&&old.revision==d.revision))downloads.add(d);
          }
          if(downloads.length!=existing.downloads.length){
            current[at]=SourceBookmark._(existing.id,existing.review,existing.access,existing.cache,List.unmodifiable(downloads));
            changed=true;
          }
          continue;
        }
        final id=current.any((r)=>r.id==row.id)?_newId():row.id;
        current.add(SourceBookmark._(id,row.review,row.access,const {},row.downloads));added++;changed=true;
      }
      if(changed)await _write(current);
      return added;
    }finally{plain.fillRange(0,plain.length,0);}
  });
  Future<List<SourceBookmark>> saveSelected(List<ReviewedSourceAccess> selected)=>_serial(()async{
    final rows=await _load();final inserted=<SourceBookmark>[];
    for(final x in selected){
      final existing=rows.where((r)=>r.review.providerId==x.review.providerId&&r.review.sensitiveLink==x.review.sensitiveLink).firstOrNull;
      if(existing!=null){inserted.add(existing);continue;}
      final item=SourceBookmark._(_newId(),x.review,x.access,const {});rows.add(item);inserted.add(item);
    }
    await _write(rows);return List.unmodifiable(inserted);
  });
  Future<void> remove(String id)=>_serial(()async{final rows=await _load();rows.removeWhere((r)=>r.id==id);await _write(rows);});
  Future<void> relink(String id,ReviewedSourceAccess selected)=>_serial(()async{
    final rows=await _load();final idx=rows.indexWhere((r)=>r.id==id);if(idx<0)throw const SourceException(SourceFailure.invalidInput);
    rows[idx]=SourceBookmark._(id,selected.review,selected.access,const {});await _write(rows);
  });
  Future<void> saveDownload(String id,SourceItem remote,LocalAudio audio)=>_serial(()async{
    if(remote.folder||remote.personalTrim!=null||audio.origin==MediaOrigin.excerpt)throw const SourceException(SourceFailure.invalidInput);
    final rows=await _load();final idx=rows.indexWhere((r)=>r.id==id);if(idx<0)throw const SourceException(SourceFailure.invalidInput);final old=rows[idx];
    final prior=old.downloads.where((d)=>d.matches(remote)).firstOrNull;
    if(prior!=null&&(prior.audioKey!=audio.key||prior.role!=audio.role))throw const SourceException(SourceFailure.changed);
    if(prior!=null)return;
    rows[idx]=SourceBookmark._(id,old.review,old.access,old.cache,List.unmodifiable([...old.downloads,SourceSavedAsset(remote.id,remote.revision,audio.key,audio.role)]));await _write(rows);
  });
  Future<void> saveCache(String id,String? parent,List<SourceItem> items)=>_serial(()async{
    final rows=await _load();final idx=rows.indexWhere((r)=>r.id==id);if(idx<0)throw const SourceException(SourceFailure.invalidInput);final old=rows[idx];final c={...old.cache,parent:List<SourceItem>.unmodifiable(items)};rows[idx]=SourceBookmark._(id,old.review,old.access,Map.unmodifiable(c),old.downloads);await _write(rows);
  });
}
