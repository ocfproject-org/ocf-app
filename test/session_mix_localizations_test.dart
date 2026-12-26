// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/apple_portable_files.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/export_location.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/session_ui_copy.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/mix_panel.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/saved_bed_replacement_page.dart';
import 'package:ocf_preview/saved_mix_editor.dart';
import 'package:ocf_preview/saved_sessions_page.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/session_page.dart';
import 'package:ocf_preview/timeline.dart';

const _locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];
const _replacementLocales = [
  ..._locales,
  Locale('fr'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
];

class _Picker extends FileSelectorPlatform {
  _Picker(this.root);
  final Directory root;
  XFile? selected;
  bool cancel = false;
  final labels = <String?>[];
  final exports = <File>[];

  @override
  Future<FileSaveLocation?> getSaveLocation({
    List<XTypeGroup>? acceptedTypeGroups,
    SaveDialogOptions options = const SaveDialogOptions(),
  }) async {
    labels.add(acceptedTypeGroups!.single.label);
    if (cancel) return null;
    final output = File('${root.path}/${options.suggestedName}');
    exports.add(output);
    return FileSaveLocation(output.path);
  }

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    labels.add(acceptedTypeGroups!.single.label);
    return selected;
  }
}

MaterialApp _host(Locale locale, Widget home, {double textScale = 1}) =>
    MaterialApp(
      locale: locale,
      supportedLocales: _replacementLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      builder: (context, child) => textScale == 1
          ? child!
          : MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
      home: home,
    );

Future<void> _await(WidgetTester tester, Finder item) async {
  for (var i = 0; i < 200 && item.evaluate().isEmpty; ++i) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(item, findsOneWidget);
}

