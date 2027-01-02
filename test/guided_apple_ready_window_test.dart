// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/guided_native_viewport.dart';

void main() {
  test('ordinary non-Apple attempt counts and read behavior are unchanged', () async {
    for (final attempts in [70,60]) {
      final window=GuidedNativeReadyWindow.testing(attempts,false,()=>const Duration(hours:1));
      expect(window.allowsAttempt(attempts-1),isTrue);
      expect(window.allowsAttempt(attempts),isFalse);
      expect(await window.invoke(() async=>true),isTrue);
      final error=StateError('original');
      await expectLater(window.invoke<bool>(()=>Future.error(error)),throwsA(same(error)));
    }
  });
  test('Apple observation has a fixed wall bound and attempt cap, no late admission', () async {
    var elapsed=Duration.zero;
    final window=GuidedNativeReadyWindow.testing(70,true,()=>elapsed);
    expect(window.allowsAttempt(70),isTrue);
    expect(window.allowsAttempt(319),isTrue);
    expect(window.allowsAttempt(320),isFalse);
    elapsed=const Duration(seconds:44);
    expect(window.allowsAttempt(100),isTrue);
    expect(await window.invoke(() async=>true),isTrue);
    elapsed=const Duration(milliseconds:45990);
    final pending=Completer<bool>();
    final result=window.invoke(()=>pending.future);
    expect(await result,isNull);
    pending.complete(true);
    expect(await result,isNull);
    elapsed=const Duration(seconds:46);
    expect(window.allowsAttempt(0),isFalse);
    var calls=0;
    expect(await window.invoke(() async {calls++; return true;}),isNull);
    expect(calls,0);
  });
  test('actual Apple native failure still propagates, never interpreted as readiness', () async {
    final window=GuidedNativeReadyWindow.testing(70,true,()=>Duration.zero);
    final failure=PlatformException(code:'guided_unavailable');
    await expectLater(window.invoke<bool>(()=>Future.error(failure)),throwsA(same(failure)));
    expect(await window.invoke(() async=>false),isFalse);
  });
}
