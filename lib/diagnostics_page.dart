// SPDX-License-Identifier: Apache-2.0
import 'dart:ffi' show Abi;
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'tv_text_input.dart';
import 'package:url_launcher/url_launcher.dart';

import 'diagnostic_screenshot.dart';
import 'diagnostics.dart';
import 'l10n/app_localizations.dart';
import 'l10n/strings.dart';

Future<bool> _launchExternal(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

Future<void> _copyText(String text) =>
    Clipboard.setData(ClipboardData(text: text));

class DiagnosticsPage extends StatefulWidget {
  const DiagnosticsPage({
    super.key,
    required this.log,
    this.version,
    this.buildNumber,
    this.launch = _launchExternal,
    this.copy = _copyText,
    this.readDevice = _readDevice,
    this.readExitHistory,
    this.pickScreenshot,
    this.shareOnDevice,
  });

  final DiagnosticsLog log;
  final String? version;
  final String? buildNumber;
  final Future<bool> Function(Uri) launch;
  final Future<void> Function(String) copy;
  final Future<String?> Function() readDevice;
  final Future<List<Object?>?> Function()? readExitHistory;
  final Future<Uint8List?> Function()? pickScreenshot;
  final Future<bool> Function(String, Uint8List?)? shareOnDevice;

  @override
  State<DiagnosticsPage> createState() => _DiagnosticsPageState();
}

class _DiagnosticsPageState extends State<DiagnosticsPage> {
  late Future<DiagnosticSnapshot> _snapshot = widget.log.snapshot();
  bool _clearing = false;

  Future<void> _clear() async {
    final copy = ocfStrings(context);
    setState(() => _clearing = true);
    final cleared = await widget.log.clear();
    if (!mounted) return;
    setState(() {
      _clearing = false;
      _snapshot = widget.log.snapshot();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(cleared ? copy.diagCleared : copy.diagClearFailed),
      ),
    );
  }

  Future<void> _toggle(bool value) async {
    final copy = ocfStrings(context);
    setState(() => _clearing = true);
    final saved = await widget.log.setEnabled(value);
    if (!mounted) return;
    setState(() {
      _clearing = false;
      _snapshot = widget.log.snapshot();
    });
    if (!saved) ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(copy.diagConsentFailed)),
    );
  }

  void _review(List<DiagnosticEntry> entries) {
    final consent = widget.log.consentSession;
    if (consent == null) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (routeContext) => _ReviewReportPage(
          report: _makeReport(
            ocfStrings(routeContext),
            widget.version,
            widget.buildNumber,
            entries.take(8),
            widget.readExitHistory ??
                (Platform.isAndroid ? _readAndroidExitHistory : null),
          ).then((report) => widget.log.consentSession == consent
              ? report : ''),
          launch: widget.launch,
          copy: widget.copy,
          readDevice: widget.readDevice,
          shareOnDevice:
              widget.shareOnDevice ??
              (Platform.isAndroid ? _shareOnAndroid : null),
          pickScreenshot:
              widget.pickScreenshot ??
              (diagnosticScreenshotPickerAvailable
                  ? pickDiagnosticScreenshot
                  : null),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _build(ocfStrings(context));

  Widget _build(AppLocalizations copy) => Scaffold(
    appBar: AppBar(title: Text(copy.diagTitle)),
    body: SafeArea(
      child: FutureBuilder<DiagnosticSnapshot>(
        future: _snapshot,
        builder: (context, snapshot) {
          final data = snapshot.data;
          if (data == null) {
            return Center(
              child: CircularProgressIndicator(
                semanticsLabel: copy.diagReading,
              ),
            );
          }
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(copy.diagEnable),
                    value: widget.log.enabled,
                    onChanged: _clearing ? null : _toggle,
                  ),
                  Text(copy.diagIntro),
                  if (Platform.isAndroid || widget.readExitHistory != null)
                    Text(copy.diagAndroidExitInfo),
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton.tonal(
                        onPressed: _clearing || !widget.log.enabled
                            ? null
                            : () => _review(data.entries),
                        child: Text(copy.diagReview),
                      ),
                      TextButton(
                        onPressed: _clearing
                            ? null
                            : () => setState(
                                () => _snapshot = widget.log.snapshot(),
                              ),
                        child: Text(copy.diagRefresh),
                      ),
                      TextButton(
                        onPressed:
                            _clearing ? null : _clear,
                        child: Text(copy.diagClear),
                      ),
                    ],
                  ),
                  if (!data.diskAvailable) Text(copy.diagDiskUnavailable),
                  Semantics(
                    header: true,
                    child: Text(
                      copy.diagRecent,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  if (data.entries.isEmpty) Text(copy.diagEmpty),
                  for (final entry in data.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Text(entry.summary),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

const _deviceChannel = MethodChannel('org.ocfproject.ocf.preview/files');

Future<bool> _shareOnAndroid(String report, Uint8List? screenshot) async =>
    await _deviceChannel.invokeMethod<bool>('shareReviewedDiagnostics', {
      'report': report,
      if (screenshot != null) 'screenshotPng': screenshot,
    }) ??
    false;

Future<List<Object?>?> _readAndroidExitHistory() =>
    _deviceChannel.invokeListMethod<Object?>('diagnosticsExitHistory');

/// Fail closed on anything outside the fixed app-only process exit schema.
/// Report numeric relative age, not raw timestamps, traces or descriptions.
List<String> summarizeAndroidExitHistory(List<Object?> values) {
  const codes = {
    'managed-crash',
    'native-crash',
    'anr',
    'low-memory',
    'signaled',
    'initialization-failure',
    'resource-limit',
  };
  final summaries = <String>[];
  for (final value in values.take(16)) {
    if (value is! Map) continue;
    final code = value['code'];
    final age = value['ageMinutes'];
    final signal = value['signal'];
    if (code is! String ||
        !codes.contains(code) ||
        age is! int ||
        age < 0 ||
        age > 10080 ||
        (signal != null &&
            (signal is! int ||
                signal < 1 ||
                signal > 64 ||
                (code != 'native-crash' && code != 'signaled'))))
      continue;
    summaries.add(
      '$code; age-min=$age${signal == null ? '' : '; signal=$signal'}',
    );
    if (summaries.length == 3) break;
  }
  return summaries;
}

Future<List<String>?> _reviewedExitHistory(
  Future<List<Object?>?> Function() read,
) async {
  try {
    final values = await read().timeout(const Duration(seconds: 2));
    return values == null ? null : summarizeAndroidExitHistory(values);
  } catch (_) {
    return null;
  }
}

Future<String?> _readDevice() async {
  if (!Platform.isAndroid) return null;
  return _deviceChannel.invokeMethod<String>('diagnosticsDeviceModel');
}

Future<String> _osRelease(AppLocalizations copy) async {
  final raw = Platform.isAndroid
      ? await _deviceChannel
            .invokeMethod<String>('diagnosticsOsRelease')
            .catchError((Object _) => null)
      : Platform.operatingSystemVersion;
  if (raw == null) return copy.maintenanceDiagNotRecorded;
  final pattern = switch (Platform.operatingSystem) {
    'android' => RegExp(r'^(\d+(?:\.\d+){0,3})'),
    'ios' || 'macos' => RegExp(r'(?:^|Version )(\d+(?:\.\d+){0,3})'),
    'linux' => RegExp(r'^(?:Linux (?:version )?)?(\d+\.\d+(?:\.\d+){0,2})'),
    'windows' => RegExp(
      r'(?:\bBuild\s+|^)(\d+(?:\.\d+){0,3})',
      caseSensitive: false,
    ),
    _ => null,
  };
  return pattern?.firstMatch(raw)?.group(1) ?? copy.maintenanceDiagNotRecorded;
}

String _architecture(AppLocalizations copy) {
  final abi = Abi.current().toString().toLowerCase();
  if (abi.endsWith('arm64e')) return 'arm64e';
  if (abi.endsWith('arm64')) return 'arm64';
  if (abi.endsWith('x64')) return 'x64';
  if (abi.endsWith('ia32')) return 'x86';
  if (abi.endsWith('arm')) return 'arm';
  if (abi.endsWith('riscv64')) return 'riscv64';
  if (abi.endsWith('riscv32')) return 'riscv32';
  return copy.maintenanceDiagOther;
}

Future<String> _makeReport(
  AppLocalizations copy,
  String? version,
  String? buildNumber,
  Iterable<DiagnosticEntry> entries,
  Future<List<Object?>?> Function()? readExitHistory,
) async {
  String known(String? value, RegExp format) =>
      value != null && value.length <= 48 && format.hasMatch(value)
      ? value
      : copy.maintenanceDiagNotRecorded;

  final platform = switch (Platform.operatingSystem) {
    'android' => 'Android',
    'ios' => 'iOS',
    'linux' => 'Linux',
    'macos' => 'macOS',
    'windows' => 'Windows',
    _ => copy.maintenanceDiagOther,
  };
  final appVersion = known(
    version,
    RegExp(r'^\d+\.\d+\.\d+(?:-[A-Za-z0-9]+(?:\.[A-Za-z0-9]+)*)?(?:\+\d+)?$'),
  );
  final build = known(buildNumber, RegExp(r'^[0-9]{1,12}$'));
  final exits = readExitHistory == null
      ? null
      : await _reviewedExitHistory(readExitHistory);
  return [
    copy.maintenanceDiagWhatHappened,
    '',
    copy.maintenanceDiagWhatExpected,
    '',
    copy.maintenanceDiagSteps,
    '',
    copy.maintenanceDiagVersion(appVersion, build),
    copy.maintenanceDiagOS(platform, await _osRelease(copy)),
    copy.maintenanceDiagArch(_architecture(copy)),
    copy.maintenanceDiagRecent,
    if (entries.isEmpty) copy.maintenanceDiagNoEvents,
    for (final entry in entries) '- ${entry.summary}',
    if (readExitHistory != null) ...[
      '',
      copy.diagAndroidExitHeading,
      if (exits == null)
        copy.maintenanceDiagNotRecorded
      else if (exits.isEmpty)
        copy.diagAndroidExitNone
      else
        for (final exit in exits) '- $exit',
    ],
  ].join('\n');
}

class _ReviewReportPage extends StatefulWidget {
  const _ReviewReportPage({
    required this.report,
    required this.launch,
    required this.copy,
    required this.readDevice,
    required this.pickScreenshot,
    required this.shareOnDevice,
  });

  final Future<String> report;
  final Future<bool> Function(Uri) launch;
  final Future<void> Function(String) copy;
  final Future<String?> Function() readDevice;
  final Future<Uint8List?> Function()? pickScreenshot;
  final Future<bool> Function(String, Uint8List?)? shareOnDevice;

  @override
  State<_ReviewReportPage> createState() => _ReviewReportPageState();
}

class _ReviewReportPageState extends State<_ReviewReportPage> {
  bool _busy = false;
  bool _includeDevice = false;
  bool _readingDevice = false;
  String? _device;
  String _note = '';
  ui.Image? _screenshot;
  String? _screenshotStatus;

  @override
  void dispose() {
    _screenshot?.dispose();
    super.dispose();
  }

  Future<void> _chooseScreenshot() async {
    final copy = ocfStrings(context);
    final pick = widget.pickScreenshot;
    if (pick == null) return;
    setState(() {
      _busy = true;
      _screenshotStatus = null;
    });
    try {
      final bytes = await pick();
      if (bytes == null || !mounted) return;
      final image = await decodeDiagnosticScreenshot(bytes);
      if (!mounted) {
        image.dispose();
        return;
      }
      final old = _screenshot;
      setState(() => _screenshot = image);
      if (old != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
    } catch (_) {
      if (mounted) {
        setState(() => _screenshotStatus = copy.diagScreenshotFailed);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _removeScreenshot() {
    final old = _screenshot;
    setState(() {
      _screenshot = null;
      _screenshotStatus = null;
    });
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

  Future<void> _setIncludeDevice(bool value) async {
    setState(() {
      _includeDevice = value;
      _readingDevice = value;
      _device = null;
    });
    if (!value) return;
    String? model;
    try {
      final candidate = (await widget.readDevice())?.trim();
      if (candidate != null &&
          RegExp(r'^[A-Za-z0-9][A-Za-z0-9 ._()+-]{0,79}$')
              .hasMatch(candidate)) {
        model = candidate;
      }
    } catch (_) {
      // An unavailable platform bridge cannot prevent reviewing a report.
    }
    if (!mounted) return;
    setState(() {
      _readingDevice = false;
      _device = model;
    });
  }

  Future<void> _action(Future<String> Function() run) async {
    final copy = ocfStrings(context);
    setState(() => _busy = true);
    String message;
    try {
      message = await run();
    } catch (_) {
      message = copy.diagActionFailed;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    final messenger = ScaffoldMessenger.of(context);
    messenger.removeCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<String> _share(String report) async {
    final copy = ocfStrings(context);
    final share = widget.shareOnDevice;
    if (share == null) return copy.diagShareUnavailable;
    // Capture exactly the displayed image, not the original file or any of
    // its metadata. Keep a clone safe if this route is closed mid-encoding.
    final preview = _screenshot?.clone();
    ByteData? png;
    try {
      png = await preview?.toByteData(format: ui.ImageByteFormat.png);
    } finally {
      preview?.dispose();
    }
    if (!mounted) return copy.diagShareCanceled;
    if (preview != null && png == null) {
      return copy.diagScreenshotEncodingFailed;
    }
    final opened = await share(
      report,
      png?.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
    );
    return opened ? copy.diagShareOpened : copy.diagShareFailed;
  }

  Future<String> _copy(String report) async {
    final copy = ocfStrings(context);
    await widget.copy(report);
    return copy.diagCopied;
  }

  Future<String> _email(String report) async {
    final copy = ocfStrings(context);
    const support = 'ocf-app@ocfproject.org';
    final draft = Uri(
      scheme: 'mailto',
      path: support,
      query:
          'subject=${Uri.encodeComponent(copy.maintenanceDiagSubject)}'
          '&body=${Uri.encodeComponent(report)}',
    );
    if (await widget.launch(draft)) {
      return copy.diagEmailOpened;
    }
    return copy.diagEmailLaunchFailed(support);
  }

  Future<String> _github() async {
    final copy = ocfStrings(context);
    final draft = Uri.https(
      'github.com',
      '/ocfproject-org/ocf-app/issues/new',
      {
        'title': copy.maintenanceDiagSubject,
        'body': copy.maintenanceDiagGitHubBody,
      },
    );
    if (await widget.launch(draft)) {
      return copy.diagGithubOpened;
    }
    return copy.diagGithubFailed;
  }

  @override
  Widget build(BuildContext context) => _build(ocfStrings(context));

  Widget _build(AppLocalizations copy) => Scaffold(
    appBar: AppBar(title: Text(copy.diagReview)),
    body: SafeArea(
      child: FutureBuilder<String>(
        future: widget.report,
        builder: (context, snapshot) {
          final body = snapshot.data;
          if (body == null) {
            return Center(
              child: CircularProgressIndicator(
                semanticsLabel: copy.diagPreparing,
              ),
            );
          }
          if (body.isEmpty) {
            return Center(child: Text(copy.diagConsentRevoked));
          }
          final report = [
            if (_note.trim().isNotEmpty) copy.maintenanceDiagNote(_note.trim()),
            body,
            if (_includeDevice && _device != null)
              copy.maintenanceDiagDevice(_device!),
          ].join('\n');
          final disabled = _busy || _readingDevice;
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(copy.diagReviewInstructions),
                  televisionTextField(
                    maxLength: 350,
                    minLines: 2,
                    maxLines: 4,
                    autocorrect: false,
                    enableSuggestions: false,
                    onChanged: (note) => setState(() => _note = note),
                    decoration: InputDecoration(
                      labelText: copy.diagNoteLabel,
                      helperText: copy.diagNoteHelp,
                      helperMaxLines: 3,
                    ),
                  ),
                  SwitchListTile(
                    title: Text(copy.diagIncludeModel),
                    subtitle: Text(
                      _readingDevice
                          ? copy.diagReadingModel
                          : _includeDevice && _device == null
                          ? copy.diagModelUnavailable
                          : copy.diagModelOptional,
                    ),
                    value: _includeDevice,
                    onChanged: disabled ? null : _setIncludeDevice,
                  ),
                  Semantics(
                    header: true,
                    child: Text(
                      copy.diagReportText,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  SelectableText(report),
                  const SizedBox(height: 12),
                  SelectableText(
                    copy.diagEmailRecipient('ocf-app@ocfproject.org'),
                  ),
                  SelectableText(
                    copy.diagDraftSubject(copy.maintenanceDiagSubject),
                  ),
                  SelectableText(
                    copy.diagGithubAddress(
                      'github.com/ocfproject-org/ocf-app/issues',
                    ),
                  ),
                  SelectableText(
                    copy.diagGithubDraft(copy.maintenanceDiagGitHubBody),
                  ),
                  const SizedBox(height: 12),
                  Text(copy.diagScreenshotHelp),
                  if (widget.pickScreenshot != null)
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed: disabled ? null : _chooseScreenshot,
                          child: Text(
                            _screenshot == null
                                ? copy.diagChooseScreenshot
                                : copy.diagReplaceScreenshot,
                          ),
                        ),
                        if (_screenshot != null)
                          TextButton(
                            onPressed: disabled ? null : _removeScreenshot,
                            child: Text(copy.diagRemoveScreenshot),
                          ),
                      ],
                    ),
                  if (widget.pickScreenshot == null)
                    Text(copy.diagNoScreenshot),
                  if (_screenshotStatus != null) Text(_screenshotStatus!),
                  if (_screenshot != null)
                    Semantics(
                      image: true,
                      label: copy.diagScreenshotSemantics,
                      child: SizedBox(
                        height: 240,
                        child: InteractiveViewer(
                          maxScale: 5,
                          child: RawImage(
                            image: _screenshot,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  if (widget.shareOnDevice != null)
                    Text(copy.diagShareInstructions),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (widget.shareOnDevice != null)
                        TextButton(
                          onPressed: disabled
                              ? null
                              : () => _action(() => _share(report)),
                          child: Text(copy.diagShare),
                        ),
                      TextButton(
                        onPressed: disabled
                            ? null
                            : () => _action(() => _copy(report)),
                        child: Text(copy.diagCopy),
                      ),
                      TextButton(
                        onPressed: disabled
                            ? null
                            : () => _action(() => _email(report)),
                        child: Text(copy.diagEmail),
                      ),
                      TextButton(
                        onPressed: disabled ? null : () => _action(_github),
                        child: Text(copy.diagGithub),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

/// Release-only substitute for a Flutter widget that failed to build.
class DiagnosticRenderFallback extends StatelessWidget {
  const DiagnosticRenderFallback({super.key});

  @override
  Widget build(BuildContext context) => _build(ocfStrings(context));

  Widget _build(AppLocalizations copy) => Directionality(
    textDirection: TextDirection.ltr,
    child: ColoredBox(
      color: Color(0xff202124),
      child: Padding(
        padding: EdgeInsets.all(8),
        child: Text(
          copy.diagFallback,
          style: TextStyle(color: Color(0xffffffff), fontSize: 14),
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ),
  );
}
