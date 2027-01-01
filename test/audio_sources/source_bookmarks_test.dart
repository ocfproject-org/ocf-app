// SPDX-License-Identifier: Apache-2.0
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/audio_sources/provider.dart';
import 'package:ocf_preview/audio_sources/link_review.dart';
import 'package:ocf_preview/audio_sources/source_review_page.dart';
import 'package:ocf_preview/audio_sources/source_bookmarks.dart';
import 'package:ocf_preview/media.dart';
class MemoryTransport implements SourceBookmarkTransport {
 Uint8List? value;bool fail=false;int writes=0;
 @override Future<Uint8List?> read()async=>value;
 @override Future<void> replace(Uint8List bytes)async{if(fail)throw const SourceException(SourceFailure.unavailable);value=Uint8List.fromList(bytes);writes++;}
}
class FixtureProvider implements SourceProvider {
 @override String get providerId=>'fixture';@override bool available=true;int opens=0;
 @override SourceAccessRequirement? recognize(Uri u)=>u.host=='fixture.invalid'?(u.fragment.isEmpty?SourceAccessRequirement.separateKey:SourceAccessRequirement.embeddedKey):null;
 @override Future<SourceConnection> open(SourceLinkReview r,SourceAccessInput a)async{opens++;throw StateError('no open');}
}
/// Synthetic-only fake; verifies store orchestration, not encryption.
class FixtureBackupCipher implements SourceBackupCipher {
 Uint8List? plain;
 final envelope=Uint8List.fromList([79,67,70,83,82,67,48,49,...List<int>.filled(45,7)]);
 @override Future<Uint8List> seal(Uint8List bytes,String password)async{
  if(password!='synthetic-passphrase')throw const SourceException(SourceFailure.invalidInput);
  plain=Uint8List.fromList(bytes);return envelope;
 }
 @override Future<Uint8List> open(Uint8List bytes,String password)async{
  if(password!='synthetic-passphrase'||bytes.length!=envelope.length||
      !List.generate(bytes.length,(i)=>bytes[i]==envelope[i]).every((x)=>x))
    throw const SourceException(SourceFailure.invalidInput);
  return Uint8List.fromList(plain!);
 }
}
void main(){
 test('portable bookmark restore is additive, keeps exact downloaded bindings and never opens provider',()async{
  final p=FixtureProvider();final reg=SourceProviderRegistry([p]);
  final first=SourceBookmarkStore(MemoryTransport(),reg), target=SourceBookmarkStore(MemoryTransport(),reg);
  final source=ReviewedSourceAccess(reg.review('https://fixture.invalid/backup#synthetic').single,const SourceAccessInput());
  final id=(await first.saveSelected([source])).single.id;
  const item=SourceItem(id:'opaque-fixture',revision:'r1',name:'Cached synthetic.wav',folder:false);
  final audio=LocalAudio('a'*64,'wav','Private audio.wav',MediaRole.signalBed,1);
  await first.saveCache(id,null,[item]);await first.saveDownload(id,item,audio);
  final cipher=FixtureBackupCipher();
  expect(await SourceBookmarkStore(MemoryTransport(),reg).portableBackup(cipher,'synthetic-passphrase'),isNull);
  final encrypted=(await first.portableBackup(cipher,'synthetic-passphrase'))!;
  expect(String.fromCharCodes(encrypted),isNot(contains('fixture.invalid')));
  expect(String.fromCharCodes(cipher.plain!),isNot(contains(item.name)));
  await expectLater(target.restorePortableBackup(cipher,encrypted,'bad-password'),throwsA(isA<SourceException>()));
  expect(await target.list(),isEmpty);
  expect(await target.restorePortableBackup(cipher,encrypted,'synthetic-passphrase'),1);
  final restored=(await target.list()).single;
  expect(restored.review.sensitiveLink,source.review.sensitiveLink);
  expect(restored.cache,isEmpty);expect(restored.downloads.single.audioKey,audio.key);
  expect(await target.restorePortableBackup(cipher,encrypted,'synthetic-passphrase'),0);
  expect((await target.list()).single.id,id);expect(p.opens,0);
 });

 test('save, relink, cached listing and offline reopen never call provider',()async{
  final transport=MemoryTransport();final provider=FixtureProvider();final reg=SourceProviderRegistry([provider]);final store=SourceBookmarkStore(transport,reg);
  final rows=await store.saveSelected([ReviewedSourceAccess(reg.review('Synthetic\nhttps://fixture.invalid/one').single,const SourceAccessInput(key:'synthetic-key'))]);expect(rows.length,1);final id=rows.single.id;
  await store.saveCache(id,null,[const SourceItem(id:'x',revision:'r',name:'Synthetic.wav',folder:false,bytes:2)]);
  provider.available=false;final reopened=await SourceBookmarkStore(transport,reg).list();expect(reopened.single.id,id);expect(reopened.single.cache[null]!.single.name,'Synthetic.wav');expect(provider.opens,0);
  await expectLater(reg.openReviewed(reopened.single.review,reopened.single.access),throwsA(isA<SourceException>()));expect(provider.opens,0);
  provider.available=true;await store.relink(id,ReviewedSourceAccess(reg.review('https://fixture.invalid/two#synthetic').single,const SourceAccessInput()));expect((await store.list()).single.cache,isEmpty);
  await store.remove(id);expect(await store.list(),isEmpty);expect(provider.opens,0);
 });
 test('failed atomic update retains saved source; duplicate source is not replicated',()async{
  final t=MemoryTransport();final p=FixtureProvider();final reg=SourceProviderRegistry([p]);final s=SourceBookmarkStore(t,reg);final x=ReviewedSourceAccess(reg.review('https://fixture.invalid/one#synthetic').single,const SourceAccessInput());
  final a=await s.saveSelected([x]);final b=await s.saveSelected([x]);expect(a.single.id,b.single.id);expect((await s.list()).length,1);t.fail=true;await expectLater(s.remove(a.single.id),throwsA(isA<SourceException>()));expect((await s.list()).single.id,a.single.id);
 });
 test('download bindings persist by exact item revision and do not replace earlier audio',()async{
  final t=MemoryTransport();final p=FixtureProvider();final reg=SourceProviderRegistry([p]);final s=SourceBookmarkStore(t,reg);final review=ReviewedSourceAccess(reg.review('https://fixture.invalid/one#synthetic').single,const SourceAccessInput());final id=(await s.saveSelected([review])).single.id;
  const old=SourceItem(id:'a',revision:'r1',name:'Synthetic.wav',folder:false);const updated=SourceItem(id:'a',revision:'r2',name:'Synthetic.wav',folder:false);
  final first=LocalAudio('a'*64,'wav','Synthetic.wav',MediaRole.signalBed,1);final second=LocalAudio('b'*64,'wav','Synthetic.wav',MediaRole.signalBed,1);
  await s.saveCache(id,null,[old]);await s.saveDownload(id,old,first);await s.saveCache(id,null,[updated]);expect((await s.list()).single.downloads.single.matches(updated),isFalse);
  await s.saveDownload(id,updated,second);p.available=false;final reopened=(await SourceBookmarkStore(t,reg).list()).single;expect(reopened.downloads.where((r)=>r.matches(old)).single.audioKey,first.key);expect(reopened.downloads.where((r)=>r.matches(updated)).single.audioKey,second.key);expect(p.opens,0);
  await expectLater(s.saveDownload(id,old,second),throwsA(isA<SourceException>().having((e)=>e.failure,'failure',SourceFailure.changed)));await s.relink(id,review);expect((await s.list()).single.downloads,isEmpty);expect(p.opens,0);
 });

}
