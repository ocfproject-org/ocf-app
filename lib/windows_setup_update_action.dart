// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'l10n/strings.dart';
import 'windows_setup_update.dart';
import 'update_notes_view.dart';

class WindowsSetupUpdateAction extends StatelessWidget {
  const WindowsSetupUpdateAction({
    super.key,
    required this.version,
    this.eligible,
    this.check = checkWindowsSetup,
    this.stage = stageWindowsSetup,
    this.open = openVerifiedWindowsSetup,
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

  @override
  Widget build(BuildContext context) {
    if (!(eligible ??
        (windowsSetupUpgradeReady &&
            supportsWindowsSetupCheck(version: version)))) {
      return const SizedBox.shrink();
    }
    return TextButton.icon(
      label: Text(ocfStrings(context).winUpdateCheck),
      icon: const Icon(Icons.system_update_alt),
      onPressed: () => showDialog<void>(
        context: context,
        builder: (_) => _WindowsSetupUpdateDialog(action: this),
      ),
    );
  }
}

// A dialog can be dismissed without cancelling the Windows shell request.
({WindowsSetupOffer offer, StagedWindowsSetup setup, Future<bool?> result})?
_pendingSetupOpen;

enum _UpdatePhase { check, offer, download, verified, opening, none, failure }

class _WindowsSetupUpdateDialog extends StatefulWidget {
  const _WindowsSetupUpdateDialog({required this.action});

  final WindowsSetupUpdateAction action;

  @override
  State<_WindowsSetupUpdateDialog> createState() =>
      _WindowsSetupUpdateDialogState();
}

/// The route owns the entire flow. The About ListView may recycle its
/// launcher while focus moves, but that cannot cancel an accepted prompt.
class _WindowsSetupUpdateDialogState extends State<_WindowsSetupUpdateDialog> {
  var _phase = _UpdatePhase.check;
  WindowsSetupOffer? _offer;
  StagedWindowsSetup? _setup;
  var _handoffAttempted = false;
  var _manualOnly = false;
  var _copying = false;
  var _pathCopied = false;

  @override
  void initState() {
    super.initState();
    if (_pendingSetupOpen case final pending?) {
      _offer = pending.offer;
      _setup = pending.setup;
      _handoffAttempted = true;
      _phase = _UpdatePhase.opening;
      unawaited(_observeOpen(pending.result));
    } else {
      unawaited(_check());
    }
  }

  Future<void> _check() async {
    try {
      final offer = await widget.action.check(widget.action.version);
      if (!mounted) return;
      setState(() {
        _offer = offer;
        _phase = offer == null ? _UpdatePhase.none : _UpdatePhase.offer;
      });
    } catch (_) {
      if (mounted) setState(() => _phase = _UpdatePhase.failure);
    }
  }

  Future<void> _discard(StagedWindowsSetup setup) async {
    try {
      if (setup.discard case final discard?) {
        await discard();
      } else {
        await setup.file.delete();
      }
    } on FileSystemException {
      // Keep uncertain files in their bounded staging slots.
    }
  }

  Future<void> _download() async {
    if (_phase != _UpdatePhase.offer || _pendingSetupOpen != null) return;
    setState(() => _phase = _UpdatePhase.download);
    final action = widget.action;
    try {
      final setup = await action.stage(_offer!, action.version);
      if (!mounted) {
        await _discard(setup);
        return;
      }
      setState(() {
        _setup = setup;
        _phase = _UpdatePhase.verified;
      });
    } catch (_) {
      if (mounted) setState(() => _phase = _UpdatePhase.failure);
    }
  }

  Future<void> _copyInstallerPath() async {
    if (_phase != _UpdatePhase.verified ||
        _copying ||
        _pendingSetupOpen != null)
      return;
    setState(() => _copying = true);
    final setup = _setup!;
    try {
      if (!await setup.stillVerified()) {
        throw const FormatException('Windows setup no longer verifies');
      }
      if (!mounted) return;
      _handoffAttempted = true;
      await Clipboard.setData(ClipboardData(text: setup.file.path));
      if (!mounted) return;
      setState(() {
        _pathCopied = true;
        _manualOnly = true;
      });
    } catch (_) {
      if (mounted) setState(() => _phase = _UpdatePhase.failure);
    } finally {
      if (mounted) setState(() => _copying = false);
    }
  }

  Future<void> _open() async {
    if (_phase != _UpdatePhase.verified ||
        _copying ||
        _manualOnly ||
        _pendingSetupOpen != null)
      return;
    setState(() => _phase = _UpdatePhase.opening);
    final action = widget.action;
    try {
      final setup = _setup!;
      if (!await setup.stillVerified()) {
        throw const FormatException('Windows setup no longer verifies');
      }
      if (!mounted) return;
      if (_pendingSetupOpen != null) {
        Navigator.of(context).pop();
        return;
      }
      _handoffAttempted = true;
      final result = Completer<bool?>();
      _pendingSetupOpen = (offer: _offer!, setup: setup, result: result.future);
      unawaited(() async {
        try {
          final opened = await action.open(setup.file);
          _pendingSetupOpen = null;
          result.complete(opened);
        } catch (_) {
          // A broken response is not evidence Windows declined the request.
          // Keep the process gate closed instead of allowing a second copy.
          result.complete(null);
        }
      }());
      await _observeOpen(result.future);
    } catch (_) {
      if (mounted) setState(() => _phase = _UpdatePhase.failure);
    }
  }

  Future<void> _observeOpen(Future<bool?> result) async {
    final opened = await result;
    if (!mounted || opened == null) return;
    if (opened) {
      if (ModalRoute.of(context)?.isCurrent == true)
        Navigator.of(context).pop();
    } else {
      setState(() {
        _manualOnly = true;
        _phase = _UpdatePhase.verified;
      });
    }
  }

  @override
  void dispose() {
    final setup = _setup;
    if (!_handoffAttempted && setup != null) unawaited(_discard(setup));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final offer = _offer;
    final phase = _phase;
    final busy = phase == _UpdatePhase.check || phase == _UpdatePhase.download;
    final body = switch (phase) {
      _UpdatePhase.offer =>
        offer!.notes.isEmpty
            ? copy.winUpdateDownload
            : '${copy.winUpdateNotes(offer.version)}\n\n${offer.notes}',
      _UpdatePhase.verified =>
        _pathCopied
            ? '${copy.winUpdateUnsigned}\n\n${copy.winUpdatePathCopied}'
            : copy.winUpdateUnsigned,
      _UpdatePhase.opening => copy.winUpdateWaiting,
      _UpdatePhase.none => copy.winUpdateNone,
      _UpdatePhase.failure => copy.winUpdateError,
      _ => '',
    };
    return AlertDialog(
      title: Text(
        offer == null
            ? copy.winUpdateCheck
            : copy.winUpdateVersion(offer.version),
      ),
      content: busy
          ? const LinearProgressIndicator()
          : SingleChildScrollView(child: phase == _UpdatePhase.offer
              ? UpdateNotesView(targetTag: 'v${offer!.version}', installedVersion: widget.action.version,
                  changelog: offer.notes, fallbackTargetNotes: offer.notes.startsWith('# OCF app changelog') || offer.notes.isEmpty ? null : offer.notes)
              : Text(body)),
      actions: [
        if (phase == _UpdatePhase.offer)
          TextButton(
            onPressed: () => widget.action.openNotes(
              Uri.parse(
                'https://github.com/ocfproject-org/ocf-app/releases/tag/v${offer!.version}',
              ),
            ),
            child: Text(copy.winUpdateOpenNotes),
          ),
        if (phase == _UpdatePhase.offer)
          TextButton(onPressed: () => widget.action.openNotes(Uri.https('github.com', '/ocfproject-org/ocf-app/releases')),
            child: Text(copy.directUpdateReleaseHistory)),
        if (phase == _UpdatePhase.failure)
          TextButton(
            onPressed: widget.action.openReleasePage,
            child: const Text('GitHub'),
          ),
        TextButton(
          onPressed: _copying ? null : () => Navigator.of(context).pop(),
          // Dismissing this dialog cannot cancel a live OS request.
          child: Text(phase == _UpdatePhase.opening ? copy.dismiss : copy.cancel),
        ),
        if (phase == _UpdatePhase.offer)
          FilledButton(
            onPressed: _download,
            child: Text(copy.winUpdateDownload),
          ),
        if (phase == _UpdatePhase.verified)
          TextButton(
            onPressed: _copying ? null : _copyInstallerPath,
            child: Text(copy.winUpdateCopyInstaller),
          ),
        if (phase == _UpdatePhase.verified && !_manualOnly)
          FilledButton(
            onPressed: _copying ? null : _open,
            child: Text(copy.winUpdateOpen),
          ),
      ],
    );
  }
}
