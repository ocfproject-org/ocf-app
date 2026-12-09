// Hosted Apple verification entrypoint only. Never use as a distributable app.
import 'dart:io';

import 'package:flutter/widgets.dart';

import '../lib/media.dart';

const _bundle = 'org.ocfproject.ocfPreview';
const _payload = 'ocf-apple-managed-storage-v1';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox.shrink());
  await _report('OCF_APPLE_STORAGE_DART_STARTED');
  try {
    if (!Platform.isIOS && !Platform.isMacOS) {
      throw StateError('This probe requires an Apple runner.');
    }
    final library = await ManagedLibrary.open();
    if (!identical(library, await ManagedLibrary.open())) {
      throw StateError('The startup root/cache changed during the launch.');
    }
    final native = await ManagedLibrary.channel.invokeMethod<String>('appData');
    if (native == null ||
        !native.endsWith('/Library/Application Support/$_bundle') ||
        await Directory(native).resolveSymbolicLinks() != library.root.path) {
      throw StateError('The native bridge did not resolve Application Support.');
    }
    final root = library.root.path;
    if (Platform.isMacOS &&
        (!root.contains('/Containers/$_bundle/Data/') ||
            !await File('$root/.ocf-app-in-use').exists())) {
      throw StateError('Expected sandbox and storage lease.');
    }
    await library.list();
    final fixture = Directory('$root/.ocf-hosted-apple-storage-probe');
    final seed = File('${fixture.path}/write-read.txt');
    if (await seed.exists()) {
      if (await seed.readAsString() != _payload) {
        throw StateError('Fixture did not survive a complete restart.');
      }
      await seed.delete();
      await fixture.delete();
      await _report('OCF_APPLE_STORAGE_RELAUNCH_PASS');
    } else {
      await fixture.create();
      await seed.writeAsString(_payload, flush: true);
      if (await seed.readAsString() != _payload) {
        throw StateError('The new fixture could not be read back.');
      }
      await _report('OCF_APPLE_STORAGE_COLD_PASS');
    }
  } catch (error) {
    await _report('OCF_APPLE_STORAGE_FAILED: $error');
  }
}

Future<void> _report(String line) async {
  debugPrint(line);
  if (Platform.isIOS) {
    await File('${Directory.systemTemp.path}/ocf-apple-storage-receipt.txt')
        .writeAsString('$line\n', mode: FileMode.append, flush: true);
  }
}
