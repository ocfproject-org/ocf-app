// Test-only entry point, never shipped.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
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
  final local = Platform.environment['LOCALAPPDATA']!;
  final status = File('$local\\ocf-fixture-status.jsonl');
  final info = await AppBuildInfo.load();
  final version = info.version;
  final admitted = supportsWindowsSetupCheck(version: version);
  void report(List<String> labels) {
    status.writeAsStringSync(
      '${jsonEncode({
        'version': version,
        'number': info.number,
        'admitted': admitted,
        'mutex': windowsSetupUpgradeReady,
        'executable': Platform.resolvedExecutable,
        'localAppData': local,
        'labels': labels,
      })}\n',
      mode: FileMode.append,
      flush: true,
    );
  }
  report(const []);
  // Hold Flutter's actual semantics tree for the hosted accessibility client.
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
  // Diagnostic only: observe the rendered tree, never perform any action.
  Timer.periodic(const Duration(seconds: 1), (timer) {
    final labels = <String>[];
    void visit(SemanticsNode node) {
      if (node.label.isNotEmpty) labels.add(node.label);
      if (labels.length >= 120) return;
      node.visitChildren((child) {
        visit(child);
        return labels.length < 120;
      });
    }
    for (final view in RendererBinding.instance.renderViews) {
      final root = view.owner?.semanticsOwner?.rootSemanticsNode;
      if (root != null) visit(root);
    }
    report(labels);
    if (timer.tick >= 20) {
      timer.cancel();
      // The semantics request is intentionally not disposed while this
      // fixture runs.
    }
  });
}
