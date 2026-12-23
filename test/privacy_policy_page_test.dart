// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/about.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/privacy_policy_page.dart';

void main() {
  testWidgets('About opens the bundled policy, scrolls, and returns', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(375, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const asset = 'assets/legal/android-privacy.md';
    final bundled = File(asset).readAsBytesSync();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      if (message == null) return null;
      final name = utf8.decode(
        message.buffer.asUint8List(
          message.offsetInBytes,
          message.lengthInBytes,
        ),
      );
      return name == asset ? ByteData.sublistView(bundled) : null;
    });
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: AppBuildInfoCard(load: () async => const AppBuildInfo()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final policy = find.text('Android app privacy policy');
    await tester.ensureVisible(policy);
    await tester.pumpAndSettle();
    await tester.tap(policy);
    await tester.pumpAndSettle();
    expect(
      find.text('Open Consciousness Functions Android app privacy policy'),
      findsOneWidget,
    );
    final contact = find.byWidgetPredicate(
      (widget) =>
          widget is SelectableText &&
          widget.data == 'Contact: ocf-app@ocfproject.org',
    );
    final list = find.byType(ListView);
    final scrollable = find
        .descendant(of: list, matching: find.byType(Scrollable))
        .first;
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.maxScrollExtent, greaterThan(0));
    for (var index = 0; index < 30 && contact.evaluate().isEmpty; index++) {
      final topLeft = tester.getTopLeft(list);
      await tester.dragFrom(
        topLeft + const Offset(9, 400),
        const Offset(0, -320),
      );
      await tester.pumpAndSettle();
    }
    expect(contact, findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('About OCF'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('locale change waits for the newly requested privacy policy', (tester) async {
    const spanish = 'assets/legal/android-privacy-es.md';
    const portuguese = 'assets/legal/android-privacy-pt-BR.md';
    final files = {
      spanish: File(spanish).readAsBytesSync(),
      portuguese: File(portuguese).readAsBytesSync(),
    };
    final pending = Completer<ByteData?>();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final key in files.keys) {
      rootBundle.evict(key);
    }
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      if (message == null) return null;
      final name = utf8.decode(message.buffer.asUint8List(message.offsetInBytes, message.lengthInBytes));
      if (name == portuguese) return pending.future;
      return files[name] == null ? null : ByteData.sublistView(files[name]!);
    });
    addTearDown(() {
      messenger.setMockMessageHandler('flutter/assets', null);
      for (final key in files.keys) {
        rootBundle.evict(key);
      }
    });
    Future<void> open(Locale locale) async {
      await tester.pumpWidget(MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: const PrivacyPolicyPage(),
      ));
      await tester.pump();
    }
    const esHeading = 'Política de privacidad de la app de Open Consciousness Functions para Android';
    const ptHeading = 'Política de privacidade do app Open Consciousness Functions para Android';
    await open(const Locale('es'));
    await tester.pumpAndSettle();
    expect(find.text(esHeading), findsOneWidget);
    await open(const Locale('pt', 'BR'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(esHeading), findsNothing);
    expect(find.text(ptHeading), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    pending.complete(ByteData.sublistView(files[portuguese]!));
    await tester.pumpAndSettle();
    expect(find.text(ptHeading), findsOneWidget);
    expect(find.text(esHeading), findsNothing);
  });

}
