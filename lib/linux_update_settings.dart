// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'desktop_update_notice.dart';
import 'update_notes_view.dart';
import 'desktop_update_transport.dart';
import 'installed_desktop_preview.dart';
import 'linux_deb_update.dart';
import 'l10n/strings.dart';

Future<InstalledDesktopPreview?> _probe() =>
    readInstalledDesktopPreview(optedIn: true);

Future<DesktopUpdateNotice?> _checkGitHub() =>
    const DesktopPreviewNoticeChecker().checkNow(optedIn: true);

Future<StagedLinuxDeb> _stageDeb(DesktopUpdateNotice notice) =>
    stageConfirmedLinuxDeb(notice, confirmed: true, probe: _probe);

Future<StagedLinuxDeb?> _recoverDeb() => recoverLinuxDebStaging(probe: _probe);

Future<StagedLinuxDeb?> _reverifyDeb() =>
    recoverLinuxDebStaging(probe: _probe, reverifyPublisher: true);

Future<bool> _openInstaller(StagedLinuxDeb staged) =>
    staged.requestSystemInstaller();

class LinuxUpdateSettings extends StatefulWidget {
  const LinuxUpdateSettings({
    super.key,
    this.probe = _probe,
    this.check = _checkGitHub,
    this.stage = _stageDeb,
    this.recover = _recoverDeb,
    this.reverify = _reverifyDeb,
    this.openInstaller = _openInstaller,
  });

  final ProbeLinuxUpdate probe;
  final Future<DesktopUpdateNotice?> Function() check;
  final Future<StagedLinuxDeb> Function(DesktopUpdateNotice notice) stage;
  final Future<StagedLinuxDeb?> Function() recover;
  final Future<StagedLinuxDeb?> Function() reverify;
  final Future<bool> Function(StagedLinuxDeb staged) openInstaller;

  @override
  State<LinuxUpdateSettings> createState() => _LinuxUpdateSettingsState();
}

class _LinuxUpdateSettingsState extends State<LinuxUpdateSettings> {
  late final _installed = _load();
  bool _busy = false;
  bool _stagedNeedsVerification = false;
  String Function(BuildContext)? _status;
  DesktopUpdateNotice? _notice;
  StagedLinuxDeb? _staged;

  Future<InstalledDesktopPreview?> _load() async {
    final installed = await widget.probe();
    if (installed?.packaging == DesktopPackaging.githubLinuxDeb) {
      final staged = await widget.recover();
      if (mounted) {
        _staged = staged;
        _stagedNeedsVerification = staged != null;
      }
    }
    return installed;
  }

