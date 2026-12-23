// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_page.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/session_pack.dart';

const _archiveTitle = 'qa-additive.ocfbackup';

Uint8List _wav(int sample) {
  const frames = 800;
  const pcmBytes = frames * 2;
  final data = ByteData(44 + pcmBytes)
    ..setUint32(0, 0x52494646)
    ..setUint32(4, 36 + pcmBytes, Endian.little)
    ..setUint32(8, 0x57415645)
    ..setUint32(12, 0x666d7420)
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, 8000, Endian.little)
    ..setUint32(28, 16000, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little)
    ..setUint32(36, 0x64617461)
    ..setUint32(40, pcmBytes, Endian.little);
  for (var i = 0; i < frames; i++) {
    data.setInt16(44 + i * 2, i.isEven ? sample : -sample, Endian.little);
  }
  return data.buffer.asUint8List();
}

TakePrompt _prompt(String id) => personalPrompt(
  resource: 'hplus.shared.$id',
  locale: 'en-US',
  sourceRevision: 'a' * 64,
  wording: 'Synthetic fixture for $id',
);

Future<({LocalAudio audio, String recipePath})> _project(
  Directory scratch,
  ManagedLibrary library,
  String title,
  int sample,
) async {
  final input = File('${scratch.path}/$title.wav');
  await input.writeAsBytes(_wav(sample));
  final audio = await library.importFile(
    input,
    '$title.wav',
    MediaRole.narration,
  );
  final mix = MixDraft();
  mix.files[2] = audio.key;
  final recipe = File('${scratch.path}/$title.json');
  await SessionPack.export(
    recipe,
    PackRecipe(title, mix, [audio], {}),
    library,
    zip: false,
  );
  final reviewed = await SessionPack.preview(recipe, library, zip: false);
  await reviewed.install(library);
  final pack = await Directory('${library.root.path}/session-packs')
      .list()
      .single;
  return (audio: audio, recipePath: '${pack.path}/session.json');
}

Future<Map<String, String>> _observedFiles(Directory root) async {
  final digests = <String, String>{};
  for (final prefix in const ['session-packs', 'media']) {
    final scope = Directory('${root.path}/$prefix');
    await for (final entity in scope.list(recursive: true)) {
      if (entity is File) {
        digests[entity.path.substring(root.path.length + 1)] = sha256
            .convert(await entity.readAsBytes())
            .toString();
      }
    }
  }
  return digests;
}

