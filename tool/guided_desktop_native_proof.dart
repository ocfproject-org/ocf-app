// SPDX-License-Identifier: Apache-2.0
// Test-only application. Runs actual approved native detailed documents, not
// the ordinary app navigation; qualification of shared routes is separate.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/desktop_guided_viewport.dart';
import 'package:ocf_preview/guided_native_viewport.dart';
import 'package:ocf_preview/paths_model.dart';
import 'package:ocf_preview/stillwater_labs.dart';

const prefix = 'org.ocfproject.ocf.labs/';
final root = desktopGuidedHostChannel;
final scenes = <(String, Map<String, Object>)>[
  ('stillwater', {'locale': 'en'}),
  ('stillwater', {'locale': 'en', 'mode': 'energyBar'}),
  ('light-and-box', {'locale': 'en', 'mode': 'trip'}),
  ('light-and-box', {'locale': 'en', 'mode': 'box'}),
  ('paths', {'map': PathsMap().kitJson(), 'slot': 'free', 'seconds': 0}),
];

void require(bool ok, String stage) {
  if (!ok) throw StateError(stage);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!desktopGuidedHostProof ||
      Platform.environment['OCF_DESKTOP_PROOF_RECEIPT'] == null) {
    exit(2);
  }
  runApp(MaterialApp(home: const NativeProof()));
}

class NativeProof extends StatefulWidget {
  const NativeProof({super.key});
  @override
  State<NativeProof> createState() => _NativeProofState();
}

