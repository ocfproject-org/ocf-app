// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/shared_voice_setup.dart';

void main() {
  final catalog = PersonalFunctionCatalog.decode(
    File('assets/personal/en-US.json').readAsStringSync(),
  );
  final first = catalog.prompts['hplus.shared.body-comfort']!;
  final second = reusableVoicePrompts(catalog).firstWhere((p) => p != first);
  for (final locale in [const Locale('es'), const Locale('pt', 'BR')]) {
    testWidgets(
      'Shared Voice states and recorder label in ${locale.toLanguageTag()}',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(430, 950));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final copy = lookupAppLocalizations(locale);
        final ready = <TakePrompt>{first.identity()};
        var failLoad = true;
        var failRecord = true;
        String? recorderLabel;
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: [locale],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: SharedVoiceSetupPage(
              load: () async {
                if (failLoad) throw StateError('synthetic load failure');
                return (prompts: [first, second], ready: {...ready});
              },
              record: (context, prompt) async {
                expect(prompt.identity(), second.identity());
                recorderLabel = sharedVoiceDisplayLabel(context, prompt, 2);
                if (failRecord) throw StateError('synthetic recorder failure');
                ready.add(prompt.identity());
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        Future<void> tap(String caption) async {
          final button = find.text(caption);
          await tester.ensureVisible(button);
          await tester.pumpAndSettle();
          await tester.tap(button);
          await tester.pumpAndSettle();
        }

        expect(find.text(copy.sharedVoiceLoadFailed), findsOneWidget);
        expect(find.text(copy.sharedVoiceDone), findsOneWidget);
        failLoad = false;
        await tap(copy.sharedVoiceRetry);
        expect(find.text(copy.sharedVoiceProgress(1, 2)), findsOneWidget);
        await tap(copy.sharedVoiceIndividual);
        expect(find.text(copy.pfLabelBodyComfort), findsOneWidget);
        expect(find.text(copy.sharedVoiceAccepted), findsOneWidget);
        expect(find.text(copy.sharedVoiceMissing), findsOneWidget);
        final next = find.textContaining(copy.sharedVoiceRecordNext('').trim());
        expect(next, findsOneWidget);
        final text = tester.widget<Text>(next).data!;
        await tap(text);
        expect(text, copy.sharedVoiceRecordNext(recorderLabel!));
        expect(recorderLabel, isNot(sharedVoiceLabel(second)));
        expect(find.text(copy.sharedVoiceRecordFailed), findsOneWidget);
        expect(ready, {first.identity()});
        failRecord = false;
        await tap(copy.sharedVoiceRetry);
        await tap(text);
        expect(find.text(copy.sharedVoiceProgress(2, 2)), findsOneWidget);
        expect(find.text(copy.sharedVoiceComplete), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
