// SPDX-License-Identifier: Apache-2.0
// Test-only closed diagnostic; no renderer or release admission.
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String,Object?> guidedAppleReadyFields(Map<Object?,Object?>? raw) {
  final enums = <String, Set<String>>{
    'runtime': {'stillwater','stillwater-light-box','stillwater-paths'},
    'stage': {'created','waiting-rules','waiting-presentation','starting-navigation','response-accepted','document-finished','initializing','native-ready','session-released'},
    'failure': {'none','other','load-deadline','presentation-deadline','response-deadline','finish-deadline','initialization-deadline','rules-missing','navigation-not-issued','navigation-failed','provisional-failed','web-process-terminated','initialization-args','initialization-rejected'},
    'domain': {'none','webkit','url','other'},
    'action': {'not-seen','allowed','denied'}, 'response': {'not-seen','allowed','denied'}, 'finish': {'not-seen','accepted','ignored'},
    'actionFrame': {'not-seen','none','main','subframe'}, 'responseFrame': {'not-seen','main','subframe'},
    for (final key in ['actionURL','responseURL','finishURL']) key: {'not-seen','match','mismatch'},
    'scheme': {'not-seen','accepted','served','denied','stopped'},
    'init': {'not-run','error','true','false-or-nonboolean'},
  };
  final values=raw??const <Object?,Object?>{};
  final code=values['code'];
  return <String, Object?>{
    for (final entry in enums.entries) entry.key: entry.value.contains(values[entry.key]) ? values[entry.key] : 'unknown',
    for (final key in ['closed','failed','loaded','ready','positiveBounds','attachedAtNavigation','boundsAtNavigation','navigationReturned']) key: values[key] is bool ? values[key] : 'unknown',
    'code': code is int && code.abs() <= 100000 ? code : 'unknown',
  };
}

String guidedAppleReadyFailure(Object error) {
  return error is PlatformException && error.code == 'guided_unavailable' ? 'guided-unavailable'
      : error is TimeoutException ? 'timeout' : error is TestFailure ? 'assertion' : 'other';
}
