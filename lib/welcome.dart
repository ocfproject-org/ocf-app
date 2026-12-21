// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'app_identity.dart';
import 'l10n/strings.dart';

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

const _tourCopy = {
  'es': (
    title: 'Recorrido breve',
    greeting: 'Te damos la bienvenida a',
    first: 'Empieza con una grabación oficial o crea tu propia sesión. No necesitas crear una cuenta.',
    play: 'Explora las grabaciones oficiales y elige Reproducir la última edición. Guarda para escuchar sin conexión solo si quieres conservar una copia para más tarde.',
    library: 'Añade archivos WAV, FLAC o MP3 de tu dispositivo. El audio importado y las grabaciones se quedan en este dispositivo.',
    create: 'Crea una línea de tiempo con bloques reutilizables o prueba una plantilla de función personal. Graba una sola vez los fragmentos compartidos y vuelve a usarlos.',
    settings: 'Elige Sistema, Claro u Oscuro. Gestiona la caché de audio o elige dónde se guardan las sesiones exportadas.',
    done: 'Listo',
  ),
  'pt-BR': (
    title: 'Tour rápido',
    greeting: 'Boas-vindas ao',
    first: 'Comece com uma gravação oficial ou monte sua própria sessão. Não é preciso criar uma conta.',
    play: 'Explore as gravações oficiais e escolha Reproduzir a edição mais recente. Salve para ouvir offline somente se quiser manter uma cópia para depois.',
    library: 'Adicione arquivos WAV, FLAC ou MP3 do seu dispositivo. Os áudios importados e as gravações ficam neste dispositivo.',
    create: 'Monte uma linha do tempo com blocos reutilizáveis ou teste um modelo de função pessoal. Grave as partes compartilhadas uma vez e reaproveite-as.',
    settings: 'Escolha Sistema, Claro ou Escuro. Gerencie o cache de áudio ou escolha onde salvar as sessões exportadas.',
    done: 'Concluir',
  ),
};

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = ocfStrings(context);
    final copy = _tourCopy[strings.localeName.replaceAll('_', '-')];
    return Scaffold(
      appBar: AppBar(title: Text(copy?.title ?? 'Quick tour')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  copy == null
                      ? 'Welcome to $ocfAppName'
                      : '${copy.greeting} $ocfAppName',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  copy?.first ??
                      'Start with an official recording or make a session of your own. '
                          'There’s no account to create.',
                ),
                const SizedBox(height: 20),
                _TourStep(
                  copy == null ? 'Play' : strings.tabPlay,
                  copy?.play ??
                      'Browse official recordings and choose Play latest. '
                          'Use Keep offline only if you want to save a copy for later.',
                ),
                _TourStep(
                  copy == null ? 'Library' : strings.tabLibrary,
                  copy?.library ??
                      'Add WAV, FLAC or MP3 files from your device. '
                          'Your imported audio and recordings stay on this device.',
                ),
                _TourStep(
                  copy == null ? 'Create' : strings.tabCreate,
                  copy?.create ??
                      'Build a timeline from reusable blocks, or try a Personal '
                          'Function template. Record shared parts once and reuse them.',
                ),
                _TourStep(
                  copy == null ? 'Settings' : strings.tabSettings,
                  copy?.settings ??
                      'Choose System, Light or Dark. Manage the audio cache or '
                          'set where session exports go.',
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(copy?.done ?? 'Done'),
                ),
              ],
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
