// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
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

Finder titleField(AppLocalizations copy) =>
    find.widgetWithText(TextField, copy.timelineName);

void main() {
  for (final locale in locales) {
    testWidgets(
      'timeline localizes actual form and saved-block messages: $locale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(430, 1330));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = Directory.systemTemp.createTempSync('ocf-timeline-copy-');
        addTearDown(() => root.deleteSync(recursive: true));
        final copy = await AppLocalizations.delegate.load(locale);
        final lib = ManagedLibrary(root);
        final bed = LocalAudio(
          'a' * 64,
          'wav',
          'Original bed Ω',
          MediaRole.signalBed,
          50,
        );
        final voice = LocalAudio(
          'b' * 64,
          'wav',
          'Original voice Ω',
          MediaRole.narration,
          3,
        );
        const blockTitle = 'Fixture authored block Ω';
        final block = SessionSegment(
          title: blockTitle,
          bedKey: bed.key,
          bedGain: .65,
          voices: [SegmentVoice(voice.key, 0, .9)],
          fixedFrames: 12 * timelineRate,
        );
        final store = TimelineStore(root);
        await tester.runAsync(
          () => store.write(SessionTimeline(title: 'My timeline', blocks: []), [
            block,
          ]),
        );
        await tester.runAsync(
          () => tester.pumpWidget(
            host(locale, TimelinePage(library: lib, media: [bed, voice])),
          ),
        );
        final title = find.widgetWithText(TextField, copy.timelineName);
        await waitFor(
          tester,
          find.byWidgetPredicate(
            (widget) =>
                widget is TextField &&
                widget.controller?.text == 'My timeline' &&
                widget.enabled == true,
          ),
        );
        final printedTitle = switch (locale.languageCode) {
          'es' => 'Línea de tiempo de la sesión',
          'pt' => 'Linha do tempo da sessão',
          _ => 'Session timeline',
        };
        expect(find.widgetWithText(AppBar, printedTitle), findsOneWidget);
        final semantics = tester.ensureSemantics();
        try {
          expect(
            find.bySemanticsLabel(
              copy.timelineLocation(copy.tabCreate, printedTitle),
            ),
            findsOneWidget,
          );
        } finally {
          semantics.dispose();
        }
        expect(tester.widget<TextField>(title).controller!.text, 'My timeline');
        expect(find.text(copy.timelineNoSignal), findsWidgets);
        expect(find.text(copy.timelineAddSavedHint), findsOneWidget);
        final add = find.text(copy.timelineAddSaved(blockTitle));
        final scroll = find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(add, 130, scrollable: scroll);
        expect(find.text(copy.timelineVoiceCount(1)), findsOneWidget);
        await tester.tap(add);
        await tester.pumpAndSettle();
        expect(
          find.text(copy.timelineAddedNumber(blockTitle, 1)),
          findsOneWidget,
        );

        final levels = find.text(copy.timelineSetLevels);
        await tester.scrollUntilVisible(levels, -130, scrollable: scroll);
        await tester.tap(levels);
        await tester.pumpAndSettle();
        expect(find.text(copy.timelineSetLevelsHelp), findsOneWidget);
        await tester.tap(find.text(copy.timelineSetBedLevel));
        await tester.pumpAndSettle();
        expect(find.text(copy.timelineBedLevel(65)), findsOneWidget);
        await tester.tap(find.text(copy.timelineApplyLevels));
        await tester.pumpAndSettle();
        expect(find.text(copy.timelineLevelsWorking), findsOneWidget);

        final limit = find.widgetWithText(TextField, copy.timelineLimit);
        await tester.scrollUntilVisible(limit, -130, scrollable: scroll);
        await tester.enterText(limit, '1:99');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        final save = find.text(copy.timelineSave);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(find.text(copy.segTimeInvalid), findsOneWidget);
        await tester.enterText(limit, '0:15');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tester.runAsync(() => tester.tap(save));
        await waitFor(tester, find.text(copy.timelineDraftSaved));
        final record = (await tester.runAsync(store.read))!;
        expect(record.timeline.title, 'My timeline');
        expect(record.timeline.limitFrames, 15 * timelineRate);
        expect(record.timeline.blocks.single.title, blockTitle);
        expect(record.timeline.blocks.single.bedKey, bed.key);
        expect(record.timeline.blocks.single.voices.single.audioKey, voice.key);
        expect(record.presets.single.title, blockTitle);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'English source, Spanish and Brazilian validation keep the original block name',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync(
        'ocf-timeline-sweep-copy-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final bed = LocalAudio(
        'c' * 64,
        'wav',
        'Bed Ω',
        MediaRole.signalBed,
        120,
      );
      const name = 'Untranslated authored name Ω';
      final bad = SessionTimeline(
        title: name,
        blocks: [
          SessionSegment(
            title: name,
            bedKey: bed.key,
            focusLevel: 10,
            sweepToNext: true,
            voices: [],
            fixedFrames: 120 * timelineRate,
          ),
        ],
      );
      for (final locale in locales) {
        final copy = await AppLocalizations.delegate.load(locale);
        await tester.runAsync(
          () => tester.pumpWidget(
            host(
              locale,
              TimelinePage(
                key: ValueKey(locale),
                library: ManagedLibrary(root),
                media: [bed],
                starter: bad,
              ),
            ),
          ),
        );
        final expected = find.widgetWithText(OutlinedButton, copy.timelineSave);
        final keep = find.widgetWithText(
          OutlinedButton,
          copy.timelineKeepCurrent,
        );
        await waitFor(
          tester,
          find.byWidgetPredicate(
            (w) =>
                w is OutlinedButton &&
                w.onPressed != null &&
                w.child is Text &&
                (w.child! as Text).data == copy.timelineKeepCurrent,
          ),
        );
        expect(keep, findsOneWidget);
        expect(expected, findsNothing);
        final play = find.widgetWithText(FilledButton, copy.timelinePlay);
        expect(
          tester
              .widget<TextField>(
                find.widgetWithText(TextField, copy.timelineName),
              )
              .controller!
              .text,
          name,
        );
        await tester.tap(play);
        await tester.pumpAndSettle();
        expect(find.text(copy.timelineErrorNeedAwake(name)), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    },
  );
  for (final locale in locales) {
    testWidgets(
      'imported timeline, saved block chooser and named edit: $locale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(450, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = Directory.systemTemp.createTempSync(
          'ocf-timeline-imported-',
        );
        addTearDown(() => root.deleteSync(recursive: true));
        final library = ManagedLibrary(root);
        final store = TimelineStore(root);
        final copy = await AppLocalizations.delegate.load(locale);
        final bed = LocalAudio(
          'd' * 64,
          'wav',
          'Existing bed Ω',
          MediaRole.signalBed,
          60,
        );
        final preset = SessionSegment(
          title: 'Original saved block Ω',
          bedKey: bed.key,
          voices: [],
          fixedFrames: 50 * timelineRate,
        );
        final unrelated = SessionTimeline(
          title: 'Unrelated working draft Ω',
          blocks: [],
        );
        await tester.runAsync(() => store.write(unrelated, [preset]));
        final incoming = SessionTimeline(
          title: 'My timeline',
          blocks: [preset],
          ending: TimelineEnding.wakingC1,
          wakingMarkers: (
            returned: timelineRate,
            closer: 2 * timelineRate,
            lastWord: 3 * timelineRate,
          ),
        );
        final recipe = PackRecipe(
          incoming.title,
          MixDraft(),
          [bed],
          {},
          {},
          incoming,
        );
        await tester.runAsync(
          () => tester.pumpWidget(
            host(
              locale,
              TimelinePage(
                library: library,
                media: [bed],
                imported: (recipe: recipe, artwork: null),
              ),
            ),
          ),
        );
        await waitFor(tester, find.text(copy.timelineImported));
        expect(
          tester
              .widget<TextField>(
                find.widgetWithText(TextField, copy.timelineName),
              )
              .controller!
              .text,
          'My timeline',
        );
        expect(find.text(copy.timelineLegacyHelp), findsOneWidget);
        expect(
          find.widgetWithText(TextField, copy.timelineWakingReturnComplete),
          findsOneWidget,
        );
        final swap = find.text(copy.timelineUseLastDuration);
        await tester.ensureVisible(swap);
        await tester.tap(swap);
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(TextField, copy.timelineWakingTail),
          findsOneWidget,
        );

        final browse = find.widgetWithText(
          OutlinedButton,
          copy.timelineBrowseSaved,
        );
        final list = find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(browse, 140, scrollable: list);
        await tester.tap(browse);
        await tester.pumpAndSettle();
        final dialog = find.byType(SimpleDialog);
        expect(
          find.descendant(
            of: dialog,
            matching: find.text(copy.timelineBrowseSaved),
          ),
          findsOneWidget,
        );
        final entry = find.descendant(
          of: dialog,
          matching: find.text(preset.title),
        );
        expect(entry, findsOneWidget);
        await tester.tap(entry);
        await tester.pumpAndSettle();
        expect(
          find.text(copy.timelineBlockAdded(preset.title)),
          findsOneWidget,
        );

        SessionTimeline? named;
        await tester.runAsync(
          () => tester.pumpWidget(
            host(
              locale,
              TimelinePage(
                key: const ValueKey('named-test'),
                library: library,
                media: [bed],
                starter: incoming,
                editingNamedSession: true,
                saveNamedSession: (result) async => named = result.timeline,
              ),
            ),
          ),
        );
        await waitFor(tester, find.text(copy.timelineCustomCopy));
        await tester.tap(find.text(copy.savedMixSave));
        await tester.pumpAndSettle();
        expect(find.text(copy.timelineUpdated), findsOneWidget);
        expect(jsonEncode(named!.toJson()), jsonEncode(incoming.toJson()));
        final saved = (await tester.runAsync(store.read))!;
        expect(
          jsonEncode(saved.timeline.toJson()),
          jsonEncode(unrelated.toJson()),
        );
        expect(saved.presets.single.title, preset.title);
        expect(tester.takeException(), isNull);
      },
    );
  }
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
        final alternate = locale.languageCode == 'pt'
            ? const Locale('es')
            : const Locale('pt', 'BR');
        final otherCopy = await AppLocalizations.delegate.load(alternate);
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
          tester.widget<TextField>(titleField(copy)).controller!.text,
          expected,
        );
        final newBlock = find.text(copy.timelineNewBlock);
        await tester.ensureVisible(newBlock);
        await tester.tap(newBlock);
        await tester.pumpAndSettle();
        const name = 'Authored block Ω';
        await tester.enterText(
          find.widgetWithText(TextField, copy.segBlockName),
          name,
        );
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        final picker = find.widgetWithText(InputDecorator, copy.segBed);
        await tester.tap(picker);
        await tester.pumpAndSettle();
        await tester.tap(find.text(bed.title).last);
        await tester.pumpAndSettle();
        final keep = find.widgetWithText(FilledButton, copy.segKeepOrder);
        await tester.ensureVisible(keep);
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
        await tester.runAsync(() => shelf.pin(first.id));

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
        Future<void> manage(Finder item, String action) async {
          await tester.tap(
            find.descendant(
              of: item,
              matching: find.byTooltip(otherCopy.savedSessionsManage),
            ),
          );
          await tester.pumpAndSettle();
          await tester.runAsync(() => tester.tap(find.text(action)));
          await tester.pumpAndSettle();
        }

        await manage(row, otherCopy.savedSessionsEdit);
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
          tester.widget<TextField>(titleField(otherCopy)).controller!.text,
          expected,
        );
        final rename = locale.languageCode == 'en'
            ? 'Manual title Ω'
            : 'My timeline';
        await tester.enterText(titleField(otherCopy), rename);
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
        expect(await tester.runAsync(shelf.pinnedIds), {record.id});

        await manage(renamed, otherCopy.savedSessionsDelete);
        await tester.runAsync(
          () => tester.tap(
            find.widgetWithText(FilledButton, otherCopy.savedSessionsDelete),
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));
        await waitFor(tester, find.text(otherCopy.savedSessionsEmpty));
        expect(await tester.runAsync(shelf.list), isEmpty);
        expect(await tester.runAsync(shelf.pinnedIds), isEmpty);
        expect(File(library.pathOf(bed)).readAsBytesSync(), originalAudio);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
