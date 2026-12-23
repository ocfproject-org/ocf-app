// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';

import 'dart:ui' show Locale;

import 'package:ocf_preview/temporary_playback_notice.dart';

const channel = MethodChannel('test/official-temporary-playback');
String downloading(AppLocalizations words) =>
    words.officialStatusDownloadingTemporary('FLAC');
String verifying(AppLocalizations words) =>
    words.officialStatusPreparing('FLAC');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final en = lookupAppLocalizations(const Locale('en'));
  final es = lookupAppLocalizations(const Locale('es'));
  final pt = lookupAppLocalizations(const Locale('pt', 'BR'));
  final calls = <MethodCall>[];
  late Completer<String> start;
  setUp(() {
    calls.clear();
    start = Completer<String>();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'startOfficialPackDownloadService')
        return start.future;
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  Future<void> nextTurn() => Future<void>.delayed(Duration.zero);

  test(
    'new language redraws the same token and progress without new start',
    () async {
      final job = TemporaryPlaybackNotice(
        channel,
        en,
        downloading,
        active: () => true,
      );
      final opening = job.start('Named recording');
      start.complete('existing');
      await opening;
      job.setProgress(downloading, 31);
      await nextTurn();
      job.updateCopy(es);
      await nextTurn();
      expect(calls.last.arguments, {
        'token': 'existing',
        'status': downloading(es),
        'percent': 31,
      });
      final count = calls.length;
      job.updateCopy(es);
      await nextTurn();
      expect(calls, hasLength(count));
      job.setProgress(verifying, null);
      job.updateCopy(pt);
      await nextTurn();
      expect(calls.last.arguments, {
        'token': 'existing',
        'status': verifying(pt),
        'percent': null,
      });
      expect(calls.first.arguments, {
        'title': 'Named recording',
        'status': downloading(en),
      });
      expect(
        calls.where(
          (call) => call.method == 'startOfficialPackDownloadService',
        ),
        hasLength(1),
      );
      await job.close();
      job.updateCopy(en);
      job.setProgress(downloading, 73);
      await nextTurn();
      expect(calls.last.method, 'stopOfficialPackDownloadService');
      expect(calls.last.arguments, {'token': 'existing'});
    },
  );

  test('switch during Android startup redraws current status once', () async {
    final job = TemporaryPlaybackNotice(
      channel,
      en,
      downloading,
      active: () => true,
    );
    final pending = job.start('Named recording');
    job.updateCopy(es);
    start.complete('late');
    await pending;
    expect(calls, hasLength(2));
    expect(calls.last.arguments, {
      'token': 'late',
      'status': downloading(es),
      'percent': null,
    });
    await job.close();
  });

  test(
    'navigation before the native start reply stops the late token',
    () async {
      var active = true;
      final job = TemporaryPlaybackNotice(
        channel,
        en,
        downloading,
        active: () => active,
      );
      final pending = job.start('Named recording');
      active = false;
      await job.close();
      job.updateCopy(es);
      start.complete('late');
      await pending;
      expect(calls.map((c) => c.method), [
        'startOfficialPackDownloadService',
        'stopOfficialPackDownloadService',
      ]);
      expect(calls.last.arguments, {'token': 'late'});
    },
  );
}
