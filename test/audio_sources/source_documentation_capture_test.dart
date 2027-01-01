// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/audio_sources/browse_session.dart';
import 'package:ocf_preview/audio_sources/source_browse_page.dart';
import 'package:ocf_preview/media.dart';
import 'source_browse_page_test.dart' show Fixture;

void main() {
  final output=Platform.environment['OCF_SOURCE_DOCUMENTATION_CAPTURE'];
  testWidgets('capture the actual Sources browser with a synthetic listing', (t) async {
    final fonts=Platform.environment['OCF_SOURCE_DOCUMENTATION_FONTS']!;
    await t.runAsync(() async {
      for(final (family,name) in [('Roboto','Roboto-Regular.ttf'),('Ahem','Roboto-Regular.ttf'),('MaterialIcons','MaterialIcons-Regular.otf')]) {
        await (FontLoader(family)..addFont(File('$fonts/$name').readAsBytes().then(ByteData.sublistView))).load();
      }
    });
    t.view.devicePixelRatio=1;
    t.view.physicalSize=const Size(490,950);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    final boundary=GlobalKey();
    final provider=Fixture();
    await t.pumpWidget(RepaintBoundary(key:boundary,child:MaterialApp(
      debugShowCheckedModeBanner:false,theme:ThemeData.dark(useMaterial3:true).copyWith(colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xff80cddd),brightness:Brightness.dark)),
      home:SourceBrowsePage<Object>(sourceName:'Synthetic audio folder',session:SourceBrowseSession(provider),
      onDiscardResult:(_)async{},onAction:(item,file,role,action)async=>null))));
    await t.pumpAndSettle();
    await t.tap(find.text('Nested'));await t.pumpAndSettle();
    await t.tap(find.text('Synthetic.wav'));await t.pumpAndSettle();
    await t.tap(find.text('Signal bed'));await t.pumpAndSettle();
    expect(provider.downloads,0);
    expect(find.text('Preview selected'),findsOneWidget);
    await t.runAsync(() async {
      final render=boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final frame=await render.toImage(pixelRatio:1);
      try {
        final bytes=(await frame.toByteData(format:ui.ImageByteFormat.png))!;
        await File(output!).writeAsBytes(bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes));
      } finally {frame.dispose();}
    });
  },skip:output==null);
}
