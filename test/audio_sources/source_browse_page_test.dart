// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/audio_sources/browse_session.dart';
import 'package:ocf_preview/audio_sources/provider.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/audio_sources/source_browse_page.dart';
class Transfer implements SourceTransfer {
 final c=Completer<SourceFile>();@override Stream<SourceProgress> get progress=>const Stream.empty();
 @override Future<SourceFile> get completed=>c.future;@override Future<void> cancel()async{if(!c.isCompleted)c.completeError(const SourceException(SourceFailure.cancelled));}
}
class Fixture implements SourceConnection {
 int lists=0,downloads=0,refreshes=0,closes=0;int? channels=2;final file=const SourceItem(id:'f',revision:'r',name:'Synthetic.wav',folder:false,bytes:2);
 @override Future<List<SourceItem>> listChildren(String? parent)async{lists++;return parent==null?[const SourceItem(id:'d',revision:'d1',name:'Nested',folder:true)]:[file];}
 @override Future<void> refresh()async{refreshes++;}
 @override Future<SourceTransfer> transfer(SourceItem selected)async{downloads++;return Transfer()..c.complete(SourceFile('/synthetic-private/selected.audio',2,channels:channels));}
 @override Future<void> disposeUnclaimed(SourceFile f)async{}
 @override Future<void> close()async{closes++;}
}
void main(){testWidgets('browse, nested search and refresh never download; actions reuse selected transfer',(t)async{
 final provider=Fixture();final actions=<SourcePickAction>[];final roles=<MediaRole>[];
 await t.pumpWidget(MaterialApp(home:SourceBrowsePage<Object>(session:SourceBrowseSession(provider),onDiscardResult:(_)async{},onAction:(item,file,role,action)async{actions.add(action);roles.add(role);return null;})));
 await t.pumpAndSettle();expect(provider.lists,1);expect(provider.downloads,0);
 await t.tap(find.text('Nested'));await t.pumpAndSettle();expect(provider.lists,2);expect(provider.downloads,0);
 await t.enterText(find.byType(TextField),'Synthetic');await t.pumpAndSettle();expect(provider.lists,2);
 await t.tap(find.text('Synthetic.wav'));await t.pumpAndSettle();await t.tap(find.text('Signal bed'));await t.pumpAndSettle();
 await t.tap(find.text('Preview selected'));await t.pumpAndSettle();expect(provider.downloads,1);expect(find.text('Downloaded'),findsOneWidget);
 await t.tap(find.text('Save to Library'));await t.pumpAndSettle();expect(provider.downloads,1);expect(actions,[SourcePickAction.preview,SourcePickAction.save]);expect(roles,[MediaRole.signalBed,MediaRole.signalBed]);
 await t.pumpWidget(const MaterialApp(home:Text('done')));await t.pumpAndSettle();expect(provider.closes,1);
  });
  testWidgets('mono signal bed warns and explicit cancel preserves selection without a second transfer',(t)async{
    final provider=Fixture()..channels=1;var actions=0;
    await t.pumpWidget(MaterialApp(home:SourceBrowsePage<Object>(session:SourceBrowseSession(provider),onDiscardResult:(_)async{},onAction:(item,file,role,action)async{actions++;return null;})));
    await t.pumpAndSettle();await t.tap(find.text('Nested'));await t.pumpAndSettle();await t.tap(find.text('Synthetic.wav'));await t.pumpAndSettle();await t.tap(find.text('Signal bed'));await t.pumpAndSettle();
    await t.tap(find.text('Preview selected'));await t.pumpAndSettle();expect(find.textContaining('Mono or unknown channel count'),findsOneWidget);expect(actions,0);
    await t.tap(find.text('Cancel'));await t.pumpAndSettle();expect(actions,0);expect(provider.downloads,1);
    await t.tap(find.text('Use this session'));await t.pumpAndSettle();await t.tap(find.text('Continue'));await t.pumpAndSettle();expect(actions,1);expect(provider.downloads,1);
  });
}