  Future<void> _check() async {
    setState(() {
      _busy = true;
      _status = null;
      _notice = null;
    });
    try {
      final notice = await widget.check();
      if (mounted) {
        setState(() {
          _notice = notice;
          if (notice == null)
            _status = (context) => ocfStrings(context).linuxUpdateNone;
        });
      }
    } on DesktopNoticeCheckException {
      if (mounted)
        setState(
          () =>
              _status = (context) => ocfStrings(context).linuxUpdateUnavailable,
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _download(DesktopUpdateNotice notice) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(ocfStrings(dialog).linuxUpdatePrompt(notice.tag)),
        content: Text(
          ocfStrings(dialog).linuxUpdateExplain(notice.packageBytes.toString()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(ocfStrings(dialog).linuxUpdateCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(ocfStrings(dialog).linuxUpdateDownload),
          ),
        ],
      ),
    );
    if (!mounted || yes != true) return;
    setState(() => _busy = true);
    try {
      final staged = await widget.stage(notice);
      if (!mounted) return;
      setState(() => _staged = staged);
      await _requestInstaller(staged);
    } on LinuxDebStagingProblem {
      if (mounted)
        setState(
          () => _status = (context) => ocfStrings(context).linuxUpdateHeld,
        );
    } on Exception {
      if (mounted)
        setState(
          () => _status = (context) => ocfStrings(context).linuxUpdateFailed,
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestInstaller(StagedLinuxDeb staged) async {
    final opened = await widget.openInstaller(staged);
    if (mounted) {
      setState(
        () => _status = (context) => opened
            ? ocfStrings(context).linuxUpdateSent
            : ocfStrings(context).linuxUpdateFallback,
      );
    }
  }

  Future<void> _reopen(StagedLinuxDeb previouslyStaged) async {
    setState(() {
      _busy = true;
      _stagedNeedsVerification = true;
    });
    try {
      final verified = await widget.reverify();
      if (!mounted) return;
      if (verified == null ||
          !verified.canReopen ||
          verified.file.path != previouslyStaged.file.path) {
        setState(
          () =>
              _status = (context) =>
                  ocfStrings(context).linuxUpdateReopenFailed,
        );
        return;
      }
      setState(() {
        _staged = verified;
        _stagedNeedsVerification = false;
      });
      await _requestInstaller(verified);
    } on Exception {
      if (mounted) {
        setState(
          () =>
              _status = (context) =>
                  ocfStrings(context).linuxUpdateReopenFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showNotes(DesktopUpdateNotice notice) => showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(ocfStrings(dialog).linuxUpdateNotesTitle(notice.tag)),
      content: SingleChildScrollView(child: UpdateNotesView(
        targetTag: notice.tag, installedVersion: notice.installedVersion,
        changelog: notice.changelog, fallbackTargetNotes: notice.exactNotes)),

      actions: [
        TextButton(
          onPressed: () => launchUrl(Uri.https('github.com', '/ocfproject-org/ocf-app/releases'),
            mode: LaunchMode.externalApplication),
          child: Text(ocfStrings(dialog).directUpdateReleaseHistory),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: Text(ocfStrings(dialog).linuxUpdateClose),
        ),
      ],
    ),
  );

  Future<void> _remove(StagedLinuxDeb staged) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(ocfStrings(dialog).linuxUpdateRemove),
        content: Text(ocfStrings(dialog).linuxUpdateCleanup),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(ocfStrings(dialog).linuxUpdateCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(ocfStrings(dialog).linuxUpdateRemove),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      await staged.discard();
      if (mounted)
        setState(() {
          _staged = null;
          _stagedNeedsVerification = false;
          _status = null;
        });
    } on Exception {
      if (mounted)
        setState(
          () =>
              _status = (context) =>
                  ocfStrings(context).linuxUpdateRemoveFailure,
        );
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<InstalledDesktopPreview?>(
    future: _installed,
    builder: (context, state) {
      if (state.data?.packaging != DesktopPackaging.githubLinuxDeb)
        return const SizedBox.shrink();
      final notice = _notice;
      final staged = _staged;
      final copy = ocfStrings(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextButton(
            onPressed: _busy || staged != null ? null : _check,
            child: Text(copy.linuxUpdateCheck),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_status != null)
            Semantics(liveRegion: true, child: Text(_status!(context))),
          if (notice != null) ...[
            Text(
              copy.linuxUpdateVersion(
                notice.tag,
                notice.packageBytes.toString(),
              ),
            ),
            TextButton(
              onPressed: () => _showNotes(notice),
              child: Text(copy.linuxUpdateNotes),
            ),
            TextButton(
              onPressed: _busy || staged != null
                  ? null
                  : () => _download(notice),
              child: Text(copy.linuxUpdateInstall),
            ),
            TextButton(
              onPressed: () => launchUrl(
                notice.releasePage,
                mode: LaunchMode.externalApplication,
              ),
              child: Text(copy.linuxUpdateGitHub),
            ),
          ],
          if (staged != null) ...[
            if (staged.canReopen) ...[
              if (!_stagedNeedsVerification) SelectableText(staged.file.path),
              TextButton(
                onPressed: _busy ? null : () => _reopen(staged),
                child: Text(copy.linuxUpdateReopen),
              ),
              if (!_stagedNeedsVerification) ...[
                TextButton(
                  onPressed: () =>
                      Clipboard.setData(ClipboardData(text: staged.file.path)),
                  child: Text(copy.linuxUpdateCopy),
                ),
                Text(copy.linuxUpdateUseFile),
              ],
              if (notice == null)
                TextButton(
                  onPressed: () => launchUrl(
                    staged.releasePage,
                    mode: LaunchMode.externalApplication,
                  ),
                  child: Text(copy.linuxUpdateGitHub),
                ),
            ],
            TextButton(
              onPressed: _busy ? null : () => _remove(staged),
              child: Text(copy.linuxUpdateRemove),
            ),
          ],
        ],
      );
    },
  );
}
