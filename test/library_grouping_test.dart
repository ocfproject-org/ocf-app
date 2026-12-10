// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/personal_takes.dart';

void main() {
  final isolated = Platform.environment['OCF_LIBRARY_WIDGET_FIXTURE'];
  testWidgets(
    'Library defaults to user audio and tags expandable template takes',
    (tester) async {
      expect(Platform.environment['XDG_DATA_HOME'], '$isolated/data');
      expect(Platform.environment['XDG_CONFIG_HOME'], '$isolated/config');
      final data = Directory('$isolated/data/ocf-preview');
      final media = Directory('${data.path}/media');
      await tester.runAsync(() async {
        await media.create(recursive: true);
        var marker = 0;
        Future<LocalAudio> seed(
          String name,
          MediaRole role, [
          MediaOrigin? origin,
        ]) async {
          final content = [marker++];
          final item = LocalAudio(
            sha256.convert(content).toString(),
            'wav',
            name,
            role,
            1.0,
            null,
            null,
            origin,
          );
          final path = '${media.path}/${item.key}';
          await File(path).writeAsBytes(content);
          await File('$path.json').writeAsString(jsonEncode(item.toJson()));
          return item;
        }

        await seed('My imported ambience', MediaRole.ambience);
        await seed(
          'My saved excerpt',
          MediaRole.signalBed,
          MediaOrigin.excerpt,
        );
        await seed(
          'Prior template take',
          MediaRole.narration,
          MediaOrigin.templateTake,
        );
        final old = await seed(
          'Older accepted template take',
          MediaRole.narration,
        );
        await PersonalTakeIndex(data).accept(
          personalPrompt(
            resource: 'hplus.shared.legacy-take',
            locale: 'en-US',
            sourceRevision: 'a' * 64,
            wording: 'Read this prompt',
          ),
          old,
        );
      });

      await tester.runAsync(() async {
        await tester.pumpWidget(
          const MaterialApp(
            home: ListeningPage(
              themeMode: ThemeMode.system,
              onThemeChanged: null,
            ),
          ),
        );
        final deadline = DateTime.now().add(const Duration(seconds: 4));
        while (DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
          await tester.pump();
          final btn = tester.widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Browse official recordings'),
          );
          if (btn.onPressed != null) break;
        }
      });
      await tester.tap(find.text('Library').last);
      await tester.pumpAndSettle();
      expect(find.text('My imported ambience'), findsOneWidget);
      expect(find.text('Ambience'), findsOneWidget);
      expect(find.text('My saved excerpt'), findsOneWidget);
      expect(find.text('Signal bed'), findsOneWidget);
      expect(find.text('Excerpt'), findsOneWidget);
      expect(find.text('2 saved takes'), findsOneWidget);
      expect(find.text('Prior template take'), findsNothing);
      expect(find.text('Older accepted template take'), findsNothing);
      await tester.ensureVisible(find.text('Template recordings'));
      await tester.tap(find.text('Template recordings'));
      await tester.pumpAndSettle();
      expect(find.text('Prior template take'), findsOneWidget);
      expect(find.text('Older accepted template take'), findsOneWidget);
      expect(find.text('Narration'), findsNWidgets(2));
      await tester.pumpWidget(const SizedBox.shrink());
    },
    skip: isolated == null,
  );
}
