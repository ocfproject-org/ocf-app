// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/saved_mix_editor.dart';
import 'package:ocf_preview/saved_sessions_page.dart';

void main() {
  testWidgets('Saved Sessions edits an independent mix at 200% text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(340, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final root = Directory.systemTemp.createTempSync('ocf-mix-edit-test-');
    addTearDown(() => root.deleteSync(recursive: true));
    final shelf = MorningSessionStore(ManagedLibrary(root));
    final original = MixDraft()
      ..noise = NoiseColor.pink
      ..timer = 10
      ..master = .63;
    final saved = (await tester.runAsync(
      () => shelf.saveMix('Original', original),
    ))!;
    final protected = (await tester.runAsync(
      () => shelf.saveMix('Imported pack', original),
    ))!;
    const foreign =
        'ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff';
    Directory('${root.path}/session-packs/${protected.id}')
        .renameSync('${root.path}/session-packs/$foreign');
    final protectedCard = (await tester.runAsync(() => shelf.load(foreign)))!;
    var local = saved;
    var saves = 0;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => SavedSessionsPage(
            load: () async => [local, protectedCard],
            play: (_) async => fail('Editing should not play'),
            canEdit: (id) async => id == local.id,
            canDelete: (id) async => id == local.id,
            edit: (id) async {
              expect(id, local.id);
              final recipe = local.recipe!;
              await openSavedMixEditor(
                context,
                title: recipe.title,
                mix: recipe.mix,
                media: const [],
                onSave: (title, mix) async {
                  local = await shelf.replaceNamedMix(id, title, mix);
                  saves++;
                },
              );
            },
            delete: (_) async => fail('Editing should not delete'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Protected mix'), findsOneWidget);
    final protectedMenu = find.descendant(
      of: find.byKey(const ValueKey(foreign)),
      matching: find.byTooltip('Manage saved session'),
    );
    await tester.tap(protectedMenu);
    await tester.pumpAndSettle();
    expect(find.text('Edit session'), findsNothing);
    await tester.tapAt(const Offset(10, 80));
    await tester.pumpAndSettle();

    final localMenu = find.descendant(
      of: find.byKey(ValueKey(saved.id)),
      matching: find.byTooltip('Manage saved session'),
    );
    Future<void> open() async {
      await tester.tap(localMenu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit session'));
      await tester.pumpAndSettle();
    }

    Finder field(String label) => find.widgetWithText(TextFormField, label);
    Future<void> show(Finder finder) async {
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(tester.element(finder), alignment: .5);
      await tester.pumpAndSettle();
      expect(finder.hitTestable(), findsOneWidget);
    }

    await open();
    await tester.enterText(field('Session name'), 'Discard me');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(saves, 0);
    expect(find.text('Original'), findsOneWidget);
    await open();
    expect(find.text('Edit saved mix'), findsOneWidget);
    await tester.enterText(field('Session name'), 'Updated');
    final noise = find.widgetWithText(InputDecorator, 'Background sound');
    await show(noise);
    await tester.tap(noise);
    await tester.pumpAndSettle();
    await tester.tap(find.text('white').last);
    await tester.pumpAndSettle();
    final timer = field('Sleep timer (seconds)');
    await show(timer);
    final save = find.text('Save changes');
    await tester.enterText(timer, '-5');
    await show(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(
      find.text('Check the highlighted fields before saving.'),
      findsOneWidget,
    );
    expect(saves, 0);
    await show(timer);
    await tester.enterText(timer, '900');
    final fade = find.byType(SwitchListTile).last;
    await show(fade);
    await tester.tap(fade);
    await tester.pumpAndSettle();
    await show(save);
    await tester.runAsync(() async {
      await tester.tap(save);
      for (var i = 0; i < 80 && saves == 0; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    expect(saves, 1);
    expect(find.text('Updated'), findsOneWidget);
    expect(original.noise, NoiseColor.pink);
    expect(original.timer, 10);
    expect(local.recipe!.mix.noise, NoiseColor.white);
    expect(local.recipe!.mix.timer, 900);
    expect(local.recipe!.mix.fade, isTrue);
    expect(local.recipe!.mix.master, .63);
    expect(tester.takeException(), isNull);
  });
}
