// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/energy_bar_audio.dart';
import 'package:ocf_preview/guided_preference_transfer.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/native_backup_inventory.dart';
import 'package:ocf_preview/paths_model.dart';
import 'package:ocf_preview/stillwater_labs.dart';
import 'package:ocf_preview/visual_guided_pacing.dart';
import 'package:ocf_preview/visual_practice_centers.dart';
import 'package:ocf_preview/visual_practice_labs.dart';
import 'package:ocf_preview/visual_practice_modules.dart';

GuidedPreferenceBundle bundle(Map<String, Object?> records) =>
    GuidedPreferenceBundle.decode(
      jsonEncode({
        'format': 'ocf-guided-preferences',
        'version': 1,
        'preferences': records,
      }),
    );
GuidedPreferenceTransfer transfer(
  Directory root, {
  Set<String> takes = const {},
}) => GuidedPreferenceTransfer(ManagedLibrary(root), acceptedTakeKeys: takes);
Future<LocalAudio> fixture(
  Directory root,
  MediaRole role,
  List<int> bytes, {
  MediaOrigin? origin,
}) async {
  final media = await Directory('${root.path}/media').create(recursive: true);
  final row = LocalAudio(
    sha256.convert(bytes).toString(),
    'wav',
    'Synthetic $role',
    role,
    2,
    null,
    null,
    origin,
  );
  await File('${media.path}/${row.key}').writeAsBytes(bytes);
  await File('${media.path}/${row.key}.json')
      .writeAsString(jsonEncode(row.toJson()));
  return row;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory old, current;
  setUp(() async {
    old = await Directory.systemTemp.createTemp('ocf-guide-old-synthetic-');
    current = await Directory.systemTemp.createTemp(
      'ocf-guide-current-synthetic-',
    );
  });
  tearDown(() async {
    await old.delete(recursive: true);
    await current.delete(recursive: true);
  });
  test('all 22 preference slots round-trip and preserve selected audio roles, no raw content or ordinary backups', () async {
    final bed = await fixture(old, MediaRole.signalBed, [1, 2, 3]);
    final voice = await fixture(old, MediaRole.narration, [4, 5, 6]);
    final ambience = await fixture(old, MediaRole.ambience, [7, 8, 9]);
    await fixture(current, MediaRole.signalBed, [1, 2, 3]);
    await fixture(current, MediaRole.narration, [4, 5, 6]);
    await fixture(current, MediaRole.ambience, [7, 8, 9]);
    await LocalVisualPracticePreferences(old).save(
      const VisualPracticePreferences(
        color: BallColor.lilac,
        density: .2,
        motion: false,
      ),
    );
    await LocalModulePreferences(old).saveBox(const BoxChoices(motion: false));
    await LocalModulePreferences(old)
        .saveRebal(const RebalChoices(size: RebalSize.spacious, motion: false));
    await LocalCenterPreferences(old).save(CenterPreferences(motion: true));
    await LocalStillwaterAppearance(old)
        .save(const StillwaterAppearance(labels: false, speed: 1.2));
    await PathsMapStore(old).save(PathsMap(duration: 1800, loop: false));
    for (final s in ['box', 'trip']) {
      await File('${old.path}/labs-light-box-$s-motion-v1.json')
          .writeAsString(jsonEncode({'schema': 1, 'reduce': true}));
    }
    for (final s in GuidedPracticeScene.values) {
      await GuidedPracticePacingStore(
        old,
        s,
      ).save(const GuidedPracticePacing(seconds: 900, loop: false));
    }
    final audio = EnergyBarAudioPreferences(
      bedKey: bed.key,
      narrationKey: voice.key,
      ambienceKey: ambience.key,
      bedGain: .3,
      narrationGain: .8,
      ambienceGain: .4,
      masterGain: .7,
      durationSeconds: 120,
    );
    for (final s in VisualAudioScene.values) {
      await EnergyBarAudioStore(old, scene: s).save(audio);
    }
    await File('${old.path}/unrelated-personal-design.json')
        .writeAsString('private-test-marker');
    await File('${current.path}/appearance-v1.txt').writeAsString('light');
    final exported = await transfer(old).snapshot();
    expect(exported.ids, hasLength(22));
    expect(exported.encode(), isNot(contains('private-test-marker')));
    expect(exported.encode(), isNot(contains(old.path)));
    expect(exported.encode(), isNot(contains('Synthetic')));
    expect((await transfer(current).snapshot()).ids, isEmpty);
    final reviewed = await transfer(current)
        .review(GuidedPreferenceBundle.decode(exported.encode()));
    expect(
      reviewed.every((r) => r.status == GuidedTransferStatus.newPreference),
      isTrue,
    );
    expect(await transfer(current).merge(exported, exported.ids), 22);
    expect((await transfer(current).snapshot()).encode(), exported.encode());
    expect(
      await File('${current.path}/appearance-v1.txt').readAsString(),
      'light',
    );
    expect(
      await File('${current.path}/unrelated-personal-design.json').exists(),
      isFalse,
    );
    expect(
      (await transfer(current).review(exported))
          .every((r) => r.status == GuidedTransferStatus.unchanged),
      isTrue,
    );
    expect(
      NativeBackupInventory.maxFileSize('stillwater-appearance-v1.json'),
      isNull,
    );
    expect(NativeBackupInventory.maxFileSize('appearance-v1.txt'), 16);
  });
  test('legacy prefs normalize but current, legacy and redirected targets are preserved', () async {
    final legacy = const RebalChoices(size: RebalSize.spacious).toJson()
      ..['schema'] = 1
      ..remove('scene');
    final legacyFile = await File('${old.path}/visual-rebal-labs-v1.json')
        .writeAsString(jsonEncode(legacy));
    final exported = await transfer(old).snapshot();
    expect(exported.ids, {'rebal'});
    expect(
      (jsonDecode(exported.encode())['preferences']['rebal']['schema']),
      2,
    );
    final kept = await File('${current.path}/visual-rebal-labs-v1.json')
        .writeAsString(
          jsonEncode(
            const RebalChoices(size: RebalSize.close).toJson()
              ..['schema'] = 1
              ..remove('scene'),
          ),
        );
    final before = await kept.readAsString();
    final review = await transfer(current).review(exported);
    expect(review.single.status, GuidedTransferStatus.existingPreference);
    await expectLater(
      transfer(current).merge(exported, {'rebal'}),
      throwsFormatException,
    );
    expect(await kept.readAsString(), before);
    expect(
      await File('${current.path}/visual-rebal-labs-v2.json').exists(),
      isFalse,
    );
    expect(await legacyFile.readAsString(), jsonEncode(legacy));
    if (!Platform.isWindows) {
      final redirect = Link('${current.path}/stillwater-appearance-v1.json');
      await redirect.create(legacyFile.path);
      final b = bundle({'stillwater': const StillwaterAppearance().toJson()});
      expect(
        (await transfer(current).review(b)).single.status,
        GuidedTransferStatus.existingPreference,
      );
      await expectLater(
        transfer(current).merge(b, {'stillwater'}),
        throwsFormatException,
      );
      expect(await redirect.target(), legacyFile.path);
    }
  });
  test('missing, wrong role, changed bytes and scripted take block import, eligible exact file permits later retry', () async {
    final row = await fixture(old, MediaRole.narration, [4, 5, 6]);
    final b = bundle({
      'audio.stillwater': EnergyBarAudioPreferences(narrationKey: row.key)
          .toJson(),
      'pacing.energyBall': jsonDecode(
        const GuidedPracticePacing(seconds: 120).encode(),
      ),
    });
    expect((await transfer(current).review(b)).first.missingRoles, {
      MediaRole.narration,
    });
    await fixture(current, MediaRole.ambience, [4, 5, 6]);
    expect(
      (await transfer(current).review(b)).first.status,
      GuidedTransferStatus.missingAudio,
    );
    await expectLater(transfer(current).merge(b, b.ids), throwsFormatException);
    expect(
      await File('${current.path}/labs-paced-energyBall-v1.json').exists(),
      isFalse,
    );
    await fixture(current, MediaRole.narration, [
      4,
      5,
      6,
    ], origin: MediaOrigin.templateTake);
    expect(
      (await transfer(current).review(b)).first.status,
      GuidedTransferStatus.missingAudio,
    );
    await fixture(current, MediaRole.narration, [4, 5, 6]);
    expect(
      (await transfer(current, takes: {row.key}).review(b)).first.status,
      GuidedTransferStatus.missingAudio,
    );
    final file = File('${current.path}/media/${row.key}');
    await file.writeAsBytes([8, 8, 8]);
    expect(
      (await transfer(current).review(b)).first.status,
      GuidedTransferStatus.missingAudio,
    );
    await file.writeAsBytes([4, 5, 6]);
    expect(
      (await transfer(current).review(b)).first.status,
      GuidedTransferStatus.newPreference,
    );
    expect(await transfer(current).merge(b, b.ids), 2);
    expect(
      (await EnergyBarAudioStore(
        current,
        scene: VisualAudioScene.stillwater,
      ).load()).narrationKey,
      row.key,
    );
  });
  test('strict invalid schema, arbitrary file IDs, malformed defaults, unknown field and unbounded payload fail', () {
    for (final rows in <Map<String, Object?>>[
      {'../../outside': {}},
      {
        'energyBall': {'schema': 1},
      },
      {
        'pacing.energyBall': {'schema': 1, 'seconds': 10, 'loop': true},
      },
      {
        'motion.box': {'schema': 1, 'reduce': false, 'path': '/private'},
      },
      {
        'audio.stillwater': {'schema': 2, 'bed': '/private/file'},
      },
      {
        'stillwater': {
          ...const StillwaterAppearance().toJson(),
          'assetUrl': 'https://example.invalid',
        },
      },
    ]) {
      expect(
        () => bundle(rows),
        throwsA(anyOf(isA<FormatException>(), isA<TypeError>())),
      );
    }
    expect(
      () => GuidedPreferenceBundle.decode('x' * (guidedPreferenceMaxBytes + 1)),
      throwsFormatException,
    );
    expect(
      () => GuidedPreferenceBundle.decode(
        '{"format":"ocf-guided-preferences","version":1.0,"preferences":{}}',
      ),
      throwsFormatException,
    );
  });
  test(
    'review must be repeated if existing data appears before confirmed merge',
    () async {
      final b = bundle({
        'pacing.energyBall': jsonDecode(
          const GuidedPracticePacing(seconds: 120).encode(),
        ),
      });
      expect(
        (await transfer(current).review(b)).single.status,
        GuidedTransferStatus.newPreference,
      );
      await GuidedPracticePacingStore(
        current,
        GuidedPracticeScene.energyBall,
      ).save(const GuidedPracticePacing(seconds: 600));
      await expectLater(
        transfer(current).merge(b, b.ids),
        throwsFormatException,
      );
      expect(
        (await GuidedPracticePacingStore(
          current,
          GuidedPracticeScene.energyBall,
        ).load()).seconds,
        600,
      );
    },
  );
}
