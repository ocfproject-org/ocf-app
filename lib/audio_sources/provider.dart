// SPDX-License-Identifier: Apache-2.0
import 'link_review.dart';

/// Safe, closed error vocabulary. Never propagate SDK exception messages.
enum SourceFailure {
  unavailable, invalidInput, missingAccess, revoked, offline, quota, lowSpace,
  cancelled, busy, closed, changed, transfer, roleConflict, invalidTrimRange, trimFailed,
}

class SourceException implements Exception {
  const SourceException(this.failure);
  final SourceFailure failure;

  @override
  String toString() => 'SourceException(${failure.name})';
}

/// Private index data, not recipe/catalog/export data. IDs are opaque and scoped
/// to one open share. Duration/channels are deliberately absent until decoding.
class SourceItem {
  const SourceItem({required this.id, required this.revision,
    required this.name, required this.folder, this.bytes,this.personalTitle,this.personalFocusLevel,this.personalDetailsEdited=false,this.personalTrim});

  final String id;
  final String revision;
  final String name;
  final bool folder;
  final int? bytes;
  // Local UI selections only. Provider serialization deliberately ignores these.
  final String? personalTitle;
  final int? personalFocusLevel;
  final bool personalDetailsEdited;
  final SourceTrimRange? personalTrim;
  SourceItem withPersonalDetails(String title,int? focusLevel)=>SourceItem(id:id,revision:revision,name:name,folder:folder,bytes:bytes,personalTitle:title,personalFocusLevel:focusLevel,personalDetailsEdited:true,personalTrim:personalTrim);
  SourceItem withSavedPersonalDetails(String title,int? focusLevel)=>SourceItem(id:id,revision:revision,name:name,folder:folder,bytes:bytes,personalTitle:title,personalFocusLevel:focusLevel,personalTrim:personalTrim);
  SourceItem withPersonalTrim(SourceTrimRange? range)=>SourceItem(id:id,revision:revision,name:name,folder:folder,bytes:bytes,personalTitle:personalTitle,personalFocusLevel:personalFocusLevel,personalDetailsEdited:personalDetailsEdited,personalTrim:range);

  @override
  String toString() => 'SourceItem(<redacted>)';
}

/// A local save choice, never part of the provider item or bookmark identity.
class SourceTrimRange {
  const SourceTrimRange(this.start, this.end,{this.preferFlac=true});
  final bool preferFlac;
  final double start, end;
  bool get valid => start.isFinite && end.isFinite && start >= 0 && end > start && end <= 86400;
  bool fits(double duration) => valid && duration.isFinite && end <= duration + 0.000001 &&
      (start > 0.000001 || end < duration - 0.000001);
}

/// Local preparation has no reliable overall percentage. These phases only
/// describe the operation that has actually begun, never network completion.
enum SourcePreparationPhase { checking, copying, decoding, saving, startingAudio, preparingSession, trimming, trimmingWav }

class SourceProgress {
  const SourceProgress(this.received, this.total);
  final int received;
  final int? total;
}

/// An app-owned, atomically completed private file. Neither remote identifiers
/// nor credentials belong in the playback/import path. Implementations must
/// verify completion before creating this result and delete partial files.
class SourceFile {
  const SourceFile(this.privatePath, this.bytes,{this.channels});
  final String privatePath;
  final int bytes;
  final int? channels;

  @override
  String toString() => 'SourceFile(<redacted>)';
}

abstract interface class SourceTransfer {
  Stream<SourceProgress> get progress;
  Future<SourceFile> get completed;
  Future<void> cancel();
}

/// Read-only access to a single reviewed share. Listing must never download
/// audio, inspect media by transfer, or traverse outside this share. The native
/// adapter owns destination allocation, disk/decode budget checks and cleanup.
abstract interface class SourceConnection {
  Future<List<SourceItem>> listChildren(String? parentId);
  Future<void> refresh();
  Future<SourceTransfer> transfer(SourceItem selected);
  /// Delete an unclaimed completed transfer and its unique staging directory.
  /// Must remain callable after close, be idempotent, and accept only files
  /// allocated by this connection (never arbitrary caller-supplied paths).
  Future<void> disposeUnclaimed(SourceFile file);
  Future<void> close();
}

abstract interface class SourceProvider implements SourceLinkRecognizer {
  bool get available;
  Future<SourceConnection> open(SourceLinkReview reviewed,
      SourceAccessInput access);
}

/// No provider is registered implicitly. The platform must admit a real adapter
/// only after its private-candidate, OS, ABI and app-key gates succeed.
class SourceProviderRegistry {
  SourceProviderRegistry(Iterable<SourceProvider> providers)
      : _providers = List.unmodifiable(providers) {
    SourceLinkRegistry(_providers); // Reject duplicate provider IDs.
  }

  final List<SourceProvider> _providers;

  List<SourceLinkReview> review(String message) =>
      SourceLinkRegistry(_providers.where((p) => p.available)).parse(message);

  /// Restore previously saved private syntax while offline. This does not
  /// admit a provider or grant access; openReviewed still checks availability.
  List<SourceLinkReview> reviewOffline(String message) =>
      SourceLinkRegistry(_providers).parse(message);

  /// Call only from a review confirmation action, never on paste or preload.
  Future<SourceConnection> openReviewed(SourceLinkReview reviewed,
      SourceAccessInput access) async {
    for (final provider in _providers) {
      if (provider.providerId != reviewed.providerId) continue;
      if (!provider.available) {
        throw const SourceException(SourceFailure.unavailable);
      }
      if (provider.recognize(reviewed.sensitiveLink) != reviewed.requirement) {
        throw const SourceException(SourceFailure.invalidInput);
      }
      if (!access.supplies(reviewed.requirement)) {
        throw const SourceException(SourceFailure.missingAccess);
      }
      try {
        return await provider.open(reviewed, access);
      } on SourceException {
        rethrow;
      } catch (_) {
        throw const SourceException(SourceFailure.unavailable);
      }
    }
    throw const SourceException(SourceFailure.unavailable);
  }
}
