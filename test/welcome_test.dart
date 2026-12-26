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
        'Browse official recordings, open Favorites for saved recording, timeline and Quick Play shortcuts, or use Quick Play for Focus beds and your own audio, with optional looping and background sounds. Where available, open Visualizer from Now Playing. Keep offline saves a copy for later. Adjust the source and background levels independently. Choose a custom background file or one of the built-in sounds.',
        'Library',
        'Add WAV, FLAC, MP3 or M4A files from your device. Android and Linux also accept compatible OGG files. M4A and OGG are decoded locally into WAV and can use more storage. Reuse recordings in custom sessions or affirmations. Your imported audio and recordings stay on this device.',
        'Create',
        'Build a timeline with reusable blocks, optional background sounds, transition sounds, bed fades, an optional end fade, and timed silent blocks. New bed-backed blocks loop by default. Build an editable Focus journey with guided preparation, or create and share your own custom OCF function. A Personal Function template lets you record shared parts once to reuse them.',
        'Settings',
        'Choose appearance or app language if available. Manage audio downloads, practice reminders, backups and session exports. GitHub previews can check for updates from About OCF; store installations update through their store.',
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
        'Explora grabaciones oficiales, abre Favoritas para acceder a grabaciones, secuencias y configuraciones de Reproducción rápida guardadas o usa Reproducción rápida con bases de Focus y tu propio audio, con repetición y sonidos de fondo opcionales. Cuando esté disponible, abre Visualizador desde En reproducción. Guarda para escuchar sin conexión si quieres conservar una copia. Ajusta los niveles del audio principal y del fondo por separado. Elige un archivo de fondo personalizado o uno de los sonidos incluidos.',
        'Biblioteca',
        'Añade archivos WAV, FLAC, MP3 o M4A de tu dispositivo. Android y Linux también aceptan archivos OGG compatibles. M4A y OGG se decodifican localmente a WAV y pueden ocupar más espacio. Reutiliza grabaciones en sesiones personalizadas o afirmaciones. El audio importado y las grabaciones se quedan en este dispositivo.',
        'Crear',
        'Crea una secuencia con bloques reutilizables, sonidos de fondo opcionales, sonidos de transición, fundidos entre bases, un fundido final opcional y bloques en silencio con duración fija. Las bases de los bloques nuevos se repiten de forma predeterminada. Construye un recorrido Focus editable con preparación guiada, o crea y comparte tu propia función OCF personalizada. Una plantilla de función personal te permite grabar los fragmentos compartidos una sola vez para reutilizarlos.',
        'Ajustes',
        'Elige la apariencia o el idioma de la app si está disponible. Gestiona descargas, recordatorios, copias de seguridad y exportaciones. Las versiones Preview de GitHub pueden buscar actualizaciones en Acerca de OCF; las instaladas desde una tienda se actualizan allí.',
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
        'Explore gravações oficiais, abra Favoritas para acessar gravações, sequências e configurações de Reprodução rápida salvas ou use Reprodução rápida com bases de Focus e seus próprios áudios, com repetição e sons de fundo opcionais. Quando disponível, abra o Visualizador em Em reprodução. Salve para ouvir offline se quiser manter uma cópia. Ajuste os níveis do áudio principal e do som de fundo separadamente. Escolha um arquivo de fundo personalizado ou um dos sons incluídos.',
        'Biblioteca',
        'Adicione arquivos WAV, FLAC, MP3 ou M4A do seu dispositivo. Android e Linux também aceitam arquivos OGG compatíveis. M4A e OGG são decodificados localmente em WAV e podem ocupar mais espaço. Reaproveite gravações em sessões personalizadas ou afirmações. Os áudios importados e as gravações ficam neste dispositivo.',
        'Criar',
        'Monte uma sequência com blocos reutilizáveis, sons de fundo opcionais, sons de transição, transições entre bases, fade final opcional e blocos silenciosos com duração fixa. As bases dos novos blocos se repetem por padrão. Crie uma jornada Focus editável com preparação guiada, ou crie e compartilhe sua própria função OCF personalizada. Um modelo de função pessoal permite gravar as partes compartilhadas uma vez para reaproveitá-las.',
        'Configurações',
        'Escolha a aparência ou o idioma do app se estiver disponível. Gerencie downloads, lembretes, backups e exportações. As versões Preview do GitHub podem verificar atualizações em Sobre o OCF; as instalações de uma loja são atualizadas por ela.',
        'Concluir',
      ],
    ),
    (
      Locale('fr'),
      [
        'Visite rapide',
        'Bienvenue dans $ocfAppName',
        'Commencez par un enregistrement officiel ou créez votre propre session. Aucun compte à créer.',
        'Écouter',
        'Parcourez les enregistrements officiels, ouvrez Favoris pour retrouver des enregistrements, chronologies et configurations de Lecture rapide enregistrés ou utilisez la Lecture rapide pour les fonds sonores Focus et vos propres fichiers audio, avec répétition et fonds sonores facultatifs. Lorsqu’il est disponible, ouvrez le Visualiseur depuis Lecture en cours. Garder hors ligne enregistre une copie pour plus tard. Réglez séparément les niveaux de l’audio principal et du fond sonore. Choisissez un fichier audio de fond personnalisé ou l’un des sons intégrés.',
        'Bibliothèque',
        'Ajoutez des fichiers WAV, FLAC, MP3 ou M4A depuis votre appareil. Android et Linux acceptent aussi les fichiers OGG compatibles. M4A et OGG sont décodés localement en WAV et peuvent occuper plus d’espace. Réutilisez les enregistrements dans des sessions personnalisées ou des affirmations. Vos fichiers audio importés et vos enregistrements restent sur cet appareil.',
        'Créer',
        'Construisez une chronologie avec des blocs réutilisables, des fonds sonores facultatifs, des sons de transition, des fondus entre fonds sonores, un fondu final facultatif et des blocs silencieux à durée définie. Les fonds sonores des nouveaux blocs sont répétés par défaut. Construisez un parcours Focus modifiable avec préparation guidée, ou créez et partagez votre propre fonction OCF personnalisée. Un modèle de fonction personnelle vous permet d’enregistrer une fois les parties communes pour les réutiliser.',
        'Paramètres',
        'Choisissez l’apparence ou la langue de l’application si elle est disponible. Gérez les téléchargements audio, les rappels de pratique, les sauvegardes et les exportations de sessions. Les versions Preview de GitHub peuvent vérifier les mises à jour depuis À propos d’OCF ; les installations issues de boutiques d’applications se mettent à jour via leur boutique.',
        'Terminé',
      ],
    ),
    (
      Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
      [
        '快速导览',
        '欢迎使用 $ocfAppName',
        '从官方录音开始，或制作自己的会话。无需创建账户。',
        '播放',
        '浏览官方录音，打开收藏以查看已保存的录音、时间线和快速播放配置快捷方式，或使用快速播放来播放 Focus 声底和自己的音频，并可选择循环和背景声音。在支持的平台上，可从正在播放打开可视化器。保存离线副本以便稍后收听。独立调整音频源和背景音量。选择自定义背景文件或内置声音。',
        '媒体库',
        '从设备添加 WAV、FLAC、MP3 或 M4A 文件。Android 和 Linux 也接受兼容的 OGG 文件。M4A 和 OGG 在本地解码为 WAV，可能占用更多存储空间。在自定义会话或肯定语中重复使用录音。导入的音频和录音保留在此设备上。',
        '创建',
        '使用可重复使用的区块制作时间线，并可选择背景声音、过渡音、声底淡化、结束淡化和定时静默区块。新的带声底区块默认循环播放。制作带引导准备的可编辑 Focus 旅程，或创建并分享您自己的自定义 OCF 功能。使用个人功能模板可录制共享部分一次并反复使用。',
        '设置',
        '选择外观或应用语言（如可用）。管理音频下载、练习提醒、备份和会话导出。GitHub 预览版可从关于 OCF 检查更新；商店安装的版本通过对应商店更新。',
        '完成',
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
