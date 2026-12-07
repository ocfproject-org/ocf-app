// SPDX-License-Identifier: Apache-2.0
import 'dart:ffi' show Abi;
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'diagnostic_screenshot.dart';
import 'diagnostics.dart';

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
    this.pickScreenshot,
    this.shareOnDevice,
  });

  final DiagnosticsLog log;
  final String? version;
  final String? buildNumber;
  final Future<bool> Function(Uri) launch;
  final Future<void> Function(String) copy;
  final Future<String?> Function() readDevice;
  final Future<Uint8List?> Function()? pickScreenshot;
  final Future<bool> Function(String, Uint8List?)? shareOnDevice;

  @override
  State<DiagnosticsPage> createState() => _DiagnosticsPageState();
}

class _DiagnosticsPageState extends State<DiagnosticsPage> {
  late Future<DiagnosticSnapshot> _snapshot = widget.log.snapshot();
  bool _clearing = false;

  Future<void> _clear() async {
    setState(() => _clearing = true);
    final cleared = await widget.log.clear();
    if (!mounted) return;
    setState(() {
      _clearing = false;
      _snapshot = widget.log.snapshot();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          cleared
              ? 'Diagnostics cleared.'
              : 'Could not clear saved diagnostics.',
        ),
      ),
    );
  }

  void _review(List<DiagnosticEntry> entries) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _ReviewReportPage(
          report: _makeReport(
            widget.version,
            widget.buildNumber,
            entries.take(8),
          ),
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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('App diagnostics')),
    body: SafeArea(
      child: FutureBuilder<DiagnosticSnapshot>(
        future: _snapshot,
        builder: (context, snapshot) {
          final data = snapshot.data;
          if (data == null) {
            return const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Reading diagnostics',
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
                  const Text(
                    'OCF keeps a small log of app steps and failure codes on this device. '
                    'It does not include your titles, recordings, settings, file paths, '
                    'or raw errors. Nothing is sent automatically.',
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton.tonal(
                        onPressed: _clearing
                            ? null
                            : () => _review(data.entries),
                        child: const Text('Review issue report'),
                      ),
                      TextButton(
                        onPressed: _clearing
                            ? null
                            : () => setState(
                                () => _snapshot = widget.log.snapshot(),
                              ),
                        child: const Text('Refresh'),
                      ),
                      TextButton(
                        onPressed:
                            _clearing ||
                                data.entries.isEmpty && data.diskAvailable
                            ? null
                            : _clear,
                        child: const Text('Clear diagnostics'),
                      ),
                    ],
                  ),
                  if (!data.diskAvailable)
                    const Text(
                      'Saved diagnostics are unavailable. Some recent events may only be available until the app closes.',
                    ),
                  Semantics(
                    header: true,
                    child: Text(
                      'Recent app events',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  if (data.entries.isEmpty)
                    const Text('No diagnostic events yet.'),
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

Future<String?> _readDevice() async {
  if (!Platform.isAndroid) return null;
  return _deviceChannel.invokeMethod<String>('diagnosticsDeviceModel');
}

Future<String> _osRelease() async {
  final raw = Platform.isAndroid
      ? await _deviceChannel
            .invokeMethod<String>('diagnosticsOsRelease')
            .catchError((Object _) => null)
      : Platform.operatingSystemVersion;
  if (raw == null) return 'Not recorded';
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
  return pattern?.firstMatch(raw)?.group(1) ?? 'Not recorded';
}

String _architecture() {
  final abi = Abi.current().toString().toLowerCase();
  if (abi.endsWith('arm64e')) return 'arm64e';
  if (abi.endsWith('arm64')) return 'arm64';
  if (abi.endsWith('x64')) return 'x64';
  if (abi.endsWith('ia32')) return 'x86';
  if (abi.endsWith('arm')) return 'arm';
  if (abi.endsWith('riscv64')) return 'riscv64';
  if (abi.endsWith('riscv32')) return 'riscv32';
  return 'Other';
}

Future<String> _makeReport(
  String? version,
  String? buildNumber,
  Iterable<DiagnosticEntry> entries,
) async {
  String known(String? value, RegExp format) =>
      value != null && value.length <= 48 && format.hasMatch(value)
      ? value
      : 'Not recorded';

  final platform = switch (Platform.operatingSystem) {
    'android' => 'Android',
    'ios' => 'iOS',
    'linux' => 'Linux',
    'macos' => 'macOS',
    'windows' => 'Windows',
    _ => 'Other',
  };
  final appVersion = known(
    version,
    RegExp(r'^\d+\.\d+\.\d+(?:-[A-Za-z0-9]+(?:\.[A-Za-z0-9]+)*)?(?:\+\d+)?$'),
  );
  final build = known(buildNumber, RegExp(r'^[0-9]{1,12}$'));
  return [
    'What happened:',
    '',
    'What I expected:',
    '',
    'Steps to reproduce:',
    '',
    'OCF version: $appVersion (build $build)',
    'OS: $platform ${await _osRelease()}',
    'Architecture: ${_architecture()}',
    'Recent diagnostic events (newest first):',
    if (entries.isEmpty) 'No events recorded.',
    for (final entry in entries) '- ${entry.summary}',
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
        setState(
          () => _screenshotStatus = 'Could not preview that screenshot. Choose a still PNG or JPEG under 8 MB.',
        );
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

  static const _subject = 'OCF app issue';
  static const _githubBody =
      'Paste the report you reviewed in OCF here. Add your steps and check for private details before posting.';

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
    setState(() => _busy = true);
    String message;
    try {
      message = await run();
    } catch (_) {
      message = 'Could not complete that action. You can select the report text below.';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    final messenger = ScaffoldMessenger.of(context);
    messenger.removeCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<String> _share(String report) async {
    final share = widget.shareOnDevice;
    if (share == null) return 'Android sharing is not available.';
    // Capture exactly the displayed image, not the original file or any of
    // its metadata. Keep a clone safe if this route is closed mid-encoding.
    final preview = _screenshot?.clone();
    ByteData? png;
    try {
      png = await preview?.toByteData(format: ui.ImageByteFormat.png);
    } finally {
      preview?.dispose();
    }
    if (!mounted) return 'Sharing canceled.';
    if (preview != null && png == null) {
      return 'Could not prepare the screenshot. Remove it and retry, or attach it yourself.';
    }
    final opened = await share(
      report,
      png?.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
    );
    return opened
        ? 'Android share sheet opened.'
        : 'Could not open the share sheet. Copy the report or attach the image yourself.';
  }

  Future<String> _copy(String report) async {
    await widget.copy(report);
    return 'Reviewed report copied.';
  }

  Future<String> _email(String report) async {
    const support = 'ocf-app@ocfproject.org';
    final draft = Uri(
      scheme: 'mailto',
      path: support,
      query:
          'subject=${Uri.encodeComponent(_subject)}'
          '&body=${Uri.encodeComponent(report)}',
    );
    if (await widget.launch(draft)) {
      return 'Email draft opened. OCF did not send it.';
    }
    return 'Could not open an email draft. Copy the report and email $support.';
  }

  Future<String> _github() async {
    final draft = Uri.https(
      'github.com',
      '/ocfproject-org/ocf-app/issues/new',
      {'title': _subject, 'body': _githubBody},
    );
    if (await widget.launch(draft)) {
      return 'GitHub opened. Paste the report if you choose to post it.';
    }
    return 'Could not open GitHub. Copy the report and visit the OCF app Issues page.';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Review issue report')),
    body: SafeArea(
      child: FutureBuilder<String>(
        future: widget.report,
        builder: (context, snapshot) {
          final body = snapshot.data;
          if (body == null) {
            return const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Preparing report',
              ),
            );
          }
          final report = [
            if (_note.trim().isNotEmpty)
              'What I was trying to do:\n${_note.trim()}\n',
            body,
            if (_includeDevice && _device != null)
              'Device make/model: $_device',
          ].join('\n');
          final disabled = _busy || _readingDevice;
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'Review the exact report below. Add what happened in your draft '
                    'and leave out private details. Email opens a draft. GitHub issues '
                    'are public: copy this report, then open GitHub and paste it only '
                    'if you want to share it. OCF does not send or post anything.',
                  ),
                  TextField(
                    maxLength: 350,
                    minLines: 2,
                    maxLines: 4,
                    autocorrect: false,
                    enableSuggestions: false,
                    onChanged: (note) => setState(() => _note = note),
                    decoration: const InputDecoration(
                      labelText: 'What were you trying to do? (optional)',
                      helperText: 'Leave out personal information, passwords and private links.',
                      helperMaxLines: 3,
                    ),
                  ),
                  SwitchListTile(
                    title: const Text('Include device make/model'),
                    subtitle: Text(
                      _readingDevice
                          ? 'Reading make/model…'
                          : _includeDevice && _device == null
                          ? 'Make/model is not available on this device.'
                          : 'Optional. Off unless you include it.',
                    ),
                    value: _includeDevice,
                    onChanged: disabled ? null : _setIncludeDevice,
                  ),
                  Semantics(
                    header: true,
                    child: Text(
                      'Report text',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  SelectableText(report),
                  const SizedBox(height: 12),
                  const SelectableText('Email to: ocf-app@ocfproject.org'),
                  const SelectableText(
                    'Email subject and GitHub title: $_subject',
                  ),
                  const SelectableText(
                    'GitHub: github.com/ocfproject-org/ocf-app/issues',
                  ),
                  const SelectableText('GitHub draft text: $_githubBody'),
                  const SizedBox(height: 12),
                  const Text(
                    'Optional screenshot: check for personal details. Email and GitHub draft buttons '
                    'do not attach images. If you want to add one there, attach it from your device '
                    'after opening the draft.',
                  ),
                  if (widget.pickScreenshot != null)
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed: disabled ? null : _chooseScreenshot,
                          child: Text(
                            _screenshot == null
                                ? 'Preview a screenshot'
                                : 'Choose a different screenshot',
                          ),
                        ),
                        if (_screenshot != null)
                          TextButton(
                            onPressed: disabled ? null : _removeScreenshot,
                            child: const Text('Remove screenshot'),
                          ),
                      ],
                    ),
                  if (widget.pickScreenshot == null)
                    const Text(
                      'In-app screenshot preview is not available on this platform.',
                    ),
                  if (_screenshotStatus != null) Text(_screenshotStatus!),
                  if (_screenshot != null)
                    Semantics(
                      image: true,
                      label: 'Selected screenshot, local review only',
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
                    const Text(
                      'Share on this device opens Android’s share sheet with the reviewed text '
                      'and, if selected, the previewed image. You choose the receiving app. '
                      'The receiving app may keep a copy.',
                    ),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (widget.shareOnDevice != null)
                        TextButton(
                          onPressed: disabled
                              ? null
                              : () => _action(() => _share(report)),
                          child: const Text('Share on this device'),
                        ),
                      TextButton(
                        onPressed: disabled
                            ? null
                            : () => _action(() => _copy(report)),
                        child: const Text('Copy report'),
                      ),
                      TextButton(
                        onPressed: disabled
                            ? null
                            : () => _action(() => _email(report)),
                        child: const Text('Open email draft'),
                      ),
                      TextButton(
                        onPressed: disabled ? null : () => _action(_github),
                        child: const Text('Open GitHub draft'),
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
  Widget build(BuildContext context) => const Directionality(
    textDirection: TextDirection.ltr,
    child: ColoredBox(
      color: Color(0xff202124),
      child: Padding(
        padding: EdgeInsets.all(8),
        child: Text(
          'This screen could not finish loading. For details, open Settings → About OCF → App diagnostics.',
          style: TextStyle(color: Color(0xffffffff), fontSize: 14),
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ),
  );
}
