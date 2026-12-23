// SPDX-License-Identifier: Apache-2.0
//
// Parser/admission only. No endpoint, persistence, or launch policy is enabled.
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

typedef LocalePackAudio = ({String assetId, String edition, String locale});
typedef LocalePackCommand = ({String id, String cue, String spokenCue});
typedef LocalePackParagraph = ({
  String text,
  String? commandId,
  String? sharedBlock,
});

typedef LocalePackFunction = ({
  String id,
  String title,
  List<LocalePackCommand> commands,
  List<LocalePackParagraph> transcript,
  List<LocalePackAudio> audio,
});

/// The app must resolve this against its verified official AUDIO release
/// snapshot, not against the locale-pack payload or an incoming URL.
typedef ResolveOfficialPackAudio = bool Function(
  String functionId,
  LocalePackAudio ref,
);

class OfficialLocalePack {
  const OfficialLocalePack._({
    required this.locale,
    required this.sequence,
    required this.coreRevision,
    required this.audioRevision,
    required this.functions,
  });

  final String locale;
  final int sequence;
  final String coreRevision;
  final String audioRevision;
  final Map<String, LocalePackFunction> functions;
  static const maxBytes = 8 * 1024 * 1024;
  static const _locales = {'en-US', 'es', 'pt-BR'};

  /// [expectedSha256] and [expectedSequence] must come from an independently
  /// admitted descriptor for this same HTTPS publication generation. A digest
  /// is integrity checking, not a signature or proof of publisher authority.
  ///
  /// A newer candidate must retain every stable function and command already
  /// present in [previous], including the bundled baseline on the first
  /// download. Failures leave ownership/lifetime of [previous] with the caller.
  static OfficialLocalePack read(
    Uint8List bytes, {
    required String expectedLocale,
    required int expectedSequence,
    required String expectedSha256,
    required String expectedCoreRevision,
    required String expectedAudioRevision,
    required int supportedReader,
    required ResolveOfficialPackAudio resolveOfficialAudio,
    OfficialLocalePack? previous,
  }) {
    if (bytes.isEmpty ||
        bytes.length > maxBytes ||
        !_locales.contains(expectedLocale) ||
        !_sha.hasMatch(expectedSha256) ||
        sha256.convert(bytes).toString() != expectedSha256) {
      throw const FormatException('Invalid locale pack descriptor or bytes.');
    }
    const invalid = FormatException('Invalid locale pack content.');
    final outer = _object(jsonDecode(utf8.decode(bytes)), const {
      'schema',
      'minReader',
      'sequence',
      'locale',
      'coreRevision',
      'audioRevision',
      'functions',
      'sharedBlocks',
    });
    final sequence = outer['sequence'];
    final minReader = outer['minReader'];
    if (outer['schema'] != 1 ||
        minReader is! int ||
        minReader < 1 ||
        minReader > supportedReader ||
        sequence is! int ||
        sequence < 1 ||
        sequence != expectedSequence ||
        outer['locale'] != expectedLocale ||
        !_commit.hasMatch(expectedCoreRevision) ||
        !_commit.hasMatch(expectedAudioRevision) ||
        outer['coreRevision'] != expectedCoreRevision ||
        outer['audioRevision'] != expectedAudioRevision ||
        (previous != null &&
            (previous.locale != expectedLocale ||
                sequence <= previous.sequence))) {
      throw const FormatException('Incompatible or stale locale pack.');
    }

    final shared = <String, String>{};
    for (final value in _array(outer['sharedBlocks'], 64)) {
      final row = _object(value, const {'id', 'text'});
      final id = _identifier(row['id'], _sharedId);
      if (shared.containsKey(id)) throw invalid;
      shared[id] = _text(row['text'], 16 * 1024);
    }
    final functions = <String, LocalePackFunction>{};
    final allCommands = <String>{};
    for (final value in _array(outer['functions'], 400)) {
      final function = _object(value, const {
        'id',
        'title',
        'commands',
        'transcript',
        'audio',
      });
      final id = _identifier(function['id'], _functionId);
      if (functions.containsKey(id)) throw invalid;
      final commands = <LocalePackCommand>[];
      final expectedCommands = <String>{};
      for (final value in _array(function['commands'], 64)) {
        final entry = _object(value, const {'id', 'cue', 'spokenCue'});
        final command = _identifier(entry['id'], _commandId);
        if (!allCommands.add(command)) throw invalid;
        expectedCommands.add(command);
        commands.add((
          id: command,
          cue: _text(entry['cue'], 256),
          spokenCue: _text(entry['spokenCue'], 256),
        ));
      }
      final transcript = <LocalePackParagraph>[];
      for (final value in _array(function['transcript'], 500)) {
        final entry = _object(value, const {
          'ordinal',
          'text',
          'commandId',
          'sharedBlock',
        });
        final sharedId = entry['sharedBlock'];
        if (entry['ordinal'] != transcript.length ||
            (sharedId == null) == (entry['text'] == null) ||
            (sharedId != null &&
                (sharedId is! String || !shared.containsKey(sharedId)))) {
          throw invalid;
        }
        final command = entry['commandId'];
        if (command != null &&
            (command is! String || !expectedCommands.contains(command))) {
          throw invalid;
        }
        transcript.add((
          text: sharedId == null
              ? _text(entry['text'], 16 * 1024)
              : shared[sharedId]!,
          commandId: command as String?,
          sharedBlock: sharedId as String?,
        ));
      }
      final audio = <LocalePackAudio>[];
      final audioKeys = <LocalePackAudio>{};
      for (final value in _array(function['audio'], 32, allowEmpty: true)) {
        final entry = _object(value, const {'assetId', 'edition', 'locale'});
        final ref = (
          assetId: _identifier(entry['assetId'], _assetId),
          edition: _identifier(entry['edition'], _edition),
          locale: _text(entry['locale'], 16),
        );
        if (!_locales.contains(ref.locale) ||
            (ref.locale != 'en-US' && ref.locale != expectedLocale) ||
            !audioKeys.add(ref) ||
            !resolveOfficialAudio(id, ref)) {
          throw invalid;
        }
        audio.add(ref);
      }
      functions[id] = (
        id: id,
        title: _text(function['title'], 256),
        commands: List.unmodifiable(commands),
        transcript: List.unmodifiable(transcript),
        audio: List.unmodifiable(audio),
      );
    }

    for (final old
        in previous?.functions.values ?? const <LocalePackFunction>[]) {
      final replacement = functions[old.id];
      final stableIds = old.commands.map((command) => command.id).toList();
      final retained = replacement?.commands
          .where((command) => stableIds.contains(command.id))
          .map((command) => command.id)
          .toList();
      if (retained == null ||
          retained.length != stableIds.length ||
          Iterable<int>.generate(stableIds.length)
              .any((i) => stableIds[i] != retained[i])) {
        throw const FormatException(
          'Locale update would remove or reorder a stable command identity.',
        );
      }
    }
    return OfficialLocalePack._(
      locale: expectedLocale,
      sequence: sequence,
      coreRevision: expectedCoreRevision,
      audioRevision: expectedAudioRevision,
      functions: Map.unmodifiable(functions),
    );
  }

