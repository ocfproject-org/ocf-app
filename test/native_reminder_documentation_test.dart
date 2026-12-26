// SPDX-License-Identifier: Apache-2.0
// Actual Flutter Settings widget capture with entirely synthetic state. It
// is not an installed-device or notification delivery test.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/reminder_platform.dart';
import 'package:ocf_preview/reminder_schedule.dart';
import 'package:ocf_preview/reminder_settings_page.dart';

class _SyntheticPlatform extends NativeReminderPlatform {
  const _SyntheticPlatform(this.delivery);
  @override
  final NativeReminderDelivery delivery;
  @override
  Future<ReminderCapabilities> status() async => (
    supported: true,
    notificationsEnabled: false,
    exactAlarmAllowed: false,
    recurrenceSupported: delivery != NativeReminderDelivery.windows,
    scheduled: 0,
  );
  @override
  Future<bool> linuxDeliveryAvailable() async => false;
  @override
  Future<List<LocalAudio>> bedtimeLibrarySounds() async => const [];
  @override
  Future<bool> requestNotifications() async =>
      throw StateError('capture cannot ask permission');
}

class _SyntheticRules implements ReminderRulesStore {
  @override
  Future<List<ReminderRule>> load() async => const [];
  @override
  Future<void> save(List<ReminderRule> rules) async =>
      throw StateError('capture cannot save');
}

void main() {
  final output = Platform.environment['OCF_NATIVE_REMINDER_CAPTURE_DIR'];
  for (final (delivery, name, brightness) in [
    (
      NativeReminderDelivery.apple,
      'apple-practice-reminders-widget-dark',
      Brightness.dark,
    ),
    (
      NativeReminderDelivery.linux,
      'linux-reminder-session-unavailable-widget-dark',
      Brightness.dark,
    ),
    (
      NativeReminderDelivery.windows,
      'windows-practice-reminders-widget-light',
      Brightness.light,
    ),
  ]) {
    testWidgets('capture actual synthetic $name', (t) async {
      await t.runAsync(() async {
        final font = File(
          Platform.environment['OCF_NATIVE_REMINDER_CAPTURE_FONT']!,
        );
        await (FontLoader(
          'Roboto',
        )..addFont(font.readAsBytes().then(ByteData.sublistView))).load();
        await (FontLoader('MaterialIcons')..addFont(
              File('${font.parent.path}/MaterialIcons-Regular.otf')
                  .readAsBytes()
                  .then(ByteData.sublistView),
            ))
            .load();
        await (FontLoader('CaptureFallback')..addFont(
              File(
                Platform
                    .environment['OCF_NATIVE_REMINDER_CAPTURE_FALLBACK_FONT']!,
              ).readAsBytes().then(ByteData.sublistView),
            ))
            .load();
      });
      final theme = ocfTheme(brightness);
      final boundary = GlobalKey();
      final copy = lookupAppLocalizations(const Locale('en'));
      await t.binding.setSurfaceSize(const Size(460, 950));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: theme.copyWith(
              textTheme: theme.textTheme.apply(
                fontFamily: 'Roboto',
                fontFamilyFallback: ['CaptureFallback'],
              ),
            ),
            locale: const Locale('en'),
            home: ReminderSettingsPage(
              store: _SyntheticRules(),
              platform: _SyntheticPlatform(delivery),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      if (delivery == NativeReminderDelivery.apple) {
        final tone = find.byKey(const ValueKey('bedtime-tone-source'));
        await t.scrollUntilVisible(tone, 240);
        await Scrollable.ensureVisible(t.element(tone), alignment: .3);
        expect(find.text(copy.reminderBedtimePresetOnly), findsOneWidget);
      } else if (delivery == NativeReminderDelivery.windows) {
        final notice = find.text(copy.reminderWindowsSchedule);
        await t.scrollUntilVisible(notice, 240);
        await Scrollable.ensureVisible(t.element(notice), alignment: .45);
      } else {
        expect(find.text(copy.reminderLinuxSessionUnavailable), findsOneWidget);
      }
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.runAsync(() async {
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await render.toImage(pixelRatio: 1.5);
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!
            .buffer
            .asUint8List();
        File('$output/$name.png').writeAsBytesSync(bytes);
        image.dispose();
      });
    }, skip: output == null);
  }
}