Future<void> _tap(
  WidgetTester tester,
  Finder item, {
  bool settle = true,
}) async {
  await tester.ensureVisible(item);
  expect(item.hitTestable(), findsOneWidget);
  await tester.runAsync(() => tester.tap(item));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

void main() {
  testWidgets('actual Session editor Apple portable JSON/ZIP transfer and cancel-review ownership', (tester) async {
    await tester.binding.setSurfaceSize(const Size(460,1300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final root=Directory.systemTemp.createTempSync('ocf-session-apple-');
    addTearDown(() => root.deleteSync(recursive:true));
    final channel=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final _exports=<File>[];
    var cancel=false;
    var pickCalls = 0;
    File? staged;
    File? original;
    channel.setMockMethodCallHandler(ApplePortableFiles.channel,(call) async {
      if (call.method=='saveSession') {
        if (cancel) return false;
        final source=File((call.arguments as Map)['path'] as String);
        expect(source.path,contains('/pack-exports/session-'));
        final result=await source.copy('${root.path}/external-${_exports.length}.${source.path.split('.').last}');
        _exports.add(result);
        return true;
      }
      expect(call.method,'pickSession');
      pickCalls++;
      if (cancel) return null;
      final intake=await Directory('${root.path}/apple-transfer-intake').create(recursive:true);
      original=_exports[0];
      staged=await original!.copy('${intake.path}/ocf-12345678-1234-1234-1234-123456789abc.json');
      return {'path':staged!.path,'name':'Selected.json'};
    });
    addTearDown(() => channel.setMockMethodCallHandler(ApplePortableFiles.channel,null));
    final library=ManagedLibrary(root);
    final copy=await AppLocalizations.delegate.load(const Locale('en'));
    const title='Apple portable session';
    await tester.pumpWidget(_host(const Locale('en'),SessionPage(
      library:library,media:const [],mix:MixDraft()..noise=NoiseColor.pink,
      initialTitle:title,extensions:const {},appleFiles:ApplePortableFiles(root),
    )));
    // Export success is published before the asynchronous private staging
    // directory cleanup completes. A disabled button can still be hit-testable;
    // wait for the actual next action to become enabled, not just for status.
    Future<void> awaitEnabledPackControl(String label) => _await(
      tester,
      find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate(
          (w) => (w is OutlinedButton && w.onPressed != null) ||
              (w is FilledButton && w.onPressed != null),
        ),
      ),
    );
    for(final label in [copy.sessionUiExportJson,copy.sessionUiExportZip]){
      await awaitEnabledPackControl(label);
      await _tap(tester,find.text(label),settle:false);
      await _await(tester,find.text(copy.sessionUiExported));
      await awaitEnabledPackControl(copy.sessionUiOpenPack);
      expect(Directory('${root.path}/pack-exports').listSync(), isEmpty);
    }
    expect(_exports.length,2);
    final recipe=PackRecipe.decode(jsonDecode(_exports[0].readAsStringSync()) as Map<String,Object?>);
    expect(recipe.title,title);
    final zip=await tester.runAsync(() => SessionPack.preview(_exports[1],library,zip:true));
    expect(zip!.recipe.title,title);
    await tester.runAsync(zip.cancel);
    await awaitEnabledPackControl(copy.sessionUiOpenPack);
    await _tap(tester,find.text(copy.sessionUiOpenPack),settle:false);
    await _await(tester,find.text(copy.sessionUiNoAutoPlay));
    expect(pickCalls, 1);
    expect(staged!.existsSync(), isTrue);
    expect(find.text(copy.sessionUiVerifiedFiles(0)),findsOneWidget);
    await _tap(tester,find.descendant(of:find.byType(AlertDialog),matching:find.text(copy.cancel)),settle:false);
    await _await(tester,find.text(copy.sessionUiImportCancelled));
    await awaitEnabledPackControl(copy.sessionUiExportJson);
    await tester.runAsync(() async {
      for(var i=0;i<40 && await staged!.exists();++i) {
        await Future<void>.delayed(const Duration(milliseconds:10));
      }
      expect(await staged!.exists(),isFalse);
      expect(await original!.exists(),isTrue);
      expect(await library.list(),isEmpty);
    });
    cancel=true;
    await awaitEnabledPackControl(copy.sessionUiExportJson);
    await _tap(tester,find.text(copy.sessionUiExportJson),settle:false);
    await _await(tester,find.text(copy.sessionUiExportCancelled));
    await awaitEnabledPackControl(copy.sessionUiOpenPack);
    expect(Directory('${root.path}/pack-exports').listSync(), isEmpty);
    expect(_exports.length,2);
    expect(tester.takeException(), isNull);
  });

  for (final locale in _locales) {
    testWidgets('real JSON/ZIP export, import review and failure UI: $locale', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(460, 1300));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync('ocf-session-copy-');
      addTearDown(() => root.deleteSync(recursive: true));
      final copy = await AppLocalizations.delegate.load(locale);
      final mix = MixDraft()..noise = NoiseColor.pink;
      final picker = _Picker(root);
      final library = ManagedLibrary(root);
      const title = 'User session Ω';
      await tester.runAsync(() => ExportLocation(root).setDesktop(root.path));
      await tester.pumpWidget(
        _host(
          locale,
          SessionPage(
            library: library,
            media: const [],
            mix: mix,
            initialTitle: title,
            extensions: const {},
            fileSelector: () => picker,
          ),
        ),
      );
      expect(
        find.text(switch (locale.languageCode) {
          'es' => 'Exportar receta JSON',
          'pt' => 'Exportar receita JSON',
          _ => 'Export recipe JSON',
        }),
        findsOneWidget,
      );
      expect(find.text(copy.sessionUiGeneratedCover), findsOneWidget);
      final field = find.widgetWithText(TextField, copy.savedMixName);
      expect(tester.widget<TextField>(field).controller!.text, title);
      await tester.enterText(field, '');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await _tap(tester, find.text(copy.sessionUiApply));
      expect(find.text(copy.sessionUiNeedName), findsOneWidget);
      await tester.enterText(field, title);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      for (final label in [copy.sessionUiExportJson, copy.sessionUiExportZip]) {
        await _tap(tester, find.text(label), settle: false);
        await _await(tester, find.text(copy.sessionUiExported));
      }
      expect(picker.labels, [copy.sessionUiFileType, copy.sessionUiFileType]);
      expect(picker.exports[0].path, endsWith('.json'));
      expect(picker.exports[1].path, endsWith('.zip'));
      final verified = PackRecipe.decode(
        jsonDecode(picker.exports[0].readAsStringSync())
            as Map<String, Object?>,
      );
      expect(verified.title, title);
      expect(verified.mix.noise, NoiseColor.pink);
      final preview = await tester.runAsync(
        () => SessionPack.preview(picker.exports[1], library, zip: true),
      );
      expect(preview!.recipe.title, title);
      expect(preview.recipe.mix.noise, NoiseColor.pink);
      expect(preview.artwork, isNotNull);
      await tester.runAsync(preview.cancel);

      final open = find.text(copy.sessionUiOpenPack);
      picker.selected = XFile(picker.exports[0].path);
      await _tap(tester, open, settle: false);
      await _await(tester, find.text(copy.sessionUiNoAutoPlay));
      expect(find.text(copy.sessionUiVerifiedFiles(0)), findsOneWidget);
      final dialog = find.byType(AlertDialog);
      await _tap(
        tester,
        find.descendant(of: dialog, matching: find.text(copy.cancel)),
        settle: false,
      );
      await _await(tester, find.text(copy.sessionUiImportCancelled));
      await _await(
        tester,
        find.ancestor(
          of: find.text(copy.sessionUiExportJson),
          matching: find.byWidgetPredicate(
            (w) => w is OutlinedButton && w.onPressed != null,
          ),
        ),
      );
      final wrong = File('${root.path}/wrong.txt')
        ..writeAsStringSync('not a session');
      picker.selected = XFile(wrong.path);
      await _tap(tester, open, settle: false);
      await _await(tester, find.text(copy.sessionUiChoosePack));
      picker.cancel = true;
      await _tap(tester, find.text(copy.sessionUiExportJson), settle: false);
      await _await(tester, find.text(copy.sessionUiExportCancelled));
      expect(picker.exports, hasLength(2));

      await tester.pumpWidget(
        _host(
          locale,
          SessionPage(
            key: const ValueKey('timeline export'),
            library: library,
            media: const [],
            mix: mix,
            initialTitle: title,
            extensions: const {},
            timeline: SessionTimeline(title: title, blocks: []),
            fileSelector: () => picker,
          ),
        ),
      );
      expect(find.text(copy.sessionUiCompactHelp), findsOneWidget);
      await _tap(tester, find.text(copy.sessionUiExportFlac), settle: false);
      await _await(tester, find.text(copy.sessionUiAudioNeedBlock));
      expect(picker.exports, hasLength(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Saved Sessions can edit and delete locally with translated menus: $locale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(420, 1050));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = Directory.systemTemp.createTempSync('ocf-shelf-copy-');
        addTearDown(() => root.deleteSync(recursive: true));
        final copy = await AppLocalizations.delegate.load(locale);
        final shelf = MorningSessionStore(ManagedLibrary(root));
        final original = MixDraft()..noise = NoiseColor.pink;
        await tester.runAsync(
          () => shelf.saveMix('Original saved mix Ω', original),
        );
        final related = (await tester.runAsync(
          () => shelf.saveMix('Keep this mix', original),
        ))!;
        var refuse = true;
        await tester.runAsync(
          () => tester.pumpWidget(
            _host(
              locale,
              Builder(
                builder: (context) => SavedSessionsPage(
                  load: shelf.list,
                  play: (_) async => fail('Editing must not play'),
                  canEdit: shelf.canDeleteLocalSession,
                  canDelete: shelf.canDeleteLocalSession,
                  edit: (id) async {
                    final entry = await shelf.load(id);
                    if (!context.mounted) return;
                    await openSavedMixEditor(
                      context,
                      title: entry.title,
                      mix: entry.recipe!.mix,
                      media: const [],
                      onSave: (title, draft) async =>
                          shelf.replaceNamedMix(id, title, draft),
                    );
                  },
                  delete: (id) async {
                    if (refuse)
                      throw const FormatException(
                        'This session contains files that could not be safely removed.',
                      );
                    await shelf.deleteLocalSession(id);
                  },
                ),
              ),
            ),
          ),
        );
        final first = find.widgetWithText(ListTile, 'Original saved mix Ω');
        await _await(tester, first);
        Future<void> menu(Finder row, String action) async {
          await _tap(
            tester,
            find.descendant(
              of: row,
              matching: find.byTooltip(copy.savedSessionsManage),
            ),
          );
          await _tap(tester, find.text(action));
        }

        await menu(first, copy.savedSessionsEdit);
        await _await(
          tester,
          find.widgetWithText(AppBar, copy.savedMixEditTitle),
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, copy.savedMixName),
          'Edited mix Ω',
        );
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        final noise = find.widgetWithText(OutlinedButton, copy.audioSourcePresets);
        await _tap(tester, noise);
        await _tap(tester, find.text(copy.quickRain).last);
        await _tap(tester, find.text(copy.savedMixSave));
        final row = find.widgetWithText(ListTile, 'Edited mix Ω');
        await _await(tester, row);
        final saved = (await tester.runAsync(shelf.list))!;
        expect(
          saved
              .singleWhere((item) => item.title == 'Edited mix Ω')
              .recipe!
              .mix
              .noise,
          NoiseColor.rain,
        );
        expect(original.noise, NoiseColor.pink);

        final dialog = find.byType(AlertDialog);
        Future<void> confirm(bool yes) async {
          await menu(row, copy.savedSessionsDelete);
          expect(
            find.text(copy.savedSessionsConfirmDelete('Edited mix Ω')),
            findsOneWidget,
          );
          final button = yes
              ? find.widgetWithText(FilledButton, copy.savedSessionsDelete)
              : find.descendant(of: dialog, matching: find.byType(TextButton));
          await _tap(tester, button);
        }

        await confirm(false);
        await _await(tester, row);
        await confirm(true);
        await _await(tester, find.text(copy.sessionUiUnsafeRemoval));
        expect(row, findsOneWidget);
        refuse = false;
        await confirm(true);
        for (var i = 0; i < 100 && row.evaluate().isNotEmpty; ++i) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
        expect(row, findsNothing);
        expect((await tester.runAsync(shelf.list))!.single.id, related.id);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Mix layer UI keeps audio selection, timing and mute semantics: $locale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(440, 1250));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final copy = await AppLocalizations.delegate.load(locale);
        final bed = LocalAudio(
          'a' * 64,
          'wav',
          'Ambient original Ω',
          MediaRole.ambience,
          25,
        );
        final voice = LocalAudio(
          'b' * 64,
          'wav',
          'Spoken original Ω',
          MediaRole.narration,
          5,
        );
        final draft = MixDraft()
          ..files[0] = bed.key
          ..files[2] = voice.key
          ..repeats[0] = true
          ..repeats[2] = true;
        var keeps = 0;
        await tester.pumpWidget(
          _host(
            locale,
            Scaffold(
              body: SingleChildScrollView(
                child: MixPanel(
                  media: [bed, voice],
                  draft: draft,
                  active: false,
                  onSave: () async => keeps++,
                ),
              ),
            ),
          ),
        );
        expect(find.text(bed.title), findsWidgets);
        expect(find.text(voice.title), findsWidgets);
        expect(find.text(copy.mixUiInstructions), findsOneWidget);
        await _tap(tester, find.text(copy.mixUiCrossfade));
        expect(draft.ambienceCrossfade, .2);
        final mute = find.byTooltip(copy.mixUiMute(copy.libraryRoleAmbience));
        await _tap(tester, mute);
        expect(
          find.byTooltip(copy.mixUiUnmute(copy.libraryRoleAmbience)),
          findsOneWidget,
        );
        expect(draft.muted[0], true);
        final gap = find.widgetWithText(TextFormField, copy.mixUiGap);
        await tester.ensureVisible(gap);
        await tester.enterText(gap, '-2');
        await tester.pumpAndSettle();
        expect(find.text(copy.mixUiInvalidSeconds), findsOneWidget);
        await tester.enterText(gap, '2.5');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        expect(draft.gap, 2.5);
        await _tap(tester, find.text(copy.mixUiSaveDevice));
        expect(keeps, 1);
        expect(draft.files[0], bed.key);
        expect(draft.files[2], voice.key);
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'picker error keeps English diagnostics and uses localized copy: $locale',
      () async {
        final copy = await AppLocalizations.delegate.load(locale);
        const raw = 'Native file picker internal message';
        expect(
          excerptPickerMessage(copy, raw),
          locale.languageCode == 'en' ? raw : copy.libraryOpenAudioFailed,
        );
        expect(
          excerptOpenMessage(
            copy,
            const FormatException('This audio uses an unsupported encoding.'),
          ),
          locale.languageCode == 'en'
              ? 'This audio uses an unsupported encoding.'
              : copy.libraryUnsupportedEncoding,
        );
      },
    );
  }

  for (final locale in _replacementLocales) {
    for (final compact in [false, true]) {
      testWidgets(
        'Library replacement veto preserves names and displays localized reason: $locale ${compact ? "narrow 200%" : "standard"}',
        (tester) async {
          await tester.binding.setSurfaceSize(
            compact ? const Size(320, 640) : const Size(420, 900),
          );
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final copy = await AppLocalizations.delegate.load(locale);
          final root = Directory.systemTemp.createTempSync('ocf-bed-copy-');
          addTearDown(() => root.deleteSync(recursive: true));
          final old = LocalAudio(
            'a' * 64,
            'wav',
            'Original custom bed Ω',
            MediaRole.signalBed,
            25,
          );
          final replacement = LocalAudio(
            'b' * 64,
            'wav',
            'Replacement bed Ω',
            MediaRole.signalBed,
            25,
          );
          final timeline = SessionTimeline(
            title: 'Authored session Ω',
            blocks: [
              SessionSegment(
                title: 'Authored block Ω',
                bedKey: old.key,
                voices: [],
                fixedFrames: 3 * timelineRate,
              ),
            ],
          );
          var attempts = 0;
          await tester.pumpWidget(
            _host(
              locale,
              SavedBedReplacementPage(
                library: ManagedLibrary(root),
                timeline: timeline,
                oldBed: old,
                media: [old, replacement],
                save: (_) async {
                  attempts++;
                  throw const FormatException(
                    'The selected bed or saved session changed.',
                  );
                },
              ),
              textScale: compact ? 2 : 1,
            ),
          );
          // The longer import guidance can put the controls beyond the first
          // viewport. Exercise a user's scroll and wait for layout, not merely
          // the synchronous scroll-offset jump from ensureVisible.
          Future<void> reveal(Finder target, {double dy = -160}) async {
            for (
              var i = 0;
              i < 30 && target.hitTestable().evaluate().isEmpty;
              i++
            ) {
              await tester.drag(find.byType(ListView).first, Offset(0, dy));
              await tester.pumpAndSettle();
            }
            expect(target.hitTestable(), findsOneWidget);
          }

          final libraryButton = find.widgetWithText(
            OutlinedButton,
            copy.audioSourceLibrary,
          );
          await reveal(libraryButton);
          await tester.tap(libraryButton.hitTestable());
          await tester.pumpAndSettle();
          final chosen = find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(replacement.title),
          );
          expect(chosen.hitTestable(), findsOneWidget);
          await tester.tap(chosen.hitTestable());
          await tester.pumpAndSettle();
          final apply = find.widgetWithText(
            FilledButton,
            copy.savedBedSwapApply,
          );
          await reveal(apply);
          expect(tester.widget<FilledButton>(apply).onPressed, isNotNull);
          await tester.runAsync(() => tester.tap(apply.hitTestable()));
          await tester.pumpAndSettle();
          expect(attempts, 1);
          final reason = find.text(copy.sessionUiBedChanged);
          await reveal(reason, dy: 160);
          expect(reason, findsOneWidget);
          expect(timeline.title, 'Authored session Ω');
          expect(timeline.blocks.single.bedKey, old.key);
          expect(timeline.blocks.single.title, 'Authored block Ω');
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
