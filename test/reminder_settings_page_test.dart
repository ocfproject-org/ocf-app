// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/reminder_platform.dart';
import 'package:ocf_preview/practice_reader.dart';
import 'package:ocf_preview/reminder_schedule.dart';
import 'package:ocf_preview/reminder_settings_page.dart';

class _FakePlatform implements ReminderPlatform {
  bool enabled = false;
  bool grant = true;
  bool failSchedule = false;
  int requests = 0, canceled = 0;
  List<Map<String, Object?>> events = [];
  List<ReminderRule> nativeRules = [];
  final previewed = <String>[];
  TonePreviewResult previewOutcome = TonePreviewResult.played;
  Future<TonePreviewResult> Function(String)? onPreview;

  @override
  Future<TonePreviewResult> previewGentleTone(String tone) async {
    previewed.add(tone);
    return onPreview?.call(tone) ?? previewOutcome;
  }

  @override
  Future<ReminderCapabilities> status() async => (
    supported: true,
    notificationsEnabled: enabled,
    exactAlarmAllowed: false,
    recurrenceSupported: true,
    scheduled: events.length,
  );

  @override
  Future<bool> requestNotifications() async {
    requests++;
    return enabled = grant;
  }

  @override
  Future<void> requestExactAlarms() async {}

  @override
  Future<ReminderReceipt> replaceSchedule(
    List<Map<String, Object?>> events, {
    List<ReminderRule> rules = const [],
  }) async {
    if (failSchedule) throw StateError('Synthetic scheduling failure.');
    this.events = events;
    nativeRules = rules;
    return (scheduled: events.length, exactScheduled: 0, inexactFallback: 0);
  }

  @override
  Future<void> cancelAll() async {
    events = [];
    nativeRules = [];
    canceled++;
  }
}

class _SoundFake extends _FakePlatform implements BedtimeSoundPlatform {
  static const id = 'clip-1234567890abcdef12345678';
  static const replacementId = 'clip-fedcba0987654321fedcba09';
  final removed = <String>[];
  final retainedOnPick = <String?>[];
  String selectedId = id;

  @override
  Future<String?> pickBedtimeSound(String? keep) async {
    retainedOnPick.add(keep);
    return selectedId;
  }

  @override
  Future<bool> bedtimeSoundAvailable(String id) async => !removed.contains(id);

  @override
  Future<void> discardBedtimeSound(String id) async => removed.add(id);
}

class _MemoryRules implements ReminderRulesStore {
  List<ReminderRule> rules = [];
  @override
  Future<List<ReminderRule>> load() async => rules.toList();
  @override
  Future<void> save(List<ReminderRule> rules) async =>
      this.rules = rules.toList();
}

