// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';

import 'official.dart';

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

  Future<String> fetch(HttpClient client) async =>
      verify(await fetchBytes(client));

  Future<Uint8List> fetchBytes(
    HttpClient client, {
    void Function()? checkCancelled,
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
    await for (final chunk in response.timeout(const Duration(seconds: 20))) {
      checkCancelled?.call();
      if (data.length + chunk.length > bytes) {
        throw const FormatException('Transcript exceeded its published size.');
      }
      data.add(chunk);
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
  final Future<String> Function(OfficialTranscript)? load;
  final Future<String?> Function(OfficialTranscript)? loadLocal;

  @override
  State<OfficialTranscriptPage> createState() => _OfficialTranscriptPageState();
}

class _OfficialTranscriptPageState extends State<OfficialTranscriptPage> {
  HttpClient? _client;
  String? _text;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    setState(() => _error = false);
    HttpClient? client;
    try {
      final local = await widget.loadLocal?.call(widget.transcript);
      if (!mounted) return;
      if (local != null) {
        setState(() => _text = local);
        return;
      }
      client = widget.load == null ? HttpClient() : null;
      _client = client;
      final text =
          await (widget.load?.call(widget.transcript) ??
              widget.transcript.fetch(client!));
      if (mounted) setState(() => _text = text);
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      client?.close(force: true);
      _client = null;
    }
  }

  @override
  void dispose() {
    _client?.close(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final audio = widget.asset;
    return Scaffold(
      appBar: AppBar(title: const Text('Recording transcript')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(audio.title, style: Theme.of(context).textTheme.titleLarge),
            Text('Edition ${audio.edition} · ${audio.locale} · ${audio.voice}'),
            const SizedBox(height: 16),
            if (_error) ...[
              const Text(
                'Could not load the verified transcript for this edition. Check the connection and try again. No other edition will be substituted.',
              ),
              OutlinedButton(
                onPressed: _read,
                child: const Text('Retry transcript'),
              ),
            ] else if (_text case final text?)
              SelectableText(text)
            else
              const LinearProgressIndicator(
                semanticsLabel: 'Loading edition-matched transcript',
              ),
          ],
        ),
      ),
    );
  }
}
