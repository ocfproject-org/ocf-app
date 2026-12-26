// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'audio_replacement.dart';
import 'l10n/strings.dart';
import 'media.dart';

enum ReplaceAudioResult { keptOriginal, deletedOriginal }

class AudioReplacementPage extends StatefulWidget {
  const AudioReplacementPage({
    super.key,
    required this.original,
    required this.choices,
    required this.review,
    required this.apply,
  });

  final LocalAudio original;
  final List<LocalAudio> choices;
  final Future<AudioSwapPlan> Function(LocalAudio) review;
  final Future<ReplaceAudioResult> Function(AudioSwapPlan) apply;

  @override
  State<AudioReplacementPage> createState() => _AudioReplacementPageState();
}

class _AudioReplacementPageState extends State<AudioReplacementPage> {
  LocalAudio? _selected;
  AudioSwapPlan? _plan;
  bool _busy = false;
  bool _failed = false;

  Future<void> _choose() async {
    final copy = ocfStrings(context);
    final selected = await showDialog<LocalAudio>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(copy.audioReplaceChoose),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final candidate in widget.choices)
              ListTile(
                title: Text(candidate.title),
                onTap: () => Navigator.pop(context, candidate),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(copy.reminderCancel),
          ),
        ],
      ),
    );
    if (!mounted || selected == null) return;
    setState(() {
      _selected = selected;
      _busy = true;
      _failed = false;
      _plan = null;
    });
    try {
      final next = await widget.review(selected);
      if (mounted) setState(() => _plan = next);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _apply(AudioSwapPlan plan) async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final result = await widget.apply(plan);
      if (mounted) Navigator.pop(context, result);
    } catch (_) {
      if (mounted)
        setState(() {
          _failed = true;
          _plan = null;
        });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final plan = _plan;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(copy.audioReplaceAll)),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(copy.audioReplaceFor(widget.original.title)),
              const SizedBox(height: 12),
              if (widget.choices.isEmpty)
                Text(copy.audioReplaceNoCandidates)
              else
                OutlinedButton(
                  onPressed: _busy ? null : _choose,
                  child: Text(_selected?.title ?? copy.audioReplaceChoose),
                ),
              if (_busy) const LinearProgressIndicator(),
              if (_failed) Text(copy.audioReplaceReviewAgain),
              if (plan != null) ...[
                const SizedBox(height: 8),
                if (plan.savedMix) Text(copy.libraryUseSavedMix),
                if (plan.openMixLanes > 0) Text(copy.libraryUseOpenMix),
                if (plan.workingBackground) Text(copy.timelineBackgroundLabel),
                if (plan.workingBlocks > 0)
                  Text(copy.audioReplaceWorkingCount(plan.workingBlocks)),
                if (plan.presets > 0)
                  Text(copy.audioReplacePresetCount(plan.presets)),
                for (final title in plan.sessions) Text(title),
                if (plan.leftBehind > 0)
                  Text(copy.audioReplaceIncomplete(plan.leftBehind)),
                if (plan.hasChanges)
                  FilledButton(
                    onPressed: _busy ? null : () => _apply(plan),
                    child: Text(
                      plan.canDelete
                          ? copy.audioReplaceAndDelete
                          : copy.audioReplaceEditable,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
