// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/android_update_transport.dart';
import 'package:ocf_preview/direct_release_selection.dart';
import 'package:ocf_preview/direct_update_foreground.dart';
import 'package:ocf_preview/direct_update_preferences.dart';

final _digest = 'a' * 64;
final InstalledDirectChannel _installed = (
  directDistribution: true,
  includePrereleases: true,
  platform: 'android',
  architecture: 'arm64-v8a',
  identity: 'org.ocfproject.ocf.preview',
  signerSha256: _digest,
  build: 2222,
  system: 35,
);

DirectUpdateOffer _offer(int build, {String platform = 'android'}) => (
  asset: (
    tag: 'v0.1.0-alpha.$build',
    file: 'ocf-preview.apk',
    platform: platform,
    architecture: _installed.architecture,
    identity: _installed.identity,
    signerSha256: _digest,
    sha256: _digest,
    bytes: 40,
    build: build,
    minimumSystem: 24,
    prerelease: true,
  ),
  changelog: '## 0.1.0-alpha.$build\n- Exact update notes',
);

void main() {
  test(
    'turning auto off wins over a pre-existing enabled preference read',
    () async {
      final env = _Environment(automatic: true);
      final reading = Completer<void>();
      final finishRead = Completer<DirectUpdatePreferences>();
      env.readPreferences = () {
        reading.complete();
        return finishRead.future;
      };
      final service = env.service();
      addTearDown(service.dispose);
      final launch = service.foreground(true);
      await reading.future;
      await service.set(DirectUpdatePreference.automaticallyCheck, false);
      finishRead.complete((automaticallyCheck: true, showNotifications: false));
      await launch;
      expect(env.checks, 0);
    },
  );

  test(
    'off/off startup performs zero HTTP; manual still works without a notice',
    () async {
      final env = _Environment();
      final service = env.service();
      addTearDown(service.dispose);
      await service.foreground(true);
      expect(env.checks, 0);
      await service.set(DirectUpdatePreference.showNotifications, true);
      await service.foreground(true);
      expect(env.checks, 0);
      expect((await service.manual())?.asset.build, 2223);
      expect(env.checks, 1);
      expect(service.notice, isNull);
    },
  );

  test('automatic checks and notices obey separate flags', () async {
    final env = _Environment(automatic: true);
    final service = env.service();
    addTearDown(service.dispose);
    await service.foreground(true);
    expect(env.checks, 1);
    expect(service.offer?.asset.build, 2223);
    expect(service.notice, isNull);
    await service.set(DirectUpdatePreference.showNotifications, true);
    await service.foreground(true);
    expect(service.notice?.asset.build, 2223);
    expect(env.checks, 1);
    expect(await service.load(), (
      automaticallyCheck: true,
      showNotifications: true,
    ));
    await service.set(DirectUpdatePreference.automaticallyCheck, false);
    expect(await service.load(), (
      automaticallyCheck: false,
      showNotifications: true,
    ));
  });

  test(
    'deduplicates shown builds across relaunch and allows a newer offer',
    () async {
      final env = _Environment(automatic: true, notifications: true);
      var service = env.service();
      await service.foreground(true);
      expect(service.notice?.asset.build, 2223);
      service.dismissNotice();
      expect(service.notice, isNull);
      service.dispose();
      env.advance(hours: 24);
      service = env.service();
      addTearDown(service.dispose);
      await service.foreground(true);
      expect(service.offer?.asset.build, 2223);
      expect(service.notice, isNull);
      env.next = _offer(2224);
      env.advance(hours: 24);
      await service.foreground(true);
      expect(service.notice?.asset.build, 2224);
    },
  );

  test(
    'background cancels automatic check; concurrent manual shares one request',
    () async {
      final env = _Environment(automatic: true, notifications: true);
      final started = Completer<void>();
      env.source = ({cancel}) async {
        started.complete();
        await cancel;
        throw const DirectUpdateCheckException(
          DirectUpdateCheckProblem.cancelled,
        );
      };
      final service = env.service();
      addTearDown(service.dispose);
      final automatic = service.foreground(true);
      await started.future;
      final manual = service.manual();
      await service.foreground(false);
      await expectLater(manual, throwsA(isA<DirectUpdateCheckException>()));
      await automatic;
      expect(env.checks, 1);
      expect(service.notice, isNull);
      await service.foreground(true);
      expect(env.checks, 1);
    },
  );

  test(
    'offline, rate limits, and wall clock rollback cannot hammer GitHub',
    () async {
      final env = _Environment(automatic: true, notifications: true);
      final service = env.service();
      addTearDown(service.dispose);
      for (final problem in [
        DirectUpdateCheckProblem.offline,
        DirectUpdateCheckProblem.rateLimited,
      ]) {
        env.source = ({cancel}) async =>
            throw DirectUpdateCheckException(problem);
        final previous = env.checks;
        await service.foreground(true);
        await service.foreground(false);
        await service.foreground(true);
        expect(env.checks, previous + 1);
        env.advance(hours: 24);
      }
      env.advance(hours: -48);
      await service.foreground(true);
      await service.foreground(true);
      expect(env.checks, 2);
      expect(env.attemptedAt, env.clock);
      env.source = null;
      env.advance(hours: 24);
      await service.foreground(true);
      expect(env.checks, 3);
    },
  );

  test(
    'desktop-only or mismatched results never produce a foreground notice',
    () async {
      final env = _Environment(automatic: true, notifications: true)
        ..next = _offer(2223, platform: 'linux');
      final service = env.service();
      addTearDown(service.dispose);
      await service.foreground(true);
      expect(service.notice, isNull);
      expect(service.offer, isNull);
      expect(env.seenBuild, 0);
    },
  );

  test(
    'attempt and seen build persist in isolated app-local directory',
    () async {
      final dir = await Directory.systemTemp.createTemp('ocf-update-history-');
      addTearDown(() => dir.delete(recursive: true));
      final local = LocalDirectUpdatePreferenceStore(root: dir);
      expect(await local.loadHistory(), (attemptedAt: null, seenBuild: 0));
      final when = DateTime.utc(2026, 12, 18, 12);
      await local.recordAttempt(when);
      await local.recordSeenBuild(2223);
      expect(await LocalDirectUpdatePreferenceStore(root: dir).loadHistory(), (
        attemptedAt: when,
        seenBuild: 2223,
      ));
      expect(await local.load(), (
        automaticallyCheck: false,
        showNotifications: false,
      ));
    },
  );
}

