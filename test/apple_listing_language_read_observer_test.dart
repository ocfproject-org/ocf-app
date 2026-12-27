// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/l10n/language_store.dart';

import '../packaging/apple/listing-language-diagnostic/observed_language_store.dart';

class DelayedStore implements LanguageStore {
  final Completer<OcfLanguage> read = Completer<OcfLanguage>();
  int loadCalls = 0;
  OcfLanguage? saved;
  @override
  Future<OcfLanguage> load() {
    loadCalls++;
    return read.future;
  }

  @override
  Future<void> save(OcfLanguage choice) async {
    saved = choice;
  }
}

void main() {
  test('observer delegates exact result, does not pre-read or retry', () async {
    final delegate = DelayedStore();
    final store = ObservedLanguageStore(delegate);
    expect(delegate.loadCalls, 0);
    final future = store.load();
    expect(delegate.loadCalls, 1);
    final probe = store.observations.single;
    expect(probe.snapshot()['status'], 'pending');
    await probe.observeCompletion(Duration.zero);
    expect(probe.snapshot()['status'], 'pending');
    expect(delegate.loadCalls, 1);
    delegate.read.complete(OcfLanguage.english);
    expect(await future, OcfLanguage.english);
    final finished = probe.snapshot();
    expect(finished['status'], 'success');
    expect(finished['choice'], 'english');
    expect(finished['error_class'], isNull);
    expect(finished['elapsed_ms'], isA<int>());
    await store.save(OcfLanguage.spanish);
    expect(delegate.saved, OcfLanguage.spanish);
    expect(delegate.loadCalls, 1);
  });

  test(
    'observer rethrows exact original exception and records class only',
    () async {
      final delegate = DelayedStore();
      final store = ObservedLanguageStore(delegate);
      final future = store.load();
      final error = StateError('PRIVATE fixture message /private/path');
      final result = expectLater(future, throwsA(same(error)));
      delegate.read.completeError(error);
      await result;
      final receipt = store.observations.single.snapshot();
      expect(receipt['status'], 'error');
      expect(receipt['error_class'], 'StateError');
      expect(receipt.toString(), isNot(contains('PRIVATE')));
      expect(receipt.toString(), isNot(contains('/private/path')));
      expect(delegate.loadCalls, 1);
    },
  );

  test('bounded observation neither completes delegate nor changes original result', () async {
    final delegate = DelayedStore();
    final store = ObservedLanguageStore(delegate);
    final read = store.load();
    await store.observations.single.observeCompletion(Duration.zero);
    expect(delegate.read.isCompleted, isFalse);
    expect(delegate.loadCalls, 1);
    delegate.read.complete(OcfLanguage.simplifiedChinese);
    expect(await read, OcfLanguage.simplifiedChinese);
  });
}
