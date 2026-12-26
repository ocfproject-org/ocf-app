// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/stereo_prompt.dart';
import 'package:ocf_preview/welcome.dart';

/// Only the OS picker boundary is mocked in this source widget regression.
/// The separate hosted macOS probe must exercise the actual native sheet.
class _CancelledLibrary extends ManagedLibrary {
  _CancelledLibrary(super.root);
  MediaRole? selected;
  @override
  Future<LocalAudio?> pickAndImport(MediaRole role) async {
    selected = role;
    return null;
  }
}

void main() {
  testWidgets(
    'desktop user keyboard reaches exact managed import role without neighboring focus false positive',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 600);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final root = Directory.systemTemp.createTempSync('ocf-keyboard-picker-');
      addTearDown(() => root.deleteSync(recursive: true));
      final library = _CancelledLibrary(root);
      final key = GlobalKey();
      await tester.runAsync(() async {
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              locale: const Locale('en'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              theme: ocfTheme(Brightness.light),
              home: ListeningPage(
                openLibrary: () async => library,
                welcome: LocalWelcomeStore(root: root),
                stereoPrompt: LocalStereoPromptStore(root: root),
                themeMode: ThemeMode.light,
                onThemeChanged: null,
              ),
            ),
          ),
        );
        final button = find.widgetWithText(
          FilledButton,
          'Browse official recordings',
        );
        for (var i = 0; i < 100; i++) {
          if (button.evaluate().isNotEmpty &&
              tester.widget<FilledButton>(button).onPressed != null)
            break;
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await tester.pump();
        }
        expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      });
      await tester.pumpAndSettle();
      Future<List<int>> pixels(Rect region) async => (await tester.runAsync(
        () async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1);
          try {
            final raw = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!.buffer.asUint8List();
            return [
              for (var y = region.top.floor(); y < region.bottom.floor(); y++)
                for (var x = region.left.floor(); x < region.right.floor(); x++)
                  ...raw.sublist(
                    (y * image.width + x) * 4,
                    (y * image.width + x) * 4 + 3,
                  ),
            ];
          } finally {
            image.dispose();
          }
        },
      ))!;
      double difference(List<int> a, List<int> b) {
        var changed = 0;
        for (var i = 0; i < a.length; i += 3) {
          if ((a[i] - b[i]).abs() >= 10 ||
              (a[i + 1] - b[i + 1]).abs() >= 10 ||
              (a[i + 2] - b[i + 2]).abs() >= 10)
            changed++;
        }
        return changed / (a.length ~/ 3);
      }

      Future<void> reach(
        String label, {
        bool rail = false,
        List<String> competitors = const [],
      }) async {
        final target = find.text(label);
        expect(target, findsOneWidget);
        final rect = tester.getRect(target);
        final region = Rect.fromLTRB(
          (rect.left - 18).clamp(0, 800),
          (rect.top - (rail ? 36 : 3)).clamp(0, 600),
          (rect.right + 18).clamp(0, 800),
          (rect.bottom + (rail ? 12 : 3)).clamp(0, 600),
        );
        final baseline = await pixels(region);
        final otherRegions = <String, Rect>{};
        final otherBaselines = <String, List<int>>{};
        for (final rival in competitors) {
          final rivalText = find.text(rival);
          expect(rivalText, findsOneWidget);
          final bounds = tester.getRect(rivalText);
          final crop = Rect.fromLTRB(
            (bounds.left - 18).clamp(0, 800),
            (bounds.top - 3).clamp(0, 600),
            (bounds.right + 18).clamp(0, 800),
            (bounds.bottom + 3).clamp(0, 600),
          );
          otherRegions[rival] = crop;
          otherBaselines[rival] = await pixels(crop);
        }
        for (var i = 0; i < 30; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
          final focus = FocusManager.instance.primaryFocus?.rect;
          final delta = difference(baseline, await pixels(region));
          final intended =
              focus != null &&
              focus.contains(rect.center) &&
              focus.width < 700 &&
              focus.height < 130;
          if (intended) {
            expect(
              delta,
              greaterThanOrEqualTo(.025),
              reason: 'Visible focus witness for $label',
            );
            if (competitors.isNotEmpty) {
              expect(delta, greaterThanOrEqualTo(.15));
              for (final rival in competitors) {
                final otherDelta = difference(
                  otherBaselines[rival]!,
                  await pixels(otherRegions[rival]!),
                );
                expect(
                  delta,
                  greaterThanOrEqualTo(otherDelta + .10),
                  reason: 'Intended role focus must dominate $rival',
                );
              }
            }
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
            await tester.pumpAndSettle();
            return;
          }
          expect(
            delta,
            lessThan(.025),
            reason: 'Neighboring focus must not look like $label',
          );
        }
        fail('Keyboard never reached $label');
      }

      await reach('Library', rail: true);
      expect(find.text('Add WAV, FLAC, MP3 or M4A'), findsOneWidget);
      await reach('Add WAV, FLAC, MP3 or M4A');
      expect(find.text('What kind of audio is this?'), findsOneWidget);
      await reach(
        'Signal bed',
        competitors: [
          'Ambience',
          'Narration',
          'Affirmation',
          'Complete recording',
        ],
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(library.selected, MediaRole.signalBed);
    },
    skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1',
  );
}
