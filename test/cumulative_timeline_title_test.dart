// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/timeline_options_copy.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/saved_sessions_page.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_page.dart';

const locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];

Future<void> waitFor(WidgetTester tester, Finder target) async {
  for (var tries = 0; tries < 100 && target.evaluate().isEmpty; tries++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(target, findsOneWidget);
}

MaterialApp host(Locale locale, Widget child) => MaterialApp(
  locale: locale,
  supportedLocales: locales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: child,
);

class _SyntheticLibrary extends ManagedLibrary {
  _SyntheticLibrary(super.root, this.bed);

  final LocalAudio bed;

  @override
  Future<List<LocalAudio>> list() async => [bed];
}

_SyntheticLibrary syntheticLibrary(Directory root) {
  const pcm = 2 * timelineRate * 2;
  final wav = ByteData(44 + pcm)
    ..setUint32(0, 0x52494646)
    ..setUint32(4, 36 + pcm, Endian.little)
    ..setUint32(8, 0x57415645)
    ..setUint32(12, 0x666d7420)
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, timelineRate, Endian.little)
    ..setUint32(28, timelineRate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little)
    ..setUint32(36, 0x64617461)
    ..setUint32(40, pcm, Endian.little);
  final bytes = wav.buffer.asUint8List();
  final bed = LocalAudio(
    sha256.convert(bytes).toString(),
    'wav',
    'Original sound bed Ω',
    MediaRole.signalBed,
    2,
  );
  final library = _SyntheticLibrary(root, bed);
  File(library.pathOf(bed))
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes);
  return library;
}

