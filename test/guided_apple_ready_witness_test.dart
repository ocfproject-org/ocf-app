// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/guided_apple_ready_witness.dart';

void main() {
  test('fixed actual-readiness diagnostics never expose arbitrary native strings', () {
    final fields=guidedAppleReadyFields({
      'runtime':'stillwater','stage':'initializing','failure':'initialization-rejected',
      'domain':'webkit','code':4,'action':'allowed','response':'allowed','finish':'accepted',
      'actionFrame':'main','responseFrame':'main','actionURL':'match','responseURL':'match','finishURL':'match',
      'init':'error','closed':false,'failed':true,'loaded':false,'ready':false,'positiveBounds':true,'attachedAtNavigation':true,'boundsAtNavigation':true,'navigationReturned':true,'scheme':'served',
      'privatePath':'/private/person','unexpectedPayload':'https://private.example/value',
    });
    expect(fields,{
      'runtime':'stillwater','stage':'initializing','failure':'initialization-rejected',
      'domain':'webkit','action':'allowed','response':'allowed','finish':'accepted','init':'error',
      'actionFrame':'main','responseFrame':'main','actionURL':'match','responseURL':'match','finishURL':'match',
      'closed':false,'failed':true,'loaded':false,'ready':false,'positiveBounds':true,'attachedAtNavigation':true,'boundsAtNavigation':true,'navigationReturned':true,'scheme':'served','code':4,
    });
    final invalid=guidedAppleReadyFields({'runtime':'/private/person','code':100001,'stage':'arbitrary','failed':'true','actionURL':'https://private.example/secret'});
    expect(invalid.values.toSet(),{'unknown'});
    expect(guidedAppleReadyFields({'stage':'session-released'})['stage'],'session-released');
    expect(guidedAppleReadyFields(null).values.toSet(),{'unknown'});
  });
  test('classify fixed failure kinds without forwarding raw errors', () {
    expect(guidedAppleReadyFailure(PlatformException(code:'guided_unavailable',message:'private')), 'guided-unavailable');
    expect(guidedAppleReadyFailure(PlatformException(code:'private',message:'private')), 'other');
    expect(guidedAppleReadyFailure(TimeoutException('private')), 'timeout');
    expect(guidedAppleReadyFailure(TestFailure('private')), 'assertion');
    expect(guidedAppleReadyFailure(StateError('private')), 'other');
  });
}
