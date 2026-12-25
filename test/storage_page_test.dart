// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/export_location.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/local_storage.dart';
import 'package:ocf_preview/storage_page.dart';

Future<void> _idle(WidgetTester tester) async {
  for (var i = 0; i < 200; i++) {
    // Disk work runs on a real isolate. Do not spin an animated progress
    // indicator through ten minutes of fake time before disk work can finish.
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await tester.pump(const Duration(milliseconds: 20));
    if (i >= 12 &&
        !tester.binding.hasScheduledFrame &&
        find.byType(LinearProgressIndicator).evaluate().isEmpty) {
      return;
    }
  }
  fail('Storage did not finish');
}

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(0);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      finder,
      100,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  expect(finder.hitTestable(), findsOneWidget);
}

void main() {
  testWidgets('Apple system-picker storage information has no persistent folder action in all four languages', (tester) async {
    final root=Directory.systemTemp.createTempSync('ocf-storage-apple-');
    addTearDown(()=>root.deleteSync(recursive:true));
    final desktop=ExportLocation(root);
    await tester.runAsync(()=>desktop.setDesktop(root.path));
    final location=ExportLocation(root,systemPickerOnly:true);
    final config=File('${root.path}/export-location.json');
    final before=config.readAsStringSync();
    final description=await tester.runAsync(location.describe);
    expect(description!.label,isNull);
    expect(description.custom,isFalse);
    expect(description.picker,ExportPicker.system);
    expect(location.defaultDesktop,isNull);
    expect(await tester.runAsync(location.choose),isFalse);
    for(final locale in const [Locale('en'),Locale('es'),Locale('pt','BR'),Locale('fr')]){
      final copy=await AppLocalizations.delegate.load(locale);
      await tester.runAsync(()async{
        await tester.pumpWidget(MaterialApp(key:ValueKey(locale),locale:locale,
          supportedLocales:AppLocalizations.supportedLocales,
          localizationsDelegates:const [AppLocalizations.delegate,...GlobalMaterialLocalizations.delegates],
          home:StoragePage(root:root,playbackBusy:()=>false,exportLocation:location)));
        await _idle(tester);
        await _reveal(tester,find.text(copy.storageAppleExportHelp));
        expect(find.text(copy.storageChooseExport),findsNothing);
        expect(find.text(copy.storageResetExport),findsNothing);
        expect(find.text(copy.storageAppleExportHelp),findsOneWidget);
      });
    }
    expect(config.readAsStringSync(),before);
  });

  testWidgets('paused Focus and recording files survive cleanup and require explicit discard',
      (tester) async {
    final root = Directory.systemTemp.createTempSync('ocf-storage-paused-focus-');
    addTearDown(() => root.deleteSync(recursive: true));
    final checkpoint = File('${root.path}/official-focus-partials/${'f' * 64}-100.part');
    final recording = File('${root.path}/official-recording-partials/${'b' * 64}-100.part');
    final playback = File('${root.path}/official-temporary/play-test/recording.flac');
    for (final file in [checkpoint, recording, playback]) {
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(List.filled(90, 0x66));
    }
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        home: StoragePage(root: root, playbackBusy: () => false),
      ));
      await _idle(tester);
      final clear = find.widgetWithText(OutlinedButton, 'Clear temporary audio');
      await _reveal(tester, clear);
      await tester.tap(clear);
      await _idle(tester);
      expect(playback.existsSync(), isFalse);
      expect(checkpoint.lengthSync(), 90);
      expect(recording.lengthSync(), 90);
      const label = 'Discard paused audio downloads';
      final discard = find.widgetWithText(OutlinedButton, label);
      Future<void> openDiscard() async {
        await _reveal(tester, discard);
        await tester.tap(discard);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
      }
      await openDiscard();
      expect(find.textContaining('The next download starts over.'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await _idle(tester);
      expect(checkpoint.lengthSync(), 90);
      expect(recording.lengthSync(), 90);
      await openDiscard();
      await tester.tap(find.widgetWithText(FilledButton, label));
      await _idle(tester);
      expect(checkpoint.existsSync(), isFalse);
      expect(recording.existsSync(), isFalse);
      expect(discard, findsNothing);
    });
  });

  testWidgets(
    'Local Storage uses exact English and both draft locales at 200% without exposing or deleting the wrong data',
    (tester) async {
      final workspace = Directory.systemTemp.createTempSync(
        'ocf-storage-locales-',
      );
      addTearDown(() => workspace.deleteSync(recursive: true));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(320, 620));

      final fixtures = [
        (
          locale: const Locale('en'),
          title: 'Local storage',
          remove: 'Remove offline downloads',
          dialog: 'Remove offline recordings?',
          confirm: 'Remove downloads',
          cancel: 'Cancel',
          busy: 'Stop playback before clearing audio.',
          freed: 'Freed 1.5 KiB.',
          help: 'To remove or copy a whole edition, go to Play → Browse official recordings → Offline editions.',
        ),
        (
          locale: const Locale('es'),
          title: 'Almacenamiento local',
          remove: 'Eliminar descargas sin conexión',
          dialog: '¿Eliminar las grabaciones sin conexión?',
          confirm: 'Eliminar descargas',
          cancel: 'Cancelar',
          busy: 'Detén la reproducción antes de eliminar el audio.',
          freed: 'Se liberaron 1.5 KiB.',
          help: 'Para eliminar o copiar una edición completa, ve a Escuchar → Explorar grabaciones oficiales → Ediciones sin conexión.',
        ),
        (
          locale: const Locale('pt', 'BR'),
          title: 'Armazenamento local',
          remove: 'Remover downloads offline',
          dialog: 'Remover as gravações offline?',
          confirm: 'Remover downloads',
          cancel: 'Cancelar',
          busy: 'Interrompa a reprodução antes de limpar o áudio.',
          freed: 'Espaço liberado: 1.5 KiB.',
          help: 'Para remover ou copiar uma edição inteira, abra Ouvir → Explorar gravações oficiais → Edições offline.',
        ),
      ];
      for (final fixture in fixtures) {
        await tester.runAsync(() async {
          final root = Directory(
            '${workspace.path}/${fixture.locale.toLanguageTag()}',
          )..createSync();
          final pinned = File(
            '${root.path}/official-offline/asset-${'a' * 64}.mp3',
          );
          final edition = File(
            '${root.path}/official-editions/Edition/official.mp3',
          );
          final private = File('${root.path}/media/fake-user-åudio.wav');
          final session = File('${root.path}/sessions/constructed.json');
          for (final marker in [edition, private, session]) {
            marker.parent.createSync(recursive: true);
            marker.writeAsStringSync('synthetic protected content');
          }
          pinned.parent.createSync(recursive: true);
          pinned.writeAsBytesSync(List<int>.filled(1536, 0));
          final exports = Directory(
            '${workspace.path}/Export-${fixture.locale.toLanguageTag()}',
          )..createSync();
          await ExportLocation(root).setDesktop(exports.path);
          final initial = await LocalAudioStorage(root).usage();
          expect(initial.offline, 1536);
          var playing = true;
          var malformedState = false;
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey(fixture.locale),
              locale: fixture.locale,
              supportedLocales: const [
                Locale('en'),
                Locale('es'),
                Locale('pt', 'BR'),
              ],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: StoragePage(
                root: root,
                playbackBusy: () {
                  if (malformedState) {
                    throw const FormatException('Synthetic invalid storage state.');
                  }
                  return playing;
                },
              ),
            ),
          );
          await _idle(tester);
          expect(find.widgetWithText(AppBar, fixture.title), findsOneWidget);
          await _reveal(tester, find.text('1.5 KiB'));
          final remove = find.widgetWithText(OutlinedButton, fixture.remove);
          await _reveal(tester, find.text(fixture.help));
          await _reveal(tester, remove);
          await tester.tap(remove);
          await tester.pumpAndSettle();
          expect(find.text(fixture.dialog), findsOneWidget);
          await tester.tap(find.widgetWithText(TextButton, fixture.cancel));
          await _idle(tester);
          expect(pinned.lengthSync(), 1536);

          await _reveal(tester, remove);
          await tester.tap(remove);
          await tester.pumpAndSettle();
          await tester.tap(find.widgetWithText(FilledButton, fixture.confirm));
          await _idle(tester);
          expect(find.text(fixture.busy).hitTestable(), findsOneWidget);
          expect(pinned.lengthSync(), 1536);

          // Exercise the real cleanup action's unexpected FormatException
          // boundary. A failed localized request must not remove any file.
          playing = false;
          malformedState = true;
          await _reveal(tester, remove);
          await tester.tap(remove);
          await tester.pumpAndSettle();
          await tester.tap(find.widgetWithText(FilledButton, fixture.confirm));
          await _idle(tester);
          final failure = switch (fixture.locale.languageCode) {
            'es' => 'No se pudo completar la operación de almacenamiento.',
            'pt' => 'Não foi possível concluir a operação de armazenamento.',
            _ => 'Synthetic invalid storage state.',
          };
          expect(find.text(failure).hitTestable(), findsOneWidget);
          if (fixture.locale.languageCode != 'en') {
            expect(find.text('Synthetic invalid storage state.'), findsNothing);
          }
          expect(pinned.lengthSync(), 1536);
          malformedState = false;
          await _reveal(tester, remove);
          await tester.tap(remove);
          await tester.pumpAndSettle();
          await tester.tap(find.widgetWithText(FilledButton, fixture.confirm));
          await _idle(tester);
          expect(find.text(fixture.freed).hitTestable(), findsOneWidget);
          expect(pinned.existsSync(), isFalse);
          await _reveal(tester, find.text(exports.path));
          await _reveal(tester, find.text(root.path));
          for (final marker in [edition, private, session]) {
            expect(marker.readAsStringSync(), 'synthetic protected content');
            expect(find.text(marker.path), findsNothing);
          }
          expect(tester.takeException(), isNull);
        });
      }
    },
  );

  testWidgets('local storage names its return to Settings', (tester) async {
    final root = Directory.systemTemp.createTempSync('ocf-storage-test-');
    addTearDown(() => root.deleteSync(recursive: true));
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) =>
                        StoragePage(root: root, playbackBusy: () => false),
                  ),
                ),
                child: const Text('Manage local storage'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Manage local storage'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        if (find.byType(LinearProgressIndicator).evaluate().isEmpty) break;
      }
      expect(find.bySemanticsLabel('Back to Settings'), findsOneWidget);
      await tester.tap(find.byTooltip('Back to Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Manage local storage'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });
}
