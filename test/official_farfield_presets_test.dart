// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/official_farfield_presets.dart';
import 'package:ocf_preview/official_focus_beds.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Quick Play has the original five Focus beds and twelve exact named loops',
    () async {
      final standard = await loadOfficialFocusBeds();
      final quick = await loadQuickPlayFocusBeds();
      expect(standard.map((bed) => bed.level), [10, 11, 12, 15, 21]);
      expect(
        quick.where((bed) => bed.preset == null).map((bed) => bed.sha),
        standard.map((bed) => bed.sha),
      );
      expect(quick.length, 17);
      final named = quick.where((bed) => bed.preset != null);
      expect(named.length, 12);
      final concentration = named.singleWhere(
        (bed) => bed.preset?.id == 'concentration',
      );
      expect(concentration.seconds, 1200);
      expect(concentration.url.host, 'github.com');
      expect(concentration.url.path, contains('/farfield-presets-0.1.0/'));
      expect(
        concentration.url.pathSegments.last,
        'ocf-preset-concentration-farfield-20m-steady-loop.flac',
      );
      expect(named.any((bed) => bed.preset?.id == 'sleep-90'), isFalse);
    },
  );

  test('manifest rejects mismatched files and duplicate payloads', () async {
    final asset = await rootBundle.loadString(
      'assets/focus/farfield-presets.json',
    );
    final data = jsonDecode(asset) as Map<String, dynamic>;
    final rows = (data['presets'] as List).cast<Map<String, dynamic>>();
    final changed = [...rows];
    changed[0] = {...rows.first, 'asset': '../../unsafe.flac'};
    expect(
      () => OfficialFarfieldPreset.decode(
        jsonEncode({...data, 'presets': changed}),
      ),
      throwsFormatException,
    );
    changed[0] = rows[1];
    expect(
      () => OfficialFarfieldPreset.decode(
        jsonEncode({...data, 'presets': changed}),
      ),
      throwsFormatException,
    );
  });
}
