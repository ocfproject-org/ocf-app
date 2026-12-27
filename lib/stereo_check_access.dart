// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'l10n/strings.dart';

/// Availability of the independent stereo-check tones. A paused session still
/// owns its playback: it is busy until explicitly stopped by the listener.
enum StereoCheckAccess { ready, busy, unavailable }

StereoCheckAccess stereoCheckAccessFor({
  required bool hasEngine,
  required bool preparing,
  required PlaybackState? state,
}) {
  if (!hasEngine) return StereoCheckAccess.unavailable;
  if (preparing ||
      state == PlaybackState.playing ||
      state == PlaybackState.paused) {
    return StereoCheckAccess.busy;
  }
  return StereoCheckAccess.ready;
}

/// Adjacent, readable reason for a disabled control. Do not offer an action
/// that stops, resumes, or otherwise changes the current meditation.
class StereoCheckAccessNotice extends StatelessWidget {
  const StereoCheckAccessNotice({super.key, required this.access});
  final StereoCheckAccess access;

  @override
  Widget build(BuildContext context) {
    if (access == StereoCheckAccess.ready) return const SizedBox.shrink();
    final copy = ocfStrings(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Semantics(
        liveRegion: true,
        child: Text(
          access == StereoCheckAccess.busy
              ? copy.stereoCheckBusy
              : copy.shellNativeAudioUnavailable,
        ),
      ),
    );
  }
}

/// Used on Settings and Help. Keep the control visible even when playback
/// owns the engine; the explanation is adjacent rather than a hidden tooltip.
class StereoCheckEntry extends StatelessWidget {
  const StereoCheckEntry({
    super.key,
    required this.label,
    required this.access,
    required this.onOpen,
  });
  final String label;
  final StereoCheckAccess access;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      OutlinedButton.icon(
        onPressed: access == StereoCheckAccess.ready ? onOpen : null,
        icon: const Icon(Icons.headphones),
        label: Text(label),
      ),
      StereoCheckAccessNotice(access: access),
    ],
  );
}
