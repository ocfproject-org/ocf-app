// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'android_update_inventory.dart';
import 'android_update_transport.dart';
import 'direct_release_selection.dart';
import 'update_notes_view.dart';
import 'direct_update_preferences.dart';
import 'l10n/strings.dart';
import 'listening_help.dart';
import 'local_preview_installer.dart';

/// The injected check provides a candidate and the verified source changelog.
/// This component does not schedule checks, send notifications, or install.
class DirectUpdateSettings extends StatefulWidget {
  const DirectUpdateSettings({
    super.key,
    required this.installed,
    this.installedVersion,
    required this.preferences,
    required this.check,
    this.openLink,
    this.showAutomaticControls = true,
    this.availableOffer,
    this.sharedCheckBusy = false,
    this.install,
    this.openSourceSettings,
    this.isSourceReady,
    this.save,
    this.openDownloads,
  });

  final InstalledDirectChannel installed;
  final String? installedVersion;
  final DirectUpdatePreferenceStore preferences;
  final Future<DirectUpdateOffer?> Function() check;
  final Future<bool> Function(Uri)? openLink;
  final bool showAutomaticControls;
  final DirectUpdateOffer? availableOffer;
  final bool sharedCheckBusy;
  final RequestPreviewInstall? install;
  final Future<bool> Function()? openSourceSettings;
  final Future<bool> Function()? isSourceReady;
  final RequestPreviewInstall? save;
  final Future<bool> Function()? openDownloads;

  @override
  State<DirectUpdateSettings> createState() => _DirectUpdateSettingsState();
}

class _DirectUpdateSettingsState extends State<DirectUpdateSettings> {
  DirectUpdatePreferences? _prefs;
  DirectUpdateOffer? _offer;
  bool _loading = false;
  bool _saving = false;
  bool _checking = false;
  bool _checked = false;
  bool _preferencesFailed = false;
  DirectUpdateCheckProblem? _checkFailure;
  bool _linkFailed = false;

