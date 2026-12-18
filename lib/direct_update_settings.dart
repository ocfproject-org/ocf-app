// SPDX-License-Identifier: Apache-2.0
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'android_update_inventory.dart';
import 'android_update_transport.dart';
import 'direct_release_selection.dart';
import 'direct_update_notes.dart';
import 'direct_update_preferences.dart';
import 'l10n/strings.dart';

/// The injected check provides a candidate and the verified source changelog.
/// This component does not schedule checks, send notifications, or install.
class DirectUpdateSettings extends StatefulWidget {
  const DirectUpdateSettings({
    super.key,
    required this.installed,
    required this.preferences,
    required this.check,
    this.openLink,
    this.showAutomaticControls = true,
  });

  final InstalledDirectChannel installed;
  final DirectUpdatePreferenceStore preferences;
  final Future<DirectUpdateOffer?> Function() check;
  final Future<bool> Function(Uri)? openLink;
  final bool showAutomaticControls;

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
    final offer = _offer;
    if (offer == null) return;
    final asset = offer.asset;
    final copy = ocfStrings(context);
    final version = asset.tag.substring(1);
    final size = asset.bytes >= 1024 * 1024
        ? copy.directUpdateMiB(_size(asset.bytes / (1024 * 1024)))
        : copy.directUpdateKiB(_size(asset.bytes / 1024));
    final changelog = offer.changelog;
    final notes = changelog == null
        ? null
        : exactDirectUpdateNotes(asset.tag, changelog);
    final target = await showDialog<Uri>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(copy.directUpdateAvailable(version)),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(copy.directUpdateSize(size)),
            const SizedBox(height: 12),
            Text(notes ?? copy.directUpdateNotesMissing),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(copy.directUpdateClose),
          ),
          if (widget.openLink != null) ...[
            TextButton(
              onPressed: () => Navigator.of(context).pop(
                Uri.https(
                  'github.com',
                  '/ocfproject-org/ocf-app/blob/main/CHANGELOG.md',
                ),
              ),
              child: Text(copy.directUpdateFullNotes),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context).pop(directReleasePage(asset)),
              child: Text(copy.directUpdateRelease),
            ),
          ],
        ],
      ),
    );
    if (target == null || !mounted) return;
    try {
      if (await widget.openLink?.call(target) == true) return;
    } on Exception {
      // Restore the details affordance and show a localized failure below.
    }
    if (mounted) setState(() => _linkFailed = true);
  }

  String _size(double amount) => NumberFormat(
    '0.##',
    Localizations.localeOf(context).toLanguageTag(),
  ).format(amount);

  @override
  Widget build(BuildContext context) {
    if (!supportsAndroidPreviewUpdates(widget.installed)) {
      return const SizedBox.shrink();
    }
    final copy = ocfStrings(context);
    final prefs = _prefs;
    final offer = _offer;
    final failure = switch (_checkFailure) {
      DirectUpdateCheckProblem.offline => copy.directUpdateOffline,
      DirectUpdateCheckProblem.rateLimited => copy.directUpdateRateLimited,
      DirectUpdateCheckProblem.unavailable => copy.directUpdateCheckFailed,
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
                onPressed: _checking ? null : _check,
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
