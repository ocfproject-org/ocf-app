// Test-only entry point, never shipped.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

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
  String? previous;
  void report(List<String> labels, List<String> taps) {
    final snapshot = jsonEncode({
        'version': version,
        'number': info.number,
        'admitted': admitted,
        'mutex': windowsSetupUpgradeReady,
        'executable': Platform.resolvedExecutable,
        'localAppData': local,
        'labels': labels,
        'tapLabels': taps,
      });
    if (snapshot == previous) return;
    previous = snapshot;
    status.writeAsStringSync(
      '$snapshot\n',
      mode: FileMode.append,
      flush: true,
    );
  }
  report(const [], const []);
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
  // Hosted Windows UIA does not enumerate Flutter's rendered controls even
  // when the engine exposes a real semantics tree. Exercise that same live
  // tree's tap action (not a service, callback, or native installer method).
  // Commands exist only under the disposable test account and are consumed
  // once. The actual OS installer remains under native UI automation.
  final commands = Directory('$local\\ocf-fixture-actions');
  const allowed = {
    'Check for Windows updates',
    'Download setup',
    'Cancel',
    'Open Windows setup',
  };
  var sequence = 0;
  Timer.periodic(const Duration(milliseconds: 250), (_) {
    final labels = <String>[];
    final taps = <({SemanticsOwner owner, SemanticsNode node, String label})>[];
    for (final view in RendererBinding.instance.renderViews) {
      final owner = view.owner?.semanticsOwner;
      final root = owner?.rootSemanticsNode;
      if (owner == null || root == null) continue;
      void visit(SemanticsNode node) {
        final data = node.getSemanticsData();
        if (data.flagsCollection.isHidden) return;
        if (data.label.isNotEmpty) labels.add(data.label);
        if (data.label.isNotEmpty && data.hasAction(ui.SemanticsAction.tap)) {
          taps.add((owner: owner, node: node, label: data.label));
        }
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }
      visit(root);
    }
    report(labels, taps.map((entry) => entry.label).toList());
    final next = sequence + 1;
    final request = File('${commands.path}\\$next.json');
    if (!request.existsSync()) return;
    sequence = next; // Never repeat an action, even on a failed reply write.
    var ok = false;
    var reason = 'not admitted';
    int? target;
    try {
      final data = jsonDecode(request.readAsStringSync());
      if (admitted &&
          windowsSetupUpgradeReady &&
          data is Map &&
          data.length == 2 &&
          data['sequence'] == next &&
          data['label'] is String &&
          allowed.contains(data['label'])) {
        final matches = taps.where((entry) => entry.label == data['label']).toList();
        reason = 'Expected one current tap-enabled node; found ${matches.length}';
        if (matches.length == 1) {
          final match = matches.single;
          target = match.node.id;
          match.owner.performAction(target, ui.SemanticsAction.tap);
          ok = true;
          reason = 'rendered Flutter semantics tap dispatched';
        }
      }
    } catch (error) {
      reason = error.toString();
    }
    final reply = File('${commands.path}\\$next.reply');
    final pending = File('${reply.path}.tmp');
    pending.writeAsStringSync(jsonEncode({
      'sequence': next,
      'ok': ok,
      'node': target,
      'reason': reason,
    }), flush: true);
    pending.renameSync(reply.path);
  });
}