  @override
  void initState() {
    super.initState();
    if (widget.showAutomaticControls &&
        supportsAndroidPreviewUpdates(widget.installed)) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _preferencesFailed = false;
    });
    try {
      final prefs = await widget.preferences.load();
      if (mounted) setState(() => _prefs = prefs);
    } on Exception {
      if (mounted) setState(() => _preferencesFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _set(DirectUpdatePreference key, bool value) async {
    if (_saving || _prefs == null) return;
    setState(() {
      _saving = true;
      _preferencesFailed = false;
    });
    try {
      await widget.preferences.set(key, value);
      final prefs = await widget.preferences.load();
      if (mounted) setState(() => _prefs = prefs);
    } on Exception {
      if (mounted) setState(() => _preferencesFailed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _check() async {
    if (_checking || !supportsAndroidPreviewUpdates(widget.installed)) return;
    setState(() {
      _checking = true;
      _checkFailure = null;
      _linkFailed = false;
      _offer = null;
    });
    try {
      final offer = await widget.check();
      if (!mounted) return;
      final asset = offer?.asset;
      final valid =
          asset != null &&
          newerDirectRelease(widget.installed, [asset]) != null;
      setState(() {
        _offer = valid ? offer : null;
        _checked = true;
      });
      if (valid) _showOffer();
    } on DirectUpdateCheckException catch (error) {
      if (mounted) setState(() => _checkFailure = error.problem);
    } on Exception {
      if (mounted)
        setState(() => _checkFailure = DirectUpdateCheckProblem.unavailable);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _showOffer() async {
    final offer = widget.availableOffer ?? _offer;
    if (offer == null) return;
    final opened = await showDirectUpdateOffer(
      context,
      offer,
      widget.openLink,
      installedVersion: widget.installedVersion,
      install: widget.install,
      openSourceSettings: widget.openSourceSettings,
      isSourceReady: widget.isSourceReady,
      save: widget.save,
      openDownloads: widget.openDownloads,
    );
    if (mounted) setState(() => _linkFailed = !opened);
  }

  @override
  Widget build(BuildContext context) {
    if (!supportsAndroidPreviewUpdates(widget.installed)) {
      return const SizedBox.shrink();
    }
    final copy = ocfStrings(context);
    final prefs = _prefs;
    final offer = widget.availableOffer ?? _offer;
    final failure = switch (_checkFailure) {
      DirectUpdateCheckProblem.offline => copy.directUpdateOffline,
      DirectUpdateCheckProblem.rateLimited => copy.directUpdateRateLimited,
      DirectUpdateCheckProblem.unavailable => copy.directUpdateCheckFailed,
      DirectUpdateCheckProblem.cancelled => null,
      null when _linkFailed => copy.directUpdateLinkFailed,
      null when _checked && offer == null => copy.directUpdateCurrent,
      _ => null,
    };
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            title: Semantics(header: true, child: Text(copy.directUpdateTitle)),
            trailing: const AppHelpButton(AppHelpTopic.previewUpdates),
          ),
          if (_loading) const LinearProgressIndicator(),
          if (prefs != null) ...[
            SwitchListTile(
              title: Text(copy.directUpdateAutomatic),
              value: prefs.automaticallyCheck,
              onChanged: _saving
                  ? null
                  : (value) =>
                        _set(DirectUpdatePreference.automaticallyCheck, value),
            ),
            SwitchListTile(
              title: Text(copy.directUpdateNotifications),
              value: prefs.showNotifications,
              onChanged: _saving
                  ? null
                  : (value) =>
                        _set(DirectUpdatePreference.showNotifications, value),
            ),
          ],
          if (_preferencesFailed)
            ListTile(
              title: Text(copy.directUpdatePreferencesFailed),
              trailing: TextButton(
                onPressed: _loading || _saving ? null : _load,
                child: Text(copy.directUpdateRetry),
              ),
            ),
          ListTile(
            title: Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton(
                onPressed: _checking || widget.sharedCheckBusy ? null : _check,
                child: Text(
                  _checking
                      ? copy.directUpdateChecking
                      : copy.directUpdateCheck,
                ),
              ),
            ),
            subtitle: failure == null
                ? null
                : Semantics(liveRegion: true, child: Text(failure)),
          ),
          if (offer != null)
            ListTile(
              title: Text(
                copy.directUpdateAvailable(offer.asset.tag.substring(1)),
              ),
              onTap: _showOffer,
            ),
        ],
      ),
    );
  }
}

/// Present only the exact target version. Download and OS handoff are offered
/// only by an installed, opted-in GitHub Preview and are never automatic.
typedef RequestPreviewInstall = Future<PreviewInstallOutcome> Function(
  DirectReleaseAsset asset, {
  Future<void>? cancel,
  void Function(int received, int total)? onProgress,
});

Future<bool> showDirectUpdateOffer(
  BuildContext context,
  DirectUpdateOffer offer,
  Future<bool> Function(Uri)? openLink, {
  String? installedVersion,
  RequestPreviewInstall? install,
  Future<bool> Function()? openSourceSettings,
  Future<bool> Function()? isSourceReady,
  RequestPreviewInstall? save,
  Future<bool> Function()? openDownloads,
}) async {
  final target = await showDialog<Uri>(
    context: context,
    barrierDismissible: install == null,
    // Directional navigation must stay inside the current update dialog.
    requestFocus: MediaQuery.navigationModeOf(context) == NavigationMode.directional
        ? true : null,
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
    builder: (context) => _DirectUpdateOfferDialog(
      offer: offer,
      installedVersion: installedVersion,
      canOpenLink: openLink != null,
      install: install,
      openSourceSettings: openSourceSettings,
      isSourceReady: isSourceReady,
      save: save,
      openDownloads: openDownloads,
    ),
  );
  if (target == null || !context.mounted) return true;
  try {
    return await openLink?.call(target) == true;
  } on Exception {
    return false;
  }
}

class _DirectUpdateOfferDialog extends StatefulWidget {
  const _DirectUpdateOfferDialog({
    required this.offer,
    this.installedVersion,
    required this.canOpenLink,
    this.install,
    this.openSourceSettings,
    this.isSourceReady,
    this.save,
    this.openDownloads,
  });

  final DirectUpdateOffer offer;
  final String? installedVersion;
  final bool canOpenLink;
  final RequestPreviewInstall? install;
  final Future<bool> Function()? openSourceSettings;
  final Future<bool> Function()? isSourceReady;
  final RequestPreviewInstall? save;
  final Future<bool> Function()? openDownloads;

  @override
  State<_DirectUpdateOfferDialog> createState() =>
      _DirectUpdateOfferDialogState();
}

class _DirectUpdateOfferDialogState extends State<_DirectUpdateOfferDialog>
    with WidgetsBindingObserver {
  Completer<void>? _cancel;
  PreviewInstallOutcome? _outcome;
  int _received = 0;
  int _total = 0;
  bool _cancelling = false;
  bool _settingsPending = false;
  bool _settingsLeftForeground = false;
  bool _checkingSource = false;
  bool _settingsFailed = false;
  bool _sourceReady = false;
  bool _sourceDenied = false;
  final _primaryActionFocus = FocusNode(debugLabel: 'Update dialog primary action');
  bool _initialPrimaryFocusRequested = false;

  void _focusPrimaryOnTelevision() {
    if (_initialPrimaryFocusRequested ||
        MediaQuery.navigationModeOf(context) != NavigationMode.directional) return;
    _initialPrimaryFocusRequested = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true ||
          !_primaryActionFocus.canRequestFocus || _primaryActionFocus.context == null) return;
      _primaryActionFocus.requestFocus();
      unawaited(Scrollable.ensureVisible(_primaryActionFocus.context!,
        duration: Duration.zero, alignment: .5));
    });
  }

  bool get _hasPermissionAction =>
      widget.install != null &&
      widget.openSourceSettings != null &&
      widget.isSourceReady != null;
  bool _downloadsFailed = false;

  @override
  void initState() {
    super.initState();
    if (widget.install != null) WidgetsBinding.instance.addObserver(this);
    // Read-only preflight: never open Android Settings or download on entry.
    if (_hasPermissionAction) {
      unawaited(_refreshSourcePermission(initial: true));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _signalCancel();
    _primaryActionFocus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _cancelDownload();
    }
    if (_settingsPending &&
        (state == AppLifecycleState.inactive ||
            state == AppLifecycleState.paused)) {
      _settingsLeftForeground = true;
    }
    if (_settingsPending &&
        _settingsLeftForeground &&
        state == AppLifecycleState.resumed) {
      unawaited(_refreshSourcePermission());
    }
  }

  Future<void> _openSourceSettings() async {
    final open = widget.openSourceSettings;
    if (open == null || _settingsPending || _checkingSource || _cancel != null) {
      return;
    }
    setState(() {
      _settingsPending = true;
      _settingsLeftForeground = false;
      _settingsFailed = false;
    });
    var opened = false;
    try {
      opened = await open();
    } on Exception {
      // Keep the existing GitHub fallback if Android cannot open Settings.
    }
    if (!mounted || opened || !_settingsPending) return;
    // An OEM can fail to open the screen, or permission may already have
    // changed. Re-read rather than leaving a stale denial or a stuck dialog.
    await _refreshSourcePermission(settingsLaunchFailed: true);
  }

  Future<void> _refreshSourcePermission({
    bool initial = false,
    bool settingsLaunchFailed = false,
  }) async {
    if (!_hasPermissionAction || _checkingSource || _cancel != null) return;
    setState(() {
      _settingsPending = false;
      _settingsLeftForeground = false;
      _checkingSource = true;
      _initialPrimaryFocusRequested = false;
    });
    var ready = false;
    try {
      ready = await widget.isSourceReady?.call() == true;
    } on Exception {
      // Leave a safe explicit retry and release/download fallback available.
    }
    if (!mounted) return;
    setState(() {
      _checkingSource = false;
      _sourceDenied = !ready;
      _sourceReady = ready && !initial;
      _settingsFailed = settingsLaunchFailed && !ready;
      if (ready && _outcome == PreviewInstallOutcome.sourceNotAllowed) {
        _outcome = null;
      }
    });
  }

  void _signalCancel() {
    final cancel = _cancel;
    if (cancel != null && !cancel.isCompleted) cancel.complete();
  }

  void _cancelDownload() {
    if (_cancel == null || _cancelling) return;
    _signalCancel();
    if (mounted) setState(() => _cancelling = true);
  }

  Future<void> _download({bool manual = false}) async {
    final install = manual ? widget.save : widget.install;
    if (install == null || _cancel != null || _settingsPending || _checkingSource) {
      return;
    }
    final cancel = Completer<void>();
    setState(() {
      _cancel = cancel;
      _outcome = null;
      _received = 0;
      _total = widget.offer.asset.bytes;
      _cancelling = false;
      _sourceReady = false;
      _settingsFailed = false;
      _downloadsFailed = false;
    });
    PreviewInstallOutcome result;
    try {
      result = await install(
        widget.offer.asset,
        cancel: cancel.future,
        onProgress: (received, total) {
          if (!mounted || cancel.isCompleted || _cancel != cancel) return;
          setState(() {
            _received = received;
            _total = total;
          });
        },
      );
    } on Exception {
      result = PreviewInstallOutcome.unavailable;
    }
    if (!mounted) return;
    setState(() {
      _cancel = null;
      _outcome = result;
      if (result == PreviewInstallOutcome.sourceNotAllowed) {
        _sourceDenied = true;
      }
    });
  }

  Future<void> _openDownloads() async {
    var opened = false;
    try {
      opened = await widget.openDownloads?.call() == true;
    } on Exception {
      // Leave the manual Files instruction visible.
    }
    if (mounted && !opened) setState(() => _downloadsFailed = true);
  }

  String _sizeText(double amount) => NumberFormat(
    '0.##',
    Localizations.localeOf(context).toLanguageTag(),
  ).format(amount);

  @override
  Widget build(BuildContext context) {
    final asset = widget.offer.asset;
    final copy = ocfStrings(context);
    final version = asset.tag.substring(1);
    final size = asset.bytes >= 1024 * 1024
        ? copy.directUpdateMiB(_sizeText(asset.bytes / (1024 * 1024)))
        : copy.directUpdateKiB(_sizeText(asset.bytes / 1024));
    final changelog = widget.offer.changelog;
    final busy = _cancel != null;
    final settingsBusy = _settingsPending || _checkingSource;
    final permissionRequired = _hasPermissionAction && _sourceDenied;
    // While permission preflight is pending only safe secondary actions are
    // available. Once the actual primary action is enabled, focus it on TV
    // without activating anything or stealing subsequent remote selections.
    if (!busy && !settingsBusy && widget.install != null) _focusPrimaryOnTelevision();
    final permissionDenied = copy.directInstallNotAllowed;
    final fraction = _total <= 0 ? null : (_received / _total).clamp(0.0, 1.0);
    final progress = _cancelling
        ? copy.directInstallCancelling
        : fraction == 1
        ? copy.directInstallVerifying
        : copy.directInstallDownloading(
            NumberFormat.percentPattern(
              Localizations.localeOf(context).toLanguageTag(),
            ).format(fraction ?? 0),
          );
    final status = switch (_outcome) {
      PreviewInstallOutcome.handedOff => copy.directInstallConfirmAndroid,
      PreviewInstallOutcome.savedForManualInstall => copy.directInstallSavedDownloads,
      PreviewInstallOutcome.unavailable => copy.directInstallFailed,
      PreviewInstallOutcome.sourceNotAllowed => permissionRequired ? null : permissionDenied,
      PreviewInstallOutcome.invalidPackage => copy.directInstallInvalid,
      PreviewInstallOutcome.cancelled => copy.directInstallCancelled,
      null => _sourceReady ? copy.directInstallSourceReady : null,
    };
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        scrollable: true,
        title: Text(copy.directUpdateAvailable(version)),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(copy.directUpdateSize(size)),
            if (!busy && _checkingSource) ...[
              const SizedBox(height: 12),
              Semantics(liveRegion: true, child: Text(copy.directInstallCheckingPermission)),
            ],
            if (!busy && permissionRequired) ...[
              const SizedBox(height: 12),
              Semantics(liveRegion: true, child: Text(permissionDenied)),
              const SizedBox(height: 8),
              Text(copy.directInstallPermissionHint),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  focusNode: _primaryActionFocus,
                  onPressed: settingsBusy ? null : _openSourceSettings,
                  child: Text(copy.directInstallOpenSettings),
                ),
              ),
              TextButton(
                // Some multi-window/OEM Settings launches do not generate a
                // complete pause/resume pair. The user can explicitly recheck.
                onPressed: _checkingSource ? null : () => _refreshSourcePermission(),
                child: Text(copy.directInstallCheckPermission),
              ),
              if (widget.save != null && _outcome != PreviewInstallOutcome.savedForManualInstall)
                OutlinedButton(
                  onPressed: settingsBusy ? null : () => _download(manual: true),
                  child: Text(copy.directInstallSaveDownloads),
                ),
            ],
            const SizedBox(height: 12),
            UpdateNotesView(targetTag: asset.tag,
                installedVersion: widget.installedVersion, changelog: changelog),
            if (busy) ...[
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: fraction == 1 || _cancelling ? null : fraction,
                semanticsLabel: progress,
              ),
              Text(progress),
            ],
            if (status != null) ...[
              const SizedBox(height: 12),
              Semantics(liveRegion: true, child: Text(status)),
            ],
            if (_downloadsFailed)
              Semantics(liveRegion: true, child: Text(copy.directInstallDownloadsFailed)),
            if (_settingsFailed)
              Semantics(
                liveRegion: true,
                child: Text(copy.directInstallSettingsFailed),
              ),
          ],
        ),
        actions: [
          if (busy)
            TextButton(
              onPressed: _cancelling ? null : _cancelDownload,
              child: Text(copy.directInstallCancel),
            )
          else ...[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(copy.directUpdateClose),
            ),
            if (widget.canOpenLink) ...[
              TextButton(
                onPressed: () => Navigator.of(context).pop(
                  Uri.https('github.com', '/ocfproject-org/ocf-app/releases'),
                ),
                child: Text(copy.directUpdateReleaseHistory),
              ),
              TextButton(
                onPressed: () =>
                    Navigator.of(context).pop(directReleasePage(asset)),
                child: Text(copy.directUpdateRelease),
              ),
            ],
            if (!permissionRequired && widget.save != null && (_outcome == PreviewInstallOutcome.sourceNotAllowed ||
                _settingsFailed || _outcome == PreviewInstallOutcome.unavailable))
              TextButton(
                onPressed: settingsBusy ? null : () => _download(manual: true),
                child: Text(copy.directInstallSaveDownloads),
              ),
            if (_outcome == PreviewInstallOutcome.savedForManualInstall && widget.openDownloads != null)
              TextButton(onPressed: _openDownloads, child: Text(copy.directInstallOpenDownloads)),
            if (widget.install != null && !permissionRequired)
              FilledButton(
                focusNode: _primaryActionFocus,
                onPressed: settingsBusy ? null : () => _download(),
                child: Text(copy.directInstallStart),
              ),
          ],
        ],
      ),
    );
  }
}
