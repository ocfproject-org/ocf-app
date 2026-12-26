// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/audio_source_chooser.dart';
import 'package:ocf_preview/audio_import_operation.dart';
import 'package:ocf_preview/library_action_issue.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';

const existing = AudioSourceChoice(
  'old',
  'Legacy retained',
  AudioSourceKind.library,
);
const selected = AudioSourceChoice(
  'bed',
  'Approved bed',
  AudioSourceKind.library,
);
const preset = AudioSourceChoice(
  'preset',
  'Pinned bed',
  AudioSourceKind.preset,
);
const file = AudioSourceChoice('new', 'New local file', AudioSourceKind.file);

void main() {
  testWidgets(
    'choose, cancel, replace and remove without empty menus at large text',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(330, 650));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      tester.binding.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(
        tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
      );
      AudioSourceChoice<String>? choice = existing;
      Widget host() => MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SingleChildScrollView(
              child: AudioSourceChooser<String>(
                label: 'Background audio',
                selection: choice,
                libraryChoices: const [selected],
                presetPicker: (choose) => TextButton(
                  onPressed: () => choose(preset),
                  child: const Text('Verified catalog'),
                ),
                chooseFile: () async => null,
                onChanged: (value) => setState(() => choice = value),
                allowNone: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(host());
      expect(find.text('Legacy retained'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Library'));
      await tester.pumpAndSettle();
      expect(find.text('Approved bed'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(choice, same(existing));
      await tester.tap(find.widgetWithText(OutlinedButton, 'Presets'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Verified catalog'));
      await tester.pumpAndSettle();
      expect(choice, same(preset));
      await tester.tap(find.widgetWithText(OutlinedButton, 'Choose file'));
      await tester.pumpAndSettle();
      expect(choice, same(preset));
      await tester.tap(find.text('Remove audio'));
      await tester.pumpAndSettle();
      expect(choice, isNull);
      expect(find.text('None (no audio)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'late transient file is discarded on leaving; errors preserve selection',
    (tester) async {
      final pending = Completer<AudioSourceChoice<String>?>();
      final discarded = <AudioSourceChoice<String>>[];
      final changes = <AudioSourceChoice<String>?>[];
      Widget host(Future<AudioSourceChoice<String>?> Function() choose) =>
          MaterialApp(
            home: Scaffold(
              body: AudioSourceChooser<String>(
                label: 'Voice',
                selection: selected,
                chooseFile: choose,
                discardChoice: (choice) async => discarded.add(choice),
                onChanged: changes.add,
              ),
            ),
          );
      await tester.pumpWidget(
        host(() async => throw const FormatException('role mismatch')),
      );
      expect(find.widgetWithText(OutlinedButton, 'Library'), findsNothing);
      expect(find.widgetWithText(OutlinedButton, 'Presets'), findsNothing);
      await tester.tap(find.text('Choose file'));
      await tester.pumpAndSettle();
      expect(find.text('Approved bed'), findsOneWidget);
      expect(
        find.textContaining('previous selection was kept'),
        findsOneWidget,
      );
      expect(changes, isEmpty);
      await tester.pumpWidget(host(() => pending.future));
      await tester.tap(find.text('Choose file'));
      await tester.pump();
      expect(find.text('Opening audio…'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      pending.complete(file);
      await tester.pumpAndSettle();
      expect(discarded, [file]);
      expect(changes, isEmpty);
    },
  );
  testWidgets('long selection exposes real stage progress and cancel keeps prior', (tester) async {
    final gate=Completer<void>(); AudioSourceChoice<String>? result;
    AudioImportOperation? operation;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:AudioSourceChooser<String>(
      label:'Focus bed',selection:existing,chooseFile:()async{
        operation=AudioImportOperation.current!;
        operation!.update(AudioImportStage.decoding,180*1024*1024);
        await gate.future; operation!.check(); return file;
      },onChanged:(x)=>result=x))));
    await tester.tap(find.text('Choose file')); await tester.pump();
    expect(find.text('Decoding audio locally…'),findsOneWidget);
    expect(find.text('Processed 180 MiB'),findsOneWidget);
    expect(find.text(existing.title),findsOneWidget);
    await tester.tap(find.text('Cancel')); await tester.pump();
    expect(operation!.cancelled,isTrue);
    expect(find.text('Cancelling audio import…'),findsOneWidget);
    gate.complete(); await tester.pumpAndSettle();
    expect(result,isNull);expect(find.text(existing.title),findsOneWidget);
    expect(find.text('Choose file'),findsOneWidget);
  });
  for (final locale in const [Locale('en'),Locale('es'),Locale('pt','BR'),Locale('fr'),Locale('zh'),Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans')]) {
    testWidgets('typed codec errors are localized without replacing the prior selection ($locale)',(tester) async {
      final copy=lookupAppLocalizations(locale);
      if(locale.scriptCode=='Hans'){
        final chinese=lookupAppLocalizations(const Locale('zh'));
        expect(copy.managedSourceImportHelp,chinese.managedSourceImportHelp);
        expect(copy.managedSourceImportHelp,contains('无须重新解码'));
        expect(copy.audioImportDecoding,chinese.audioImportDecoding);
      }
      final changed=<AudioSourceChoice<String>?>[];
      await tester.pumpWidget(MaterialApp(
        locale:locale,supportedLocales:AppLocalizations.supportedLocales,
        localizationsDelegates:const [AppLocalizations.delegate,...GlobalMaterialLocalizations.delegates],
        home:Scaffold(body:AudioSourceChooser<String>(
          label:'Fixture',selection:selected,
          chooseFile:() async=>throw const LibraryActionException(LibraryActionIssue.unsupportedEncoding,'raw diagnostic'),
          onChanged:changed.add,
        )),
      ));
      await tester.tap(find.widgetWithText(OutlinedButton,copy.audioSourceChooseFile));
      await tester.pumpAndSettle();
      expect(find.text(copy.libraryUnsupportedEncoding),findsOneWidget);
      expect(find.text('raw diagnostic'),findsNothing);
      expect(find.text(selected.title),findsOneWidget);
      expect(changed,isEmpty);
      expect(tester.takeException(),isNull);
    });
  }

}
