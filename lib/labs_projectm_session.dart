// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'l10n/strings.dart';
import 'labs_projectm_viewer.dart';

const labsProjectMEnabled = bool.fromEnvironment('OCF_PRIVATE_LABS');
const _renderer = MethodChannel('org.ocfproject.ocf.labs/visualizer');

Future<void> openLabsProjectM(
  BuildContext context,
  NativeEngine engine,
  Listenable updates,
) async {
  final viewport = MediaQuery.sizeOf(context);
  final longSide = math.max(viewport.width, viewport.height);
  final scale = math.min(
    MediaQuery.devicePixelRatioOf(context),
    1080 / longSide,
  );
  final words = ocfStrings(context);
  int? texture;
  LabsVisualAudioTap? audio;
  Timer? timer;
  var busy = false, failed = false, running = false;
  final playing = ValueNotifier(engine.state == PlaybackState.playing);
  final errors = ValueNotifier(false);
  void refresh() {
    playing.value = engine.state == PlaybackState.playing;
  }

  Future<void> frame() async {
    if (busy || failed || !running) return;
    final pcm = audio?.read();
    if (pcm == null || pcm.isEmpty) return;
    busy = true;
    try {
      await _renderer.invokeMethod<void>('pcm', {
        'id': texture,
        'samples': pcm,
      });
    } catch (_) {
      failed = true;
      errors.value = true;
    } finally {
      busy = false;
    }
  }

  try {
    _renderer.setMethodCallHandler((call) async {
      if (call.method == 'surfaceFailed' &&
          (texture == null || call.arguments == texture)) {
        failed = true;
        errors.value = true;
        timer?.cancel();
        audio?.enable(false);
      }
    });
    texture = await _renderer.invokeMethod<int>('open', {
      'width': (viewport.width * scale).round().clamp(1, 1080),
      'height': (viewport.height * scale).round().clamp(1, 1080),
      'preset': _preset,
    });
    if (texture == null || !context.mounted) return;
    audio = engine.openLabsVisualAudio();
    updates.addListener(refresh);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => LabsProjectMViewer(
          texture: ValueListenableBuilder(
            valueListenable: errors,
            builder: (context, hasError, child) => hasError
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        words.labsVisualFailed,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : child!,
            child: Texture(textureId: texture!),
          ),
          audioPlaying: playing,
          onStateChanged: (state) {
            running = state.animate && !failed;
            audio?.enable(running);
            timer?.cancel();
            if (running) {
              timer = Timer.periodic(
                const Duration(milliseconds: 33),
                (_) => unawaited(frame()),
              );
            }
            unawaited(
              _renderer
                  .invokeMethod<void>('state', {
                    'id': texture,
                    'animate': running,
                    'keepScreenOn': state.keepScreenOn && !failed,
                  })
                  .catchError((Object _) {}),
            );
          },
          exitLabel: words.labsExitFullScreen,
          pauseLabel: words.labsPauseVisuals,
          resumeLabel: words.labsResumeVisuals,
          reducedMotionLabel: words.labsReduceMotion,
        ),
      ),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(words.labsVisualFailed)));
    }
  } finally {
    running = false;
    timer?.cancel();
    updates.removeListener(refresh);
    audio?.dispose();
    _renderer.setMethodCallHandler(null);
    if (texture != null) {
      try {
        await _renderer.invokeMethod<void>('close', {'id': texture});
      } catch (_) {
        // Activity destruction also closes the window and worker.
      }
    }
    playing.dispose();
    errors.dispose();
  }
}

const _preset = r'''
[preset00]
MILKDROP_PRESET_VERSION=201
PSVERSION_WARP=0
PSVERSION_COMP=3
fDecay=0
warp=0
wave_a=0
comp_1=`shader_body
comp_2=`{
comp_3=`float2 p = uv - float2(0.5, 0.5);
comp_4=`p.x *= texsize.x / texsize.y;
comp_5=`float3 accum = float3(0.022, 0.034, 0.055);
comp_6=`for (int i = 0; i < 7; ++i) {
comp_7=`  float f = float(i);
comp_8=`  float phase = time * 0.32 - f * 0.42;
comp_9=`  float angle = f * 0.12 + 0.38 * sin(phase);
comp_10=`  float2 drift = 0.029 * float2(cos(phase), sin(phase)) * f / 6.0;
comp_11=`  float2 t = p - drift;
comp_12=`  float2 q = float2(t.x * cos(angle) - t.y * sin(angle), t.x * sin(angle) + t.y * cos(angle));
comp_13=`  float span = 0.062 + f * 0.090 + 0.016 * sin(phase);
comp_14=`  float dist = abs(max(abs(q.x), abs(q.y)) - span);
comp_15=`  float edge = 1.0 - smoothstep(0.002, 0.008, dist);
comp_16=`  float halo = 1.0 - smoothstep(0.005, 0.024, dist);
comp_17=`  float3 ink = lerp(float3(0.12, 0.56, 0.62), float3(0.34, 0.31, 0.53), f / 6.0);
comp_18=`  accum = max(accum, float3(0.022, 0.034, 0.055) + ink * (0.58 * edge + 0.16 * halo));
comp_19=`}
comp_20=`float point = 1.0 - smoothstep(0.005, 0.010, length(p));
comp_21=`ret = min(max(accum, float3(0.22, 0.44, 0.48) * point), float3(0.30, 0.47, 0.50));
comp_22=`}

''';
