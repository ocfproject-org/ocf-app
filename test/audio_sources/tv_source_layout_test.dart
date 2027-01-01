// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/audio_sources/browse_session.dart';
import 'package:ocf_preview/audio_sources/source_browse_page.dart';
import 'package:ocf_preview/audio_sources/provider.dart';
import 'package:ocf_preview/tv_presentation.dart';
import 'source_browse_page_test.dart' show Fixture,Transfer;

class LongFixture extends Fixture {
  @override Future<List<SourceItem>> listChildren(String? parent) async {
    lists++;
    return parent == null ? [const SourceItem(id:'d',revision:'d1',name:'Nested',folder:true)]
      : [file,for(var n=1;n<18;n++)SourceItem(id:'f$n',revision:'r',name:'Row $n.wav',folder:false,bytes:2)];
  }
}

class DelayedFixture extends Fixture {
  @override Future<SourceTransfer> transfer(SourceItem selected)async{
    downloads++;return Transfer();
  }
}

void main(){
  testWidgets('TV focuses transfer cancel then restores original preview action',(t)async{
    t.view.devicePixelRatio=1;t.view.physicalSize=const Size(960,540);
    addTearDown(t.view.resetDevicePixelRatio);addTearDown(t.view.resetPhysicalSize);
    final provider=DelayedFixture();
    await t.pumpWidget(MaterialApp(builder:(_,child)=>TelevisionPresentation(child:child!),
      home:SourceBrowsePage<Object>(sourceName:'Synthetic Sources',session:SourceBrowseSession(provider),onDiscardResult:(_)async{},onAction:(item,file,role,action)async=>null)));
    await t.pumpAndSettle();await t.tap(find.text('Nested'));await t.pumpAndSettle();
    await t.tap(find.text('Synthetic.wav'));await t.pumpAndSettle();
    await t.ensureVisible(find.text('Preview selected'));await t.tap(find.text('Preview selected'));
    await t.pump();await t.pump(const Duration(milliseconds:100));await t.pump();
    expect(provider.downloads,1);
    expect(FocusManager.instance.primaryFocus?.debugLabel,'Sources cancel transfer');
    await t.sendKeyEvent(LogicalKeyboardKey.select);
    await t.pumpAndSettle();
    expect(find.text('Transfer cancelled. Your selection is kept.'),findsOneWidget);
    expect(FocusManager.instance.primaryFocus?.debugLabel,'Sources preview');
  });

  testWidgets('TV Sources leaves search nonediting, shows side-by-side actions, preserves list and stops without download',(t)async{
    t.view.devicePixelRatio=1;
    t.view.physicalSize=const Size(960,540);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    final provider=LongFixture();
    await t.pumpWidget(MaterialApp(builder:(_,child)=>TelevisionPresentation(child:child!),
      home:SourceBrowsePage<Object>(sourceName:'Synthetic Sources',session:SourceBrowseSession(provider),onDiscardResult:(_)async{},onAction:(item,file,role,action)async=>null)));
    await t.pumpAndSettle();
    final search=t.widget<TextField>(find.byType(TextField));
    expect(search.readOnly,isTrue);
    expect(search.enableIMEPersonalizedLearning,isFalse);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await t.pumpAndSettle();
    expect(t.widget<TextField>(find.byType(TextField)).readOnly,isTrue);
    await t.tap(find.text('Nested'));await t.pumpAndSettle();
    expect(find.text('Synthetic Sources'),findsWidgets);
    await t.tap(find.text('Synthetic.wav'));await t.pumpAndSettle();
    expect(find.text('Edit details'),findsOneWidget);
    final list=t.getRect(find.byType(ListView));
    final action=t.getRect(find.text('Edit details'));
    expect(list.height,greaterThan(150));
    expect(list.right,lessThan(action.center.dx));
    expect(provider.downloads,0);
    await t.drag(find.byType(ListView),const Offset(0,-400));await t.pumpAndSettle();
    expect(find.text('Row 6.wav'),findsOneWidget);
    expect(find.text('Edit details'),findsOneWidget);
    expect(t.takeException(),isNull);
  });
}
