// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/official_edition_transcripts.dart';
import 'package:ocf_preview/official_function_guide.dart';
import 'package:ocf_preview/official_transcript.dart';

void main() {
  late List<OfficialAudio> rows;
  late OfficialAudio audio;
  late OfficialFunctionGuides guides;
  late OfficialTranscript item;
  late Directory root, pack;
  late List<int> bytes;
  late File marker;

  setUp(() {
    rows = OfficialAudio.browse(
      File('assets/catalog/catalog.json').readAsBytesSync(),
    );
    audio = rows.firstWhere((row) => row.functionId == 'OCF-FND-001');
    final payload = jsonDecode(
      File('assets/catalog/function-guides.json').readAsStringSync(),
    );
    bytes = utf8.encode('Exact edition fixture transcript.');
    final receipt = payload['editions'][audio.assetId]['transcript'];
    receipt['size_bytes'] = bytes.length;
    receipt['sha256'] = sha256.convert(bytes).toString();
    guides = OfficialFunctionGuides.read(jsonEncode(payload));
    item = guides.recording(audio)!.transcript!;
    root = Directory.systemTemp.createTempSync('ocf-edition-sidecars-');
    pack = Directory('${root.path}/official-editions/${audio.tag}')
      ..createSync(recursive: true);
    marker = File('${pack.path}/ready.json');
    addTearDown(() => root.deleteSync(recursive: true));
  });

  Map<String, Object> markerFor({String? digest, List<String>? assets}) => {
    'schema': 1,
    'tag': audio.tag,
    'edition': audio.edition,
    'manifestSha256': digest ?? audio.manifestSha,
    'assets': assets ?? [audio.assetId],
  };

  test('complete stable edition inventory includes preparation, dedupes and rejects substitutions', () {
    final edition = rows.where((row) => row.tag == audio.tag).toList();
    expect(edition.any((row) => row.isPreparation), isTrue);
    expect(edition.length, 60);
    expect(
      OfficialEditionTranscripts.inventory(guides, [...edition, ...edition]),
      hasLength(60),
    );
    final unavailable = OfficialAudio.fromJson({
      ...audio.toJson(),
      'edition': '0.2.0',
    });
    expect(
      OfficialEditionTranscripts.inventory(guides, [unavailable]),
      isEmpty,
    );
  });

  test(
    'verifies bytes atomically and does not re-fetch valid prior work',
    () async {
      final client = HttpClient();
      addTearDown(() => client.close(force: true));
      var policyCalls = 0, fetchCalls = 0;
      Future<void> run() => OfficialEditionTranscripts.verifyOrFetch(
        pack,
        item,
        client: client,
        beforeFile: () async {
          policyCalls++;
        },
        cancelled: () => false,
        fetchForTest: (_) async {
          fetchCalls++;
          return bytes;
        },
      );
      await run();
      await run();
      expect(policyCalls, 1);
      expect(fetchCalls, 1);
      expect(await OfficialEditionTranscripts.checkStored(pack, item), isTrue);
      expect(
        await OfficialEditionTranscripts.readReady(
          root,
          audio,
          item,
          guides: guides,
        ),
        isNull,
      );
      marker.writeAsStringSync(jsonEncode(markerFor(digest: 'wrong')));
      expect(
        await OfficialEditionTranscripts.readReady(
          root,
          audio,
          item,
          guides: guides,
        ),
        isNull,
      );
      marker.writeAsStringSync(jsonEncode(markerFor(assets: [])));
      expect(
        await OfficialEditionTranscripts.readReady(
          root,
          audio,
          item,
          guides: guides,
        ),
        isNull,
      );
      marker.writeAsStringSync(jsonEncode(markerFor()));
      expect(
        await OfficialEditionTranscripts.readReady(
          root,
          audio,
          item,
          guides: guides,
        ),
        utf8.decode(bytes),
      );
      final wrong = guides
          .recording(
            rows.firstWhere(
              (other) =>
                  other.assetId != audio.assetId && other.tag == audio.tag,
            ),
          )!
          .transcript!;
      expect(
        await OfficialEditionTranscripts.readReady(
          root,
          audio,
          wrong,
          guides: guides,
        ),
        isNull,
      );
      final stored = File('${pack.path}/transcripts/${item.id}.txt');
      stored.writeAsBytesSync([...bytes]..[0] = 0);
      expect(
        await OfficialEditionTranscripts.readReady(
          root,
          audio,
          item,
          guides: guides,
        ),
        isNull,
      );
      await run();
      expect(fetchCalls, 2);
      expect(
        await OfficialEditionTranscripts.readReady(
          root,
          audio,
          item,
          guides: guides,
        ),
        utf8.decode(bytes),
      );
    },
  );

  test(
    'policy block, cancellation, and invalid bytes never leave a sidecar',
    () async {
      final client = HttpClient();
      addTearDown(() => client.close(force: true));
      var stop = false;
      final file = File('${pack.path}/transcripts/${item.id}.txt');
      Future<void> run(
        Future<void> Function() policy,
        Future<List<int>> Function(OfficialTranscript) read,
      ) => OfficialEditionTranscripts.verifyOrFetch(
        pack,
        item,
        client: client,
        beforeFile: policy,
        cancelled: () => stop,
        fetchForTest: read,
      );
      await expectLater(
        run(() async => throw StateError('not permitted'), (_) async {
          fail('Do not open network before policy succeeds');
        }),
        throwsStateError,
      );
      expect(file.existsSync(), isFalse);
      await expectLater(
        run(() async {}, (_) async {
          stop = true;
          return bytes;
        }),
        throwsA(isA<OfficialEditionTranscriptCancelled>()),
      );
      expect(file.existsSync(), isFalse);
      stop = false;
      await expectLater(
        run(() async {}, (_) async => [1, 2]),
        throwsFormatException,
      );
      expect(file.existsSync(), isFalse);
    },
  );

  testWidgets(
    'local reader retains exact English source language and selection under French UI',
    (tester) async {

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fr'),
          supportedLocales: const [Locale('en'), Locale('fr')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: OfficialTranscriptPage(
            asset: audio,
            transcript: item,
            loadLocal: (_) async => item.verify(bytes),
            load: (_, _) async => throw StateError('no network expected'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final text = find.byWidgetPredicate((w) =>
          w is SelectableText && w.data == utf8.decode(bytes));
      expect(text, findsOneWidget);
      expect(tester.widget<SelectableText>(text).enableInteractiveSelection, isTrue);
      expect(tester.getSemantics(text).getSemanticsData().locale, const Locale('en', 'US'));
      final copy = await AppLocalizations.delegate.load(const Locale('fr'));
      expect(find.text(copy.transcriptRetry), findsNothing);
      expect(tester.widget<Text>(find.text(copy.transcriptTitle)).locale, isNull);
      await tester.longPress(text);
      await tester.pumpAndSettle();
      final editable = find.descendant(of: text, matching: find.byType(EditableText));
      expect(tester.state<EditableTextState>(editable).textEditingValue.selection.isCollapsed, isFalse);
    },
  );
}
