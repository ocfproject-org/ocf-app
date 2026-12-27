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
import 'package:ocf_preview/focus_journey.dart';
import 'package:ocf_preview/focus_journey_setup.dart';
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

class _PendingLookupLibrary extends ManagedLibrary {
  _PendingLookupLibrary(this.audio, this.pending) : super(Directory.systemTemp);
  final LocalAudio audio;
  final Completer<LocalAudio?> pending;
  @override
  Future<List<LocalAudio>> list() async => [audio];
  @override
  Future<LocalAudio?> readStandaloneByKey(String key) => pending.future;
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

  testWidgets('Focus Journey prep and hold pickers audition without choosing or scrolling to name', (tester) async {
    final players = <_Preview>[];
    final resolved = <String>[];
    final bed = OfficialFocusBed.decode(jsonEncode({'schema':1,'beds':[{
      'level':10, 'tag':'focus-beds-0.3.0', 'bytes':1234,
      'sha256':'a'*64,'seconds':1200,
    }]})).single;
    final catalog = FocusJourneyBedCatalog([bed]);
    final audio = LocalAudio(bed.sha,'flac',bed.title,MediaRole.signalBed,1200);
    final draft = FocusJourneyDraft.starter(title:'Existing name',target:10,catalog:catalog,
        availableAudio:{audio.key:audio});
    await tester.binding.setSurfaceSize(const Size(700, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home:FocusJourneySetupPage(
      initial:draft,catalog:catalog,library:{audio.key:audio},
      bedAudition:BedAuditionSettings(canPlay:()=>true,volume:()=>.31,
          createPlayer:(){final p=_Preview();players.add(p);return p;}),
      resolveBedAudition:(key,origin,{required signalOnly}) async {
        expect(origin,JourneyBedOrigin.catalog);
        expect(key,bed.key);
        resolved.add(key);return '/verified/cached.flac';
      },
    )));
    await tester.pumpAndSettle();
    final title = find.byKey(const ValueKey('journey-title'));
    await tester.tap(title);await tester.pump();
    for (final key in ['prep-bed-energy-ball','hold-bed-0']) {
      final host=find.byKey(ValueKey(key));
      await tester.ensureVisible(host);await tester.pumpAndSettle();
      final button=find.descendant(of:host,matching:find.widgetWithText(OutlinedButton,'Presets'));
      await tester.ensureVisible(button);await tester.pumpAndSettle();
      final before=tester.getTopLeft(button).dy;
      await tester.tap(button);await tester.pumpAndSettle();
      await tester.tap(find.text('Preview saved bed (up to 30 seconds)'));await tester.pump();
      expect(players.last.calls,['play:/verified/cached.flac:0.31']);
      await tester.tap(find.widgetWithText(TextButton,'Cancel').last);
      await tester.pumpAndSettle();
      expect(players.last.calls.last,'dispose');
      expect(find.byType(FocusJourneySetupPage),findsOneWidget);
      expect(tester.getTopLeft(button).dy,closeTo(before,2));
    }
    expect(resolved,[bed.key,bed.key]);
    expect(tester.takeException(),isNull);
  });

  testWidgets('cached selection immediately identifies verification and Back keeps previous choice', (tester) async {
    final pending = Completer<LocalAudio?>();
    final bed = OfficialFocusBed.decode(jsonEncode({'schema':1,'beds':[{
      'level':10, 'tag':'focus-beds-0.3.0', 'bytes':100,
      'sha256':'a'*64,'seconds':1200,
    }]})).single;
    final audio = LocalAudio(bed.sha,'flac',bed.title,MediaRole.signalBed,1200);
    var selections=0;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:OfficialFocusBedButton(
      library:_PendingLookupLibrary(audio,pending),load:() async=>[bed],
      onSelected:(_,_)=>selections++,
    ))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose an official Focus bed'));await tester.pumpAndSettle();
    await tester.tap(find.text(bed.title));await tester.pump();
    expect(find.text('Verifying selected saved bed…'),findsOneWidget);
    expect(find.byType(CircularProgressIndicator),findsOneWidget);
    await tester.pageBack();await tester.pumpAndSettle();
    expect(find.text('Choose an official Focus bed'),findsOneWidget);
    pending.complete(null);await tester.pumpAndSettle();
    expect(selections,0);
    expect(tester.takeException(),isNull);
  });

  testWidgets('one preview lease across nested pickers cancels the previous owner', (tester) async {
    final players=<_Preview>[];
    final settings=BedAuditionSettings(canPlay:()=>true,volume:()=>.4,
        createPlayer:(){final p=_Preview();players.add(p);return p;});
    final a=BedAuditionController(settings,isCurrent:()=>true);
    final b=BedAuditionController(settings,isCurrent:()=>true);
    addTearDown(a.dispose);addTearDown(b.dispose);
    await a.toggle('a',() async=>'/one.flac');
    expect(a.state,BedAuditionState.playing);
    await b.toggle('b',() async=>'/two.flac');
    expect(a.state,BedAuditionState.idle);
    expect(players.first.calls.last,'dispose');
    expect(b.state,BedAuditionState.playing);
    settings.stopCurrent();
    expect(players.last.calls.last,'dispose');
    expect(b.state,BedAuditionState.idle);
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
