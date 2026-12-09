// SPDX-License-Identifier: Apache-2.0
import 'l10n/app_localizations.dart';
import 'l10n/app_localizations_en.dart';
import 'l10n/strings.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'listening_help.dart';
import 'media.dart';
import 'personal_plan.dart';
import 'personal_takes.dart';
import 'recording.dart';

List<PersonalPromptRow> reusableVoicePrompts(PersonalFunctionCatalog catalog) =>
    [
      for (final key in {
        for (final plan in catalog.functions)
          for (final key in plan.promptKeys)
            if (!plan.isFunctionPrompt(key) &&
                (key.startsWith('hplus.shared.') ||
                    key.startsWith('hplus.optional.')))
              key,
      })
        catalog.prompts[key]!,
    ];

typedef SharedVoiceProgress = ({
  List<PersonalPromptRow> prompts,
  Set<TakePrompt> ready,
});

SharedVoiceProgress inspectSharedVoiceProgress(
  PersonalFunctionCatalog catalog,
  Map<TakePrompt, AcceptedTake> takes,
  Set<String> savedNarration,
) {
  final prompts = reusableVoicePrompts(catalog);
  return (
    prompts: prompts,
    ready: {
      for (final prompt in prompts)
        if (savedNarration.contains(takes[prompt.identity()]?.audio))
          prompt.identity(),
    },
  );
}

Future<void> openSharedVoiceSetup(
  BuildContext context,
  ManagedLibrary library,
  NativeEngine engine,
) async {
  PersonalFunctionCatalog? catalog;
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      settings: const RouteSettings(name: 'create/shared-voice'),
      builder: (context) => SharedVoiceSetupPage(
        load: () async {
          final active = catalog ??= PersonalFunctionCatalog.decode(
            await rootBundle.loadString('assets/personal/en-US.json'),
          );
          final takes = await PersonalTakeIndex(library.root).entries();
          final narration = {
            for (final item in await library.list())
              if (item.role == MediaRole.narration) item.key,
          };
          return inspectSharedVoiceProgress(active, takes, narration);
        },
        record: (context, prompt) async {
          await Navigator.of(context).push<LocalAudio>(
            MaterialPageRoute(
              builder: (_) => RecordingPage(
                library: library,
                engine: engine,
                guided: (
                  name: sharedVoiceLabel(prompt),
                  wording: prompt.text,
                  prompt: prompt.identity(),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

String sharedVoiceLabel(PersonalPromptRow prompt) {
  final words = prompt.key
      .split('.')
      .skip(2)
      .where((word) => word != 'v3')
      .join(' ')
      .replaceAll('-', ' ');
  return '${words[0].toUpperCase()}${words.substring(1)}';
}

class SharedVoiceSetupPage extends StatefulWidget {
  const SharedVoiceSetupPage({
    super.key,
    required this.load,
    required this.record,
  });
  final Future<SharedVoiceProgress> Function() load;
  final Future<void> Function(BuildContext, PersonalPromptRow) record;

  @override
  State<SharedVoiceSetupPage> createState() => _SharedVoiceSetupPageState();
}

class _SharedVoiceSetupPageState extends State<SharedVoiceSetupPage> {
  AppLocalizations _s = AppLocalizationsEn();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _s = ocfStrings(context);
  }

  SharedVoiceProgress? _progress;
  bool _busy = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final progress = await widget.load();
      if (mounted) {
        setState(() {
          _progress = progress;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = _s.sharedVoiceSetupLoadError);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _record(PersonalPromptRow prompt) async {
    if (_busy || _error != null) return;
    setState(() => _busy = true);
    try {
      await widget.record(context, prompt);
      if (mounted) await _load();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _s.sharedVoiceSetupRecordError;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    final next = progress?.prompts
        .where((prompt) => !progress.ready.contains(prompt.identity()))
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text(_s.sharedVoice),
        actions: const [AppHelpButton(AppHelpTopic.voices)],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(_s.sharedVoiceSetupDone),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (progress != null)
                Text(
                  _s.sharedVoiceSetupProgress(
                    (progress.ready.length).toString(),
                    (progress.prompts.length).toString(),
                  ),
                ),
              if (_busy) const LinearProgressIndicator(),
              if (_error case final error?) ...[
                Semantics(liveRegion: true, child: Text(error)),
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () {
                          setState(() => _busy = true);
                          _load();
                        },
                  child: Text(_s.sharedVoiceSetupRetry),
                ),
              ],
              if (next != null)
                FilledButton.icon(
                  onPressed: _busy || _error != null
                      ? null
                      : () => _record(next),
                  icon: const Icon(Icons.mic_none),
                  label: Text(
                    _s.sharedVoiceSetupRecordNext(
                      (sharedVoiceLabel(next)).toString(),
                    ),
                  ),
                ),
              if (progress != null && next == null)
                Text(_s.sharedVoiceSetupAllReady),
              Text(_s.sharedVoiceSetupHelp),
              const SizedBox(height: 12),
              if (progress != null)
                ExpansionTile(
                  title: Text(_s.sharedVoiceSetupShowPrompts),
                  children: [
                    for (final prompt in progress.prompts)
                      ListTile(
                        title: Text(sharedVoiceLabel(prompt)),
                        subtitle: Text(
                          progress.ready.contains(prompt.identity())
                              ? _s.personalFunctionTakeReady
                              : _s.personalFunctionTakeNeeded,
                        ),
                        onTap: _busy || _error != null
                            ? null
                            : () => _record(prompt),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
