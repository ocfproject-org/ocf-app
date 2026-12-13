// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import 'personal_plan.dart';

typedef PersonalDraftReceipt = ({String sha256, String coreRevision});
typedef PersonalDraftEvent = ({
  String id,
  String section,
  PersonalPromptRow prompt,
});
typedef PersonalDraftFunction = ({
  String title,
  List<PersonalDraftEvent> events,
});

/// Receipts are app-owned pins, not claims made by the draft payload. There
/// are no shipped non-English projections until complete candidates pass
/// the separate upstream gates.
const bundledPersonalDraftReceipts = <String, PersonalDraftReceipt>{};
const _rightsHeld = {
  'hplus.optional.affirmation.gateway',
  'hplus.optional.affirmation.synccreation',
};
final _localeTag = RegExp(r'^[a-z]{2,3}(?:-[A-Z][a-z]{3})?(?:-[A-Z]{2})?$');
final _commandId = RegExp(r'^OCF-CMD-[A-Z]{3}-[0-9]{3}-[A-Z0-9-]{1,65}$');
final _stableId = RegExp(r'^OCF-[A-Z]{3}-[0-9]{3}$');
final _identity = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,199}$');
final _revision = RegExp(r'^[0-9a-f]{40}$');

enum PersonalDraftFailure {
  notBundled,
  invalid,
  functionUnavailable,
  gatedReference,
}

class PersonalDraftUnavailable implements Exception {
  const PersonalDraftUnavailable(this.reason, {this.reference});
  final PersonalDraftFailure reason;
  final String? reference;
}

class PersonalDraftCatalog {
  const PersonalDraftCatalog._(this.functions, this.unavailable);
  final Map<String, PersonalDraftFunction> functions;
  final Map<String, PersonalDraftUnavailable> unavailable;

  PersonalDraftFunction require(String id) =>
      functions[id] ??
      (throw unavailable[id] ??
          const PersonalDraftUnavailable(
            PersonalDraftFailure.functionUnavailable,
          ));
}

class PersonalDraftLoader {
  const PersonalDraftLoader({
    this.receipts = bundledPersonalDraftReceipts,
    this.bundle,
  });
  final Map<String, PersonalDraftReceipt> receipts;
  final AssetBundle? bundle;

  Future<PersonalDraftCatalog> load(String locale) async {
    final receipt = receipts[locale];
    if (receipt == null ||
        !_localeTag.hasMatch(locale) ||
        locale.split('-').first == 'en') {
      throw const PersonalDraftUnavailable(PersonalDraftFailure.notBundled);
    }
    try {
      final data = await (bundle ?? rootBundle).load(
        'assets/personal/provisional/$locale.json',
      );
      if (data.lengthInBytes > 4 * 1024 * 1024 ||
          !_revision.hasMatch(receipt.coreRevision)) {
        throw const FormatException();
      }
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      if (sha256.convert(bytes).toString() != receipt.sha256) {
        throw const FormatException();
      }
      final root = _map(jsonDecode(utf8.decode(bytes)));
      if (root['schema'] != 'ocf-app-personal-script-draft/v1' ||
          root['locale'] != locale ||
          root['core_revision'] != receipt.coreRevision ||
          root['status'] != 'provisional' ||
          root['production_authorized'] != false ||
          root['official_audio_available'] != false) {
        throw const FormatException();
      }
      final functions = <String, PersonalDraftFunction>{};
      final unavailable = <String, PersonalDraftUnavailable>{};
      final prompts = <String, PersonalPromptRow>{};
      for (final value in _list(root['functions'], 256)) {
        final row = _map(value);
        final id = _text(row['id']);
        if (!_stableId.hasMatch(id) ||
            functions.containsKey(id) ||
            unavailable.containsKey(id)) {
          throw const FormatException();
        }
        if (row['status'] == 'gated-external-cue' &&
            !row.containsKey('events')) {
          final reference = _text(row['command_id']);
          if (!_commandId.hasMatch(reference)) throw const FormatException();
          unavailable[id] = PersonalDraftUnavailable(
            PersonalDraftFailure.gatedReference,
            reference: reference,
          );
          continue;
        }
        if (row['status'] != 'ready-for-text-preview')
          throw const FormatException();
        final events = <PersonalDraftEvent>[];
        final ids = <String>{};
        for (final event in _list(row['events'], 128)) {
          final e = _map(event);
          final eventId = _text(e['event']);
          final section = _text(e['section']);
          final key = _text(e['key']);
          final text = _text(e['text']);
          if (!_identity.hasMatch(eventId) ||
              !ids.add(eventId) ||
              !_identity.hasMatch(section) ||
              !_identity.hasMatch(key) ||
              _rightsHeld.contains(key) ||
              e['locale'] != locale ||
              text.contains('{{') ||
              text.contains('}}')) {
            throw const FormatException();
          }
          final prompt = PersonalPromptRow.fromJson(key, locale, {
            'text': text,
            'revision': e['revision'],
          });
          final existing = prompts.putIfAbsent(key, () => prompt);
          if (existing.text != text ||
              existing.sourceRevision != prompt.sourceRevision) {
            throw const FormatException();
          }
          events.add((id: eventId, section: section, prompt: existing));
        }
        functions[id] = (
          title: _text(row['title']),
          events: List.unmodifiable(events),
        );
      }
      return PersonalDraftCatalog._(
        Map.unmodifiable(functions),
        Map.unmodifiable(unavailable),
      );
    } catch (_) {
      throw const PersonalDraftUnavailable(PersonalDraftFailure.invalid);
    }
  }
}

Map<String, Object?> _map(Object? value) {
  if (value is! Map<String, Object?>) throw const FormatException();
  return value;
}

List<Object?> _list(Object? value, int max) {
  if (value is! List<Object?> || value.isEmpty || value.length > max) {
    throw const FormatException();
  }
  return value;
}

String _text(Object? value) {
  if (value is! String || value.trim().isEmpty || value.length > 100000) {
    throw const FormatException();
  }
  return value;
}
