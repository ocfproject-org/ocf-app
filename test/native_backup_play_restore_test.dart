// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/affirmation_track.dart';
import 'package:ocf_preview/audio_source_chooser.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/morning_routine_editor.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_page.dart';
import 'package:ocf_preview/native_backup_preparation.dart';
import 'package:ocf_preview/native_backup_ready_receipt.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

const _name = 'synthetic-preview.ocfbackup';
const _cue = 'Synthetic QA cue';
const _edited = 'Synthetic QA edited cue';
const _pinTitle = 'Synthetic restored Morning';
const _voiceTitle = 'Synthetic accepted take 00';

Future<String> _hash(File file) async =>
    (await sha256.bind(file.openRead()).first).toString();

Uint8List _wav(int value, int frames) {
  final bytes = frames * 2;
  final data = ByteData(44 + bytes)
    ..setUint32(0, 0x52494646)
    ..setUint32(4, 36 + bytes, Endian.little)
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
    ..setUint32(40, bytes, Endian.little);
  for (var i = 0; i < frames; i++) {
    data.setInt16(44 + i * 2, i.isEven ? value : -value, Endian.little);
  }
  return data.buffer.asUint8List();
}

Future<LocalAudio> _audio(
  Directory root,
  String title,
  int sample,
  int frames,
  MediaRole role,
) async {
  final bytes = _wav(sample, frames);
  final metadata = LocalAudio(
    sha256.convert(bytes).toString(),
    'wav',
    title,
    role,
    frames / 8000,
  );
  final folder = await Directory('${root.path}/media').create(recursive: true);
  final file = File('${folder.path}/${metadata.key}');
  await file.writeAsBytes(bytes);
  await File('${file.path}.json').writeAsString(jsonEncode(metadata.toJson()));
  return metadata;
}

TakePrompt _prompt(int index) => personalPrompt(
  resource: 'hplus.shared.qa-restore-$index',
  locale: 'en-US',
  sourceRevision: 'a' * 64,
  wording: 'Synthetic acceptance prompt $index',
);

Future<Map<String, String>> _mediaHashes(Directory root) async {
  final result = <String, String>{};
  await for (final entity in Directory('${root.path}/media').list()) {
    if (entity is File) {
      result[entity.uri.pathSegments.last] = await _hash(entity);
    }
  }
  return result;
}

Future<void> _wait(WidgetTester tester, bool Function() done, String step) async {
  for (var i = 0; i < 800 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    await tester.pump(const Duration(milliseconds: 25));
  }
  expect(done(), isTrue, reason: step);
}

