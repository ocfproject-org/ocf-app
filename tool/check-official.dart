// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/official.dart';

Future<void> main(List<String> args) async {
  if (args.isEmpty ||
      args.length > 2 ||
      args.length == 2 && args[1] != '--offline') {
    throw ArgumentError('Usage: check-official.dart TEST_ROOT [--offline]');
  }
  final root = Directory(args.first);
  final offline = args.length == 2;
  if (!offline) {
    final transfer = OfficialTransfer();
    try {
      final offer = await transfer.check(root);
      final file = await transfer.pin(root, offer);
      stdout.writeln('${offer.title}: ${offer.tag} ${offer.assetId}');
      stdout.writeln(
        '${await file.length()} verified bytes; SHA-256 ${offer.sha}',
      );
    } finally {
      transfer.close();
    }
  }
  // Reads only local metadata and bytes in this path.
  final saved = await OfficialTransfer.cachedOffer(root);
  if (saved == null) throw StateError('No stored official audio identity');
  final file = await OfficialTransfer.verifiedOfflineFile(root, saved);
  stdout.writeln(
    'Opened and decoded ${saved.assetId} at ${await file.length()} verified bytes without a download client.',
  );
  if (offline) {
    final engine = NativeEngine();
    try {
      engine.playFile(file.path, false, 2, .1);
      for (var i = 0; i < 250; i++) {
        if (engine.state == PlaybackState.expired) {
          stdout.writeln('The native playback route reached its deadline.');
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      throw StateError('Offline playback did not reach its deadline.');
    } finally {
      engine.dispose();
    }
  }
}
