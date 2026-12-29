// SPDX-License-Identifier: Apache-2.0
import 'dart:ui' show SemanticsAction;

import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/visual_audio_seek.dart';

void main() {
  test(
    'serializes latest committed target, retries busy and reports true failure',
    () {
      final q = VisualAudioSeekQueue();
      final sent = <double>[];
      bool submit(double x) {
        sent.add(x);
        return true;
      }

      q.request(15);
      expect(q.poll(0, submit), isFalse);
      q.request(60);
      q.request(165.1);
      expect(q.poll(1, submit), isFalse);
      expect(sent, [15]);
      expect(
        q.poll(0, (x) {
          sent.add(x);
          return false;
        }),
        isFalse,
      );
      expect(q.poll(1, submit), isFalse);
      expect(q.poll(0, submit), isFalse);
      expect(sent, [15, 165.1, 165.1]);
      expect(q.poll(2, submit), isTrue);
      expect(
        q.poll(2, submit),
        isFalse,
      ); // one terminal error, no automatic retry
      q.request(7);
      expect(q.poll(2, (_) => throw StateError('invalid output')), isTrue);
      q.request(80);
      q.reset();
      expect(q.poll(0, submit), isFalse);
      expect(sent, [
        15,
        165.1,
        165.1,
      ]); // stale target never reaches new session
    },
  );

  testWidgets(
    'actual slider drag commits once, preview is not real seek; keyboard and semantics commit',
    (tester) async {
      final sent = <double>[];
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 500,
                child: VisualAudioPositionSlider(
                  focusNode: focus,
                  position: 15,
                  duration: 300,
                  onSeek: sent.add,
                ),
              ),
            ),
          ),
        ),
      );
      final findSlider = find.byType(Slider);
      final rect = tester.getRect(findSlider);
      final gesture = await tester.startGesture(
        Offset(rect.left + 40, rect.center.dy),
      );
      await tester.pump();
      for (var i = 0; i < 12; i++) {
        await gesture.moveBy(const Offset(18, 0));
        await tester.pump();
      }
      expect(sent, isEmpty);
      expect(tester.widget<Slider>(findSlider).value, greaterThan(100));
      await gesture.up();
      await tester.pump();
      expect(sent, hasLength(1));
      expect(
        tester.widget<Slider>(findSlider).value,
        15,
      ); // native still authoritative
      // The slider's accessibility and keyboard handlers may invoke onChanged
      // directly or pair the callbacks. Both paths must commit.
      final slider = tester.widget<Slider>(findSlider);
      slider.onChanged!(30);
      expect(sent.last, 30);
      slider.onChangeStart!(30);
      slider.onChanged!(45);
      expect(sent.last, 30);
      slider.onChangeEnd!(45);
      expect(sent.last, 45);
      focus.requestFocus();
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      final before = sent.length;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(sent.length, greaterThan(before));
      final beforeSemantics = sent.length;
      SemanticsNode? actionNode;
      void visit(SemanticsNode node) {
        if (node.getSemanticsData().hasAction(SemanticsAction.increase)) {
          actionNode = node;
        }
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      visit(tester.getSemantics(findSlider));
      expect(actionNode, isNotNull);
      actionNode!.owner!.performAction(
        actionNode!.id,
        SemanticsAction.increase,
      );
      await tester.pump();
      expect(sent.length, greaterThan(beforeSemantics));
      semantics.dispose();
    },
  );
}
