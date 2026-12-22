// Test-only entry point, never shipped.
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:ocf_preview/about.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/windows_setup_update.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!const bool.fromEnvironment('OCF_WINDOWS_SETUP_FIXTURE')) {
    throw StateError('Missing fixture compile flag');
  }
  await initializeWindowsSetupUpgrade();
  SemanticsBinding.instance.ensureSemantics();
  runApp(MaterialApp(
    title: 'OCF Preview Setup Rehearsal',
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: const [Locale('en')],
    locale: const Locale('en'),
    home: Scaffold(body: SingleChildScrollView(child: AppBuildInfoCard())),
  ));
}
