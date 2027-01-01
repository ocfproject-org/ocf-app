// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/quick_play.dart';

class _EmptyLibrary extends ManagedLibrary {
  _EmptyLibrary() : super(Directory.systemTemp);

  @override
  Future<List<LocalAudio>> list() async => const [];
}

void main() {
  testWidgets('registry ids distinguish numbered, variant and named beds', (
    tester,
  ) async {
    final beds = (await tester.runAsync(loadQuickPlayFocusBeds))!;
    final ids = beds.map((bed) => bed.realtimeId);
    expect(ids, containsAll(['focus-11', 'focus-11-gamma-pink', 'wake-beta']));
    expect(ids.toSet(), hasLength(beds.length));
  });

  for (final live in [true, false]) {
    testWidgets(
      live
          ? 'Quick Play starts a supported realtime bed without saving a file'
          : 'Quick Play keeps file selection and favorites without a registry',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1050));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final beds = OfficialFocusBed.decode(jsonEncode({
          'schema': 1,
          'beds': [
            for (final level in [10, 11])
              {
                'level': level,
                'tag': 'focus-beds-0.3.0',
                'bytes': 2000000,
                'sha256': (level == 10 ? 'a' : 'b') * 64,
                'seconds': 1200,
              },
          ],
        }));
        QuickPlayRequest? request;
        var saves = 0;
        final library = _EmptyLibrary();
        final page = QuickPlayPage(
          media: const [],
          saveFavorite: (_, __) async => fail('Unexpected favorite'),
          chooseFocus: (context) async {
            final picked = await pickOfficialFocusBed(
              context,
              library: library,
              load: () async => beds,
              searchable: true,
              supportsRealtime: live ? (id) => id == 'focus-11' : null,
              save: (bed, _, __) async {
                saves++;
                return LocalAudio(
                  bed.sha, 'flac', bed.title, MediaRole.signalBed, 1200,
                );
              },
            );
            return picked == null ? null : (audio: picked.$2, bed: picked.$1);
          },
        );
        await tester.pumpWidget(MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                request = await Navigator.of(context).push<QuickPlayRequest>(
                  MaterialPageRoute(builder: (_) => page),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ));
        Future<void> tap(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        await tap(find.text('Open'));
        final favorite = find.byKey(const ValueKey('quick-save-favorite'));
        expect(favorite, findsOneWidget);
        await tap(find.descendant(
          of: find.byKey(const ValueKey('quick-primary-source')),
          matching: find.text('Presets'),
        ));
        expect(find.text('Focus 10 · Farfield'), findsOneWidget);
        expect(find.byKey(const ValueKey('quick-realtime-focus-10')), findsNothing);
        final generate = find.byKey(const ValueKey('quick-realtime-focus-11'));
        expect(generate, live ? findsOneWidget : findsNothing);
        await tap(live ? generate : find.text('Focus 11 · Farfield'));
        expect(saves, live ? 0 : 1);
        expect(favorite, live ? findsNothing : findsOneWidget);
        await tap(find.text('Start playback'));
        expect(request!.isFocusSource, isTrue);
        expect(request!.audioTimeLimit, 3600);
        if (live) {
          expect((request!.source as RealtimeFocusAudio).nativeSource,
              'ocf-farfield:focus-11');
        } else {
          expect(request!.source.key, beds.last.key);
        }
      },
    );
  }
}
