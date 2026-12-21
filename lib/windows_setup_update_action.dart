// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'l10n/strings.dart';
import 'windows_setup_update.dart';

class WindowsSetupUpdateAction extends StatefulWidget {
  const WindowsSetupUpdateAction({
    super.key,
    required this.version,
    this.eligible,
    this.check = checkWindowsSetup,
    this.stage = stageWindowsSetup,
    this.open = _openSetup,
    this.openReleasePage = _openReleasePage,
    this.openNotes = _openNotes,
  });

  final String version;
  final bool? eligible;
  final Future<WindowsSetupOffer?> Function(String) check;
  final Future<StagedWindowsSetup> Function(WindowsSetupOffer, String) stage;
  final Future<bool> Function(File) open;
  final Future<bool> Function() openReleasePage;
  final Future<bool> Function(Uri) openNotes;

  static Future<bool> _openReleasePage() => launchUrl(
    Uri.parse('https://github.com/ocfproject-org/ocf-app/releases'),
    mode: LaunchMode.externalApplication,
  );

  static Future<bool> _openNotes(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  static Future<bool> _openSetup(File file) => launchUrl(
    Uri.file(file.path, windows: true),
    mode: LaunchMode.externalApplication,
  );

  @override
  State<WindowsSetupUpdateAction> createState() =>
      _WindowsSetupUpdateActionState();
}

class _WindowsSetupUpdateActionState extends State<WindowsSetupUpdateAction> {
  bool _busy = false;

  Future<bool> _confirm(
    String title,
    String body,
    String action, {
    Uri? notes,
  }) async {
    final copy = ocfStrings(context);
    return await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(child: Text(body)),
            actions: [
              if (notes != null)
                TextButton(
                  onPressed: () => widget.openNotes(notes),
                  child: Text(copy.winUpdateOpenNotes),
                ),
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: Text(copy.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(action),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _run() async {
    StagedWindowsSetup? setup;
    var handoffAttempted = false;
    setState(() => _busy = true);
    final copy = ocfStrings(context);
    try {
      final offer = await widget.check(widget.version);
      if (!mounted) return;
      if (offer == null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(copy.winUpdateNone)));
        return;
      }
      if (!await _confirm(
            copy.winUpdateVersion(offer.version),
            offer.notes.isEmpty
                ? copy.winUpdateDownload
                : '${copy.winUpdateNotes(offer.version)}\n\n${offer.notes}',
            copy.winUpdateDownload,
            notes: Uri.parse(
              'https://github.com/ocfproject-org/ocf-app/releases/tag/v${offer.version}',
            ),
          ) ||
          !mounted)
        return;
      setup = await widget.stage(offer, widget.version);
      if (!mounted ||
          !await _confirm(
            copy.winUpdateVersion(offer.version),
            copy.winUpdateUnsigned,
            copy.winUpdateOpen,
          ) ||
          !mounted)
        return;
      if (!await setup.stillVerified()) {
        throw const FormatException('Windows setup no longer verifies');
      }
      if (!mounted) return;
      handoffAttempted = true;
      if (!await widget.open(setup.file))
        throw StateError('Windows did not open setup');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(copy.winUpdateError),
            action: SnackBarAction(
              label: 'GitHub',
              onPressed: widget.openReleasePage,
            ),
          ),
        );
      }
    } finally {
      if (setup != null && !handoffAttempted) {
        try {
          if (setup.discard case final discard?) {
            await discard();
          } else {
            await setup.file.delete();
          }
        } on FileSystemException {
          /* Best effort. */
        }
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!(widget.eligible ??
        (windowsSetupUpgradeReady &&
            supportsWindowsSetupCheck(version: widget.version)))) {
      return const SizedBox.shrink();
    }
    return TextButton.icon(
      label: Text(ocfStrings(context).winUpdateCheck),
      icon: _busy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.system_update_alt),
      onPressed: _busy ? null : _run,
    );
  }
}
