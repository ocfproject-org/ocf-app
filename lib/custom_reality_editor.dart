// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'custom_reality_check.dart';

Future<CustomRealityCheck?> editCustomRealityCheck(
  BuildContext context, {
  CustomRealityCheck? existing,
}) => showDialog(
  context: context,
  builder: (_) => _CustomRealityEditor(existing: existing),
);

class _CustomRealityEditor extends StatefulWidget {
  const _CustomRealityEditor({this.existing});
  final CustomRealityCheck? existing;

  @override
  State<_CustomRealityEditor> createState() => _CustomRealityEditorState();
}

class _CustomRealityEditorState extends State<_CustomRealityEditor> {
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _prompt = TextEditingController(text: widget.existing?.prompt);
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _prompt.dispose();
    super.dispose();
  }

  void _save() {
    try {
      final id = widget.existing?.id;
      final check = id == null
          ? CustomRealityCheck.create(title: _title.text, prompt: _prompt.text)
          : CustomRealityCheck(
              id: id,
              title: _title.text,
              prompt: _prompt.text,
            );
      Navigator.pop(context, check);
    } on FormatException catch (problem) {
      setState(() => _error = problem.message);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.existing == null ? 'Add custom check' : 'Edit custom check',
    ),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Use a safe check you can do without force or risk. Custom text stays on this device. Android controls whether notification details show on the lock screen.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            maxLength: CustomRealityCheck.titleLimit,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'Check name'),
          ),
          TextField(
            controller: _prompt,
            maxLength: CustomRealityCheck.promptLimit,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(labelText: 'What to check'),
            onSubmitted: (_) => _save(),
          ),
          if (_error case final error?)
            Semantics(liveRegion: true, child: Text(error)),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Use this check')),
    ],
  );
}
