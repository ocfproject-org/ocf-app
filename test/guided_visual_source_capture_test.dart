// SPDX-License-Identifier: Apache-2.0
import 'dart:ffi' show DynamicLibrary;
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/stereo_prompt.dart';
import 'package:ocf_preview/welcome.dart';

void main() {
  final env = Platform.environment;
  final capture = env['OCF_GUIDED_SOURCE_CAPTURE'];
  final isolated = Platform.isLinux && capture != null &&
      capture.startsWith('/tmp/ocf-guided-main-migration.') &&
      (env['XDG_DATA_HOME'] ?? '').startsWith('$capture/') &&
      (env['XDG_CONFIG_HOME'] ?? '').startsWith('$capture/');
  testWidgets('actual ordinary Play route and lightweight guidance source screenshots', (tester) async {
    final library = DynamicLibrary.open('${env['LD_LIBRARY_PATH']}/libocf_engine.so');
    expect(library.providesSymbol('ocf_test_resume_output'),isTrue,
        reason: 'Use only the synthetic paced-null audio engine.');
    final fonts=env['OCF_GUIDED_CAPTURE_FONTS']!;
    await tester.runAsync(() async {
      for(final (family,name) in [('Roboto','Roboto-Regular.ttf'),('Ahem','Roboto-Regular.ttf'),('MaterialIcons','MaterialIcons-Regular.otf')]) {
        await (FontLoader(family)..addFont(File('$fonts/$name').readAsBytes().then(ByteData.sublistView))).load();
      }
      final root=(await ManagedLibrary.open()).root;
      expect(root.path,startsWith(env['XDG_DATA_HOME']!));
      await LocalWelcomeStore(root:root).dismiss();
      await LocalStereoPromptStore(root:root).dismiss();
    });
    tester.view.devicePixelRatio=1;
    tester.view.physicalSize=const Size(490,950);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final dispatcher=tester.binding.platformDispatcher;
    dispatcher.localesTestValue=[const Locale('en')];
    dispatcher.platformBrightnessTestValue=Brightness.dark;
    addTearDown(dispatcher.clearLocalesTestValue);
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    final boundary=GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key:boundary,child:OcfPreview(
      visualPracticeLabs:true,createEngine:()=>NativeEngine())));
    Future<void> waitFor(bool Function() ready,String label) async {
      for(var i=0;i<200&&!ready();i++) {
        await tester.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:10)));
        await tester.pump(const Duration(milliseconds:25));
      }
      expect(ready(),isTrue,reason:label);
    }
    Future<void> captureScreen(String name) async {
      // Active visual painters can keep scheduling frames. Capture a stable
      // sampled frame without asking the animation clock to settle forever.
      await tester.pump(const Duration(milliseconds:300));
      await tester.runAsync(() async {
        final render=boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final frame=await render.toImage(pixelRatio:1);
        try {
          final bytes=(await frame.toByteData(format:ui.ImageByteFormat.png))!;
          await File('$capture/$name.png').writeAsBytes(bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes));
        } finally { frame.dispose(); }
      });
    }
    final entry=find.widgetWithText(OutlinedButton,'Visual practice');
    await waitFor(()=>entry.evaluate().length==1&&tester.widget<OutlinedButton>(entry).onPressed!=null,'ordinary Play entry available');
    await tester.ensureVisible(entry);
    await captureScreen('guided-visual-play-source');
    await tester.tap(entry);
    await tester.pumpAndSettle();
    final energy=find.widgetWithText(FilledButton,'Energy Ball');
    expect(energy,findsOneWidget);
    await tester.ensureVisible(energy);
    await captureScreen('guided-visual-modules-source');
    await tester.tap(energy);
    await tester.pump(const Duration(milliseconds:450));
    await waitFor(()=>find.text('Energy Ball').evaluate().isNotEmpty,'actual energy-ball route');
    await tester.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:150)));
    await tester.pump(const Duration(milliseconds:300));
    await captureScreen('guided-visual-energy-ball-source');
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  },skip:!isolated);
}
