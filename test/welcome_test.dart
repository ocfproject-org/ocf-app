// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/app_identity.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/welcome.dart';

class _MemoryWelcome implements WelcomeStore {
  bool dismissed = false;
  bool failSave = false;

  @override
  Future<bool> isDismissed() async => dismissed;

  @override
  Future<void> dismiss() async {
    if (failSave) throw const FileSystemException('test failure');
    dismissed = true;
  }
}

OcfPreview _app(WelcomeStore store) => OcfPreview(
  welcome: store,
  createEngine: () => throw StateError('Not needed to show the tour'),
);

void main() {
  for (final (locale, expected) in const [
    (
      Locale('en'),
      [
        'Quick tour',
        'Welcome to $ocfAppName',
        'Start with an official recording or make a session of your own. There’s no account to create.',
        'Play',
        'Browse official recordings and choose Play latest. Use Keep offline only if you want to save a copy for later.',
        'Library',
        'Add WAV, FLAC or MP3 files from your device. Your imported audio and recordings stay on this device.',
        'Create',
        'Build a timeline from reusable blocks, or try a Personal Function template. Record shared parts once and reuse them.',
        'Settings',
        'Choose System, Light or Dark. Manage the audio cache or set where session exports go.',
        'Done',
      ],
    ),
    (
      Locale('es'),
      [
        'Recorrido breve',
        'Te damos la bienvenida a $ocfAppName',
        'Empieza con una grabación oficial o crea tu propia sesión. No necesitas crear una cuenta.',
        'Escuchar',
        'Explora las grabaciones oficiales y elige Reproducir la última edición. Guarda para escuchar sin conexión solo si quieres conservar una copia para más tarde.',
        'Biblioteca',
        'Añade archivos WAV, FLAC o MP3 de tu dispositivo. El audio importado y las grabaciones se quedan en este dispositivo.',
        'Crear',
        'Crea una línea de tiempo con bloques reutilizables o prueba una plantilla de función personal. Graba una sola vez los fragmentos compartidos y vuelve a usarlos.',
        'Ajustes',
        'Elige Sistema, Claro u Oscuro. Gestiona la caché de audio o elige dónde se guardan las sesiones exportadas.',
        'Listo',
      ],
    ),
    (
      Locale('pt', 'BR'),
      [
        'Tour rápido',
        'Boas-vindas ao $ocfAppName',
        'Comece com uma gravação oficial ou monte sua própria sessão. Não é preciso criar uma conta.',
        'Ouvir',
        'Explore as gravações oficiais e escolha Reproduzir a edição mais recente. Salve para ouvir offline somente se quiser manter uma cópia para depois.',
        'Biblioteca',
        'Adicione arquivos WAV, FLAC ou MP3 do seu dispositivo. Os áudios importados e as gravações ficam neste dispositivo.',
        'Criar',
        'Monte uma linha do tempo com blocos reutilizáveis ou teste um modelo de função pessoal. Grave as partes compartilhadas uma vez e reaproveite-as.',
        'Configurações',
        'Escolha Sistema, Claro ou Escuro. Gerencie o cache de áudio ou escolha onde salvar as sessões exportadas.',
        'Concluir',
      ],
    ),
  ]) {
    testWidgets('Quick Tour shows every translated section and closes: $locale', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(400, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      bool? completed;
      await tester.pumpWidget(MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                completed = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(builder: (_) => const WelcomePage()),
                );
              },
              child: const Text('Test route'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Test route'));
      await tester.pumpAndSettle();
      expect(find.text(expected.first), findsOneWidget);
      for (final text in expected.skip(1)) {
        final target = find.text(text);
        if (target.evaluate().isEmpty) {
          await tester.scrollUntilVisible(target, 120,
              scrollable: find.byType(Scrollable).first);
        }
        expect(target, findsOneWidget);
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
      }
      final button = find.widgetWithText(FilledButton, expected.last);
      expect(button.hitTestable(), findsOneWidget);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(completed, isTrue);
      expect(find.byType(WelcomePage), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (layout, width) in [('compact', 380.0), ('wide', 800.0)]) {
    testWidgets('system Back from Settings returns to Play ($layout)', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_app(_MemoryWelcome()..dismissed = true));
      await tester.pumpAndSettle();
      expect(
        find.byType(NavigationRail),
        width > 640 ? findsOneWidget : findsNothing,
      );
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Open quick tour'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Browse official recordings'), findsOneWidget);
    });
  }

  test(
    'local marker starts absent and persists independently of the store',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-welcome-test-');
      addTearDown(() => root.delete(recursive: true));
      final store = LocalWelcomeStore(root: root);
      expect(await store.isDismissed(), isFalse);
      await store.dismiss();
      await store.dismiss();
      expect(await LocalWelcomeStore(root: root).isDismissed(), isTrue);
      expect(await root.list().length, 1);
    },
  );

  testWidgets('tour is optional and stays reopenable after completion', (
    tester,
  ) async {
    final store = _MemoryWelcome();
    await tester.pumpWidget(_app(store));
    await tester.pumpAndSettle();
    expect(find.text('Browse official recordings'), findsOneWidget);
    expect(find.text('Take a quick tour'), findsOneWidget);
    await tester.tap(find.text('Take a quick tour'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to OCF Preview'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(store.dismissed, isFalse);

    await tester.tap(find.text('Take a quick tour'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Done'), 150);
    await tester.ensureVisible(find.text('Done'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(store.dismissed, isTrue);
    expect(find.text('Take a quick tour'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(store));
    await tester.pumpAndSettle();
    expect(find.text('Take a quick tour'), findsNothing);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open quick tour'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to OCF Preview'), findsOneWidget);
  });

  testWidgets('failed dismissal is visible and retryable', (tester) async {
    final store = _MemoryWelcome()..failSave = true;
    await tester.pumpWidget(_app(store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();
    expect(find.text('Could not save your choice. Try again.'), findsOneWidget);
    expect(find.text('Browse official recordings'), findsOneWidget);
    store.failSave = false;
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();
    expect(find.text('Take a quick tour'), findsNothing);
  });

  testWidgets('tour Done is tappable with large text and system navigation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: 48);
    tester.binding.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(
      tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
    );
    await tester.pumpWidget(const MaterialApp(home: WelcomePage()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Done'), 150);
    await tester.ensureVisible(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Done').hitTestable(), findsOneWidget);
    expect(
      tester.getBottomLeft(find.byType(FilledButton)).dy,
      lessThanOrEqualTo(432),
    );
    expect(tester.takeException(), isNull);
  });
}
