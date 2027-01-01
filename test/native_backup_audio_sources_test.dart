// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/audio_sources/private_assets.dart';
import 'package:ocf_preview/native_backup_snapshot.dart';
import 'package:ocf_preview/native_backup_archive.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/native_backup_selection.dart';
import 'package:ocf_preview/audio_sources/source_backup_payload.dart';

void main() {
  test('encrypted source payload travels through full native backup and review into pending restore', () async {
    final root=await Directory.systemTemp.createTemp('ocf-source-envelope-');
    addTearDown(()=>root.delete(recursive:true));
    final source=await Directory('${root.path}/source').create();
    final target=await Directory('${root.path}/target').create();
    final work=await Directory('${root.path}/work').create();
    final opaque=<int>[79,67,70,83,82,67,48,49,...List<int>.filled(45,7)];
    // Never re-export the encrypted pending import from the live root.
    await File('${source.path}/${SourceBackupPayload.archivePath}').writeAsBytes(opaque);
    final empty=await NativeBackupSnapshot.capture(source:source,workParent:work);
    expect(empty.inventory.entries,isEmpty);
    final captured=await NativeBackupSnapshot.capture(source:source,workParent:work,
      categories:{BackupCategory.settings},captureSources:()async=>opaque);
    expect(captured.inventory.entries.keys,{SourceBackupPayload.archivePath});
    await captured.inventory.verifyStage(captured.stage);
    final artifact=await NativeBackupArchive.writeVerified(payload:captured.stage,
      inventory:captured.inventory,workParent:work);
    final incoming=await prepareNativeRestore(archive:artifact.file,target:target,
      workParent:work,inspectAudio:(_)async=>throw StateError('no media'));
    expect(incoming.groups.single.id,SourceBackupPayload.archivePath);
    await incoming.apply();
    expect(await File('${target.path}/${SourceBackupPayload.archivePath}').readAsBytes(),opaque);
    await incoming.dispose();
    final excluded=await NativeBackupSnapshot.capture(source:source,workParent:work,
      categories:{BackupCategory.sessions},captureSources:()async=>throw StateError('not selected'));
    expect(excluded.inventory.entries,isEmpty);
    await expectLater(NativeBackupSnapshot.capture(source:source,workParent:work,
      captureSources:()async=>[1,2,3]),throwsFormatException);
  });

  test('actual snapshot includes expressly saved source audio and sidecars, excludes private markers', () async {
    final root = await Directory.systemTemp.createTemp('ocf-private-backup-');
    addTearDown(() => root.delete(recursive: true));
    final work = await Directory('${root.path}/work').create();
    final media = await Directory('${root.path}/media').create();
    Future<String> asset(String content, String title) async {
      final bytes = utf8.encode(content);
      final key = '${sha256.convert(bytes)}.wav';
      await File('${media.path}/$key').writeAsBytes(bytes);
      await File('${media.path}/$key.json').writeAsString(jsonEncode({'title': title}));
      return key;
    }
    final restricted = await asset('synthetic restricted bytes', 'Synthetic private name');
    final ordinary = await asset('synthetic ordinary bytes', 'Synthetic local name');
    await PrivateSourceAssets.mark(root, restricted);
    final snapshot = await NativeBackupSnapshot.capture(source: root, workParent: work);
    expect(snapshot.inventory.entries.keys.toSet(), {
      'media/$ordinary', 'media/$ordinary.json',
      'media/$restricted', 'media/$restricted.json',
    });
    await snapshot.inventory.verifyStage(snapshot.stage);
    expect(await File('${snapshot.stage.path}/media/$restricted').readAsString(), 'synthetic restricted bytes');
    expect(await File('${snapshot.stage.path}/media/$restricted.json').exists(), isTrue);
    expect(await Directory('${snapshot.stage.path}/${PrivateSourceAssets.directory}').exists(), isFalse);
    expect(await File('${media.path}/$restricted').readAsString(), 'synthetic restricted bytes');
    expect(await PrivateSourceAssets.read(root), {restricted});
  });

  test('private provenance is not a portable archive entry', () async {
    final root = await Directory.systemTemp.createTemp('ocf-private-backup-');
    addTearDown(() => root.delete(recursive: true));
    final work = await Directory('${root.path}/work').create();
    await File('${root.path}/${PrivateSourceAssets.directory}').writeAsString('synthetic damage');
    final snapshot = await NativeBackupSnapshot.capture(source: root, workParent: work);
    expect(snapshot.inventory.entries, isEmpty);
    await snapshot.inventory.verifyStage(snapshot.stage);
  });
}
