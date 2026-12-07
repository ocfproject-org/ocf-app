// SPDX-License-Identifier: Apache-2.0
import 'official.dart';
import 'smart.dart';
import 'web_backup.dart';

typedef ImportedSmartChoice = ({
  String mode,
  bool sessionSpecific,
  Map<String, String> choices,
});

/// Scope pinned to the live site's 030 preferences and native Smart Play
/// registry. Do not infer identity from a displayed voice or release name.
ImportedSmartChoice? resolveImportedSmart(
  JsonObject? saved,
  OfficialAudio offer,
  List<SmartControl> controls,
) {
  if (saved == null ||
      !smartEdition(offer) ||
      offer.edition != '0.3.0' ||
      offer.stableVoiceId != 'mike-original' ||
      controls.isEmpty)
    return null;
  final sessions = saved['sessions'];
  if (sessions is! JsonObject) return null;
  final key = '${offer.functionId.toLowerCase()}-030';
  final local = sessions[key];
  final picked = local ?? saved['default'];
  if (picked is! JsonObject || picked['choices'] is! JsonObject) return null;
  final mode = picked['mode'];
  if (mode is! String ||
      !{'standard', 'experienced', 'full', 'advanced'}.contains(mode))
    return null;
  final raw = picked['choices'] as JsonObject;
  final choices = <String, String>{};
  for (final control in controls) {
    final value = switch (mode) {
      'full' => 'full',
      'experienced' =>
        {'relaxation', 'return'}.contains(control.id) ? 'short' : null,
      'advanced' => raw[control.id],
      _ => null,
    };
    if (value is String && control.options.contains(value)) {
      choices[control.id] = value;
    }
  }
  return (
    mode: mode,
    sessionSpecific: local != null,
    choices: Map.unmodifiable(choices),
  );
}
