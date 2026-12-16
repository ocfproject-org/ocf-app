// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/export_location.dart';
import 'package:ocf_preview/local_storage.dart';

void main() {
  late Directory temp;
  late Directory root;
  late LocalAudioStorage storage;
  late CacheAccess access;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('ocf-storage-');
    root = await Directory('${temp.path}/managed').create();
    storage = LocalAudioStorage(root);
    access = CacheAccess();
  });
  tearDown(() => temp.delete(recursive: true));

  Future<File> put(String name, int size) async {
    final file = File('${root.path}/$name');
    await file.parent.create(recursive: true);
    return file.writeAsBytes(List.filled(size, 0x66), flush: true);
  }

  test('clear only named cache files; protect pin, reusable voice, catalog and links', () async {
    final clearable = [
      await put('official-temporary/play-old/recording.mp3', 71),
      await put('official-temporary/play-flac/recording.flac', 103),
      await put('official-temporary/play-old/.download-retry/audio.part', 20),
      await put('official-offline/.download-stalled/audio.part', 18),
      await put('smart-play-working/session-abandoned/session.flac', 143),
      await put('smart-play-sources/${'1' * 64}.flac', 59),
      await put('smart-play-sources/.asset-resume/part', 13),
    ];
    final pin = await put('official-offline/asset-${'2' * 64}.mp3', 321);
    final flacPin = await put('official-offline/asset-${'6' * 64}.flac', 487);
    final protected = [
      await put('official-offline/personal.flac', 31),
      await put('official-temporary/play-old/other.flac', 37),
      await put('official-temporary/foreign/recording.flac', 43),
      await put('official-editions/edition-fixture/recording.flac', 47),
      await put('media/${'3' * 64}.wav', 42),
      await put('sessions/two-sessions-reuse-one-recording.json', 21),
      await put('session-timeline.json', 32),
      await put('catalog-cache/catalog.json', 19),
      await put('appearance-v1.txt', 4),
      await put('pack-exports/session-live/staged.zip', 44),
      await put('official-temporary/play-old/other.zip', 11),
      await put('smart-play-sources/personal.flac', 7),
      await put('smart-play-settings/default-v1.json', 18),
      await put('smart-play-settings/asset-${'5' * 64}.json', 18),
    ];
    final outside = await File('${temp.path}/chosen-export.zip')
        .writeAsString('outside');
    final folderLink = Link('${root.path}/official-temporary/play-other');
    final fileLink = Link('${root.path}/smart-play-sources/${'4' * 64}.flac');
    final pinLink = Link(
      '${root.path}/official-offline/asset-${'7' * 64}.flac',
    );
    final tempLink = Link(
      '${root.path}/official-temporary/play-link/recording.flac',
    );
    if (!Platform.isWindows) {
      await pinLink.create(outside.path);
      await Directory(tempLink.parent.path).create();
      await tempLink.create(outside.path);
      await folderLink.create(temp.path);
      await fileLink.create(outside.path);
    }

    expect(await storage.usage(), (temporary: 427, offline: 808, pausedFocus: 0));
    expect(await storage.clear(playbackBusy: () => false, access: access), (
      bytes: 427,
      skipped: 0,
    ));
    for (final item in clearable) {
      expect(await item.exists(), isFalse);
    }
    expect(await pin.length(), 321);
    expect(await flacPin.length(), 487);
    expect(await storage.usage(), (temporary: 0, offline: 808, pausedFocus: 0));
    expect(
      await storage.clear(
        offline: true,
        playbackBusy: () => false,
        access: access,
      ),
      (bytes: 808, skipped: 0),
    );
    expect(await pin.exists(), isFalse);
    expect(await flacPin.exists(), isFalse);
    for (final item in protected) {
      expect(await item.exists(), isTrue);
    }
    expect(await outside.readAsString(), 'outside');
    if (!Platform.isWindows) {
      expect(await folderLink.exists(), isTrue);
      expect(await fileLink.exists(), isTrue);
      expect(await pinLink.exists(), isTrue);
      expect(await tempLink.exists(), isTrue);
    }
  });

  test('default cleanup preserves paused Focus; explicit discard touches only its category', () async {
    final partial = await put('official-focus-partials/${'f' * 64}-100.part', 90);
    final unmapped = await put('official-focus-partials/user-file.part', 33);
    final play = await put('official-temporary/play-one/recording.flac', 17);
    final finished = await put('media/${'e' * 64}.flac', 100);
    final personal = await put('media/${'c' * 64}.wav', 23);
    final edition = await put('official-editions/audio-0.3.0/audio/staged.part', 49);
    expect(await storage.usage(), (temporary: 17, offline: 0, pausedFocus: 90));
    expect(await storage.clear(playbackBusy: () => false, access: access),
        (bytes: 17, skipped: 0));
    expect(await play.exists(), isFalse);
    expect(await partial.readAsBytes(), List.filled(90, 0x66));
    expect(await storage.usage(), (temporary: 0, offline: 0, pausedFocus: 90));
    await expectLater(storage.discardPausedFocus(playbackBusy: () => true, access: access),
        throwsFormatException);
    expect(await partial.exists(), isTrue);
    expect(await storage.discardPausedFocus(playbackBusy: () => false, access: access),
        (bytes: 90, skipped: 0));
    expect(await partial.exists(), isFalse);
    expect(await storage.usage(), (temporary: 0, offline: 0, pausedFocus: 0));
    for (final file in [unmapped, finished, personal, edition]) {
      expect(await file.exists(), isTrue);
    }
  });

  test(
    'transfer and playback prevent cleanup; no new transfer during cleanup',
    () async {
      final path = await put(
        'official-temporary/play-active/recording.mp3',
        12,
      );
      final flac = await put('official-temporary/play-flac/recording.flac', 17);
      final done = Completer<void>();
      final running = access.use(() => done.future);
      await expectLater(
        storage.clear(playbackBusy: () => false, access: access),
        throwsFormatException,
      );
      expect(await path.exists(), isTrue);
      expect(await flac.exists(), isTrue);
      done.complete();
      await running;
      await expectLater(
        storage.clear(playbackBusy: () => true, access: access),
        throwsFormatException,
      );
      expect(await path.exists(), isTrue);
      expect(await flac.exists(), isTrue);

      final ready = Completer<void>();
      final stopping = access.clear(() => ready.future);
      await expectLater(access.use(() async {}), throwsFormatException);
      ready.complete();
      await stopping;
      expect(await storage.clear(playbackBusy: () => false, access: access), (
        bytes: 29,
        skipped: 0,
      ));
    },
  );

  test('export default persists independently and missing folder falls back without migration', () async {
    final fallback = ExportLocation(root).defaultDesktop;
    final chosen = await Directory('${temp.path}/exports').create();
    final existingFile = await File('${chosen.path}/existing.zip')
        .writeAsString('user content');
    final place = ExportLocation(root);
    await place.setDesktop(chosen.path);
    final reopened = ExportLocation(root);
    expect(await reopened.describe(), (
      label: chosen.path,
      picker: null,
      custom: true,
      unavailable: false,
    ));
    expect(await reopened.desktopInitial(), chosen.path);
    await chosen.rename('${temp.path}/moved');
    expect((await reopened.describe()).unavailable, isTrue);
    if (fallback == null || !await fallback.exists()) {
      expect(await reopened.desktopInitial(), isNull);
    } else {
      expect(await reopened.desktopInitial(), fallback.path);
    }
    await reopened.reset();
    expect((await reopened.describe()).custom, isFalse);
    expect(
      await File('${temp.path}/moved/existing.zip').readAsString(),
      'user content',
    );
    expect(await existingFile.exists(), isFalse);
  }, skip: Platform.isAndroid || Platform.isWindows);
}
