// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/personal_draft_catalog.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/shared_voice_setup.dart';

class _PrivatePack extends CachingAssetBundle {
  _PrivatePack(this.bytes);
  final Uint8List bytes;
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(bytes);
}

void main() {
  final timing = PersonalFunctionCatalog.decode(
    File('assets/personal/en-US.json').readAsStringSync(),
  );
  final packPath = Platform.environment['OCF_TEST_FULL_SPANISH_PERSONAL_PACK'];
  test('unavailable localized shared setup cannot use English takes', () async {
    expect(
      await loadPersonalRecordingCatalog(timing, locale: 'en'),
      same(timing),
    );
    await expectLater(
      loadPersonalRecordingCatalog(timing, locale: 'es'),
      throwsA(
        isA<PersonalDraftUnavailable>().having(
          (e) => e.reason,
          'reason',
          PersonalDraftFailure.notBundled,
        ),
      ),
    );
  });

  test(
    'the full Spanish pack reuses one exact take in two functions',
    () async {
      final virtualPack = _PrivatePack(await File(packPath!).readAsBytes());
      final loader = PersonalDraftLoader(
        bundle: virtualPack,
        receipts: {
          'es': (
            sha256: sha256.convert(virtualPack.bytes).toString(),
            coreRevision: '6c2be67e432879f3f938bc261a6e2c207c749a3d',
          ),
        },
      );
      final all = await loadPersonalRecordingCatalog(
        timing,
        locale: 'es',
        loader: loader,
      );
      expect(all.functions.length, 59);
      final energy = all.functions.singleWhere((f) => f.id == 'OCF-EXP-007');
      expect(energy.narratedEvents, hasLength(62));
      expect(
        energy.requiredPrompts().every(
          (key) => all.prompts[key]!.identity().locale == 'es',
        ),
        isTrue,
      );
      const shared = 'hplus.shared.body-comfort';
      final english = timing.prompts[shared]!;
      final spanish = all.prompts[shared]!;
      expect(spanish.identity().locale, 'es');
      expect(spanish.text, isNot(english.text));
      final accepted = <TakePrompt, AcceptedTake>{
        english.identity(): (audio: 'english-wav', wording: english.text),
      };
      expect(
        inspectSharedVoiceProgress(all, accepted, {'english-wav'}).ready,
        isEmpty,
      );
      accepted[spanish.identity()] = (
        audio: 'spanish-wav',
        wording: spanish.text,
      );
      expect(
        inspectSharedVoiceProgress(all, accepted, {
          'spanish-wav',
          'english-wav',
        }).ready,
        {spanish.identity()},
      );
      for (final id in ['OCF-BOD-003', 'OCF-FND-001']) {
        final editor = await loadPersonalRecordingCatalog(
          timing,
          locale: 'es',
          loader: loader,
          requestedId: id,
        );
        final plan = editor.functions.single;
        expect(plan.promptKeys, contains(shared));
        expect(
          accepted[editor.prompts[shared]!.identity()]?.audio,
          'spanish-wav',
        );
        expect(
          accepted[editor.prompts[plan.slots['opener']]!.identity()],
          isNull,
        );
      }
      expect(accepted[english.identity()]?.audio, 'english-wav');
      expect(
        inspectSharedVoiceProgress(timing, accepted, {
          'spanish-wav',
          'english-wav',
        }).ready,
        {english.identity()},
      );
    },
    skip: packPath == null,
  );
}
