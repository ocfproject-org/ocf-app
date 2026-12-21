// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'custom_reality_check.dart';
import 'l10n/strings.dart';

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
  bool _invalid = false;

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
    } on FormatException {
      setState(() => _invalid = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    return AlertDialog(
      title: Text(
        widget.existing == null
            ? copy.reminderAddCheck
            : copy.reminderCustomEditTitle,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(copy.reminderCustomEditorHelp),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              maxLength: CustomRealityCheck.titleLimit,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: copy.reminderCustomNameLabel,
              ),
            ),
            TextField(
              controller: _prompt,
              maxLength: CustomRealityCheck.promptLimit,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: copy.reminderCustomPromptLabel,
              ),
              onSubmitted: (_) => _save(),
            ),
            if (_invalid)
              Semantics(
                liveRegion: true,
                child: Text(copy.reminderCustomInvalid),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(copy.cancel),
        ),
        FilledButton(onPressed: _save, child: Text(copy.reminderCustomUse)),
      ],
    );
  }
}
