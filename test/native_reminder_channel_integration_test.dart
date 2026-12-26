// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/language_store.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/reminder_platform.dart';
import 'package:ocf_preview/reminder_schedule.dart';
import 'package:ocf_preview/reminder_settings_page.dart';
import 'package:ocf_preview/stereo_prompt.dart';
import 'package:ocf_preview/welcome.dart';

class _Native extends NativeReminderPlatform {
  const _Native(this.delivery, String locale) : super(noticeLocale: locale);
  @override
  final NativeReminderDelivery delivery;
  // This fixture tests Settings/navigation or channel bodies, never discovery
  // from the machine's actual managed Library. The bedtime fixture tests real
  // synthetic directories separately.
  @override
  Future<List<LocalAudio>> bedtimeLibrarySounds() async => const [];
}

class _LinuxFixture extends _Native {
  const _LinuxFixture(String locale)
    : super(NativeReminderDelivery.linux, locale);
  @override
  Future<ReminderCapabilities> status() async => (
    supported: true,
    notificationsEnabled: false,
    exactAlarmAllowed: false,
    recurrenceSupported: true,
    scheduled: 0,
  );
  @override
  Future<bool> linuxDeliveryAvailable() async => true;
}

class _LinuxUnavailable extends _Native {
  _LinuxUnavailable() : super(NativeReminderDelivery.linux, 'en');
  int requests = 0, cancelAllCalls = 0, cancelBedtimeCalls = 0;
  @override
  Future<ReminderCapabilities> status() async => (
    supported: true,
    notificationsEnabled: false,
    exactAlarmAllowed: false,
    recurrenceSupported: true,
    scheduled: 2,
  );
  @override
  Future<bool> linuxDeliveryAvailable() async => false;
  @override
  Future<bool> requestNotifications() async {
    requests++;
    return false;
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
  }

  @override
  Future<void> cancelBedtime() async {
    cancelBedtimeCalls++;
  }

  @override
  Future<ReminderReceipt> replaceSchedule(
    List<Map<String, Object?>> events, {
    List<ReminderRule> rules = const [],
  }) async =>
      throw StateError('An unavailable session must never replace the queue');
}

class _Store implements ReminderRulesStore {
  List<ReminderRule> rules = [];
  @override
  Future<List<ReminderRule>> load() async => [...rules];
  @override
  Future<void> save(List<ReminderRule> next) async => rules = [...next];
}

class _Routes extends NavigatorObserver {
  final pushes = <String?>[];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushes.add(route.settings.name);
  }
}

final messenger =
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
void mock(Future<Object?> Function(MethodCall) handler) =>
    messenger.setMockMethodCallHandler(NativeReminderPlatform.channel, handler);
