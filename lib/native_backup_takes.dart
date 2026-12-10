// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'personal_takes.dart';

typedef TakeConflict = ({AcceptedTake existing, AcceptedTake incoming});

/// A read-only preflight for the reusable voice portion of a native backup.
typedef TakeRestoreReview = ({
  Map<TakePrompt, AcceptedTake> additions,
  Map<TakePrompt, TakeConflict> conflicts,
  int unchanged,
  Map<TakePrompt, AcceptedTake?> expected,
  Set<String> verifiedMedia,
});

/// [staged] is the private extraction directory, not installed data. Validate
/// all payloads, including those linked only by conflicting or unused prompts,
/// before presenting the review. Never use the library's recovering scan here.
Future<TakeRestoreReview> reviewBackupTakes({
  required Directory staged,
  required PersonalTakeIndex destination,
}) async {
  final incoming = await PersonalTakeIndex(staged).entries();
  final verified = <String>{};
  for (final take in incoming.values) {
    if (verified.add(take.audio)) await verifyTakeMedia(staged, take.audio);
  }

  final local = await destination.entries();
  final additions = <TakePrompt, AcceptedTake>{};
  final conflicts = <TakePrompt, TakeConflict>{};
  var unchanged = 0;
  for (final MapEntry(key: key, value: take) in incoming.entries) {
    final existing = local[key];
    if (existing == null) {
      additions[key] = take;
    } else if (existing == take) {
      unchanged++;
    } else {
      conflicts[key] = (existing: existing, incoming: take);
    }
  }
  return (
    additions: Map<TakePrompt, AcceptedTake>.unmodifiable(additions),
    conflicts: Map<TakePrompt, TakeConflict>.unmodifiable(conflicts),
    unchanged: unchanged,
    expected: Map<TakePrompt, AcceptedTake?>.unmodifiable({
      for (final key in incoming.keys) key: local[key],
    }),
    verifiedMedia: Set.unmodifiable(verified),
  );
}
