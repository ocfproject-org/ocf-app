// SPDX-License-Identifier: Apache-2.0
import 'media.dart';

/// Scripted takes belong to the exact accepted prompt route, not arbitrary
/// generic narration or sound-bed menus. Legacy accepted records may predate
/// the explicit origin; deliberate excerpts remain separately user-owned.
bool isScriptedTake(
  LocalAudio audio, {
  Set<String> acceptedTakeKeys = const {},
}) =>
    audio.origin == MediaOrigin.templateTake ||
    (audio.origin != MediaOrigin.excerpt &&
        acceptedTakeKeys.contains(audio.key));

bool isOrdinaryNarration(
  LocalAudio audio, {
  Set<String> acceptedTakeKeys = const {},
}) =>
    audio.role == MediaRole.narration &&
    !isScriptedTake(audio, acceptedTakeKeys: acceptedTakeKeys);

bool isSignalBed(LocalAudio audio, {Set<String> acceptedTakeKeys = const {}}) =>
    audio.role == MediaRole.signalBed &&
    !isScriptedTake(audio, acceptedTakeKeys: acceptedTakeKeys);

bool isGenericBed(
  LocalAudio audio, {
  Set<String> acceptedTakeKeys = const {},
}) =>
    (audio.role == MediaRole.signalBed || audio.role == MediaRole.ambience) &&
    !isScriptedTake(audio, acceptedTakeKeys: acceptedTakeKeys);
