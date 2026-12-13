// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'function_cue_style.dart';
import 'morning_cue_catalog.dart';

class MorningCuePicker extends StatefulWidget {
  const MorningCuePicker({
    super.key,
    required this.load,
    required this.existing,
  });
  final Future<List<MorningCueChoice>> Function() load;
  final Set<String> existing;

  @override
  State<MorningCuePicker> createState() => _MorningCuePickerState();
}

class _MorningCuePickerState extends State<MorningCuePicker> {
  late final _choices = widget.load();
  bool _historical = false;
  String _query = '';

  String _search(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
  bool _matches(MorningCueChoice choice) {
    final value = _search('${choice.title} ${choice.text} ${choice.group}');
    final query = _search(_query);
    return query.split(' ').every(value.contains) ||
        value.replaceAll(' ', '').contains(query.replaceAll(' ', ''));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Choose a guide cue')),
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    ChoiceChip(
                      label: const Text('OCF'),
                      selected: !_historical,
                      onSelected: (_) => setState(() => _historical = false),
                    ),
                    ChoiceChip(
                      label: const Text('Original Human Plus'),
                      selected: _historical,
                      onSelected: (_) => setState(() => _historical = true),
                    ),
                  ],
                ),
                TextField(
                  onChanged: (value) => setState(() => _query = value),
                  decoration: const InputDecoration(
                    labelText: 'Search cues',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<MorningCueChoice>>(
              future: _choices,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Could not open the cue catalog. Existing cues were not changed.',
                    ),
                  );
                }
                final choices = snapshot.data;
                if (choices == null)
                  return const Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: 'Loading guide cues',
                    ),
                  );
                final visible = choices
                    .where(
                      (x) =>
                          (x.row['kind'] == 'hplus') == _historical &&
                          _matches(x),
                    )
                    .toList();
                if (visible.isEmpty)
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No matching cues.'),
                  );
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  itemCount: visible.length,
                  itemBuilder: (context, index) {
                    final choice = visible[index];
                    final added = widget.existing.contains(
                      morningChoiceKey(choice.row),
                    );
                    return ListTile(
                      title: Text(
                        choice.text,
                        style: added ? null : functionCueStyle(context),
                      ),
                      subtitle: Text(
                        '${choice.title} · ${choice.group}${added ? ' · Already added' : ''}',
                      ),
                      enabled: !added,
                      trailing: Icon(added ? Icons.check : Icons.add),
                      onTap: added
                          ? null
                          : () => Navigator.pop(context, choice),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
