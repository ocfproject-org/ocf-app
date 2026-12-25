// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'l10n/narration_language.dart';
import 'l10n/strings.dart';
import 'media.dart';
import 'personal_draft_catalog.dart';
import 'personal_takes.dart';

/// A text preview is intentionally not the recorder or timed assembly path.
class PersonalDraftView extends StatefulWidget {
  const PersonalDraftView({
    super.key,
    required this.locale,
    required this.library,
    required this.requestedId,
    required this.loader,
  });

  final String locale;
  final ManagedLibrary library;
  final String? requestedId;
  final PersonalDraftLoader loader;

  @override
  State<PersonalDraftView> createState() => _PersonalDraftViewState();
}

typedef _Loaded = ({
  PersonalDraftCatalog catalog,
  Map<TakePrompt, AcceptedTake> accepted,
  Set<String> recordings,
});

class _PersonalDraftViewState extends State<PersonalDraftView> {
  late Future<_Loaded> _draft = _load();
  String? _selected;

  Future<_Loaded> _load() async {
    final catalog = await widget.loader.load(widget.locale);
    final accepted = await PersonalTakeIndex(widget.library.root).entries();
    final media = await widget.library.inspect();
    return (
      catalog: catalog,
      accepted: accepted,
      recordings: {
        for (final item in media)
          if (item.role == MediaRole.narration) item.key,
      },
    );
  }

  @override
  void didUpdateWidget(covariant PersonalDraftView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.locale != widget.locale ||
        oldWidget.requestedId != widget.requestedId ||
        oldWidget.library != widget.library ||
        oldWidget.loader != widget.loader) {
      _selected = null;
      _draft = _load();
    }
  }

  String _reason(AppLocalizations copy, PersonalDraftUnavailable failure) =>
      switch (failure.reason) {
        PersonalDraftFailure.notBundled => copy.personalDraftNotBundled,
        PersonalDraftFailure.invalid ||
        PersonalDraftFailure.timingMismatch => copy.personalDraftInvalid,
        PersonalDraftFailure.functionUnavailable =>
          copy.personalDraftFunctionUnavailable,
        PersonalDraftFailure.gatedReference => copy.personalDraftGated(
          '${failure.reference}',
        ),
      };

  @override
  Widget build(BuildContext context) => _build(ocfStrings(context));

  Widget _build(AppLocalizations copy) => Scaffold(
    appBar: AppBar(title: Text(copy.personalDraftTitle)),
    body: FutureBuilder<_Loaded>(
      future: _draft,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final error = snapshot.error;
        final data = snapshot.data;
        if (data == null || error != null) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                error is PersonalDraftUnavailable
                    ? _reason(copy, error)
                    : copy.personalDraftReadFailed,
              ),
            ],
          );
        }
        final catalog = data.catalog;
        final ids = [...catalog.functions.keys, ...catalog.unavailable.keys]
          ..sort();
        final id = widget.requestedId ?? _selected ?? ids.first;
        final function = catalog.functions[id];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(copy.personalDraftReadOnly),
            if (widget.requestedId == null)
              DropdownButton<String>(
                value: id,
                isExpanded: true,
                items: [
                  for (final candidate in ids)
                    DropdownMenuItem(
                      value: candidate,
                      child: Text(
                        catalog.functions[candidate]?.title ?? candidate,
                        locale: catalog.functions.containsKey(candidate)
                            ? narrationLanguage(catalog.locale)
                            : null,
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => _selected = value),
              ),
            if (function == null)
              Text(
                _reason(
                  copy,
                  catalog.unavailable[id] ??
                      const PersonalDraftUnavailable(
                        PersonalDraftFailure.functionUnavailable,
                      ),
                ),
              )
            else ...[
              Text(
                function.title,
                style: Theme.of(context).textTheme.titleLarge,
                locale: narrationLanguage(catalog.locale),
              ),
              for (final event in function.events)
                ListTile(
                  key: ValueKey(event.id),
                  title: Text(
                    event.prompt.text,
                    locale: narrationLanguage(event.prompt.locale),
                  ),
                  subtitle: Text(
                    data.recordings.contains(
                          data.accepted[event.prompt.identity()]?.audio,
                        )
                        ? copy.personalDraftSavedTake(event.section)
                        : event.section,
                  ),
                ),
            ],
          ],
        );
      },
    ),
  );
}
