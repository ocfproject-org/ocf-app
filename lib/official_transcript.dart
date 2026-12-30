// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/narration_language.dart';
import 'l10n/strings.dart';
import 'official.dart';
import 'tv_presentation.dart';

class OfficialTranscript {
  const OfficialTranscript._(this.id, this.bytes, this.sha);
  final String id, sha;
  final int bytes;
  Uri get url => Uri.https('ocfproject.org', '/transcripts/$id.txt');

  static OfficialTranscript? read(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final id = raw['asset_id'];
    final bytes = raw['size_bytes'];
    final sha = raw['sha256'];
    if (id is! String ||
        !RegExp(r'^asset-[a-f0-9]{64}$').hasMatch(id) ||
        bytes is! int ||
        bytes <= 0 ||
        bytes > 1024 * 1024 ||
        sha is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(sha)) {
      return null;
    }
    return OfficialTranscript._(id, bytes, sha);
  }

  String verify(List<int> body) {
    if (body.length != bytes || sha256.convert(body).toString() != sha) {
      throw const FormatException('Transcript does not match this recording.');
    }
    return utf8.decode(body);
  }

  Future<String> fetch(
    HttpClient client, {
    void Function(int done, int total)? onProgress,
  }) async => verify(await fetchBytes(client, onProgress: onProgress));

  Future<Uint8List> fetchBytes(
    HttpClient client, {
    void Function()? checkCancelled,
    void Function(int done, int total)? onProgress,
  }) async {
    checkCancelled?.call();
    final request = await client
        .getUrl(url)
        .timeout(const Duration(seconds: 20));
    request.followRedirects = false;
    final response = await request.close().timeout(const Duration(seconds: 20));
    checkCancelled?.call();
    if (response.statusCode != HttpStatus.ok ||
        response.contentLength > bytes) {
      throw const HttpException('Matching transcript could not be loaded.');
    }
    final data = BytesBuilder(copy: false);
    onProgress?.call(0, bytes);
    await for (final chunk in response.timeout(const Duration(seconds: 20))) {
      checkCancelled?.call();
      if (data.length + chunk.length > bytes) {
        throw const FormatException('Transcript exceeded its published size.');
      }
      data.add(chunk);
      onProgress?.call(data.length, bytes);
    }
    checkCancelled?.call();
    return data.takeBytes();
  }
}

class OfficialTranscriptPage extends StatefulWidget {
  const OfficialTranscriptPage({
    super.key,
    required this.asset,
    required this.transcript,
    this.load,
    this.loadLocal,
  });
  final OfficialAudio asset;
  final OfficialTranscript transcript;
  final Future<String> Function(
    OfficialTranscript,
    void Function(int done, int total) onProgress,
  )? load;
  final Future<String?> Function(OfficialTranscript)? loadLocal;

  @override
  State<OfficialTranscriptPage> createState() => _OfficialTranscriptPageState();
}

class _OfficialTranscriptPageState extends State<OfficialTranscriptPage> {
  HttpClient? _client;
  String? _text;
  bool _error = false;
  bool _cancelled = false;
  bool _downloading = false;
  double? _progress;
  int _attempt = 0;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    final attempt = ++_attempt;
    bool current() => mounted && attempt == _attempt;
    setState(() {
      _error = false;
      _cancelled = false;
      _downloading = false;
      _progress = null;
    });
    HttpClient? client;
    try {
      final local = await widget.loadLocal?.call(widget.transcript);
      if (!current()) return;
      if (local != null) {
        setState(() => _text = local);
        return;
      }
      client = widget.load == null ? HttpClient() : null;
      _client = client;
      setState(() => _downloading = true);
      void onProgress(int done, int total) {
        if (!current()) return;
        final step = (done * 100 ~/ total) / 100;
        if (_progress != step) setState(() => _progress = step);
      }

      final text =
          await (widget.load?.call(widget.transcript, onProgress) ??
              widget.transcript.fetch(client!, onProgress: onProgress));
      if (current()) setState(() => _text = text);
    } catch (_) {
      if (current()) setState(() => _error = true);
    } finally {
      client?.close(force: true);
      if (current()) _client = null;
    }
  }

  void _cancel() {
    ++_attempt;
    _client?.close(force: true);
    _client = null;
    setState(() => _cancelled = true);
  }

  @override
  void dispose() {
    _client?.close(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final audio = widget.asset;
    final l10n = ocfStrings(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.transcriptTitle)),
      body: SafeArea(
        top: false,
        child: TelevisionReaderScroll(
          label: l10n.transcriptTitle, compactFocusCue: true,
          child: ListView(
          primary: MediaQuery.navigationModeOf(context) == NavigationMode.directional ? true : null,
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              audio.title,
              style: Theme.of(context).textTheme.titleLarge,
              locale: narrationLanguage(audio.locale),
            ),
            Text(
              l10n.detailEditionIdentity(
                audio.edition,
                audio.locale,
                audio.voice,
              ),
            ),
            const SizedBox(height: 16),
            if (_error || _cancelled) ...[
              if (_error) Text(l10n.transcriptFailed),
              OutlinedButton(
                onPressed: _read,
                child: Text(l10n.transcriptRetry),
              ),
            ] else if (_text case final text?)
              Semantics(
                localeForSubtree: narrationLanguage(audio.locale),
                child: televisionReadingText(context, SelectableText(text)),
              )
            else ...[
              if (_downloading)
                Text('${l10n.transcriptProgress} · ${audio.title}'),
              LinearProgressIndicator(
                value: _progress,
                semanticsLabel: l10n.transcriptProgress,
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(onPressed: _cancel, child: Text(l10n.cancel)),
              ),
            ],
          ],
        ),
        ),
      ),
    );
  }
}
