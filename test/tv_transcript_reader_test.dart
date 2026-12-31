// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_transcript.dart';
import 'package:ocf_preview/official_function_guide.dart';
import 'package:ocf_preview/regular_function_transcript.dart';
import 'package:ocf_preview/personal_draft_catalog.dart';
import 'package:ocf_preview/recording.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/privacy_policy_page.dart';
import 'package:ocf_preview/accepted_voice_takes_page.dart';
import 'package:ocf_preview/personal_takes.dart';

import 'tv_outline_pixel_probe.dart';

import 'package:ocf_preview/tv_presentation.dart';

final _synthetic = List.generate(
  110,
  (i) => 'Synthetic transcript paragraph $i. A readable local test sentence.',
).join('\n\n');

class _LocalizedTextBundle extends CachingAssetBundle {
  _LocalizedTextBundle(this.words);
  final String words;
  static const locale = 'es';
  final revision = 'b' * 40;
  late final data = Uint8List.fromList(
    utf8.encode(
      jsonEncode({
        'schema': 'ocf-app-personal-script-draft/v1',
        'locale': locale,
        'core_revision': revision,
        'status': 'provisional',
        'production_authorized': false,
        'official_audio_available': false,
        'functions': [
          {
            'id': 'OCF-BOD-010',
            'title': 'Guion de prueba',
            'status': 'ready-for-text-preview',
            'events': [
              {
                'event': 'body',
                'section': 'body',
                'key': 'hplus.testing.reader',
                'locale': locale,
                'text': words,
                'revision': sha256.convert(utf8.encode(words)).toString(),
              },
            ],
          },
        ],
      }),
    ),
  );
  PersonalDraftLoader get loader => PersonalDraftLoader(
    bundle: this,
    receipts: {
      locale: (sha256: sha256.convert(data).toString(), coreRevision: revision),
    },
  );
  @override
  Future<ByteData> load(String key) async {
    expect(key, 'assets/personal/provisional/es.json');
    return ByteData.sublistView(data);
  }
}

