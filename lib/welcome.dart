// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'app_identity.dart';

import 'media.dart';
import 'portable_store_access.dart';

abstract interface class WelcomeStore {
  Future<bool> isDismissed();
  Future<void> dismiss();
}

final class LocalWelcomeStore implements WelcomeStore {
  const LocalWelcomeStore({this.root});

  final Directory? root;
  Future<Directory> _root() async => root ?? (await ManagedLibrary.open()).root;

  @override
  Future<bool> isDismissed() async {
    final folder = await _root();
    return PortableStoreAccess.read(
      folder,
      () => File('${folder.path}/welcome-v1-dismissed').exists(),
    );
  }

  @override
  Future<void> dismiss() async {
    final folder = await _root();
    await PortableStoreAccess.write(folder, () => _dismiss(folder));
  }

  Future<void> _dismiss(Directory folder) async {
    await folder.create(recursive: true);
    final temp = await folder.createTemp('.welcome-');
    try {
      final marker = await File('${temp.path}/dismissed')
          .writeAsString('1\n', flush: true);
      await marker.rename('${folder.path}/welcome-v1-dismissed');
    } finally {
      await temp.delete(recursive: true);
    }
  }
}

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Quick tour')),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Welcome to $ocfAppName',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text(
                'Start with an official recording or make a session of your own. '
                'There’s no account to create.',
              ),
              const SizedBox(height: 20),
              const _TourStep(
                'Play',
                'Browse official recordings and choose Play latest. '
                    'Use Keep offline only if you want to save a copy for later.',
              ),
              const _TourStep(
                'Library',
                'Add WAV, FLAC or MP3 files from your device. '
                    'Your imported audio and recordings stay on this device.',
              ),
              const _TourStep(
                'Create',
                'Build a timeline from reusable blocks, or try a Personal '
                    'Function template. Record shared parts once and reuse them.',
              ),
              const _TourStep(
                'Settings',
                'Choose System, Light or Dark. Manage the audio cache or '
                    'set where session exports go.',
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Done'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _TourStep extends StatelessWidget {
  const _TourStep(this.title, this.body);

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        const SizedBox(height: 4),
        Text(body),
      ],
    ),
  );
}
