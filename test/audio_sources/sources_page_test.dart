// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/audio_sources/provider.dart';
import 'package:ocf_preview/audio_sources/link_review.dart';
import 'package:ocf_preview/audio_sources/source_bookmarks.dart';
import 'package:ocf_preview/audio_sources/source_review_page.dart';
import 'package:ocf_preview/audio_sources/sources_page.dart';
import 'package:ocf_preview/audio_sources/source_privacy_copy.dart';
import 'package:ocf_preview/media.dart';
import 'source_bookmarks_test.dart' show MemoryTransport,FixtureProvider;
import 'source_browse_page_test.dart' show Fixture;
class OpenFixture extends FixtureProvider {
  final connection=Fixture();
  @override Future<SourceConnection> open(r,a)async{opens++;return connection;}
}
void main(){
  testWidgets('saved hub does not open until browse; one selected transfer returns to picker', (t)async{
    final p=OpenFixture();final reg=SourceProviderRegistry([p]);final store=SourceBookmarkStore(MemoryTransport(),reg);
    await store.saveSelected([ReviewedSourceAccess(reg.review('Synthetic label\nhttps://fixture.invalid/one#synthetic').single,const SourceAccessInput())]);
    String? result;await t.pumpWidget(MaterialApp(home:Builder(builder:(ctx)=>Scaffold(body:TextButton(onPressed:()async{
      result=await Navigator.of(ctx).push<String>(MaterialPageRoute(builder:(_)=>SourcesPage<String>(registry:reg,store:store,onDiscardResult:(_)async{},onAction:(item,file,role,action)async=>action.name)));
    },child:const Text('Open chooser'))))));await t.tap(find.text('Open chooser'));await t.pumpAndSettle();expect(p.opens,0);expect(find.text('Synthetic label'),findsOneWidget);
    await t.tap(find.text('Browse'));await t.pumpAndSettle();expect(p.opens,1);expect(p.connection.downloads,0);await t.tap(find.text('Nested'));await t.pumpAndSettle();expect(p.connection.downloads,0);
    await t.tap(find.text('Synthetic.wav'));await t.pumpAndSettle();await t.tap(find.text('Use this session'));await t.pumpAndSettle();expect(result,'useSession');expect(p.connection.downloads,1);expect(p.connection.closes,1);expect((await store.list()).single.cache.length,2);
  });
  testWidgets('offline cached nested folders and explicit removal remain local', (t)async{
    final p=OpenFixture();final reg=SourceProviderRegistry([p]);final store=SourceBookmarkStore(MemoryTransport(),reg);final row=(await store.saveSelected([ReviewedSourceAccess(reg.review('Synthetic label\nhttps://fixture.invalid/one#synthetic').single,const SourceAccessInput())])).single;
    await store.saveCache(row.id,null,[const SourceItem(id:'d',revision:'d1',name:'Nested',folder:true)]);await store.saveCache(row.id,'d',[const SourceItem(id:'f',revision:'r',name:'Cached.wav',folder:false)]);p.available=false;
    await t.pumpWidget(MaterialApp(home:SourcesPage<String>(registry:reg,store:store,onDiscardResult:(_)async{},onAction:(item,file,role,action)async=>null,allowedRoles:const [MediaRole.completeRecording])));await t.pumpAndSettle();expect(p.opens,0);expect(find.text(sourcePrivacyNotice('en')),findsOneWidget);await t.tap(find.text('Browse'));await t.pumpAndSettle();expect(find.text('Nested'),findsOneWidget);await t.tap(find.text('Nested'));await t.pumpAndSettle();expect(find.text('Cached.wav'),findsOneWidget);expect(p.opens,0);
    await t.pageBack();await t.pumpAndSettle();await t.tap(find.text('Remove'));await t.pumpAndSettle();expect(find.textContaining('Imported audio is retained'),findsOneWidget);await t.tap(find.widgetWithText(FilledButton,'Remove'));await t.pumpAndSettle();expect((await store.list()),isEmpty);expect(p.opens,0);
  });
  testWidgets('a downloaded cached revision is usable offline with its saved role; no remote request',(t)async{
    final p=OpenFixture();final reg=SourceProviderRegistry([p]);final store=SourceBookmarkStore(MemoryTransport(),reg);final row=(await store.saveSelected([ReviewedSourceAccess(reg.review('Synthetic label\nhttps://fixture.invalid/one#synthetic').single,const SourceAccessInput())])).single;
    const item=SourceItem(id:'f',revision:'r1',name:'Cached.wav',folder:false);final local=LocalAudio('a'*64,'wav','Cached.wav',MediaRole.signalBed,1);await store.saveCache(row.id,null,[item]);await store.saveDownload(row.id,item,local);p.available=false;String? picked;
    await t.pumpWidget(MaterialApp(home:Builder(builder:(ctx)=>Scaffold(body:TextButton(onPressed:()async{picked=await Navigator.of(ctx).push<String>(MaterialPageRoute(builder:(_)=>SourcesPage<String>(registry:reg,store:store,onDiscardResult:(_)async{},onAction:(item,file,role,action)async=>throw StateError('unexpected transfer'),availableSaved:(row)async=>row.downloads,onExistingAction:(saved,item,role,action)async{expect(role,MediaRole.signalBed);return (handled:true,result:local.key);})));},child:const Text('Open hub'))))));await t.tap(find.text('Open hub'));await t.pumpAndSettle();await t.tap(find.text('Browse'));await t.pumpAndSettle();expect(find.text('Downloaded'),findsOneWidget);await t.tap(find.text('Cached.wav'));await t.pumpAndSettle();await t.tap(find.text('Use this session'));await t.pumpAndSettle();expect(picked,local.key);expect(p.opens,0);expect(p.connection.downloads,0);
  });

}