  static final _sha = RegExp(r'^[a-f0-9]{64}$');
  static final _commit = RegExp(r'^[a-f0-9]{40}$');
  static final _functionId = RegExp(r'^OCF-[A-Z]{3}-[0-9]{3}$');
  static final _commandId = RegExp(r'^OCF-CMD-[A-Z0-9]+(?:-[A-Z0-9]+)+$');
  static final _sharedId = RegExp(r'^[a-z][a-z0-9-]{0,63}$');
  static final _assetId = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_.:-]{0,199}$');
  static final _edition = RegExp(r'^[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}$');

  static Map<String, Object?> _object(Object? value, Set<String> keys) {
    if (value is! Map<String, Object?> ||
        value.length != keys.length ||
        !value.keys.toSet().containsAll(keys)) {
      throw const FormatException('Unexpected locale pack fields.');
    }
    return value;
  }

  static List<Object?> _array(
    Object? value,
    int limit, {
    bool allowEmpty = false,
  }) {
    if (value is! List<Object?> ||
        value.length > limit ||
        (!allowEmpty && value.isEmpty)) {
      throw const FormatException('Invalid locale pack list length.');
    }
    return value;
  }

  static String _identifier(Object? value, RegExp format) {
    if (value is! String || !format.hasMatch(value)) {
      throw const FormatException('Invalid locale pack identity.');
    }
    return value;
  }

  static String _text(Object? value, int limit) {
    if (value is! String ||
        value.trim().isEmpty ||
        value.length > limit ||
        value.runes.any((rune) => rune < 32 && rune != 10 && rune != 9)) {
      throw const FormatException('Invalid locale pack prose.');
    }
    return value;
  }
}