void main() {
  var now = DateTime(2026, 12, 5, 6);
  testWidgets(
    'saved custom cue changes only on Save, and removal reverts to the built-in',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 860));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = _MemoryRules();
      final bridge = _SoundFake()..enabled = true;
      await tester.pumpWidget(
        MaterialApp(
          home: ReminderSettingsPage(
            store: store,
            platform: bridge,
            now: () => now,
            realityOnly: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> press(String label, double scroll) async {
        final control = find.text(label);
        if (control.evaluate().isEmpty)
          await tester.scrollUntilVisible(control, scroll);
        await tester.ensureVisible(control);
        await tester.pumpAndSettle();
        expect(control.hitTestable(), findsOneWidget);
        await tester.tap(control);
        await tester.pumpAndSettle();
      }

      await press('Choose a sound file', 180);
      await press('Save reminders', 200);
      expect(
        store.rules
            .singleWhere((r) => r.action == ReminderAction.bedtime)
            .toneId,
        _SoundFake.id,
      );
      expect(
        store.rules
            .singleWhere((r) => r.action == ReminderAction.bedtime)
            .enabled,
        isFalse,
      );
      expect(bridge.requests, 0);
      expect(bridge.events, isEmpty);
      await press('Enable bedtime cues', -250);
      await press('Save reminders', 220);
      final custom = bridge.nativeRules.singleWhere(
        (r) => r.action == ReminderAction.bedtime,
      );
      expect(custom.enabled, isTrue);
      expect(custom.toneId, _SoundFake.id);
      await press('Remove custom sound', -250);
      expect(
        bridge.nativeRules
            .singleWhere((r) => r.action == ReminderAction.bedtime)
            .toneId,
        _SoundFake.id,
      );
      expect(bridge.removed, isEmpty);
      await press('Save reminders', 220);
      expect(
        bridge.nativeRules
            .singleWhere((r) => r.action == ReminderAction.bedtime)
            .toneId,
        'soft-chime',
      );
      expect(bridge.removed, [_SoundFake.id]);
    },
  );

  testWidgets(
    'save after replacing and removing cleans both clips only after success',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 860));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final saved = ReminderRule.bedtime(
        window: BedtimeWindow(
          start: 23 * 60,
          end: 7 * 60,
          interval: 60,
          maxCues: 2,
        ),
        toneId: _SoundFake.id,
        realityType: RealityCheckType.standard,
        enabled: true,
      );
      final store = _MemoryRules()..rules = [saved];
      final bridge = _SoundFake()
        ..enabled = true
        ..nativeRules = [saved]
        ..selectedId = _SoundFake.replacementId;
      await tester.pumpWidget(
        MaterialApp(
          home: ReminderSettingsPage(
            store: store,
            platform: bridge,
            now: () => now,
            realityOnly: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      String? bedtimeTone(List<ReminderRule> rules) => rules
          .singleWhere((rule) => rule.action == ReminderAction.bedtime)
          .toneId;
      Future<void> press(String label, double scroll) async {
        final control = find.text(label);
        if (control.evaluate().isEmpty) {
          await tester.scrollUntilVisible(control, scroll);
        }
        await tester.ensureVisible(control);
        await tester.pumpAndSettle();
        expect(control.hitTestable(), findsOneWidget);
        await tester.tap(control);
        await tester.pumpAndSettle();
      }

      await press('Replace custom sound', 180);
      expect(bridge.previewed, [_SoundFake.replacementId]);
      expect(bridge.retainedOnPick, [_SoundFake.id]);
      await press('Remove custom sound', 180);
      expect(bedtimeTone(bridge.nativeRules), _SoundFake.id);
      expect(bridge.removed, isEmpty);

      bridge.failSchedule = true;
      await press('Save reminders', 220);
      expect(bedtimeTone(await store.load()), _SoundFake.id);
      expect(bedtimeTone(bridge.nativeRules), _SoundFake.id);
      expect(bridge.removed, isEmpty);

      bridge.failSchedule = false;
      await press('Save reminders', 220);
      expect(bedtimeTone(await store.load()), 'soft-chime');
      expect(bedtimeTone(bridge.nativeRules), 'soft-chime');
      expect(
        bridge.removed,
        {_SoundFake.id, _SoundFake.replacementId}.toList(),
      );
    },
  );

  testWidgets(
    'custom file selection previews without permission or scheduling',
    (tester) async {
      final store = _MemoryRules();
      final bridge = _SoundFake()..grant = false;
      await tester.pumpWidget(
        MaterialApp(
          home: ReminderSettingsPage(store: store, platform: bridge),
        ),
      );
      await tester.pumpAndSettle();
      final choice = find.text('Choose a sound file');
      await tester.scrollUntilVisible(choice, 140);
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(bridge.previewed, [_SoundFake.id]);
      expect(bridge.requests, 0);
      expect(bridge.canceled, 0);
      expect(bridge.nativeRules, isEmpty);
      expect(bridge.events, isEmpty);
      expect(await store.load(), isEmpty);
      final remove = find.text('Remove custom sound');
      await tester.scrollUntilVisible(remove, 140);
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(find.text('Soft chime'), findsOneWidget);
      expect(bridge.removed, isEmpty);
      expect(bridge.events, isEmpty);
    },
  );

  testWidgets(
    'bedtime tone auditions from the Reality entry with reminders and permission off',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 860));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = _MemoryRules();
      final bridge = _FakePlatform()..grant = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => PracticeReader(
              destination: PracticeReaderDestination.reality,
              loadLibrary: () async => const {},
              importBackup: () async {},
              openRealitySettings: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => ReminderSettingsPage(
                    store: store,
                    platform: bridge,
                    now: () => now,
                    realityOnly: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose check and reminders'));
      await tester.pumpAndSettle();
      final control = find.byKey(const ValueKey('bedtime-tone'));
      await tester.scrollUntilVisible(control, 240);
      await tester.ensureVisible(control);
      await tester.pumpAndSettle();
      expect(bridge.previewed, isEmpty);
      expect(find.text('Bedtime window start'), findsNothing);
      final menu = find.descendant(
        of: control,
        matching: find.byType(DropdownButton<String>),
      );
      Future<void> choose(String tone) async {
        await tester.tap(menu);
        await tester.pumpAndSettle();
        await tester.tap(find.text(tone).last);
        await tester.pumpAndSettle();
      }

      await choose('Soft bell');
      expect(bridge.previewed, ['soft-bell']);
      bridge.previewOutcome = TonePreviewResult.mediaMuted;
      await choose('Soft chime');
      expect(bridge.previewed, ['soft-bell', 'soft-chime']);
      final replay = find.text('Preview tone');
      await tester.ensureVisible(replay);
      await tester.pumpAndSettle();
      expect(find.textContaining('Media volume is muted'), findsOneWidget);
      bridge.previewOutcome = TonePreviewResult.played;
      await tester.tap(replay);
      await tester.pumpAndSettle();
      expect(bridge.previewed, ['soft-bell', 'soft-chime', 'soft-chime']);
      expect(find.textContaining('Media volume is muted'), findsNothing);
      final stale = Completer<TonePreviewResult>();
      final latest = Completer<TonePreviewResult>();
      bridge.onPreview = (tone) =>
          tone == 'soft-bell' ? stale.future : latest.future;
      await choose('Soft bell');
      await choose('Soft chime');
      latest.complete(TonePreviewResult.played);
      await tester.pumpAndSettle();
      stale.complete(TonePreviewResult.mediaMuted);
      await tester.pumpAndSettle();
      expect(find.textContaining('Media volume is muted'), findsNothing);
      expect(bridge.previewed.skip(3), ['soft-bell', 'soft-chime']);

      expect(bridge.requests, 0);
      expect(bridge.canceled, 0);
      expect(bridge.events, isEmpty);
      expect(bridge.nativeRules, isEmpty);
      expect(await store.load(), isEmpty);
    },
  );

  testWidgets(
    'bedtime alone needs consent and only its native rule is submitted',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 860));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final day = ReminderRule.hourly(
        id: 'reality',
        window: ReminderWindow.fromMinutes(540, 660),
        realityType: RealityCheckType.traceSteps,
      );
      final store = _MemoryRules()..rules = [day];
      final bridge = _FakePlatform()..grant = false;
      await tester.pumpWidget(
        MaterialApp(
          home: ReminderSettingsPage(
            store: store,
            platform: bridge,
            now: () => now,
            realityOnly: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final toggle = find.widgetWithText(SwitchListTile, 'Enable bedtime cues');
      final save = find.text('Save reminders');
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      expect(bridge.requests, 0);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      Future<void> submit() async {
        await tester.scrollUntilVisible(save, 280);
        await tester.ensureVisible(save);
        await tester.pumpAndSettle();
        if (save.hitTestable().evaluate().isEmpty) {
          await tester.drag(find.byType(ListView).first, const Offset(0, -240));
          await tester.pumpAndSettle();
        }
        await tester.tap(save);
        await tester.pumpAndSettle();
      }

      await submit();
      expect(bridge.requests, 1);
      expect(store.rules.single.toJson(), day.toJson());
      bridge.grant = true;
      await submit();
      expect(bridge.requests, 2);
      expect(bridge.events, isEmpty);
      final bedtime = bridge.nativeRules.singleWhere(
        (rule) => rule.action == ReminderAction.bedtime,
      );
      expect(bedtime.enabled, isTrue);
      expect(bedtime.bedtimeWindow!.interval, 60);
      expect(bedtime.bedtimeWindow!.maxCues, 2);
      await tester.scrollUntilVisible(toggle, -280);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await submit();
      expect(bridge.requests, 2);
      expect(bridge.canceled, 1);
      expect(store.rules.single.toJson(), day.toJson());
    },
  );

  test('overnight data leaves prior-version settings bytes readable', () async {
    final root = await Directory.systemTemp.createTemp('ocf-bedtime');
    addTearDown(() => root.delete(recursive: true));
    final legacy = ReminderRule.daily(
      id: 'morning',
      action: ReminderAction.morning,
      clock: ReminderClock(8, 30),
      enabled: true,
    );
    final store = LocalReminderRules(root);
    await store.save([legacy]);
    final legacyFile = File('${root.path}/reminders-v1.json');
    final bedtimeFile = File('${root.path}/bedtime-cues-v1.json');
    final before = await legacyFile.readAsBytes();
    final night = ReminderRule.bedtime(
      window: BedtimeWindow(
        start: 23 * 60,
        end: 7 * 60,
        interval: 60,
        maxCues: 2,
      ),
      toneId: 'soft-bell',
      enabled: true,
    );
    await store.save([legacy, night]);
    expect(await legacyFile.readAsBytes(), before);
    expect(await bedtimeFile.exists(), true);
    expect((await store.load()).map((r) => r.id), ['morning', 'bedtime']);
    await store.save([legacy]);
    expect(await legacyFile.readAsBytes(), before);
    expect(await bedtimeFile.exists(), false);
    expect((await store.load()).single.id, 'morning');
  });

  test('bounded queue preserves one-shot tone and exact request', () {
    final rules = [
      ReminderRule.daily(
        id: 'affirmations',
        action: ReminderAction.affirmations,
        clock: ReminderClock(9, 0),
        enabled: true,
      ),
      ReminderRule.daily(
        id: 'morning',
        action: ReminderAction.morning,
        clock: ReminderClock(7, 0),
        enabled: true,
      ),
      ReminderRule.hourly(
        id: 'reality',
        window: ReminderWindow.fromMinutes(0, 1440),
        enabled: true,
      ),
      ReminderRule.once(
        id: 'dream',
        at: now.add(const Duration(days: 26)),
        toneId: 'soft-bell',
        enabled: true,
      ),
    ];
    final events = buildReminderQueue(rules, now);
    expect(events.length, lessThan(512));
    expect(events.map((e) => e['id']).toSet(), hasLength(events.length));
    expect(
      events.where((e) => e['action'] == 'dream').single,
      containsPair('toneId', 'soft-bell'),
    );
    expect(
      events.where((e) => e['exact'] == true).single,
      containsPair('action', 'dream'),
    );
    expect(events.where((e) => e['action'] == 'affirmations'), isNotEmpty);
    expect(events.where((e) => e['action'] == 'morning'), isNotEmpty);
    expect(
      buildReminderQueue(
        rules,
        now.add(const Duration(days: 27)),
      ).where((e) => e['action'] == 'dream'),
      isEmpty,
    );
  });

  test('local store writes bounded opt-in rule data and reopens', () async {
    final folder = await Directory.systemTemp.createTemp(
      'ocf-reminders-storage-',
    );
    addTearDown(() => folder.delete(recursive: true));
    final store = LocalReminderRules(folder);
    expect(await store.load(), isEmpty);
    final original = ReminderRule.daily(
      id: 'morning',
      action: ReminderAction.morning,
      clock: ReminderClock(7, 10),
      enabled: true,
    );
    await store.save([original]);
    expect(
      (await LocalReminderRules(folder).load()).single.toJson(),
      original.toJson(),
    );
    final bad = ReminderRule.daily(
      id: 'affirmations',
      action: ReminderAction.morning,
      clock: ReminderClock(2, 0),
      enabled: true,
    );
    await expectLater(store.save([bad]), throwsFormatException);
    expect((await store.load()).single.toJson(), original.toJson());
  });

  testWidgets('opt-in, denied permission, exact action and disable', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(375, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = _MemoryRules();
    final bridge = _FakePlatform()..grant = false;
    await tester.pumpWidget(
      MaterialApp(
        home: ReminderSettingsPage(
          store: store,
          platform: bridge,
          now: () => now,
        ),
      ),
    );
    Future<void> settleIo() async {
      await tester.pumpAndSettle();
    }

    await settleIo();
    expect(bridge.requests, 0);
    expect(bridge.events, isEmpty);
    expect(
      tester
          .widget<SwitchListTile>(
            find.widgetWithText(SwitchListTile, 'Daily My Morning reminder'),
          )
          .value,
      isFalse,
    );

    await tester.tap(find.text('Daily My Morning reminder'));
    await tester.pumpAndSettle();
    Future<void> save() async {
      await tester.scrollUntilVisible(find.text('Save reminders'), 220);
      await tester.ensureVisible(find.text('Save reminders'));
      await tester.pumpAndSettle();
      if (find.text('Save reminders').hitTestable().evaluate().isEmpty) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -240));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Save reminders'));
      await settleIo();
    }

    await save();
    expect(bridge.requests, 1);
    expect(bridge.events, isEmpty);
    expect(await store.load(), isEmpty);
    bridge.grant = true;
    await save();
    expect(bridge.requests, 2);
    expect(bridge.events.map((e) => e['action']).toSet(), {'morning'});
    expect(
      (await store.load()).where((rule) => rule.enabled).single.action,
      ReminderAction.morning,
    );
    await tester.scrollUntilVisible(
      find.text('Daily My Morning reminder'),
      -220,
    );
    await tester.ensureVisible(find.text('Daily My Morning reminder'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Daily My Morning reminder').hitTestable());
    await tester.pumpAndSettle();
    await save();
    expect(bridge.canceled, 1);
    expect(bridge.events, isEmpty);
    expect((await store.load()).where((rule) => rule.enabled), isEmpty);
  });

  test(
    'reality type is local, optional, and preserves occurrence identities',
    () async {
      final folder = await Directory.systemTemp.createTemp(
        'ocf-reality-settings-',
      );
      addTearDown(() => folder.delete(recursive: true));
      final store = LocalReminderRules(folder);
      final legacy = ReminderRule.hourly(
        id: 'reality',
        window: ReminderWindow.fromMinutes(540, 660),
        enabled: true,
      );
      final legacyJson = legacy.toJson();
      expect(legacyJson, isNot(contains('realityType')));
      expect(
        ReminderRule.fromJson(legacyJson).realityType,
        RealityCheckType.standard,
      );
      expect(
        ReminderRule.fromJson({...legacyJson, 'realityType': 'futureType'})
            .realityType,
        RealityCheckType.standard,
      );
      final typed = ReminderRule.fromJson({
        ...legacyJson,
        'realityType': 'readTwice',
      });
      await store.save([typed]);
      expect(
        (await LocalReminderRules(folder).load()).single.realityType,
        RealityCheckType.readTwice,
      );
      final originalEvents = buildReminderQueue([legacy], now);
      final typedEvents = buildReminderQueue([typed], now);
      expect(
        typedEvents.map((event) => event['id']),
        originalEvents.map((event) => event['id']),
      );
      expect(
        typedEvents,
        everyElement(containsPair('realityType', 'readTwice')),
      );
      final invalid = ReminderRule.daily(
        id: 'morning',
        action: ReminderAction.morning,
        clock: ReminderClock(7, 0),
      ).toJson();
      expect(
        () => ReminderRule.fromJson({...invalid, 'realityType': 'readTwice'}),
        throwsFormatException,
      );
    },
  );

  testWidgets(
    'reality page previews type, keeps opt-in, and cancels only its reminders',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(375, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final morning = ReminderRule.daily(
        id: 'morning',
        action: ReminderAction.morning,
        clock: ReminderClock(8, 25),
        enabled: true,
      );
      final store = _MemoryRules()..rules = [morning];
      final bridge = _FakePlatform()..enabled = true;
      await tester.pumpWidget(
        MaterialApp(
          home: ReminderSettingsPage(
            store: store,
            platform: bridge,
            now: () => now,
            realityOnly: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Daily My Morning reminder'), findsNothing);
      expect(find.text(RealityCheckType.standard.instruction), findsOneWidget);
      await tester.tap(find.text('Choose reality checks'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(CheckboxListTile, RealityCheckType.standard.label),
      );
      await tester.tap(
        find.widgetWithText(CheckboxListTile, RealityCheckType.pinchNose.label),
      );
      await tester.tap(find.text('Use selected checks'));
      await tester.pumpAndSettle();
      expect(find.text(RealityCheckType.pinchNose.instruction), findsOneWidget);
      Future<void> save() async {
        await tester.scrollUntilVisible(find.text('Save reminders'), 200);
        await tester.ensureVisible(find.text('Save reminders'));
        await tester.pumpAndSettle();
        if (find.text('Save reminders').hitTestable().evaluate().isEmpty) {
          await tester.drag(find.byType(ListView).first, const Offset(0, -240));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('Save reminders'));
        await tester.pumpAndSettle();
      }

      final toggle = find.widgetWithText(
        SwitchListTile,
        'Reality check reminders',
      );
      Future<void> toggleReality() async {
        await tester.scrollUntilVisible(toggle, -150);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
      }

      await save();
      expect(bridge.requests, 0);
      expect(bridge.events.map((e) => e['action']).toSet(), {'morning'});
      expect(store.rules.first.toJson(), morning.toJson());
      expect(store.rules.last.realityType, RealityCheckType.pinchNose);
      expect(store.rules.last.enabled, isFalse);

      await toggleReality();
      await save();
      final realityEvents = bridge.events.where(
        (e) => e['action'] == 'reality',
      );
      expect(realityEvents, isNotEmpty);
      expect(
        realityEvents,
        everyElement(containsPair('realityType', 'pinchNose')),
      );
      expect(
        bridge.events.where((e) => e['action'] == 'morning'),
        everyElement(isNot(contains('realityType'))),
      );
      expect(store.rules.first.toJson(), morning.toJson());

      await toggleReality();
      await save();
      expect(bridge.canceled, 0);
      expect(bridge.events.map((e) => e['action']).toSet(), {'morning'});
      expect(store.rules.last.realityType, RealityCheckType.pinchNose);
      expect(store.rules.last.enabled, isFalse);
    },
  );
  testWidgets(
    'Reality reader entry supports together, shuffle and a saved pool',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 850));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = _MemoryRules();
      final bridge = _FakePlatform()..enabled = true;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => PracticeReader(
              destination: PracticeReaderDestination.reality,
              loadLibrary: () async => const {},
              importBackup: () async {},
              openRealitySettings: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => ReminderSettingsPage(
                    store: store,
                    platform: bridge,
                    now: () => now,
                    realityOnly: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose check and reminders'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose reality checks'));
      await tester.pumpAndSettle();
      for (final tag in [
        RealityCheckType.fingerThroughPalm,
        RealityCheckType.stretchFinger,
        RealityCheckType.pinchNose,
      ]) {
        await tester.tap(find.widgetWithText(CheckboxListTile, tag.label));
      }
      await tester.tap(find.text('Use selected checks'));
      await tester.pumpAndSettle();
      final together = [
        RealityCheckType.standard,
        RealityCheckType.fingerThroughPalm,
        RealityCheckType.stretchFinger,
        RealityCheckType.pinchNose,
      ];
      expect(
        find.text(RealitySelection.expandedText(together)),
        findsNWidgets(2),
      );
      Future<void> chooseDelivery(String mode) async {
        await tester.tap(find.byType(DropdownButton<RealityDelivery>));
        await tester.pumpAndSettle();
        await tester.tap(find.text(mode).last);
        await tester.pumpAndSettle();
      }

      await chooseDelivery('Shuffle 2 checks');
      expect(
        find.text(RealitySelection.expandedText(together.take(2).toList())),
        findsOneWidget,
      );
      await chooseDelivery('Shuffle 3 checks');
      expect(
        find.text(RealitySelection.expandedText(together.take(3).toList())),
        findsOneWidget,
      );
      expect(find.text('Notification preview (example mix)'), findsOneWidget);
      final switcher = find.widgetWithText(
        SwitchListTile,
        'Reality check reminders',
      );
      await tester.ensureVisible(switcher);
      await tester.tap(switcher);
      await tester.pumpAndSettle();
      final save = find.text('Save reminders');
      await tester.scrollUntilVisible(save, 260);
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      if (save.hitTestable().evaluate().isEmpty) {
        await tester.drag(find.byType(ListView).last, const Offset(0, -240));
        await tester.pumpAndSettle();
      }
      await tester.tap(save);
      await tester.pumpAndSettle();
      final enabled = bridge.nativeRules.single;
      expect(enabled.realitySelection!.types, together);
      expect(enabled.realitySelection!.delivery, RealityDelivery.shuffleThree);
      expect(bridge.events, isNotEmpty);
      expect(
        bridge.events,
        everyElement(containsPair('realityDelivery', 'shuffleThree')),
      );
      expect(
        bridge.events,
        everyElement(
          containsPair(
            'realityTypes',
            together.map((item) => item.name).toList(),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Back to previous page'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose check and reminders'));
      await tester.pumpAndSettle();
      expect(find.text('Shuffle 3 checks'), findsOneWidget);
      expect(find.text('Notification preview (example mix)'), findsOneWidget);
    },
  );
  for (final locale in const [Locale('en'), Locale('es'), Locale('pt', 'BR')]) {
    final copy = lookupAppLocalizations(locale);
    testWidgets(
      'custom check can be written, selected, and previewed privately: $locale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(420, 1000));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final store = _MemoryRules();
        final bridge = _FakePlatform()..enabled = true;
        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            MaterialApp(
              locale: locale,
              supportedLocales: const [
                Locale('en'),
                Locale('es'),
                Locale('pt', 'BR'),
              ],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              home: ReminderSettingsPage(
                store: store,
                platform: bridge,
                now: () => now,
                realityOnly: true,
              ),
            ),
          );
          await tester.pumpAndSettle();
          final location = copy.settingsLocationSemantics(
            [copy.reminderRealityPath, copy.reminderPath].join(', '),
          );
          expect(find.bySemanticsLabel(location), findsOneWidget);
          if (locale.languageCode != 'en') {
            expect(
              find.bySemanticsLabel(
                'Location: ${copy.reminderRealityPath}, ${copy.reminderPath}',
              ),
              findsNothing,
            );
          }
        } finally {
          semantics.dispose();
        }
        await tester.tap(find.text(copy.reminderChooseChecks));
        await tester.pumpAndSettle();
        final add = find.text(copy.reminderAddCheck);
        await tester.ensureVisible(add);
        await tester.pumpAndSettle();
        await tester.tap(add);
        await tester.pumpAndSettle();
        expect(find.text(copy.reminderCustomEditorHelp), findsOneWidget);
        final dialog = find.byType(AlertDialog).last;
        final use = find.descendant(
          of: dialog,
          matching: find.text(copy.reminderCustomUse),
        );
        await tester.tap(use);
        await tester.pumpAndSettle();
        expect(find.text(copy.reminderCustomInvalid), findsOneWidget);
        expect(await store.load(), isEmpty);
        expect(bridge.requests, 0);
        await tester.enterText(
          find.widgetWithText(TextField, copy.reminderCustomNameLabel),
          'My watch',
        );
        await tester.enterText(
          find.widgetWithText(TextField, copy.reminderCustomPromptLabel),
          'Did the hands move backwards?',
        );
        await tester.tap(use);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<CheckboxListTile>(
                find.widgetWithText(CheckboxListTile, 'My watch'),
              )
              .value,
          isTrue,
        );
        final manage = find.byTooltip(copy.reminderManageCheck('My watch'));
        await tester.ensureVisible(manage);
        await tester.tap(manage);
        await tester.pumpAndSettle();
        await tester.tap(find.text(copy.reminderEditCheck));
        await tester.pumpAndSettle();
        expect(find.text(copy.reminderCustomEditTitle), findsOneWidget);
        expect(
          tester.widget<TextField>(
            find.widgetWithText(TextField, copy.reminderCustomNameLabel),
          ).controller!.text,
          'My watch',
        );
        await tester.tap(find.text(copy.reminderCustomUse));
        await tester.pumpAndSettle();
        await tester.tap(find.text(copy.reminderUseChecks));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Did the hands move backwards?'),
          findsOneWidget,
        );
        final save = find.text(copy.reminderSave);
        await tester.scrollUntilVisible(save, 260);
        await tester.ensureVisible(save);
        await tester.pumpAndSettle();
        await tester.tap(save);
        await tester.pumpAndSettle();
        final stored = store.rules.singleWhere(
          (item) => item.action == ReminderAction.reality,
        );
        final custom = stored.realitySelection!.custom.values.single;
        expect(custom.title, 'My watch');
        expect(custom.prompt, 'Did the hands move backwards?');
        expect(stored.enabled, isFalse);
        expect(bridge.requests, 0);
      },
    );
  }

  for (final draft in [
    (
      locale: const Locale('es'),
      title: 'Recordatorios de pruebas de realidad',
      tone: 'Tono nocturno',
      option: 'Campana suave',
      muted: 'El volumen multimedia está silenciado.',
      save: 'Guardar recordatorios',
      denied: 'No se activaron las notificaciones. Tus ajustes anteriores no cambiaron.',
    ),
    (
      locale: const Locale('pt', 'BR'),
      title: 'Lembretes de testes de realidade',
      tone: 'Tom noturno',
      option: 'Campainha suave',
      muted: 'O volume de mídia está silenciado.',
      save: 'Salvar lembretes',
      denied: 'As notificações não foram ativadas. Suas configurações anteriores não mudaram.',
    ),
  ]) {
    testWidgets(
      'draft reminder labels (${draft.locale}) preserve preview IDs and never schedule',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 1500));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final store = _MemoryRules();
        final bridge = _FakePlatform()
          ..previewOutcome = TonePreviewResult.mediaMuted
          ..grant = false;
        await tester.pumpWidget(
          MaterialApp(
            locale: draft.locale,
            supportedLocales: const [Locale('es'), Locale('pt', 'BR')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: ReminderSettingsPage(
              store: store,
              platform: bridge,
              now: () => now,
              realityOnly: true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.text(draft.title),
          ),
          findsOneWidget,
        );
        final control = find.byKey(const ValueKey('bedtime-tone'));
        await tester.scrollUntilVisible(control, 250);
        await tester.ensureVisible(control);
        await tester.pumpAndSettle();
        expect(find.text(draft.tone), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: control,
            matching: find.byType(DropdownButton<String>),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(draft.option).last);
        await tester.pumpAndSettle();
        expect(find.textContaining(draft.muted), findsOneWidget);
        expect(bridge.previewed, ['soft-bell']);
        expect(bridge.requests, 0);
        expect(bridge.nativeRules, isEmpty);
        expect(await store.load(), isEmpty);
        final realityToggle = find.widgetWithText(SwitchListTile, draft.title);
        await tester.ensureVisible(realityToggle);
        await tester.tap(realityToggle);
        await tester.pumpAndSettle();
        final save = find.text(draft.save);
        await tester.scrollUntilVisible(save, 240);
        await tester.ensureVisible(save);
        await tester.pumpAndSettle();
        expect(save.hitTestable(), findsOneWidget);
        await tester.tap(save);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text(draft.denied), 170);
        expect(find.text(draft.denied), findsOneWidget);
        expect(bridge.requests, 1);
        expect(bridge.nativeRules, isEmpty);
        expect(await store.load(), isEmpty);
      },
    );
  }
}