final class _Environment
    implements DirectUpdatePreferenceStore, DirectUpdateHistoryStore {
  _Environment({this.automatic = false, this.notifications = false});

  bool automatic;
  bool notifications;
  DateTime clock = DateTime.utc(2026, 12, 18, 12);
  DateTime? attemptedAt;
  int seenBuild = 0;
  int checks = 0;
  DirectUpdateOffer? next = _offer(2223);
  CheckDirectOffer? source;
  Future<DirectUpdatePreferences> Function()? readPreferences;

  ForegroundDirectUpdates service() => ForegroundDirectUpdates(
    installed: _installed,
    preferences: this,
    history: this,
    now: () => clock,
    check: ({cancel}) async {
      checks++;
      final injected = source;
      return injected == null ? next : injected(cancel: cancel);
    },
  );

  void advance({required int hours}) =>
      clock = clock.add(Duration(hours: hours));

  @override
  Future<DirectUpdatePreferences> load() async {
    final read = readPreferences;
    return read != null
        ? await read()
        : (automaticallyCheck: automatic, showNotifications: notifications);
  }

  @override
  Future<void> set(DirectUpdatePreference preference, bool enabled) async {
    switch (preference) {
      case DirectUpdatePreference.automaticallyCheck:
        automatic = enabled;
      case DirectUpdatePreference.showNotifications:
        notifications = enabled;
    }
  }

  @override
  Future<DirectUpdateHistory> loadHistory() async =>
      (attemptedAt: attemptedAt, seenBuild: seenBuild);

  @override
  Future<void> recordAttempt(DateTime value) async => attemptedAt = value;

  @override
  Future<void> recordSeenBuild(int build) async => seenBuild = build;
}
