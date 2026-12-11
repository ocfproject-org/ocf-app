// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'official.dart';
import 'portable_store_access.dart';

/// Device preference for original official audio only. It does not change
/// learned progress, portable session recipes, existing copies or edition packs.
final class OfficialAudioPreferenceStore {
  const OfficialAudioPreferenceStore(this.root);

  final Directory root;
  File get _file => File('${root.path}/official-audio-format-v1.txt');

  Future<OfficialRecordingFormat> load() =>
      PortableStoreAccess.read(root, () async {
        final file = _file;
        if (await FileSystemEntity.type(file.path, followLinks: false) !=
                FileSystemEntityType.file ||
            await file.length() > 16) {
          return OfficialRecordingFormat.flac;
        }
        return switch ((await file.readAsString()).trim()) {
          'mp3' => OfficialRecordingFormat.mp3,
          _ => OfficialRecordingFormat.flac,
        };
      });

  Future<void> save(OfficialRecordingFormat format) =>
      PortableStoreAccess.write(root, () async {
        await root.create(recursive: true);
        final staging = await root.createTemp('.official-audio-format-');
        try {
          final choice = await File('${staging.path}/choice')
              .writeAsString('${format.name}\n', flush: true);
          await choice.rename(_file.path);
        } finally {
          await staging.delete(recursive: true);
        }
      });
}

class OfficialAudioPreferenceSetting extends StatefulWidget {
  const OfficialAudioPreferenceSetting({super.key, required this.root});
  final Directory root;

  @override
  State<OfficialAudioPreferenceSetting> createState() =>
      _OfficialAudioPreferenceSettingState();
}

class _OfficialAudioPreferenceSettingState
    extends State<OfficialAudioPreferenceSetting> {
  OfficialRecordingFormat? _format;
  bool _busy = false;
  String? _error;

  OfficialAudioPreferenceStore get _store =>
      OfficialAudioPreferenceStore(widget.root);

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      final format = await _store.load();
      if (mounted)
        setState(() {
          _format = format;
          _error = null;
        });
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Could not read the audio format preference.');
    }
  }

  Future<void> _save(OfficialRecordingFormat? format) async {
    if (_busy || format == null || format == _format) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _store.save(format);
      if (mounted) setState(() => _format = format);
    } catch (_) {
      if (mounted)
        setState(
          () =>
              _error = 'Could not save the audio format preference. Try again.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Official recording format',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      Semantics(
        label: 'Preferred official recording format',
        child: DropdownButton<OfficialRecordingFormat>(
          isExpanded: true,
          value: _format,
          hint: const Text('Reading format preference…'),
          onChanged: _busy || _format == null ? null : _save,
          items: [
            for (final format in OfficialRecordingFormat.values)
              DropdownMenuItem(value: format, child: Text(format.label)),
          ],
        ),
      ),
      const Text(
        'FLAC is lossless and uses more space. MP3 uses less space. This applies to Play and Keep offline for original official recordings. Existing copies and whole-edition packs are unchanged.',
      ),
      if (_error case final message?) ...[
        Text(message),
        if (_format == null)
          TextButton(
            onPressed: _restore,
            child: const Text('Retry format preference'),
          ),
      ],
    ],
  );
}
