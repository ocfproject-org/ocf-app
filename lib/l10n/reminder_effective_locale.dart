// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../reminder_platform.dart';
import 'language_store.dart';

/// Sends the actually resolved Flutter locale, never the device locale or the
/// raw preference. Android applies an independent, reminder-only allowlist.
class ReminderEffectiveLocale extends StatefulWidget {
  const ReminderEffectiveLocale({super.key, required this.child});

  final Widget child;

  @override
  State<ReminderEffectiveLocale> createState() =>
      _ReminderEffectiveLocaleState();
}

class _ReminderEffectiveLocaleState extends State<ReminderEffectiveLocale> {
  String? _sent;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!Platform.isAndroid) return;
    final effective = Localizations.localeOf(context);
    final tag = OcfLanguage.supportedLocales.contains(effective)
        ? effective.toLanguageTag()
        : 'en';
    if (_sent == tag) return;
    _sent = tag;
    unawaited(_sync(tag));
  }

  Future<void> _sync(String tag) async {
    try {
      await NativeReminderPlatform.channel.invokeMethod<void>(
        'setEffectiveReminderLocale',
        <String, Object>{'policy': 1, 'tag': tag},
      );
    } on MissingPluginException {
      // Old native bridges still use their default reminder strings.
    } on PlatformException {
      // Localization must not affect playback or reminder permission/timing.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