Map<String, Object?> status({
  bool supported = true,
  bool enabled = true,
  int scheduled = 0,
}) => {
  'supported': supported,
  'notificationsEnabled': enabled,
  'exactAlarmAllowed': false,
  'recurrenceSupported': false,
  'scheduled': scheduled,
};
Widget host(
  Widget child,
  Locale locale, {
  List<NavigatorObserver> observers = const [],
}) => MaterialApp(
  navigatorObservers: observers,
  locale: locale,
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: child,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(
    () => messenger.setMockMethodCallHandler(
      NativeReminderPlatform.channel,
      null,
    ),
  );

  for (final locale in const [
    Locale('en'),
    Locale('es'),
    Locale('pt', 'BR'),
    Locale('fr'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
  ]) {
    testWidgets(
      'Windows native Settings finite queue, progress and permission in $locale',
      (t) async {
        await t.binding.setSurfaceSize(const Size(850, 2200));
        addTearDown(() => t.binding.setSurfaceSize(null));
        final copy = lookupAppLocalizations(locale);
        final store = _Store();
        final bridge = _Native(
          NativeReminderDelivery.windows,
          locale.toLanguageTag(),
        );
        final methods = <String>[];
        final receipt = Completer<Map<String, Object?>>();
        var enabled = false;
        var scheduled = 0;
        mock((call) async {
          methods.add(call.method);
          switch (call.method) {
            case 'status':
              return status(enabled: enabled, scheduled: scheduled);
            case 'requestNotifications':
              enabled = true;
              return true;
            case 'replaceSchedule':
              final args = call.arguments as Map;
              expect(args.keys.toSet(), {'requests', 'locale'});
              expect(args['locale'], locale.toLanguageTag());
              final rows = args['requests'] as List;
              expect(rows, isNotEmpty);
              expect(rows.length, lessThanOrEqualTo(600));
              for (final row in rows.cast<Map<Object?, Object?>>()) {
                expect(row.keys.toSet(), {'id', 'action', 'epochMs', 'tone'});
                expect(row['tone'], 'device');
              }
              scheduled = rows.length;
              return receipt.future;
            default:
              throw StateError('Unexpected native call ${call.method}');
          }
        });
        await t.pumpWidget(
          host(ReminderSettingsPage(store: store, platform: bridge), locale),
        );
        await t.pumpAndSettle();
        expect(methods, ['status']); // opening Settings never opts in.
        expect(find.text(copy.reminderWindowsTone), findsOneWidget);
        expect(find.text(copy.reminderPreviewTone), findsNothing);
        expect(find.text(copy.reminderPrecise), findsNothing);
        expect(find.text(copy.reminderWindowsSchedule), findsOneWidget);
        final toggle = find.widgetWithText(
          SwitchListTile,
          copy.reminderAffirmation,
        );
        await t.tap(toggle);
        await t.pumpAndSettle();
        final save = find.widgetWithText(FilledButton, copy.reminderSave);
        await t.ensureVisible(save);
        await t.tap(save);
        await t.pump();
        await t.pump(const Duration(milliseconds: 100));
        expect(methods, [
          'status',
          'status',
          'requestNotifications',
          'replaceSchedule',
        ]);
        expect(t.widget<FilledButton>(save).onPressed, isNull);
        expect(find.text(copy.reminderWindowsSaving), findsOneWidget);
        await t.pump(
          const Duration(seconds: 70),
        ); // no timeout or retry for 48s+ native operation.
        expect(methods.where((m) => m == 'replaceSchedule').length, 1);
        receipt.complete({
          'notificationsEnabled': true,
          'scheduled': scheduled,
          'exactScheduled': 0,
          'inexactFallback': 0,
        });
        await t.pumpAndSettle();
        expect(find.text(copy.reminderSaved), findsOneWidget);
        expect(
          store.rules.any(
            (r) => r.enabled && r.action == ReminderAction.affirmations,
          ),
          true,
        );
        expect(t.widget<FilledButton>(save).onPressed, isNotNull);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Windows unsupported portable path never exposes editable reminders',
    (t) async {
      final calls = <String>[];
      mock((call) async {
        calls.add(call.method);
        return status(supported: false, enabled: false);
      });
      await t.pumpWidget(
        host(
          ReminderSettingsPage(
            store: _Store(),
            platform: const _Native(NativeReminderDelivery.windows, 'en'),
          ),
          const Locale('en'),
        ),
      );
      await t.pumpAndSettle();
      final copy = lookupAppLocalizations(const Locale('en'));
      expect(find.text(copy.reminderWindowsUnavailable), findsOneWidget);
      expect(find.text(copy.reminderSave), findsNothing);
      expect(calls, ['status']);
    },
  );

  for (final locale in const [
    Locale('en'),
    Locale('es'),
    Locale('pt', 'BR'),
    Locale('fr'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
  ]) {
    for (final kind in [
      NativeReminderDelivery.apple,
      NativeReminderDelivery.linux,
    ]) {
      testWidgets(
        '$kind Settings disclose recurrence and permission policy in $locale',
        (t) async {
          await t.binding.setSurfaceSize(const Size(850, 2200));
          addTearDown(() => t.binding.setSurfaceSize(null));
          final copy = lookupAppLocalizations(locale);
          final calls = <String>[];
          mock((call) async {
            calls.add(call.method);
            return {...status(enabled: false), 'recurrenceSupported': true};
          });
          await t.pumpWidget(
            host(
              ReminderSettingsPage(
                store: _Store(),
                platform: kind == NativeReminderDelivery.linux
                    ? _LinuxFixture(locale.toLanguageTag())
                    : _Native(kind, locale.toLanguageTag()),
              ),
              locale,
            ),
          );
          await t.pumpAndSettle();
          expect(
            find.text(
              kind == NativeReminderDelivery.apple
                  ? copy.reminderAppleSchedule
                  : copy.reminderLinuxSchedule,
            ),
            findsOneWidget,
          );
          expect(
            find.text(copy.reminderLinuxOptIn),
            kind == NativeReminderDelivery.linux
                ? findsOneWidget
                : findsNothing,
          );
          expect(find.text(copy.reminderPreviewTone), findsOneWidget);
          expect(find.text(copy.reminderPrecise), findsNothing);
          expect(find.text(copy.reminderCustomChoose), findsNothing);
          expect(
            calls,
            kind == NativeReminderDelivery.apple ? ['status'] : isEmpty,
          );
          expect(t.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'Windows denial and rejected receipt retain saved rules; explicit opt-out cancels',
    (t) async {
      await t.binding.setSurfaceSize(const Size(850, 2200));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final store = _Store();
      final copy = lookupAppLocalizations(const Locale('en'));
      final calls = <String>[];
      var enabled = false;
      mock((call) async {
        calls.add(call.method);
        switch (call.method) {
          case 'status':
            return status(enabled: enabled);
          case 'requestNotifications':
            return enabled;
          case 'replaceSchedule':
            throw PlatformException(code: 'reminders_unavailable');
          case 'cancelAll':
            return null;
          default:
            throw StateError('unexpected ${call.method}');
        }
      });
      await t.pumpWidget(
        host(
          ReminderSettingsPage(
            store: store,
            platform: const _Native(NativeReminderDelivery.windows, 'en'),
          ),
          const Locale('en'),
        ),
      );
      await t.pumpAndSettle();
      final toggle = find.widgetWithText(
        SwitchListTile,
        copy.reminderAffirmation,
      );
      final save = find.widgetWithText(FilledButton, copy.reminderSave);
      Future<void> press(Finder finder) async {
        await t.ensureVisible(finder);
        await t.tap(finder);
        await t.pumpAndSettle();
      }

      await press(toggle);
      await press(save);
      expect(find.text(copy.reminderDenied), findsOneWidget);
      expect(store.rules, isEmpty);
      expect(calls.where((c) => c == 'replaceSchedule'), isEmpty);
      enabled = true;
      await press(save);
      expect(find.text(copy.reminderSaveFailed), findsOneWidget);
      expect(store.rules, isEmpty);
      await press(toggle);
      await press(save);
      expect(calls.where((c) => c == 'cancelAll').length, 1);
      expect(store.rules.any((r) => r.enabled), false);
      expect(find.text(copy.reminderOff), findsOneWidget);
    },
  );

  testWidgets(
    'Linux unavailable standard bus explicitly warns and all-off cancels all owned rules without requesting permission',
    (t) async {
      await t.binding.setSurfaceSize(const Size(850, 2200));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final store = _Store()
        ..rules = [
          ReminderRule.daily(
            id: 'affirmations',
            action: ReminderAction.affirmations,
            clock: ReminderClock(7, 30),
            enabled: true,
          ),
          ReminderRule.bedtime(
            window: BedtimeWindow(
              start: 1380,
              end: 420,
              interval: 60,
              maxCues: 2,
            ),
            toneId: 'soft-chime',
            enabled: true,
          ),
        ];
      final bridge = _LinuxUnavailable();
      final copy = lookupAppLocalizations(const Locale('en'));
      await t.pumpWidget(
        host(
          ReminderSettingsPage(store: store, platform: bridge),
          const Locale('en'),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text(copy.reminderLinuxSessionUnavailable), findsOneWidget);
      expect(bridge.requests, 0);
      for (final label in [
        copy.reminderAffirmation,
        copy.reminderEnableBedtime,
      ]) {
        final toggle = find.widgetWithText(SwitchListTile, label);
        await t.ensureVisible(toggle);
        await t.tap(toggle);
        await t.pumpAndSettle();
      }
      final save = find.widgetWithText(FilledButton, copy.reminderSave);
      await t.ensureVisible(save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(bridge.cancelAllCalls, 1);
      expect(bridge.cancelBedtimeCalls, 0);
      expect(bridge.requests, 0);
      expect(store.rules.any((r) => r.enabled), false);
      expect(find.text(copy.reminderOff), findsOneWidget);
    },
  );

  for (final kind in [
    NativeReminderDelivery.android,
    NativeReminderDelivery.apple,
    NativeReminderDelivery.windows,
    NativeReminderDelivery.linux,
  ]) {
    testWidgets(
      'new $kind reminder settings open with every schedule off and no enrollment/permission',
      (t) async {
        await t.binding.setSurfaceSize(const Size(850, 2200));
        addTearDown(() => t.binding.setSurfaceSize(null));
        final calls = <String>[];
        mock((call) async {
          calls.add(call.method);
          if (call.method == 'status') return status(enabled: false);
          throw StateError('Opening must not call ${call.method}');
        });
        final store = _Store();
        // The Android fixture overrides only the host selector; the actual
        // Library discovery path is tested separately with synthetic files.
        final bridge = kind == NativeReminderDelivery.linux
            ? const _LinuxFixture('en')
            : _Native(kind, 'en');
        await t.pumpWidget(
          host(
            ReminderSettingsPage(store: store, platform: bridge),
            const Locale('en'),
          ),
        );
        await t.pumpAndSettle();
        final copy = lookupAppLocalizations(const Locale('en'));
        for (final label in [
          copy.reminderAffirmation,
          copy.reminderMorning,
          copy.reminderRealityPage,
          copy.reminderEnableBedtime,
          copy.reminderDreamOnce,
        ]) {
          expect(
            t
                .widget<SwitchListTile>(
                  find.widgetWithText(SwitchListTile, label),
                )
                .value,
            false,
          );
        }
        expect(store.rules, isEmpty);
        expect(
          calls,
          kind == NativeReminderDelivery.linux ? isEmpty : ['status'],
        );
      },
    );
  }

  test('native Apple and Android method payloads remain distinct', () async {
    final rules = [
      ReminderRule.daily(
        id: 'morning',
        action: ReminderAction.morning,
        clock: ReminderClock(7, 30),
        enabled: true,
      ),
    ];
    final events = buildReminderQueue(rules, DateTime.now());
    for (final kind in [
      NativeReminderDelivery.apple,
      NativeReminderDelivery.android,
    ]) {
      mock((call) async {
        expect(call.method, 'replaceSchedule');
        final args = call.arguments as Map;
        if (kind == NativeReminderDelivery.apple) {
          expect(args.keys.toSet(), {'requests', 'locale'});
          expect(args['locale'], 'fr');
          expect(args['requests'], [
            {
              'id': 'ocf.practice.wall.morning.450',
              'action': 'morning',
              'minute': 450,
              'tone': 'device',
            },
          ]);
        } else {
          expect(args.keys.toSet(), {'events', 'rules'});
          expect(args['events'], events);
          expect(args['rules'], [rules.single.toJson()]);
        }
        return {
          'notificationsEnabled': true,
          'scheduled': 1,
          'exactScheduled': 0,
          'inexactFallback': 0,
        };
      });
      expect(
        (await _Native(
          kind,
          'fr',
        ).replaceSchedule(events, rules: rules)).scheduled,
        1,
      );
    }
  });

  test('Apple schedule uses effective receipt-scoped device locale, not raw region', () async {
    const hans = Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans');
    const admitted = [Locale('en'),Locale('es'),Locale('pt','BR'),Locale('fr'),hans];
    final rules = [
      ReminderRule.daily(id:'morning',action:ReminderAction.morning,
          clock:ReminderClock(7,30),enabled:true),
    ];
    final events = buildReminderQueue(rules, DateTime.now());
    for (final (preferences, choices, expected) in const [
      ([Locale('zh','CN')],admitted,'zh-Hans'),
      ([Locale('zh','SG')],admitted,'zh-Hans'),
      ([Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans',countryCode:'CN')],admitted,'zh-Hans'),
      ([Locale('zh','TW'),Locale('fr','CA')],admitted,'fr'),
      ([Locale('zh','HK')],admitted,'en'),
      ([Locale('zh','CN')],[Locale('en')],'en'),
    ]) {
      // ListeningPage hands Localizations.localeOf(context).toLanguageTag()
      // to this bridge for both explicit saves and refreshes.
      final effective = OcfLanguage.resolveLocale(preferences,choices).toLanguageTag();
      expect(effective,expected);
      mock((call) async {
        expect(call.method,'replaceSchedule');
        final args=call.arguments as Map;
        expect(args['locale'],expected);
        expect(args['requests'],[{
          'id':'ocf.practice.wall.morning.450','action':'morning','minute':450,'tone':'device',
        }]);
        return {'notificationsEnabled':true,'scheduled':1,'exactScheduled':0,'inexactFallback':0};
      });
      expect((await _Native(NativeReminderDelivery.apple,effective)
          .replaceSchedule(events,rules:rules)).scheduled,1);
    }
  });

  testWidgets(
    'actual ListeningPage handles native cold dream and warm checked routes',
    (t) async {
      final root = Directory.systemTemp.createTempSync('ocf-channel-routes-');
      addTearDown(() => root.deleteSync(recursive: true));
      final welcome = LocalWelcomeStore(root: root);
      final stereo = LocalStereoPromptStore(root: root);
      await t.runAsync(() async {
        await welcome.dismiss();
        await stereo.dismiss();
      });
      final routes = _Routes();
      String? cold = 'dream';
      mock((call) async {
        if (call.method == 'takeLaunchAction') {
          final action = cold;
          cold = null;
          return action;
        }
        if (call.method == 'status') return status();
        throw StateError('unexpected ${call.method}');
      });
      await t.runAsync(() async {
        await t.pumpWidget(
          host(
            ListeningPage(
              createEngine: () =>
                  throw UnsupportedError('No audio engine in route test'),
              openLibrary: () async => ManagedLibrary(root),
              nativeReminderBridge: const _Native(
                NativeReminderDelivery.windows,
                'en',
              ),
              themeMode: ThemeMode.system,
              onThemeChanged: null,
              welcome: welcome,
              stereoPrompt: stereo,
            ),
            const Locale('en'),
            observers: [routes],
          ),
        );
      });
      Future<void> until(bool Function() done) async {
        for (var i = 0; i < 100 && !done(); i++) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await t.pump(const Duration(milliseconds: 50));
        }
        expect(done(), true, reason: 'Observed routes ${routes.pushes}');
      }

      await until(() => routes.pushes.contains('practice/reminders'));
      for (final (action, path) in [
        ('morning', 'practice/morning'),
        ('reality', 'practice/reality'),
        ('affirmations', 'practice/affirmations'),
        ('bedtime', 'practice/reality'),
      ]) {
        final previousCount = routes.pushes.where((r) => r == path).length;
        final data = const StandardMethodCodec().encodeMethodCall(
          MethodCall('openAction', action),
        );
        await messenger.handlePlatformMessage(
          NativeReminderPlatform.channel.name,
          data,
          (_) {},
        );
        await until(
          () => routes.pushes.where((r) => r == path).length > previousCount,
        );
      }
      final before = routes.pushes.length;
      await messenger.handlePlatformMessage(
        NativeReminderPlatform.channel.name,
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('openAction', '../../private'),
        ),
        (_) {},
      );
      await t.pump(const Duration(milliseconds: 500));
      expect(routes.pushes.length, before);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
