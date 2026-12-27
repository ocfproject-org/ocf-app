// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'app_identity.dart';

import 'l10n/strings.dart';
import 'media.dart';
import 'portable_store_access.dart';
import 'tv_presentation.dart';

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
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    return Scaffold(
      appBar: AppBar(title: Text(copy.tourTitle)),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: TelevisionReaderScroll(
              label: copy.tourTitle,
              child: ListView(
              primary: MediaQuery.navigationModeOf(context) == NavigationMode.directional
                  ? true
                  : null,
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  copy.tourGreeting(ocfAppName),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(copy.tourIntroduction),
                const SizedBox(height: 20),
                _TourStep(copy.tabPlay, copy.tourPlayBody),
                _TourStep(copy.tabLibrary, copy.tourLibraryBody),
                _TourStep(copy.tabCreate, copy.tourCreateBody),
                _TourStep(copy.tabSettings, copy.tourSettingsBody),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(copy.libraryDone),
                ),
              ],
              ),
            ),
          ),
        ),
      ),
    );
  }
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
