// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/accepted_voice_takes_page.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/shared_voice_setup.dart';

void main() {
  final catalog = PersonalFunctionCatalog.decode(
    File('assets/personal/en-US.json').readAsStringSync(),
  );
  final prompts = reusableVoicePrompts(catalog);
  final first = prompts.first;

  testWidgets(
    'manage an exact accepted prompt from Shared Voice at 200% text',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 790));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final prompt = first.identity();
      var currentAudio = 'a' * 64 + '.wav';
      var calls = 0;
      bool accepted = true;
      bool stale = false;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: SharedVoiceSetupPage(
            load: () async => (prompts: [first], ready: {if (accepted) prompt}),
            record: (_, _) async =>
                fail('Management must not open the recorder'),
            manage: (context) => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => AcceptedVoiceTakesPage(
                  load: () async => [
                    if (accepted)
                      (
                        prompt: prompt,
                        take: (audio: currentAudio, wording: first.text),
                        title: stale ? 'Replacement' : 'My take',
                      ),
                  ],
                  unassign: (selected, expected) async {
                    calls++;
                    expect(selected, prompt);
                    if (currentAudio != expected)
                      throw const FormatException('Changed');
                    accepted = false;
                  },
                ),
              ),
            ),
          ),
        ),
      );

      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        expect(finder.hitTestable(), findsOneWidget);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tester.pumpAndSettle();
      await tap(find.text('Manage accepted takes'));
      expect(find.text('My take'), findsOneWidget);
      await tap(find.text('Unassign take'));
      expect(
        find.textContaining('existing sessions will stay'),
        findsOneWidget,
      );
      await tap(find.text('Cancel'));
      expect(calls, 0);
      expect(accepted, isTrue);

      await tap(find.text('Unassign take'));
      currentAudio = 'b' * 64 + '.wav';
      stale = true;
      await tap(find.widgetWithText(FilledButton, 'Unassign take'));
      expect(calls, 1);
      expect(accepted, isTrue);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.drag(find.byType(ListView), const Offset(0, 500));
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not unassign'), findsOneWidget);
      final replacement = find.text('Replacement');
      await tester.scrollUntilVisible(
        replacement,
        120,
        scrollable: find.byType(Scrollable).last,
      );
      expect(replacement, findsOneWidget);

      await tap(find.text('Unassign take'));
      await tap(find.widgetWithText(FilledButton, 'Unassign take'));
      expect(calls, 2);
      expect(accepted, isFalse);
      expect(find.text('No accepted takes to manage.'), findsOneWidget);
      expect(
        find.textContaining('Your recording and sessions are unchanged'),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('0 of 1 shared takes ready'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'setup uses unique shared prompts and counts only exact saved narration',
    () {
      expect(prompts.map((p) => p.key).toSet(), hasLength(prompts.length));
      expect(prompts.any((p) => p.key.endsWith('body-comfort')), isTrue);
      expect(prompts.any((p) => p.key.startsWith('hplus.function.')), isFalse);
      final second = prompts[1];
      final takes = <TakePrompt, AcceptedTake>{
        first.identity('Edited locally'): (
          audio: 'edited',
          wording: 'Edited locally',
        ),
        second.identity(): (audio: 'missing', wording: second.text),
      };
      expect(
        inspectSharedVoiceProgress(catalog, takes, {'edited'}).ready,
        isEmpty,
      );
      takes[first.identity()] = (audio: 'original', wording: first.text);
      final ready = inspectSharedVoiceProgress(catalog, takes, {
        'edited',
        'original',
      }).ready;
      expect(ready, {first.identity()});
    },
  );

  testWidgets(
    'recording is optional; canceled work stays next and accepted work is reused on reopen',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 790));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final taken = <TakePrompt>{};
      final visits = <TakePrompt>[];
      var accept = false;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SharedVoiceSetupPage(
                      load: () async => (
                        prompts: prompts.take(2).toList(),
                        ready: {...taken},
                      ),
                      record: (_, prompt) async {
                        visits.add(prompt.identity());
                        if (accept) taken.add(prompt.identity());
                      },
                    ),
                  ),
                ),
                child: const Text('Open setup'),
              ),
            ),
          ),
        ),
      );
      Future<void> tap(Finder finder) async {
        if (finder.evaluate().isEmpty) {
          await tester.scrollUntilVisible(finder, 150);
        }
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Open setup'));
      expect(visits, isEmpty);
      await tap(find.text('Done for now'));
      expect(visits, isEmpty);
      await tap(find.text('Open setup'));
      final firstNext = find.text('Record next: ${sharedVoiceLabel(first)}');
      await tap(firstNext);
      expect(firstNext, findsOneWidget);
      expect(find.text('0 of 2 shared takes ready'), findsOneWidget);
      accept = true;
      await tap(firstNext);
      expect(firstNext, findsNothing);
      expect(find.text('1 of 2 shared takes ready'), findsOneWidget);
      await tap(find.text('Done for now'));
      await tap(find.text('Open setup'));
      final progress = find.text('1 of 2 shared takes ready');
      for (var frame = 0; frame < 6 && progress.evaluate().isEmpty; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(progress, findsOneWidget);
      expect(
        find.text('Record next: ${sharedVoiceLabel(prompts[1])}'),
        findsOneWidget,
      );
      expect(visits, [first.identity(), first.identity()]);
    },
  );
}