Future<void> _idle(WidgetTester tester) async {
  for (var i = 0; i < 400; i++) {
    await tester.pump(const Duration(milliseconds: 15));
    if (tester.widget<PopScope>(find.byType(PopScope).first).canPop) {
      await tester.pumpAndSettle();
      return;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
  fail('Synthetic backup operation did not finish');
}

Future<void> _press(
  WidgetTester tester,
  String label, {
  bool up = false,
}) async {
  final control = find.text(label);
  await tester.scrollUntilVisible(
    control,
    up ? -150 : 150,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(control);
  await tester.pumpAndSettle();
  expect(control.hitTestable(), findsOneWidget);
  await tester.tap(control);
  await _idle(tester);
}

void main() {
  for (final (locale, confirmLabel, noAdditions, invalidLabel) in const [
    (
      Locale('en'),
      'Restore reviewed data',
      'Restore finished. No new items were added.',
      'Incomplete or invalid OCF native backup.',
    ),
    (
      Locale('es'),
      'Restaurar los datos revisados',
      'Restauración completada. No se añadió ningún elemento nuevo.',
      'No se pudo verificar esta copia de seguridad. Comprueba el archivo y vuelve a revisarlo.',
    ),
    (
      Locale('pt', 'BR'),
      'Restaurar os dados revisados',
      'Restauração concluída. Nenhum item novo foi adicionado.',
      'Não foi possível verificar este backup. Confira o arquivo e revise-o novamente.',
    ),
  ]) {
    testWidgets(
      'real archive review, additive confirm, discard and duplicate: $locale',
      (tester) async {
        final scratch = Directory.systemTemp.createTempSync('ocf-additive-qa-');
        addTearDown(() => scratch.deleteSync(recursive: true));
        final from = Directory('${scratch.path}/source')..createSync();
        final to = Directory('${scratch.path}/destination')..createSync();
        final fromLibrary = ManagedLibrary(from);
        final toLibrary = ManagedLibrary(to);
        final fromTakes = PersonalTakeIndex(from);
        final toTakes = PersonalTakeIndex(to);
        final incoming = _prompt('qa-incoming');
        final existing = _prompt('qa-existing');
        final overlap = _prompt('qa-conflict');
        final fixtures = (await tester.runAsync(() async {
          final source = await _project(
            scratch,
            fromLibrary,
            'Incoming QA',
            800,
          );
          final local = await _project(scratch, toLibrary, 'Local QA', 1200);
          await fromTakes.accept(incoming, source.audio);
          await fromTakes.accept(overlap, source.audio);
          await toTakes.accept(existing, local.audio);
          await toTakes.accept(overlap, local.audio);
          final archive = await prepareNativeBackup(
            source: from,
            workParent: scratch,
          );
          final original = await archive.file.readAsBytes();
          final corrupt = File('${scratch.path}/bad.ocfbackup')
            ..writeAsStringSync('Fabricated invalid archive');
          return (
            archive: archive,
            original: original,
            corrupt: corrupt,
            source: source,
            local: local,
            before: await _observedFiles(to),
          );
        }))!;
        var picks = 0;
        var applies = 0;
        File? pick = fixtures.archive.file;
        final copy = await AppLocalizations.delegate.load(locale);
        await tester.pumpWidget(
          MaterialApp(
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            locale: locale,
            home: NativeBackupPage(
              root: to,
              pick: () async {
                picks++;
                return pick == null
                    ? null
                    : (file: pick, name: _archiveTitle, disposable: false);
              },
              onRestored: () async {
                applies++;
              },
            ),
          ),
        );
        await _idle(tester);

        Future<void> unchanged() async {
          expect(
            await tester.runAsync(() => _observedFiles(to)),
            fixtures.before,
          );
          expect(await tester.runAsync(toTakes.read), {
            existing: fixtures.local.audio.key,
            overlap: fixtures.local.audio.key,
          });
        }

        Future<void> open({bool up = false}) async {
          await _press(tester, copy.backupOpen, up: up);
          await tester.scrollUntilVisible(
            find.text(copy.backupReviewName(_archiveTitle)),
            140,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text(copy.backupReviewCounts(1, 1)), findsOneWidget);
          expect(find.text(copy.backupReviewConflicts(0, 1)), findsOneWidget);
        }

        // A real preview may stage temporary data but must not alter these stores.
        await open();
        await unchanged();
        expect(applies, 0);
        await _press(tester, copy.backupDiscardReview);
        expect(find.text(copy.backupReviewName(_archiveTitle)), findsNothing);
        await unchanged();

        await open(up: true);
        await _press(tester, confirmLabel);
        expect(applies, 1);
        final after = (await tester.runAsync(() async {
          return (
            files: await _observedFiles(to),
            takes: await toTakes.read(),
            sourceFiles: await _observedFiles(from),
          );
        }))!;
        expect(after.files, {...fixtures.before, ...after.sourceFiles});
        expect(after.takes, {
          existing: fixtures.local.audio.key,
          overlap: fixtures.local.audio.key,
          incoming: fixtures.source.audio.key,
        });

        // Make duplicates traverse actual review + apply, not just the parser.
        await _press(tester, copy.backupOpen, up: true);
        await _press(tester, confirmLabel);
        expect(find.text(noAdditions), findsOneWidget);
        expect(applies, 2);
        expect(await tester.runAsync(() => _observedFiles(to)), after.files);
        expect(await tester.runAsync(toTakes.read), after.takes);

        pick = null;
        await _press(tester, copy.backupOpen, up: true);
        expect(find.text(copy.backupOpenCancelled), findsOneWidget);
        pick = fixtures.corrupt;
        await _press(tester, copy.backupOpen, up: true);
        expect(find.text(copy.backupRestoreReviewed), findsNothing);
        expect(find.text(invalidLabel), findsOneWidget);
        if (locale.languageCode != 'en') {
          expect(
            find.text('Incomplete or invalid OCF native backup.'),
            findsNothing,
          );
        }
        expect(await tester.runAsync(() => _observedFiles(to)), after.files);
        expect(await tester.runAsync(toTakes.read), after.takes);
        expect(fixtures.archive.file.readAsBytesSync(), fixtures.original);
        expect(applies, 2);
        expect(picks, 5);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(fixtures.archive.dispose);
      },
      // The shared Linux app UI CI builds the real decoder for this group;
      // plain widget-only runs need not have a host native engine.
      skip:
          !Platform.isLinux ||
          Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1',
    );
  }
}