Future<void> _remote(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'actual Preparation recording transcript is readable by TV D-pad and returns with Back',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(960, 540));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final asset = OfficialAudio.browse(
        File('assets/catalog/catalog.json').readAsBytesSync(),
      ).firstWhere((a) => a.isPreparation);
      final bytes = utf8.encode(_synthetic);
      final transcript = OfficialTranscript.read({
        'asset_id': 'asset-${'a' * 64}',
        'size_bytes': bytes.length,
        'sha256': sha256.convert(bytes).toString(),
      })!;
      var network = 0;
      const frame = Key('actual-transcript-composited-frame');
      await tester.pumpWidget(
        RepaintBoundary(
          key: frame,
          child: MaterialApp(
            theme: ocfTheme(Brightness.dark, television: true),
            builder: (_, child) => TelevisionPresentation(child: child!),
            home: Scaffold(
              body: Builder(
                builder: (context) => FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => OfficialTranscriptPage(
                        asset: asset,
                        transcript: transcript,
                        loadLocal: (_) async => transcript.verify(bytes),
                        load: (_, _) async {
                          network++;
                          throw StateError(
                            'No network in local transcript test',
                          );
                        },
                      ),
                    ),
                  ),
                  child: const Text('Open transcript'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open transcript'));
      await tester.pumpAndSettle();
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      expect(position.maxScrollExtent, greaterThan(100));
      expect(
        tester.widget<SelectableText>(find.byType(SelectableText)).data,
        _synthetic,
      );
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
      }
      expect(
        position.pixels,
        greaterThan(0),
        reason:
            'D-pad must scroll actual matched transcript without touching text',
      );
      expect(network, 0);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'TV reading surface',
      );
      expect(
        await brightFocusEdge(tester, frame),
        0,
        reason: 'Active reader keeps a compact leading-edge cue, not a full viewport white border',
      );
      for (var i = 0; i < 8 && position.pixels > 0; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
      }
      expect(position.pixels, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<Tooltip>()
            ?.message,
        'Back',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(find.text('Open transcript'), findsOneWidget);
      expect(network, 0);
    },
  );
  testWidgets(
    'localized actual script scrolls and Select moves to report action without activating',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(960, 540));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final words = List.generate(
        100,
        (i) => 'Texto sintético de lectura $i para verificar la navegación.',
      ).join('\n\n');
      final bundle = _LocalizedTextBundle(words);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('es'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          builder: (_, child) => TelevisionPresentation(child: child!),
          home: RegularFunctionTranscriptPage(
            id: 'OCF-BOD-010',
            title: 'Guion de prueba',
            locale: 'es',
            loader: bundle.loader,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<SelectableText>(find.byType(SelectableText)).data,
        words,
      );
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'TV reading surface',
      );
      await _remote(tester, LogicalKeyboardKey.arrowDown);
      expect(position.pixels, greaterThan(0));
      await _remote(tester, LogicalKeyboardKey.arrowUp);
      expect(position.pixels, 0);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'TV reading surface',
      );
      await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<TextButton>(),
        isNotNull,
      );
      expect(
        find.byType(RegularFunctionTranscriptPage),
        findsOneWidget,
        reason: 'Select transfers focus only',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'actual function guide long text scrolls and retains real actionable links',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(960, 540));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final guides = OfficialFunctionGuides.read(
        File('assets/catalog/function-guides.json').readAsStringSync(),
      );
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => TelevisionPresentation(child: child!),
          home: OfficialFunctionGuidePage(
            content: guides,
            id: 'OCF-EXP-007',
            preparationId: preparationLearningId,
            hasRecording: const {'OCF-EXP-007', 'OCF-FND-001'},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'TV reading surface',
      );
      await _remote(tester, LogicalKeyboardKey.arrowDown);
      expect(position.pixels, greaterThan(0));
      for (
        var i = 0;
        i < 45 &&
            find
                .widgetWithText(ListTile, 'Access to Energy')
                .hitTestable()
                .evaluate()
                .isEmpty;
        i++
      ) {
        await _remote(tester, LogicalKeyboardKey.arrowDown);
        if (position.pixels >= position.maxScrollExtent) break;
      }
      expect(
        find.widgetWithText(ListTile, 'Access to Energy').hitTestable(),
        findsWidgets,
      );
      await _remote(tester, LogicalKeyboardKey.select);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        isNot('TV reading surface'),
      );
      expect(
        find.widgetWithText(AppBar, 'Energy Ball'),
        findsOneWidget,
        reason: 'First Select only transfers real action focus',
      );
      // Find the actual link through D-pad while the guide remains selected.
      String? tileTitle() {
        final tile = FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<ListTile>();
        return tile?.title is Text ? (tile!.title as Text).data : null;
      }

      for (var i = 0; i < 10 && tileTitle() != 'Access to Energy'; i++) {
        await _remote(tester, LogicalKeyboardKey.arrowDown);
      }
      expect(tileTitle(), 'Access to Energy');
      await _remote(tester, LogicalKeyboardKey.select);
      expect(find.widgetWithText(AppBar, 'Access to Energy'), findsOneWidget);
    },
  );

  testWidgets(
    'recording script is separately scrollable with TV controls still reachable',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(960, 540));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final control = FocusNode(debugLabel: 'Actual record control');
      addTearDown(control.dispose);
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => TelevisionPresentation(child: child!),
          home: Scaffold(
            body: GuidedRecordingLayout(
              wording: _synthetic,
              controls: const [],
              primary: FilledButton(
                focusNode: control,
                onPressed: () => calls++,
                child: const Text('Record'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      control.requestFocus();
      await tester.pumpAndSettle();
      expect(control.hasPrimaryFocus, isTrue);
      for (
        var i = 0;
        i < 8 &&
            FocusManager.instance.primaryFocus?.debugLabel !=
                'TV reading surface';
        i++
      ) {
        await _remote(tester, LogicalKeyboardKey.arrowLeft);
        if (FocusManager.instance.primaryFocus?.debugLabel !=
            'TV reading surface')
          await _remote(tester, LogicalKeyboardKey.arrowDown);
      }
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'TV reading surface',
      );
      final scroll = find
          .descendant(
            of: find.byKey(const Key('guided-recording-script')),
            matching: find.byType(Scrollable),
          )
          .first;
      final position = tester.state<ScrollableState>(scroll).position;
      await _remote(tester, LogicalKeyboardKey.arrowDown);
      expect(position.pixels, greaterThan(0));
      expect(calls, 0);
      for (var i = 0; i < 4 && !control.hasPrimaryFocus; i++)
        await _remote(tester, LogicalKeyboardKey.arrowRight);
      expect(control.hasPrimaryFocus, isTrue);
      expect(calls, 0);
      await _remote(tester, LogicalKeyboardKey.select);
      expect(calls, 1);
    },
  );

  testWidgets(
    'TV selectable transcript still supports deliberate pointer selection',
    (tester) async {
      final asset = OfficialAudio.browse(
        File('assets/catalog/catalog.json').readAsBytesSync(),
      ).firstWhere((a) => a.isPreparation);
      const words = 'Synthetic selectable sentence for the TV pointer.';
      final bytes = utf8.encode(words);
      final transcript = OfficialTranscript.read({
        'asset_id': 'asset-${'b' * 64}',
        'size_bytes': bytes.length,
        'sha256': sha256.convert(bytes).toString(),
      })!;
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => TelevisionPresentation(child: child!),
          home: OfficialTranscriptPage(
            asset: asset,
            transcript: transcript,
            loadLocal: (_) async => transcript.verify(bytes),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final text = find.byType(SelectableText);
      expect(
        tester.widget<SelectableText>(text).enableInteractiveSelection,
        isTrue,
      );
      await tester.longPressAt(tester.getTopLeft(text) + const Offset(15, 10));
      await tester.pumpAndSettle();
      final editable = find.descendant(
        of: text,
        matching: find.byType(EditableText),
      );
      expect(
        tester
            .state<EditableTextState>(editable)
            .textEditingValue
            .selection
            .isCollapsed,
        isFalse,
      );
    },
  );
  testWidgets('TV bundled privacy text has a readable focus stop and scrolls', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(960, 540));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const asset = 'assets/legal/android-privacy.md';
    final data = File(asset).readAsBytesSync();
    rootBundle.evict(asset);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      if (message == null) return null;
      final key = utf8.decode(
        message.buffer.asUint8List(
          message.offsetInBytes,
          message.lengthInBytes,
        ),
      );
      return key == asset ? ByteData.sublistView(data) : null;
    });
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => TelevisionPresentation(child: child!),
        home: const PrivacyPolicyPage(),
      ),
    );
    await tester.pumpAndSettle();
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    expect(position.maxScrollExtent, greaterThan(0));
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'TV reading surface',
    );
    await _remote(tester, LogicalKeyboardKey.arrowDown);
    expect(position.pixels, greaterThan(0));
  });

  testWidgets(
    'accepted take long wording retains expansion and unassign as real controls',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(960, 540));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var unassign = 0;
      final prompt = personalPrompt(
        resource: 'hplus.testing.reader',
        locale: 'en-US',
        sourceRevision: sha256.convert(utf8.encode(_synthetic)).toString(),
        wording: _synthetic,
      );
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => TelevisionPresentation(child: child!),
          home: AcceptedVoiceTakesPage(
            load: () async => [
              (
                prompt: prompt,
                take: (audio: '${'a' * 64}.wav', wording: _synthetic),
                title: 'Synthetic accepted take',
              ),
            ],
            unassign: (_, _) async {
              unassign++;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      bool expansionFocused() =>
          FocusManager.instance.primaryFocus?.context
              ?.findAncestorWidgetOfExactType<ExpansionTile>() !=
          null;
      for (var i = 0; i < 8 && !expansionFocused(); i++) {
        await _remote(
          tester,
          FocusManager.instance.primaryFocus?.debugLabel == 'TV reading surface'
              ? LogicalKeyboardKey.select
              : LogicalKeyboardKey.arrowDown,
        );
      }
      expect(expansionFocused(), isTrue);
      await _remote(tester, LogicalKeyboardKey.select);
      expect(
        tester.widget<SelectableText>(find.byType(SelectableText)).data,
        _synthetic,
      );
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'TV reading surface',
      );
      final reader = find.byType(TelevisionReaderScroll);
      final node = tester.state(reader);
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      final before = position.pixels;
      await _remote(tester, LogicalKeyboardKey.arrowDown);
      expect(position.pixels, greaterThan(before));
      expect(unassign, 0);
      expect(node.mounted, isTrue);
    },
  );
}
