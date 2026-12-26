// SPDX-License-Identifier: Apache-2.0
// Explicit read-only source proof; do not expose or activate a renderer.
import 'dart:io';

import 'package:ocf_preview/portable_original_pack_verifier.dart';

Future<void> main(List<String> args) async {
  if (args.length != 1) {
    stderr.writeln('Pass a trusted app-private visualizer cache root');
    exitCode = 2;
    return;
  }
  try {
    final catalog = await verifyPortableOriginalPack(Directory(args.single));
    stdout.writeln(
      'PINNED_ORIGINAL_PACK_VERIFY_PASS presets=${catalog.presetNames.length} textures=${catalog.textureCount} manifest=${catalog.manifestSha256} source-only no renderer',
    );
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exitCode = 1;
  }
}
