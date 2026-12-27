// SPDX-License-Identifier: Apache-2.0
// Diagnostic delegate only: preserve the actual product store and Future result.
import 'dart:async';

import 'package:ocf_preview/l10n/language_store.dart';

String safeLanguageErrorClass(Object error) {
  final type = error.runtimeType.toString();
  // Output only bounded runtime class, never error.toString(), file paths,
  // error messages, stack, platform method payloads or user data.
  return RegExp(r'^[A-Za-z_$][A-Za-z0-9_$]{0,79}$').hasMatch(type)
      ? type
      : 'UnclassifiedError';
}

class LanguageLoadObservation {
  final Stopwatch _watch = Stopwatch()..start();
  final Completer<void> _done = Completer<void>();
  OcfLanguage? _choice;
  String? _errorClass;

  void success(OcfLanguage choice) {
    _choice = choice;
    _watch.stop();
    _done.complete();
  }

  void failure(Object error) {
    _errorClass = safeLanguageErrorClass(error);
    _watch.stop();
    _done.complete();
  }

  Map<String, Object?> snapshot() => {
    'status': _choice != null
        ? 'success'
        : (_errorClass != null ? 'error' : 'pending'),
    'elapsed_ms': _watch.elapsedMilliseconds,
    'choice': _choice?.name,
    'error_class': _errorClass,
  };

  /// Bounded observation after the app's initial visible state is recorded.
  /// Never change the app deadline, complete its Future, or retry its read.
  Future<void> observeCompletion(Duration bound) async {
    try {
      await _done.future.timeout(bound);
    } on TimeoutException {
      // Keep the actual observation pending in the diagnostic receipt.
    }
  }
}

class ObservedLanguageStore implements LanguageStore {
  ObservedLanguageStore(this.delegate);
  final LanguageStore delegate;
  final List<LanguageLoadObservation> observations = [];

  @override
  Future<OcfLanguage> load() async {
    final observed = LanguageLoadObservation();
    observations.add(observed);
    try {
      final value = await delegate.load();
      observed.success(value);
      return value;
    } catch (error) {
      observed.failure(error);
      rethrow;
    }
  }

  @override
  Future<void> save(OcfLanguage choice) => delegate.save(choice);
}