Future<void> _press(WidgetTester tester, Finder control) async {
  if (control.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      control,
      130,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(control);
  await tester.pumpAndSettle();
  expect(control.hitTestable(), findsOneWidget);
  await tester.tap(control);
  await tester.pump();
}


// Invoke the actual visible enabled button callback in the real I/O zone.
// A pointer tap starts it in the fake clock zone, which can strand filesystem
// continuations. Ordinary page tests separately exercise pointer dispatch.
Future<void> _pressIo(WidgetTester tester, String label, bool Function() done) async {
  final control = find.widgetWithText(FilledButton, label);
  if (control.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(control, 130,
        scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(control);
  await tester.pumpAndSettle();
  expect(control.hitTestable(), findsOneWidget);
  final callback = tester.widget<FilledButton>(control).onPressed;
  expect(callback, isNotNull);
  await tester.runAsync(() async {
    callback!();
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    while (!done() && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  });
  await tester.pumpAndSettle();
  expect(done(), isTrue, reason: '$label: ${tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).whereType<String>().join(" | ")}');
}

Directory? _fixtureOutput() {
  final path = Platform.environment['OCF_PLAY_RESTORE_FIXTURE_DIR'];
  if (path == null) return null;
  // Only an explicitly supplied, empty, real mktemp folder can receive exports.
  if (!RegExp(r'^/tmp/ocf-play-restore\.[A-Za-z0-9]+$').hasMatch(path) ||
      FileSystemEntity.typeSync(path, followLinks: false) !=
          FileSystemEntityType.directory) {
    throw StateError('Use an empty mktemp /tmp/ocf-play-restore.XXXXXXXX folder.');
  }
  final output = Directory(path);
  if (output.resolveSymbolicLinksSync() != path || output.listSync().isNotEmpty) {
    throw StateError('Refusing a nonempty or redirected fixture directory.');
  }
  return output;
}

void main() {
  testWidgets(
    'large paired restore: detached preparation, durable review, additive apply and Morning reuse',
    (tester) async {
      debugPrint('Play restore QA: creating synthetic fixture');
      final output = _fixtureOutput();
      final scratch = Directory.systemTemp.createTempSync('ocf-play-restore-qa-');
      addTearDown(() => scratch.deleteSync(recursive: true));
      await tester.binding.setSurfaceSize(const Size(460, 960));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final source = Directory('${scratch.path}/source')..createSync();
      final target = Directory('${scratch.path}/target')..createSync();
      final work = Directory('${target.path}/native-backup/work')
        ..createSync(recursive: true);
      final store = WebBackupStore(target);
      final targetTakes = PersonalTakeIndex(target);
      final sourceTakes = PersonalTakeIndex(source);
      final sourceShelf = MorningSessionStore(ManagedLibrary(source));
      final targetShelf = MorningSessionStore(ManagedLibrary(target));
      final job = NativeBackupPreparation(target: target, retainReady: true);
      final reopened = NativeBackupPreparation(target: target, retainReady: true);
      addTearDown(() async {
        await tester.runAsync(() => job.close().timeout(const Duration(seconds: 15)));
        await tester.runAsync(() => reopened.close().timeout(const Duration(seconds: 15)));
      });
      final expectedTakes = <TakePrompt, String>{};
      final fixture = (await tester.runAsync(() async => (() async {
        // The ordinary test stays small. A requested device fixture defaults
        // to 200 MiB of valid synthetic PCM across 50 distinct files.
        final mib = int.tryParse(Platform.environment['OCF_PLAY_RESTORE_MIB_PER_WAV'] ?? '4');
        if (mib == null || mib < 1 || mib > 8) {
          throw StateError('Synthetic WAV size must be 1–8 MiB.');
        }
        final frames = output == null ? 8000 : mib * 1024 * 1024 ~/ 2;
        LocalAudio? voice;
        for (var i = 0; i < 43; i++) {
          final audio = await _audio(
            source,
            'Synthetic accepted take ${i.toString().padLeft(2, '0')}',
            500 + i,
            frames,
            MediaRole.narration,
          );
          await sourceTakes.accept(
            _prompt(i),
            audio,
            wording: 'Synthetic acceptance prompt $i',
          );
          expectedTakes[_prompt(i)] = audio.key;
          voice ??= audio;
        }
        for (var i = 0; i < 7; i++) {
          await _audio(source, 'Synthetic audio $i', 1000 + i, frames,
              MediaRole.signalBed);
        }
        final local = await _audio(
          target, 'Synthetic existing local voice', 1600, 8000, MediaRole.narration,
        );
        await targetTakes.accept(_prompt(100), local);
        final sourceStore = WebBackupStore(source);
        final selected = await sourceStore.saveCustomAffirmation(
          text: 'Synthetic Morning affirmation.',
          category: 'calm',
        );
        await sourceStore.saveRoutine(
          [],
          [
            {
              'id': '12345678-1234-4234-8234-123456789abc',
              'kind': 'custom',
              'text': _cue,
            },
          ],
          affirmationDraft: [selected],
        );
        final localAffirmation = await store.saveCustomAffirmation(
          text: 'Synthetic existing local affirmation.',
          category: 'calm',
        );
        await File('${source.path}/appearance-v1.txt').writeAsString('light\n');
        await File('${target.path}/appearance-v1.txt').writeAsString('dark\n');
        await File('${source.path}/welcome-v1-dismissed').writeAsString('1\n');
        await File('${target.path}/welcome-v1-dismissed').writeAsString('1\n');
        final acceptedVoice = voice!;
        final pinned = await sourceShelf.saveTimeline(
          buildAffirmationTrack(title: _pinTitle, voice: acceptedVoice),
        );
        await sourceShelf.pin(pinned.id);
        final archive = await prepareNativeBackup(source: source, workParent: scratch);
        expect(archive.sessions, 1);
        expect(archive.reusableTakes, 43);
        expect(archive.unresolvedMedia, 0);
        final before = await _mediaHashes(target);
        final incoming = await _mediaHashes(source);
        expect(incoming.length, 100);
        if (output != null) {
          final localArchive = await prepareNativeBackup(
            source: target,
            workParent: scratch,
          );
          try {
            await archive.file.copy('${output.path}/$_name');
            await localArchive.file.copy('${output.path}/synthetic-existing.ocfbackup');
            await File('${output.path}/manifest.json').writeAsString(jsonEncode({
              'syntheticOnly': true,
              'incomingSha256': archive.sha256Hex,
              'incomingBytes': archive.bytes,
              'existingSha256': localArchive.sha256Hex,
              'incomingMediaFiles': incoming.length,
              'incomingTakes': 43,
              'expectedSourceSessionId': pinned.id,
              'expectedIncomingVoiceKey': acceptedVoice.key,
              'expectedMediaHashes': {...before, ...incoming},
              'expectedLocalTake': local.key,
            }));
          } finally {
            await localArchive.dispose();
          }
        }
        return (
          archive: archive,
          voice: acceptedVoice,
          local: local,
          pinned: pinned,
          selected: selected,
          localAffirmation: localAffirmation,
          before: before,
          incoming: incoming,
        );
      })().timeout(const Duration(minutes: 4))))!;
      addTearDown(() async {
        await tester.runAsync(() => fixture.archive.dispose().timeout(const Duration(seconds: 15)));
      });
      debugPrint('Play restore QA: fixture ready');
      var reads = 0;
      var maxRead = 0;
      var readBytes = 0;
      var notices = 0;
      var safeWhenNotified = false;
      // Both signals govern real provider I/O. Creating them in the fake
      // widget-test zone starves their listeners while runAsync waits.
      final (entered, resume) = (await tester.runAsync(() async =>
        (Completer<void>(), Completer<void>())))!;
      final input = (await tester.runAsync(fixture.archive.file.open))!;
      Future<void>? intake;
      try {
        debugPrint('Play restore QA: starting provider intake');
        await tester.runAsync(() async {
          intake = job.prepareForward(
            name: _name,
            workParent: () async => work,
            readNext: (maximum) async {
              if (maximum > maxRead) maxRead = maximum;
              reads++;
              if (reads == 1) {
                debugPrint('Play restore QA: provider first read');
                entered.complete();
                await resume.future;
              }
              final bytes = await input.read(maximum);
              readBytes += bytes.length;
              return bytes;
            },
            notifyWhenReady: () async {
              notices++;
              safeWhenNotified =
                  await NativeBackupReadyReceipt(work).hasPending() &&
                  !job.running &&
                  job.review != null &&
                  (await targetTakes.read()).length == 1;
            },
          );
          await Future.any<void>([
            entered.future,
            intake!.then((_) {
              if (!entered.isCompleted) {
                throw StateError('Intake ended before provider read: ${job.failure}');
              }
            }),
          ]).timeout(const Duration(seconds: 30));
        });
        debugPrint('Play restore QA: provider entered');
        expect(job.running, isTrue);
        // Observe the live owner from a real Backup page, then remove the
        // route while the provider is still paused. This models route loss,
        // not an Android task being killed or its process being reclaimed.
        await tester.pumpWidget(MaterialApp(
          home: NativeBackupPage(
            root: target,
            preparation: job,
            onRestored: () async => fail('Review was not approved'),
          ),
        ));
        await tester.pump();
        await tester.pumpWidget(const SizedBox.shrink());
        expect(job.running, isTrue);
        await tester.runAsync(() async {
          expect(await _mediaHashes(target), fixture.before);
          resume.complete();
          await intake!.timeout(const Duration(minutes: 3));
        });
      } finally {
        await tester.runAsync(() async {
          if (!resume.isCompleted) resume.complete();
          try {
            if (intake != null) await intake!.timeout(const Duration(seconds: 15));
          } finally {
            await input.close();
          }
        });
      }
      debugPrint('Play restore QA: verified intake completed');
      expect(reads, greaterThan(100));
      expect(maxRead, lessThanOrEqualTo(64 * 1024));
      expect(readBytes, fixture.archive.bytes);
      expect(notices, 1);
      expect(safeWhenNotified, isTrue);
      expect(job.review!.reusableTakes, 43);
      expect(job.review!.sessions, 1);
      expect(await tester.runAsync(() => _mediaHashes(target)), fixture.before);
      // Simulate orderly shutdown after the ready notification, then a new
      // Backup page reopening its durable review. No consent is persisted.
      await tester.runAsync(job.close);
      debugPrint('Play restore QA: reopening review');
      // Reopen the actual durable receipt in the real I/O zone before
      // attaching the localized page. Device tap-back is a separate gate.
      await tester.runAsync(() => reopened.reopen(() async => work)
          .timeout(const Duration(seconds: 30)));
      expect(reopened.review, isNotNull, reason: reopened.failure);
      final spanish = await AppLocalizations.delegate.load(const Locale('es'));
      var applied = false;
      Widget localized(Locale locale, Widget child) => MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: child,
      );
      await tester.pumpWidget(localized(
        const Locale('es'),
        NativeBackupPage(
          root: target,
          preparation: reopened,
          onRestored: () async { applied = true; },
        ),
      ));
      await _wait(tester, () => reopened.review != null && !reopened.running,
          'durable review reopened');
      expect(applied, isFalse);
      expect(await tester.runAsync(() => _mediaHashes(target)), fixture.before);
      debugPrint('Play restore QA: applying reviewed archive');
      await _pressIo(tester, spanish.backupRestoreReviewed, () => applied);
      await tester.runAsync(() async {
        expect(await _mediaHashes(target), {...fixture.before, ...fixture.incoming});
        expect(await targetTakes.read(), {...expectedTakes, _prompt(100): fixture.local.key});
        expect((await targetShelf.pinned()).single.id, fixture.pinned.id);
        final restored = await targetShelf.load(fixture.pinned.id);
        expect(restored.recipe!.timeline!.sources, {fixture.voice.key});
        expect(await File('${target.path}/appearance-v1.txt').readAsString(), 'dark\n');
        expect(await File('${target.path}/welcome-v1-dismissed').readAsString(), '1\n');
        expect(await NativeBackupReadyReceipt(work).hasPending(), isFalse);
      });

      // Real editable routine widget, backed by the restored store, in PT-BR.
      // Explicit user language selection and notification tap are device gates.
      debugPrint('Play restore QA: editing restored Morning routine');
      final portuguese = await AppLocalizations.delegate.load(const Locale('pt', 'BR'));
      final initial = (await tester.runAsync(store.load))!;
      final routine = (initial['routine'] as List).cast<JsonObject>();
      expect(routine.single['text'], _cue);
      expect((initial['nativeMorningAffirmations'] as List), contains(fixture.selected));
      expect((initial['custom'] as List).map((r) => (r as Map)['id']),
          contains(fixture.localAffirmation));
      var morningSaved = false;
      await tester.pumpWidget(localized(
        const Locale('pt', 'BR'),
        Builder(builder: (context) => Scaffold(
          body: FilledButton(
            onPressed: () => Navigator.of(context).push<bool>(MaterialPageRoute<bool>(
              builder: (_) => MorningRoutineEditor(
                initial: routine,
                save: (baseline, draft) async {
                  await store.saveRoutine(baseline, draft);
                  morningSaved = true;
                },
                cue: (row) => (text: row['text'] as String, label: ''),
              ),
            )),
            child: Text(portuguese.prEditMorning),
          ),
        )),
      ));
      await _press(tester, find.text(portuguese.prEditMorning));
      await tester.pumpAndSettle();
      await _press(tester, find.text(portuguese.mrAddCue));
      await tester.enterText(find.byType(TextFormField), _edited);
      await _press(tester, find.text(portuguese.mrKeepCue));
      await tester.pumpAndSettle();
      await _pressIo(tester, portuguese.mrSave, () => morningSaved);
      await _wait(tester, () => find.byType(MorningRoutineEditor).evaluate().isEmpty,
          'restored Morning routine saved');
      final edited = (await tester.runAsync(store.load))!;
      expect((edited['routine'] as List).map((r) => (r as Map)['text']),
          [_cue, _edited]);
      expect(edited['nativeMorningPins'], initial['nativeMorningPins']);
      expect(edited['nativeMorningAffirmations'], initial['nativeMorningAffirmations']);

      // Pick an actual restored accepted voice, then save and pin the resulting
      // track against the real shelf, without opening a microphone.
      debugPrint('Play restore QA: reusing restored voice');
      final english = await AppLocalizations.delegate.load(const Locale('en'));
      var reused = false;
      final media = (await tester.runAsync(ManagedLibrary(target).list))!;
      await tester.pumpWidget(localized(
        const Locale('en'),
        AffirmationTrackPage(
          loadMedia: () async => media,
          loadMorningScript: () async => null,
          useMorningByDefault: true,
          recordVoice: (_) async => fail('Restored take must not open microphone'),
          importBed: () async => null,
          preview: (_) async => fail('No implicit playback'),
          save: (track, pin) async {
            expect(track.sources, {fixture.voice.key});
            expect(pin, isTrue);
            final session = await targetShelf.saveTimeline(track);
            await targetShelf.pin(session.id);
            reused = true;
          },
        ),
      ));
      final voiceChooser = find.byWidgetPredicate((widget) =>
          widget is AudioSourceChooser<String> &&
          widget.label == english.atVoiceClip);
      final selector = find.descendant(
        of: voiceChooser,
        matching: find.widgetWithText(OutlinedButton, english.audioSourceLibrary),
      );
      await _wait(tester, () => selector.evaluate().isNotEmpty &&
          tester.widget<OutlinedButton>(selector).onPressed != null, 'voice selector');
      await _press(tester, selector);
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(_voiceTitle),
      ).hitTestable());
      await tester.pumpAndSettle();
      await _pressIo(tester, english.atSave, () => reused);
      await tester.runAsync(() async {
        expect((await targetShelf.pinned()).length, 2);
        expect(await _mediaHashes(target), {...fixture.before, ...fixture.incoming});
        expect(await _hash(fixture.archive.file), fixture.archive.sha256Hex);
      });
      expect(tester.takeException(), isNull);
      debugPrint('Play restore QA: finished');
      await tester.pumpWidget(const SizedBox.shrink());
    },
    skip: !Platform.isLinux ||
        Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1',
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
