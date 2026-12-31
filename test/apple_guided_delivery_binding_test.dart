// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import '../lib/guided_native_viewport.dart';

void main() {
  test('Apple guided qualification and delivery marks never masquerade', () {
    final one = List.filled(64, 'a').join();
    final two = List.filled(64, 'b').join();
    Map<String, String> bound(String digest, String purpose) => {'digest': digest, 'purpose': purpose};
    expect(appleGuidedDeliveryMatches('', '', null), isTrue);
    expect(appleGuidedDeliveryMatches('', '', bound(one, 'delivery')), isFalse);
    expect(appleGuidedDeliveryMatches(one, 'delivery', null), isFalse);
    expect(appleGuidedDeliveryMatches(one, 'delivery', bound(two, 'delivery')), isFalse);
    expect(appleGuidedDeliveryMatches('proof', 'proof', bound('proof', 'proof')), isFalse);
    expect(appleGuidedDeliveryMatches(one, 'delivery', bound(one, 'delivery')), isTrue);
    expect(appleGuidedDeliveryMatches(one, 'delivery', bound(one, 'owner-rehearsal')), isFalse);
    expect(appleGuidedDeliveryMatches(one, 'owner-rehearsal', bound(one, 'owner-rehearsal')), isTrue);
    expect(appleGuidedDeliveryMatches(one, 'delivery', {...bound(one, 'delivery'), 'extra': 'bad'}), isFalse);
  });
}
