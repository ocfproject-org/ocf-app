// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/about.dart';
import 'package:ocf_preview/app_changelog_page.dart';
import 'package:ocf_preview/app_identity.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/project_links.dart';

void main() {
  for (final (locale, labels) in const [
    (Locale('en'), ['Version: ', 'Build number: ', 'Build date (UTC): ', 'Not recorded', 'Copy build details']),
    (Locale('es'), ['Versión: ', 'Número de compilación: ', 'Fecha de compilación (UTC): ', 'No consta', 'Copiar detalles de compilación']),
    (Locale('pt', 'BR'), ['Versão: ', 'Número da compilação: ', 'Data da compilação (UTC): ', 'Não registrado', 'Copiar detalhes da compilação']),
  ]) {
    testWidgets('About copies admitted locale labels and exact build values: $locale', (
      tester,
    ) async {
      const info = AppBuildInfo(version: '0.1.0-alpha.47', dateUtc: '2026-12-03');
      String? captured;
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          captured = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.pumpWidget(MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Scaffold(
          body: ListView(children: [AppBuildInfoCard(load: () async => info)]),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(labels[4]));
      await tester.tap(find.text(labels[4]));
      await tester.pumpAndSettle();
      expect(captured, [
        ocfAppName,
        '${labels[0]}${info.version}',
        '${labels[1]}${labels[3]}',
        '${labels[2]}${info.dateUtc}',
      ].join('\n'));
      if (locale.languageCode == 'en') expect(captured, info.copyText);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'About opens bundled release notes at large text and can return offline',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 480);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: ListView(
              children: [
                AppBuildInfoCard(
                  load: () async =>
                      const AppBuildInfo(version: '0.1.0-alpha.96'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.text('App changelog');
      expect(
        tester.getTopLeft(button).dy,
        greaterThan(tester.getTopLeft(find.text('Version: 0.1.0-alpha.96')).dy),
      );
      await tester.runAsync(() async {
        await tester.tap(button);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        for (var i = 0; i < 30; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
          if (find.text('Latest bundled release').evaluate().isNotEmpty) break;
        }
      });
      await tester.pumpAndSettle();
      expect(find.text('App changelog'), findsOneWidget);
      expect(find.text('Installed version: 0.1.0-alpha.96'), findsOneWidget);
      expect(find.text('Latest bundled release'), findsOneWidget);
      expect(find.text('Unreleased'), findsNothing);
      final installed = find.text(
        '0.1.0-alpha.96 — private preview · 2026-12-06',
      );
      // Real bundled history grows after every published release. Budget
      // enough small drags to traverse all historical rows at 200% text.
      final releaseCount = RegExp(r'^## 0\.1\.0-alpha\.', multiLine: true)
          .allMatches(File('CHANGELOG.md').readAsStringSync()).length;
      Future<void> scrollTo(Finder target) async {
        for (
          var i = 0;
          i < releaseCount * 5 + 50 && target.hitTestable().evaluate().isEmpty;
          i++
        ) {
          await tester.drag(find.byType(ListView), const Offset(0, -100));
          await tester.pumpAndSettle();
        }
        expect(target.hitTestable(), findsOneWidget);
      }

      await scrollTo(installed);
      expect(find.text('Installed version'), findsOneWidget);
      await scrollTo(
        find.textContaining('Record reusable voice prompts', findRichText: true),
      );
      await scrollTo(find.text('Older releases'));
      await scrollTo(find.text('Older releases · GitHub'));
      // The installed private release remains available offline; unrelated
      // private releases are not part of the public-history window.
      final public = publicReleaseHistoryWindow(
        parseReleaseNotes(File('CHANGELOG.md').readAsStringSync()),
      ).notes;
      expect(public.any((note) => note.version == '0.1.0-alpha.95'), isFalse);
      // Choose a real older published chapter beyond the separate recent
      // changes entry, then verify its actual content at large text.
      final olderNote = public.skip(2).firstWhere(
        (note) => note.blocks.any((block) => block.startsWith('• ')),
      );
      final older = find.text(olderNote.title);
      await scrollTo(older);
      await tester.tap(older);
      await tester.pumpAndSettle();
      final bullet = olderNote.blocks.firstWhere((b) => b.startsWith('• '));
      await scrollTo(find.text(bullet.replaceAll('**', ''), findRichText: true));
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Version: 0.1.0-alpha.96'), findsOneWidget);
    },
  );

  testWidgets(
    'About keeps privacy first and contribution links reachable at large text',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 480);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: ListView(
              children: [
                AppBuildInfoCard(load: () async => const AppBuildInfo()),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final source = find.text('Source code and contribute');
      final privacy = find.text('Android app privacy policy');
      expect(
        tester.getTopLeft(privacy).dy,
        lessThan(tester.getTopLeft(source).dy),
      );
      for (var i = 0; i < 8 && source.hitTestable().evaluate().isEmpty; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -145));
        await tester.pumpAndSettle();
      }
      expect(source.hitTestable(), findsOneWidget);
      await tester.tap(source);
      await tester.pumpAndSettle();
      expect(find.byType(ProjectLinksPage), findsOneWidget);
      final repo = find.text('https://github.com/ocfproject-org/ocf-app');
      expect(repo, findsOneWidget);
      final issues = find.text(
        'https://github.com/ocfproject-org/ocf-app/issues',
      );
      for (var i = 0; i < 8 && issues.hitTestable().evaluate().isEmpty; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -145));
        await tester.pumpAndSettle();
      }
      expect(issues.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('About opens the official Discord callout without launching it', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              AppBuildInfoCard(load: () async => const AppBuildInfo()),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('OCF Community Discord'));
    await tester.pumpAndSettle();
    expect(find.text('https://discord.gg/kxW8bKbqr'), findsOneWidget);
    expect(find.text('Open ocf community discord'), findsOneWidget);
    expect(find.text('Copy ocf community discord link'), findsOneWidget);
    expect(find.text('Open app source code'), findsNothing);
  });

  testWidgets(
    'Discord opens and copies only the exact official invite on demand',
    (tester) async {
      final opened = <Uri>[];
      String? copied;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ProjectLinksPage(
            communityOnly: true,
            open: (uri) async {
              opened.add(uri);
              return true;
            },
          ),
        ),
      );
      expect(opened, isEmpty);
      await tester.tap(find.text('Copy ocf community discord link'));
      await tester.pumpAndSettle();
      expect(copied, 'https://discord.gg/kxW8bKbqr');
      expect(opened, isEmpty);
      await tester.tap(find.text('Open ocf community discord'));
      expect(opened.map((uri) => uri.toString()), [
        'https://discord.gg/kxW8bKbqr',
      ]);
    },
  );

  testWidgets('links open only when requested and copy the exact URL offline', (
    tester,
  ) async {
    Uri? opened;
    String? copied;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ProjectLinksPage(
          open: (uri) async {
            opened = uri;
            return false;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(opened, isNull);
    await tester.tap(find.text('Copy app source code link'));
    await tester.pumpAndSettle();
    expect(copied, 'https://github.com/ocfproject-org/ocf-app');
    expect(opened, isNull);
    await tester.ensureVisible(find.text('Open issues and feature requests'));
    await tester.tap(find.text('Open issues and feature requests'));
    await tester.pumpAndSettle();
    expect(
      opened.toString(),
      'https://github.com/ocfproject-org/ocf-app/issues',
    );
    expect(
      find.text('Could not open a browser. Copy the link to open it yourself.'),
      findsOneWidget,
    );
  });

  testWidgets('shows the installed build details and copies them', (
    tester,
  ) async {
    const info = AppBuildInfo(
      version: '0.1.0-alpha.47',
      number: '2047',
      dateUtc: '2026-12-03',
    );
    String? captured;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        captured = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AppBuildInfoCard(load: () async => info)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('About OCF'), findsOneWidget);
    expect(find.text('Version: 0.1.0-alpha.47'), findsOneWidget);
    expect(find.text('Build number: 2047'), findsOneWidget);
    expect(find.text('Build date (UTC): 2026-12-03'), findsOneWidget);
    await tester.tap(find.text('Copy build details'));
    await tester.pumpAndSettle();
    expect(captured, info.copyText);
  });

  testWidgets('About stays available when build metadata cannot be read', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppBuildInfoCard(
            load: () async => throw const FormatException(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('About OCF'), findsOneWidget);
    expect(find.text('Build number: Not recorded'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