void main() {
  test('locked editor read distinguishes a missing file from a saved same title',
      () async {
    final root = Directory.systemTemp.createTempSync('ocf-new-timeline-title-');
    addTearDown(() => root.deleteSync(recursive: true));
    final store = TimelineStore(root);
    expect((await store.readForEditor()).isNew, isTrue);
    await store.write(SessionTimeline(title: 'My timeline', blocks: []), []);
    final saved = await store.readForEditor();
    expect(saved.isNew, isFalse);
    expect(saved.draft.timeline.title, 'My timeline');
  });

  testWidgets('only an unedited synthesized title follows locale changes', (tester) async {
    await tester.binding.setSurfaceSize(const Size(440, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final root = Directory.systemTemp.createTempSync('ocf-timeline-switch-');
    addTearDown(() => root.deleteSync(recursive: true));
    final child = TimelinePage(library: ManagedLibrary(root), media: []);
    Future<void> mount(Locale locale) async {
      await tester.pumpWidget(host(locale, child));
      await tester.pumpAndSettle();
    }

    await tester.runAsync(() => mount(const Locale('en')));
    await waitFor(tester, find.byWidgetPredicate((w) =>
        w is TextField && w.enabled == true &&
        w.controller?.text == 'My timeline'));
    await mount(const Locale('es'));
    final spanish = await AppLocalizations.delegate.load(const Locale('es'));
    final spanishTitle = find.widgetWithText(TextField, spanish.timelineName);
    expect(tester.widget<TextField>(spanishTitle).controller!.text, spanish.timelineDefaultName);
    await tester.enterText(spanishTitle, 'Authored Ω');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await mount(const Locale('pt', 'BR'));
    final portuguese = await AppLocalizations.delegate.load(const Locale('pt', 'BR'));
    expect(tester.widget<TextField>(
        find.widgetWithText(TextField, portuguese.timelineName)).controller!.text, 'Authored Ω');
    expect(File('${root.path}/session-timeline.json').existsSync(), isFalse);
    expect(tester.takeException(), isNull);
  });

  for (final locale in locales) {
    testWidgets(
      'new named title is saved once, reopens, and preserves its relationships: $locale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(440, 1500));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = Directory.systemTemp.createTempSync(
          'ocf-new-named-default-',
        );
        addTearDown(() => root.deleteSync(recursive: true));
        final library = syntheticLibrary(root);
        final bed = library.bed;
        final originalAudio = File(library.pathOf(bed)).readAsBytesSync();
        final shelf = MorningSessionStore(library);
        final copy = await AppLocalizations.delegate.load(locale);
        final options = TimelineOptionsCopy(locale.toLanguageTag());
        final expected = switch (locale.languageCode) {
          'es' => 'Mi línea de tiempo',
          'pt' => 'Minha linha do tempo',
          _ => 'My timeline',
        };
        final saves = <MorningSession>[];
        await tester.runAsync(
          () => tester.pumpWidget(
            host(
              locale,
              TimelinePage(
                library: library,
                media: [bed],
                saveNamedSession: (selection) async {
                  saves.add(await shelf.saveTimeline(selection.timeline));
                },
              ),
            ),
          ),
        );
        await waitFor(
          tester,
          find.byWidgetPredicate(
            (w) =>
                w is TextField &&
                w.enabled == true &&
                w.controller?.text == expected,
          ),
        );
        expect(
          tester.widget<TextField>(find.widgetWithText(TextField, options.timelineName)).controller!.text,
          expected,
        );
        final newBlock = find.widgetWithText(OutlinedButton, options.timelineNewBlock);
        final timelineScroll = find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        );
        // Translated help text and new timeline options can leave this lazy
        // ListView child unbuilt. Scroll the actual viewport, then allow a
        // layout frame before tapping; the bottom action bar must not cover it.
        if (newBlock.evaluate().isEmpty) {
          await tester.scrollUntilVisible(newBlock, 240, scrollable: timelineScroll);
        }
        await tester.ensureVisible(newBlock);
        await tester.pumpAndSettle();
        expect(newBlock.hitTestable(), findsOneWidget);
        expect(tester.getRect(newBlock).bottom,
            lessThanOrEqualTo(tester.getRect(timelineScroll).bottom));
        await tester.tap(newBlock);
        await tester.pumpAndSettle();
        const name = 'Authored block Ω';
        await tester.enterText(
          find.widgetWithText(TextField, copy.segBlockName),
          name,
        );
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        final picker = find.text(copy.audioSourceLibrary).first;
        await tester.tap(picker);
        await tester.pumpAndSettle();
        await tester.tap(find.text(bed.title).last);
        await tester.pumpAndSettle();
        final keep = find.widgetWithText(FilledButton, copy.segKeepOrder);
        if (keep.evaluate().isEmpty) {
          await tester.scrollUntilVisible(keep, 220, scrollable: find.byType(Scrollable).first);
        }
        await tester.ensureVisible(keep);
        await tester.pumpAndSettle();
        await tester.tap(keep);
        await tester.pumpAndSettle();
        final save = find.text(copy.timelineSaveNamed);
        for (var i = 0; i < 2; i++) {
          await tester.runAsync(() => tester.tap(save));
          await tester.pump();
          await waitFor(tester, find.text(copy.timelineNamedSaved));
        }
        expect(saves, hasLength(2));
        expect(saves[0].id, saves[1].id);
        final first = saves.first;
        expect(first.title, expected);
        if (locale.languageCode == 'en') {
          final recipe = first.recipe!;
          final legacy = PackRecipe(
            'My timeline',
            MixDraft()..noise = null,
            [bed],
            const {},
            const {},
            SessionTimeline(
              title: 'My timeline',
              blocks: recipe.timeline!.blocks,
            ),
          );
          final exact = utf8.encode(jsonEncode(legacy.encode()));
          expect(first.id, sha256.convert(exact).toString());
          expect(
            File('${root.path}/session-packs/${first.id}/session.json')
                .readAsBytesSync(),
            exact,
          );
        }
        expect(first.recipe!.timeline!.blocks.single.title, name);
        expect(first.recipe!.timeline!.blocks.single.bedKey, bed.key);
        expect(
          File('${root.path}/session-timeline.json').existsSync(),
          isFalse,
        );
        final reopened = await tester.runAsync(() => shelf.load(first.id));
        expect(reopened!.title, expected);
        final oldRecipe = File(
          '${root.path}/session-packs/${first.id}/session.json',
        );
        final originalRecipe = oldRecipe.readAsBytesSync();
        expect(sha256.convert(originalRecipe).toString(), first.id);
        await tester.runAsync(() => shelf.pin(first.id));

        // Reopen the stored title in a different language through the actual
        // Saved Sessions page. The locale only changes the controls, never the
        // title or the content-addressed recipe that the user already saved.
        final alternate = locale.languageCode == 'pt'
            ? const Locale('es')
            : const Locale('pt', 'BR');
        final otherCopy = await AppLocalizations.delegate.load(alternate);
        await tester.runAsync(
          () => tester.pumpWidget(
            host(
              alternate,
              Builder(
                builder: (context) => SavedSessionsPage(
                  load: shelf.list,
                  play: (_) async => fail('Editing should not play'),
                  canEdit: shelf.canEditNamedTimeline,
                  canDelete: shelf.canDeleteLocalSession,
                  edit: (id) async {
                    final loaded = await shelf.load(id);
                    if (!context.mounted) return;
                    await Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => TimelinePage(
                          library: library,
                          media: [bed],
                          starter: loaded.recipe!.timeline,
                          editingNamedSession: true,
                          saveNamedSession: (selection) async {
                            await shelf.replaceNamedTimeline(
                              id,
                              selection.timeline,
                            );
                          },
                        ),
                      ),
                    );
                  },
                  delete: shelf.deleteLocalSession,
                ),
              ),
            ),
          ),
        );
        final row = find.widgetWithText(ListTile, expected);
        await waitFor(tester, row);
        expect(oldRecipe.readAsBytesSync(), orderedEquals(originalRecipe));
        expect(await tester.runAsync(shelf.pinnedIds), {first.id});

        Future<void> manage(Finder item, String action) async {
          final menu = find.descendant(
            of: item,
            matching: find.byTooltip(otherCopy.savedSessionsManage),
          );
          await tester.ensureVisible(menu);
          await tester.tap(menu);
          await tester.pumpAndSettle();
          await tester.runAsync(() => tester.tap(find.text(action)));
          await tester.pump();
        }

        await manage(row, otherCopy.savedSessionsEdit);
        final title = find.widgetWithText(TextField, otherCopy.timelineName);
        await waitFor(
          tester,
          find.byWidgetPredicate(
            (widget) =>
                widget is TextField &&
                widget.enabled == true &&
                widget.controller?.text == expected,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(title).controller!.text, expected);
        expect(oldRecipe.readAsBytesSync(), orderedEquals(originalRecipe));
        final rename = locale.languageCode == 'en'
            ? 'Manual title Ω'
            : 'My timeline';
        await tester.ensureVisible(title);
        await tester.enterText(title, rename);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tester.runAsync(
          () => tester.tap(find.text(otherCopy.savedMixSave)),
        );
        await waitFor(tester, find.text(otherCopy.timelineUpdated));
        final back = MaterialLocalizations.of(
          tester.element(find.byType(AppBar)),
        ).backButtonTooltip;
        await tester.runAsync(() => tester.tap(find.byTooltip(back)));
        await tester.pump(const Duration(milliseconds: 400));
        final renamed = find.widgetWithText(ListTile, rename);
        await waitFor(tester, renamed);

        final record = (await tester.runAsync(shelf.list))!.single;
        expect(record.title, rename);
        expect(record.id, isNot(first.id));
        expect(
          record.recipe!.timeline!.blocks.single.toJson(),
          first.recipe!.timeline!.blocks.single.toJson(),
        );
        final newRecipe = File(
          '${root.path}/session-packs/${record.id}/session.json',
        );
        final renamedBytes = newRecipe.readAsBytesSync();
        expect(sha256.convert(renamedBytes).toString(), record.id);
        expect(oldRecipe.existsSync(), isFalse);
        expect(await tester.runAsync(shelf.pinnedIds), {record.id});
        expect(
          File(library.pathOf(bed)).readAsBytesSync(),
          orderedEquals(originalAudio),
        );

        // Cancel is deliberately separate from the confirmed delete. Neither
        // action should touch the shared sound bed or create a working draft.
        await manage(renamed, otherCopy.savedSessionsDelete);
        final confirm = find.widgetWithText(
          FilledButton,
          otherCopy.savedSessionsDelete,
        );
        await waitFor(tester, confirm);
        final cancel = MaterialLocalizations.of(
          tester.element(find.byType(AlertDialog)),
        ).cancelButtonLabel;
        await tester.tap(find.widgetWithText(TextButton, cancel));
        await tester.pumpAndSettle();
        expect(newRecipe.readAsBytesSync(), orderedEquals(renamedBytes));
        expect(await tester.runAsync(shelf.pinnedIds), {record.id});
        expect(renamed, findsOneWidget);

        await manage(renamed, otherCopy.savedSessionsDelete);
        await waitFor(tester, confirm);
        await tester.runAsync(() => tester.tap(confirm));
        await tester.pump(const Duration(milliseconds: 400));
        await waitFor(tester, find.text(otherCopy.savedSessionsEmpty));
        expect(await tester.runAsync(shelf.list), isEmpty);
        expect(await tester.runAsync(shelf.pinnedIds), isEmpty);
        expect(newRecipe.existsSync(), isFalse);
        expect(
          File('${root.path}/session-timeline.json').existsSync(),
          isFalse,
        );
        final finalAudio = File(library.pathOf(bed)).readAsBytesSync();
        expect(finalAudio, orderedEquals(originalAudio));
        expect(sha256.convert(finalAudio).toString(), bed.sha256);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