class _NativeProofState extends State<NativeProof> {
  int stage = -1;
  double width = 640;
  Completer<int>? creation;
  final List<Object> receipts = [];
  String phase = 'capability';
  int activeScene = -1;
  Map<String, int> lastEvidence = {};
  int? activeId;
  final checkpointClock = Stopwatch()..start();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(run()));
  }

  Future<Map<String, int>> pixels(int id) async {
    final evidence = (await root.invokeMapMethod<String, int>('proofEvidence', {
      'id': id,
    }))!;
    lastEvidence = evidence;
    if (checkpointClock.elapsedMilliseconds >= 1000) checkpoint();
    return evidence;
  }

  void observe(String value) {
    phase = value;
    checkpoint();
  }

  Future<Map<String, int>> awaitPixels(
    int id,
    bool Function(Map<String, int>) ok,
  ) async {
    final until = DateTime.now().add(const Duration(seconds: 30));
    do {
      final p = await pixels(id);
      if (ok(p)) return p;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    } while (DateTime.now().isBefore(until));
    throw StateError('pixel evidence deadline');
  }

  Future<void> run() async {
    try {
      observe('capability');
      require(await initializeDesktopGuidedViewport(), 'native capability');
      for (var i = 0; i < scenes.length; i++) {
        final (scene, args) = scenes[i];
        activeScene = i;
        activeId = null;
        lastEvidence = {};
        observe('create');
        creation = Completer<int>();
        setState(() {
          stage = i;
          width = 640;
        });
        final id = await creation!.future.timeout(const Duration(seconds: 30));
        activeId = id;
        observe('initial-pixels');
        final view = MethodChannel('$prefix$scene/$id');
        final before = await awaitPixels(
          id,
          (p) => p['frames']! >= 3 && p['nonblack']! > 20 && p['varied']! > 20,
        );
        observe('renderer-ready');
        final deadline = DateTime.now().add(const Duration(seconds: 30));
        while (await view.invokeMethod<bool>('ready') != true) {
          require(DateTime.now().isBefore(deadline), 'renderer ready');
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
        observe('offline');
        require(
          await view.invokeMethod<bool>('proofOfflineStart') == true,
          'offline start',
        );
        final offlineDeadline = DateTime.now().add(const Duration(seconds: 5));
        String? offline;
        do {
          offline = await view.invokeMethod<String>('proofOfflineResult');
          if (offline == 'rejected') break;
          require(
            offline != 'unexpected-response' &&
                DateTime.now().isBefore(offlineDeadline),
            'offline resource rejection',
          );
          await Future<void>.delayed(const Duration(milliseconds: 100));
        } while (true);
        Future<Map<String, dynamic>> state(String method) async =>
            jsonDecode((await view.invokeMethod<String>(method))!)
                as Map<String, dynamic>;
        Map<String, dynamic>? cueState;
        observe('cue');
        if (scene == 'stillwater') {
          require(
            await view.invokeMethod<bool>(
                  'appearance',
                  jsonEncode(const StillwaterAppearance(tint: 'gold').toJson()),
                ) ==
                true,
            'appearance',
          );
          require(
            (await state('snapshot'))['tint'] == 'gold',
            'appearance readback',
          );
          if (args['mode'] == 'energyBar') {
            require(
              await view.invokeMethod<bool>('lessonPosition', 12000) == true,
              'lesson cue',
            );
            cueState = await state('status');
            require(
              cueState['energyBar'] == true &&
                  ((cueState['clock'] as num) - 12).abs() < 1,
              'lesson readback',
            );
          }
        } else if (scene == 'light-and-box') {
          final mode = args['mode'];
          if (mode == 'box') {
            require(
              await view.invokeMethod<bool>('position', 20) == true,
              'box cue',
            );
          } else {
            require(
              await view.invokeMethod<bool>('focus', {
                    'level': 15,
                    'progress': .5,
                  }) ==
                  true,
              'trip cue',
            );
          }
          cueState = await state('status');
          require(cueState['mode'] == mode, 'actual box/trip mode retained');
          if (mode == 'trip')
            require(cueState['level'] == 15, 'trip focus readback');
        } else {
          require(
            await view.invokeMethod<bool>('sync', {
                  'slot': 'focus.10',
                  'seconds': 120,
                  'running': false,
                }) ==
                true,
            'paths cue',
          );
          cueState = await state('state');
          require(cueState['slot'] == 'focus.10', 'paths cue readback');
        }
        observe('input');
        for (final (kind, x, pressed) in [
          ('down', .45, 1),
          ('move', .65, 1),
          ('up', .65, 0),
        ]) {
          require(
            await root.invokeMethod<bool>('input', {
                  'id': id,
                  'kind': kind,
                  'x': x,
                  'y': .55,
                  'buttons': 1,
                  'pressed': pressed,
                }) ==
                true,
            'native input',
          );
        }
        if (scene == 'paths') {
          final after = await state('state');
          require(
            after['yaw'] != cueState!['yaw'] ||
                after['pitch'] != cueState['pitch'],
            'actual Paths camera responds to pointer',
          );
        }
        observe('changed-pixels');
        final changed = await awaitPixels(
          id,
          (p) => p['changes']! > before['changes']! && p['inputs']! >= 3,
        );
        observe('suspend');
        await root.invokeMethod<void>('visibility', {
          'id': id,
          'visible': false,
        });
        await Future<void>.delayed(const Duration(milliseconds: 500));
        final stopped = await pixels(id);
        await Future<void>.delayed(const Duration(milliseconds: 500));
        require((await pixels(id))['frames'] == stopped['frames']!, 'suspend');
        observe('resume-resize');
        await root.invokeMethod<void>('visibility', {
          'id': id,
          'visible': true,
        });
        setState(() => width = 480);
        final resized = await awaitPixels(
          id,
          (p) =>
              p['frames']! > stopped['frames']! &&
              p['width']! != changed['width']! &&
              p['varied']! > 20,
        );
        observe('dispose');
        setState(() => stage = -1);
        await Future<void>.delayed(const Duration(milliseconds: 500));
        bool removed = false;
        try {
          await pixels(id);
        } on PlatformException {
          removed = true;
        }
        require(removed, 'dispose');
        receipts.add({
          'scene': scene,
          'mode': args['mode'] ?? scene,
          'before': before,
          'changed': changed,
          'resized': resized,
          'disposed': removed,
          'syntheticFetch': offline,
          'cueReadback': true,
          'pathsCameraReadback': scene == 'paths',
        });
        activeId = null;
        observe('scene-complete');
      }
      observe('complete');
      checkpoint(terminal: true, passed: true);
      exit(0);
    } catch (error) {
      // Only a fixed error class and last observed numeric counters. Never
      // save a stack, platform exception message, renderer content or pixels.
      final id = activeId;
      if (id != null) {
        try {
          final observed = await root
              .invokeMapMethod<String, int>('proofEvidence', {'id': id})
              .timeout(const Duration(seconds: 2));
          if (observed != null) lastEvidence = observed;
        } catch (_) {}
      }
      checkpoint(
        terminal: true,
        failure: switch (error) {
          TimeoutException() => 'timeout',
          PlatformException() => 'platform',
          StateError() => 'assertion',
          _ => 'other',
        },
      );
      exit(1);
    }
  }

  void checkpoint({
    bool terminal = false,
    bool passed = false,
    String? failure,
  }) {
    final file = File(Platform.environment['OCF_DESKTOP_PROOF_RECEIPT']!);
    // A killed process leaves the last complete checkpoint rather than
    // partial JSON. The workflow independently bounds and validates it.
    final pending = File('${file.path}.pending');
    pending.writeAsStringSync(
      jsonEncode({
        'schema': 1,
        'source': Platform.environment['OCF_DESKTOP_PROOF_SOURCE'] ?? '',
        'terminal': terminal,
        'passed': passed,
        'completed': receipts.length,
        'receipts': receipts,
        'phase': phase,
        'activeScene': activeScene,
        'lastEvidence': lastEvidence,
        'failure': failure,
      }),
      flush: true,
    );
    pending.renameSync(file.path);
    checkpointClock.reset();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: stage < 0
          ? const Text('Native guided proof')
          : SizedBox(
              width: width,
              height: 360,
              child: GuidedNativeViewport(
                key: ValueKey(stage),
                viewType: '$prefix${scenes[stage].$1}',
                creationParams: scenes[stage].$2,
                onCreated: (id) => creation?.complete(id),
                onUnavailable: () {
                  if (creation?.isCompleted == false)
                    creation!.completeError(StateError('unavailable'));
                },
              ),
            ),
    ),
  );
}
