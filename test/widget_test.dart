import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/main.dart';

void main() {
  testWidgets('Preview disables playback if the native engine cannot open', (
    tester,
  ) async {
    await tester.pumpWidget(
      OcfPreview(createEngine: () => throw StateError('offline test')),
    );
    expect(find.text('OCF Preview'), findsOneWidget);
    final browse = find.widgetWithText(
      FilledButton,
      'Browse official recordings',
    );
    expect(tester.widget<FilledButton>(browse).onPressed, isNull);
    expect(find.text('Mix multiple layers'), findsNothing);
    expect(
      find.text('Native audio is unavailable on this build.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    final create = find.widgetWithText(FilledButton, 'Build a custom mix');
    expect(tester.widget<FilledButton>(create).onPressed, isNull);
    expect(find.text('Mix multiple layers'), findsNothing);
  });
}
