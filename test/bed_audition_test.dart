// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/audio_source_chooser.dart';
import 'package:ocf_preview/bed_audition.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official_focus_beds.dart';

class _Preview implements BedPreviewPlayer {
  final List<String> calls = [];
  @override
  PlaybackState state = PlaybackState.stopped;
  @override
  void play(String verifiedPath, double volume) {
    calls.add('play:$verifiedPath:$volume');
    state = PlaybackState.playing;
  }
  @override
  void pause() { calls.add('pause'); state = PlaybackState.paused; }
  @override
  void resume() { calls.add('resume'); state = PlaybackState.playing; }
  @override
  void dispose() { calls.add('dispose'); state = PlaybackState.stopped; }
}

class _NoScanLibrary extends ManagedLibrary {
  _NoScanLibrary(super.root);
  @override
  Future<List<LocalAudio>> list() async =>
      fail('A cached candidate must not scan any unrelated Library media');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('cached selection does not scan Library; rechecks bytes and role', () async {
    final folder = Directory.systemTemp.createTempSync('ocf-bed-lookup-');
    addTearDown(() => folder.deleteSync(recursive:true));
    final library = _NoScanLibrary(folder);
    final bytes = List<int>.generate(1024 * 1024, (i) => i % 251);
    final digest = sha256.convert(bytes).toString();
    final bed = OfficialFocusBed.decode(jsonEncode({'schema':1,'beds':[{
      'level':10, 'tag':'focus-beds-0.3.0', 'bytes':bytes.length,
      'sha256':digest,'seconds':1200,
    }]})).single;
    final media = Directory('${folder.path}/media')..createSync();
    final data = File('${media.path}/${bed.key}')..writeAsBytesSync(bytes);
    final sidecar = File('${data.path}.json');
    void metadata(MediaRole role) => sidecar.writeAsStringSync(jsonEncode(
        LocalAudio(digest,'flac','Renamed local bed',role,1200).toJson()));
    metadata(MediaRole.signalBed);
    expect((await findInstalledOfficialFocusBed(library, bed))?.title,'Renamed local bed');
    expect(await verifyStandaloneBedForAudition(library, bed.key, pinned:bed),data.path);
    metadata(MediaRole.narration);
    await expectLater(findInstalledOfficialFocusBed(library, bed),
        throwsA(isA<OfficialFocusBedRoleConflict>()));
    await expectLater(verifyStandaloneBedForAudition(library, bed.key,pinned:bed),
        throwsFormatException);
    metadata(MediaRole.signalBed);
    bytes[0]=255;
    data.writeAsBytesSync(bytes);
    await expectLater(findInstalledOfficialFocusBed(library, bed),throwsFormatException);
    await expectLater(verifyStandaloneBedForAudition(library, bed.key,pinned:bed),throwsFormatException);
  });

  testWidgets('picker auditions a real resolved source without selecting; pause, resume, stop and dismiss', (tester) async {
    final players=< _Preview>[];
    var allowed=true;
    const previous=AudioSourceChoice('prior','Prior',AudioSourceKind.library);
    const next=AudioSourceChoice('bed','Actual cached bed',AudioSourceKind.library);
    const excluded=AudioSourceChoice('voice','Not a bed',AudioSourceKind.library);
    AudioSourceChoice<String>? selected=previous;
    final pending = Completer<String>();
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:AudioSourceChooser<String>(
      label:'Focus bed',selection:selected,libraryChoices:const [next,excluded],
      auditionSettings:BedAuditionSettings(canPlay:()=>allowed,volume:()=>.42,createPlayer:() {
        final p=_Preview();players.add(p);return p;
      }),
      canAudition:(choice)=>choice==next,
      resolveAudition: (_) => pending.future,
      onChanged:(choice)=>selected=choice,
    ))));
    await tester.tap(find.widgetWithText(OutlinedButton,'Library'));
    await tester.pumpAndSettle();
    final play = find.text('Preview saved bed (up to 30 seconds)');
    expect(play,findsOneWidget);
    await tester.tap(play);await tester.pump();
    expect(find.text('Verifying saved bed…'),findsOneWidget);
    expect(players,isEmpty);
    pending.complete('/verified/existing.flac');await tester.pump();
    expect(players.single.calls,['play:/verified/existing.flac:0.42']);
    expect(selected,previous);
    await tester.tap(find.text('Pause audition'));await tester.pump();
    expect(players.single.calls.last,'pause');
    await tester.tap(find.text('Resume audition'));await tester.pump();
    expect(players.single.calls.last,'resume');
    await tester.tap(find.text('Stop audition'));await tester.pump();
    expect(players.single.calls.last,'dispose');
    expect(selected,previous);
    await tester.tap(play);await tester.pump();
    expect(players,hasLength(2));
    // A newly active main session stops the independent sample.
    allowed=false;await tester.pump(const Duration(milliseconds: 110));
    expect(players.last.calls.last,'dispose');
    await tester.tap(play);await tester.pump();
    expect(find.text('Stop current playback before previewing a bed.'),findsOneWidget);
    expect(players,hasLength(2));
    allowed=true;await tester.tap(play);await tester.pump();
    expect(players,hasLength(3));
    await tester.tap(find.text(next.title));await tester.pumpAndSettle();
    expect(players.last.calls.last,'dispose');
    expect(selected,next);
    expect(tester.takeException(),isNull);
  });

  testWidgets('late verification after cancel cannot start any audio', (tester) async {
    final pending=Completer<String>();
    var starts=0;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:AudioSourceChooser<String>(
      label:'Focus bed', libraryChoices:const [
        AudioSourceChoice('bed','Saved bed',AudioSourceKind.preset),
      ],
      auditionSettings:BedAuditionSettings(canPlay:()=>true,volume:()=>.3,
          createPlayer:(){starts++;return _Preview();}),
      resolveAudition:(_)=>pending.future,onChanged:(_)=>fail('Unexpected selection'),
    ))));
    await tester.tap(find.widgetWithText(OutlinedButton,'Library'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preview saved bed (up to 30 seconds)'));await tester.pump();
    expect(find.text('Verifying saved bed…'),findsOneWidget);
    // Dialog cancellation and the inline cancel are distinct buttons.
    await tester.tap(find.widgetWithText(TextButton,'Cancel').last);
    await tester.pumpAndSettle();
    pending.complete('/late/file.flac');await tester.pumpAndSettle();
    expect(starts,0);
    expect(tester.takeException(),isNull);
  });
}
