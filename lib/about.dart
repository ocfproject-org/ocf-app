// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/strings.dart';
import 'linux_update_settings.dart';
import 'app_changelog_page.dart';
import 'app_identity.dart';
import 'apple_legal_pages.dart';
import 'diagnostics.dart';
import 'diagnostics_page.dart';
import 'direct_update_settings.dart';
import 'privacy_policy_page.dart';
import 'project_links.dart';
import 'windows_setup_update_action.dart';

class AppBuildInfo {
  const AppBuildInfo({this.version, this.number, this.dateUtc});
  final String? version;
  final String? number;
  final String? dateUtc;
  static const _channel = MethodChannel('org.ocfproject.ocf.preview/files');

  static Future<AppBuildInfo> load() async {
    if (Platform.isAndroid) {
      try {
        final data = await _channel.invokeMapMethod<String, String>(
          'appBuildInfo',
        );
        if (data != null) {
          return AppBuildInfo(
            version: data['version'],
            number: data['number'],
            dateUtc: data['dateUtc'],
          );
        }
      } on PlatformException {
        // An unavailable build bridge must not break Settings.
      } on MissingPluginException {
        // A differently packaged client might not provide this bridge.
      }
    }
    String? nonempty(String value) => value.isEmpty ? null : value;
    return AppBuildInfo(
      version: nonempty(const String.fromEnvironment('OCF_APP_VERSION')),
      number: nonempty(const String.fromEnvironment('OCF_APP_BUILD')),
      dateUtc: nonempty(const String.fromEnvironment('OCF_APP_BUILD_DATE_UTC')),
    );
  }

  String get copyText =>
      '$ocfAppName\nVersion: ${version ?? 'Not recorded'}\n'
      'Build number: ${number ?? 'Not recorded'}\n'
      'Build date (UTC): ${dateUtc ?? 'Not recorded'}';
}

class AppBuildInfoCard extends StatefulWidget {
  const AppBuildInfoCard({
    super.key,
    this.load = AppBuildInfo.load,
    this.diagnostics,
    this.directUpdates,
  });
  final Future<AppBuildInfo> Function() load;
  final DiagnosticsLog? diagnostics;
  final DirectUpdateSettings? directUpdates;

  @override
  State<AppBuildInfoCard> createState() => _AppBuildInfoCardState();
}

class _AppBuildInfoCardState extends State<AppBuildInfoCard> {
  late final _info = widget.load();

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: FutureBuilder<AppBuildInfo>(
        future: _info,
        builder: (context, snapshot) {
          final copy = ocfStrings(context);
          final info = snapshot.data ?? const AppBuildInfo();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  copy.settingsCopyAbout,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 6),
              if (snapshot.connectionState != ConnectionState.done)
                Text(copy.settingsCopyBuildReading)
              else ...[
                Text(
                  copy.settingsCopyBuildVersion(
                    info.version ?? copy.settingsCopyBuildMissing,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          AppChangelogPage(installedVersion: info.version),
                    ),
                  ),
                  icon: const Icon(Icons.history),
                  label: Text(copy.settingsCopyChangelog),
                ),
                if (widget.directUpdates case final updates?)
                  updates,
                if (info.version case final version?)
                  WindowsSetupUpdateAction(version: version),
                Text(
                  copy.settingsCopyBuildNumber(
                    info.number ?? copy.settingsCopyBuildMissing,
                  ),
                ),
                Text(
                  copy.settingsCopyBuildDate(
                    info.dateUtc ?? copy.settingsCopyBuildMissing,
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final localized = switch (copy.localeName.replaceAll('_', '-')) {
                      'es' || 'pt-BR' || 'fr' || 'zh-Hans' => true,
                      _ => false,
                    };
                    await Clipboard.setData(ClipboardData(
                      text: localized
                          ? [
                              ocfAppName,
                              copy.settingsCopyBuildVersion(
                                info.version ?? copy.settingsCopyBuildMissing,
                              ),
                              copy.settingsCopyBuildNumber(
                                info.number ?? copy.settingsCopyBuildMissing,
                              ),
                              copy.settingsCopyBuildDate(
                                info.dateUtc ?? copy.settingsCopyBuildMissing,
                              ),
                            ].join('\n')
                          : info.copyText,
                    ));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(copy.settingsCopyBuildCopied)),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_outlined),
                  label: Text(copy.settingsCopyBuildCopy),
                ),
              ],
              const LinuxUpdateSettings(),
              TextButton.icon(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => DiagnosticsPage(
                      log: widget.diagnostics ?? diagnosticsLog,
                      version: info.version,
                      buildNumber: info.number,
                    ),
                  ),
                ),
                icon: const Icon(Icons.bug_report_outlined),
                label: Text(copy.diagTitle),
              ),
              TextButton.icon(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => usesAppleLegalPages(defaultTargetPlatform)
                        ? const AppleLegalPage()
                        : const PrivacyPolicyPage(),
                  ),
                ),
                icon: const Icon(Icons.privacy_tip_outlined),
                label: Text(
                  usesAppleLegalPages(defaultTargetPlatform)
                      ? applePrivacyTitle(copy.localeName)
                      : copy.settingsCopyAndroidPrivacy,
                ),
              ),
              if (usesAppleLegalPages(defaultTargetPlatform))
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => const AppleLegalPage(support: true),
                    ),
                  ),
                  icon: const Icon(Icons.help_outline),
                  label: Text(appleSupportTitle(copy.localeName)),
                ),
              TextButton.icon(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProjectLinksPage(),
                  ),
                ),
                icon: const Icon(Icons.code),
                label: Text(copy.settingsCopySource),
              ),
              TextButton.icon(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProjectLinksPage(communityOnly: true),
                  ),
                ),
                icon: const Icon(Icons.forum_outlined),
                label: Text(copy.settingsCopyDiscord),
              ),
            ],
          );
        },
      ),
    ),
  );
}
