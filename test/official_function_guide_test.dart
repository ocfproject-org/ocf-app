// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/imported_learning.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_function_guide.dart';
import 'package:ocf_preview/official_page.dart';
import 'package:ocf_preview/official_transcript.dart';
import 'package:ocf_preview/web_backup_store.dart';

List<OfficialAudio> energyEditions() =>
    OfficialAudio.browse(File('assets/catalog/catalog.json').readAsBytesSync())
        .where((row) => row.functionId == 'OCF-FND-001')
        .toList();

void main() {
  test(
    'public guide bundle is complete and transcript identity is per edition',
    () {
      final guides = OfficialFunctionGuides.read(
        File('assets/catalog/function-guides.json').readAsStringSync(),
      );
      expect(guides.guides, hasLength(59));
      expect(guides.chains, hasLength(17));
      expect(guides.contains('OCF-EXP-007'), isTrue);
      final rows = energyEditions();
      expect(rows.map((row) => row.edition), ['0.3.0', '0.2.0', '0.1.0']);
      expect(rows.map((row) => guides.recording(row)?.transcript?.sha), [
        '878b9a47db11eec6287d39debe5b9a934bdbfb27fe5292e27cca84668b014ec2',
        '0d491704ecfe953c50a160d476823b7bf99574733d9e7f9a45f7f3c86666e2d8',
        '862cd9fcaec92e3bb859256dba59d0d8b07245560f0b7c44ba9cec1300b2df75',
      ]);
      final mislabeled = OfficialAudio.fromJson({
        ...rows.first.toJson(),
        'edition': '0.2.0',
      });
      expect(guides.recording(mislabeled), isNull);
    },
  );

  test('the weight stack override must name a real Nutricia mode', () {
    final raw = File('assets/catalog/function-guides.json').readAsStringSync();
    final bad = raw.replaceFirst(
      '"cue": "Plus Food Less"',
      '"cue": "Unknown mode"',
    );
    expect(() => OfficialFunctionGuides.read(bad), throwsFormatException);
  });

  testWidgets('weight management uses and opens Food Less, not Food More', (
    tester,
  ) async {
    final guides = OfficialFunctionGuides.read(
      File('assets/catalog/function-guides.json').readAsStringSync(),
    );
    Future<void> show({String? id}) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          home: OfficialFunctionGuidePage(
            content: guides,
            id: id,
            preparationId: preparationLearningId,
            hasRecording: const {},
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show();
    await tester.scrollUntilVisible(find.text('Weight management'), 240);
    await tester.tap(find.text('Weight management'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('1. Nutricia'), 200);
    final chainCue = find.textContaining('Plus Food Less ·');
    expect(chainCue, findsOneWidget);
    final children =
        (tester.widget<Text>(chainCue).textSpan! as TextSpan).children!;
    final cueSpan = children.first as TextSpan;
    expect(cueSpan.text, 'Plus Food Less');
    expect(
      cueSpan.style?.color,
      Theme.of(tester.element(chainCue)).colorScheme.primary,
    );
    expect(cueSpan.style?.fontWeight, FontWeight.w600);
    expect((children.last as TextSpan).style, isNull);
    expect(find.textContaining('Plus Food More ·'), findsNothing);
    await tester.tap(find.text('1. Nutricia'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Nutricia'), findsOneWidget);
    expect(find.text('Selected stack cue'), findsOneWidget);
    final less = find.text('Plus Food Less');
    expect(less, findsOneWidget);
    expect(find.text('Plus Food More'), findsOneWidget);
    expect(
      tester.getTopLeft(less).dy,
      lessThan(tester.getTopLeft(find.text('Plus Food More')).dy),
    );

    await show(id: 'OCF-BOD-010');
    expect(find.text('Selected stack cue'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Plus Food More')).dy,
      lessThan(tester.getTopLeft(find.text('Plus Food Less')).dy),
    );
  });

  testWidgets('chains show required progress and ignore optional variations', (tester) async {
    final guides = OfficialFunctionGuides.read(
      File('assets/catalog/function-guides.json').readAsStringSync(),
    );
    final chain = guides.chains.singleWhere((c) => c.title == 'Weight management');
    final stack = find.widgetWithText(ExpansionTile, chain.title);
    Future<void> show(Set<String> learned) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(MaterialApp(home: OfficialFunctionGuidePage(
        content: guides,
        learnedFunctions: learned,
        preparationId: preparationLearningId,
        hasRecording: const {},
      )));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(stack, 240);
    }

    await show({chain.steps.first.id});
    expect(tester.widget<ExpansionTile>(stack).leading, isNull);
    await tester.tap(find.text(chain.title));
    await tester.pumpAndSettle();
    final nutricia = find.widgetWithText(ListTile, '1. Nutricia');
    await tester.scrollUntilVisible(nutricia, 140);
    expect((tester.widget<ListTile>(nutricia).leading as Tooltip).message, 'Learned');
    final next = find.text('2. ${guides.guides[chain.steps[1].id]!.title}');
    await tester.scrollUntilVisible(next, 140);
    expect(find.byTooltip('Not learned'), findsWidgets);

    await show(chain.steps.map((step) => step.id).toSet());
    expect((tester.widget<ExpansionTile>(stack).leading as Tooltip).message, 'Learned');
  });

  test('existing preparation marks or completions quiet only the guidance', () {
    final prep = OfficialAudio.browse(
      File('assets/catalog/catalog.json').readAsBytesSync(),
    ).firstWhere((row) => row.isPreparation);
    final mark = nativeLearningMark(prep);
    final learned = ImportedLearning({
      'nativeLearned': [mark],
    });
    expect(learned.preparationAcknowledged, isTrue);
    final completed = ImportedLearning({
      'nativePracticeEvents': [
        {'id': '1' * 32, 'recording': mark},
      ],
    });
    expect(completed.preparationAcknowledged, isTrue);
    expect(completed.hasNativeMark(prep), isFalse);
    expect(
      ImportedLearning({
        'records': [
          {'subject': 'preparation:human-plus'},
        ],
      }).preparationAcknowledged,
      isTrue,
    );
    expect(
      ImportedLearning({
        'nativeLearned': [nativeLearningMark(energyEditions().first)],
      }).preparationAcknowledged,
      isFalse,
    );
    expect(ImportedLearning(null).preparationAcknowledged, isFalse);
  });

  testWidgets(
    'acknowledged preparation is collapsed and deliberate access remains',
    (tester) async {
      final guides = OfficialFunctionGuides.read(
        File('assets/catalog/function-guides.json').readAsStringSync(),
      );
      Future<void> show(bool acknowledged) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          MaterialApp(
            home: OfficialFunctionGuidePage(
              content: guides,
              preparationId: preparationLearningId,
              preparationAcknowledged: acknowledged,
              hasRecording: const {preparationLearningId},
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show(false);
      expect(find.text('Preparation first'), findsOneWidget);
      expect(find.text('Open Preparation Learning'), findsOneWidget);
      await show(true);
      expect(find.text('Preparation first'), findsNothing);
      expect(find.text('Open Preparation Learning'), findsNothing);
      await tester.tap(find.text('Preparation Learning').first);
      await tester.pumpAndSettle();
      expect(find.text('Open Preparation Learning'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'chain step and optional prior practice both open a native guide',
    (tester) async {
      final guides = OfficialFunctionGuides.read(
        File('assets/catalog/function-guides.json').readAsStringSync(),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: OfficialFunctionGuidePage(
            content: guides,
            preparationId: preparationLearningId,
            hasRecording: const {preparationLearningId, 'OCF-FND-001'},
          ),
        ),
      );
      await tester.tap(find.text('Learning'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1. Relax'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Relax'), findsOneWidget);
      expect(find.text('How to use this function'), findsOneWidget);
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('energy-tip'),
          home: OfficialFunctionGuidePage(
            id: 'OCF-EXP-007',
            content: guides,
            preparationId: preparationLearningId,
            hasRecording: const {preparationLearningId, 'OCF-FND-001'},
          ),
        ),
      );
      await tester.scrollUntilVisible(find.text('Access to Energy'), 160);
      expect(find.text('Optional prior practice'), findsOneWidget);
      await tester.tap(find.text('Access to Energy'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Access to Energy'), findsOneWidget);
      expect(find.text('Plus Energize'), findsOneWidget);
      expect(find.textContaining('Choose the purpose or goal'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Function change history'),
        160,
      );
      await tester.tap(find.text('Function change history'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('does not establish that a new recording'),
        findsOneWidget,
      );
    },
  );

  testWidgets('transcript reader retries and rejects altered bytes', (
    tester,
  ) async {
    final body = utf8.encode('This text belongs to exactly one recording.');
    final transcript = OfficialTranscript.read({
      'asset_id': 'asset-${'a' * 64}',
      'size_bytes': body.length,
      'sha256': sha256.convert(body).toString(),
    })!;
    expect(() => transcript.verify([...body]..[0] = 0), throwsFormatException);
    expect(() => transcript.verify(body.sublist(1)), throwsFormatException);
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: OfficialTranscriptPage(
          asset: energyEditions().last,
          transcript: transcript,
          load: (entry, progress) async {
            if (attempts++ == 0) throw const SocketException('offline');
            return entry.verify(body);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('No other edition will be substituted'),
      findsOneWidget,
    );
    await tester.tap(find.text('Retry transcript'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Edition 0.1.0'), findsOneWidget);
    expect(find.text(utf8.decode(body)), findsOneWidget);
  });

  testWidgets('transcript shows named byte progress and ignores late cancel result', (
    tester,
  ) async {
    final body = utf8.encode('One verified transcript.');
    final transcript = OfficialTranscript.read({
      'asset_id': 'asset-${'a' * 64}',
      'size_bytes': body.length,
      'sha256': sha256.convert(body).toString(),
    })!;
    final result = Completer<String>();
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: OfficialTranscriptPage(
          asset: energyEditions().last,
          transcript: transcript,
          load: (entry, progress) {
            attempts++;
            progress(1, 2);
            return result.future;
          },
        ),
      ),
    );
    await tester.pump();
    expect(
      find.text('Loading edition-matched transcript · Access to Energy'),
      findsOneWidget,
    );
    expect(tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    ).value, .5);
    await tester.tap(find.text('Cancel'));
    result.complete(transcript.verify(body));
    await tester.pumpAndSettle();
    expect(find.text('Retry transcript'), findsOneWidget);
    expect(find.text(utf8.decode(body)), findsNothing);
    expect(attempts, 1);
  });

  testWidgets(
    'Official Browse opens the guide and selects edition-matched reading',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(403, 897);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final root = Directory.systemTemp.createTempSync('ocf-guide-browse-');
      addTearDown(() => root.deleteSync(recursive: true));
      final prep = OfficialAudio.browse(
        File('assets/catalog/catalog.json').readAsBytesSync(),
      ).firstWhere((offer) => offer.isPreparation);
      await tester.runAsync(
        () => WebBackupStore(root).setRecordingLearned(prep, true),
      );
      final engine = NativeEngine();
      addTearDown(engine.dispose);
      var starts = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: OfficialPage(
            library: ManagedLibrary(root),
            engine: engine,
            onStarted: (_, _, {temporary, metadataToken}) => starts++,
          ),
        ),
      );
      await tester.runAsync(() async {
        for (
          var i = 0;
          i < 160 && find.text('Search sessions').evaluate().isEmpty;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
          await tester.pump(const Duration(milliseconds: 30));
        }
      });
      expect(find.text('Function guides and chains'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'OCF-FND-001');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Access to Energy'));
      await tester.pumpAndSettle();
      expect(find.text('Read transcript · edition 0.3.0'), findsOneWidget);
      final detailList = find.byKey(const PageStorageKey('official-detail'));
      Future<void> seek(Finder target, {bool earlier = false}) async {
        for (var i = 0; i < 16 && target.hitTestable().evaluate().isEmpty; i++) {
          await tester.drag(detailList, Offset(0, earlier ? 130 : -130));
          await tester.pumpAndSettle();
        }
        expect(target.hitTestable(), findsOneWidget);
      }
      await seek(find.text('How to use this function'));
      await tester.runAsync(() async {
        await tester.tap(find.text('How to use this function'));
        for (
          var i = 0;
          i < 40 && find.byType(OfficialFunctionGuidePage).evaluate().isEmpty;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
          await tester.pump(const Duration(milliseconds: 30));
        }
      });
      await tester.pumpAndSettle();
      expect(find.text('Plus Energize'), findsOneWidget);
      final guide = tester.widget<OfficialFunctionGuidePage>(
        find.byType(OfficialFunctionGuidePage),
      );
      expect(guide.preparationAcknowledged, isTrue);
      expect(find.text('Open Preparation Learning'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      final editions = find.byType(DropdownButton<OfficialAudio>);
      await seek(editions);
      await tester.tap(editions);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('0.2.0 · en-US').last);
      await tester.pumpAndSettle();
      expect(find.text('Read transcript · edition 0.2.0'), findsOneWidget);
      final transcript = find.text('Read transcript · edition 0.2.0');
      await seek(transcript, earlier: true);
      await tester.tap(transcript);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final reader = tester.widget<OfficialTranscriptPage>(
        find.byType(OfficialTranscriptPage),
      );
      expect(reader.asset.edition, '0.2.0');
      expect(
        reader.transcript.sha,
        '0d491704ecfe953c50a160d476823b7bf99574733d9e7f9a45f7f3c86666e2d8',
      );
      expect(starts, 0);
    },
    skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1',
  );
}
