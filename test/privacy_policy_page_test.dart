// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/about.dart';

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
}
