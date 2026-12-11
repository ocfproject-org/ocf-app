// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/audio_references_dialog.dart';
import 'package:ocf_preview/recording_removal.dart';

void main() {
  testWidgets('names every blocking session and sends Edit to the selected ID',
      (tester) async {
    String? picked;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
      return TextButton(
        onPressed: () => showDialog<void>(
          context: context,
          builder: (_) => AudioReferencesDialog(
            title: 'Large bed',
            references: AudioInUse({'the open mix'}, [
              (id: 'one', title: 'Evening plan', imported: false),
              (id: 'two', title: 'Morning plan', imported: false),
            ]),
            editSession: (id) async { picked = id; },
          ),
        ),
        child: const Text('Open'),
      );
    })));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Evening plan'), findsOneWidget);
    expect(find.text('Morning plan'), findsOneWidget);
    expect(find.text('the open mix'), findsOneWidget);
    expect(find.textContaining('was not deleted'), findsOneWidget);
    await tester.tap(find.text('Edit').last);
    await tester.pumpAndSettle();
    expect(picked, 'two');
  });
}
