// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'desktop_update_notice.dart';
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

Future<bool> _openInstaller(StagedLinuxDeb staged) =>
    staged.requestSystemInstaller();

class LinuxUpdateSettings extends StatefulWidget {
  const LinuxUpdateSettings({
    super.key,
    this.probe = _probe,
    this.check = _checkGitHub,
    this.stage = _stageDeb,
    this.openInstaller = _openInstaller,
  });

  final ProbeLinuxUpdate probe;
  final Future<DesktopUpdateNotice?> Function() check;
  final Future<StagedLinuxDeb> Function(DesktopUpdateNotice notice) stage;
  final Future<bool> Function(StagedLinuxDeb staged) openInstaller;

  @override
  State<LinuxUpdateSettings> createState() => _LinuxUpdateSettingsState();
}

class _LinuxUpdateSettingsState extends State<LinuxUpdateSettings> {
  late final _installed = widget.probe();
  bool _busy = false;
  String Function(BuildContext)? _status;
  DesktopUpdateNotice? _notice;
  StagedLinuxDeb? _staged;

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
      if (!mounted) {
        await staged.discard();
        return;
      }
      setState(() => _staged = staged);
      final opened = await widget.openInstaller(staged);
      if (mounted) {
        setState(
          () => _status = (context) => opened
              ? ocfStrings(context).linuxUpdateSent
              : ocfStrings(context).linuxUpdateFallback,
        );
      }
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

  Future<void> _showNotes(DesktopUpdateNotice notice) => showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(ocfStrings(dialog).linuxUpdateNotesTitle(notice.tag)),
      content: SingleChildScrollView(child: SelectableText(notice.exactNotes)),
      actions: [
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
            SelectableText(staged.file.path),
            TextButton(
              onPressed: () =>
                  Clipboard.setData(ClipboardData(text: staged.file.path)),
              child: Text(copy.linuxUpdateCopy),
            ),
            Text(copy.linuxUpdateUseFile),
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
