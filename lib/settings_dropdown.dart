// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

/// Settings menus keep their existing light appearance. In dark mode the
/// popup separates from the page, and the saved choice is marked independently
/// of the transient keyboard focus highlight.
class SettingsDropdown<T> extends StatelessWidget {
  const SettingsDropdown({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.hint,
  });

  final Map<T, String> options;
  final T? value;
  final ValueChanged<T?>? onChanged;
  final Widget? hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final colors = theme.colorScheme;
    final dropdown = DropdownButton<T>(
      value: value,
      onChanged: onChanged,
      hint: hint,
      isExpanded: true,
      dropdownColor: dark ? colors.surfaceContainerHigh : null,
      itemHeight: dark ? null : kMinInteractiveDimension,
      selectedItemBuilder: dark
          ? (_) => [for (final label in options.values) Text(label)]
          : null,
      items: [
        for (final entry in options.entries)
          DropdownMenuItem<T>(
            value: entry.key,
            child: dark
                ? _DarkMenuChoice(
                    label: entry.value,
                    selected: entry.key == value,
                    accent: colors.primary,
                  )
                : Text(entry.value),
          ),
      ],
    );
    if (!dark) return dropdown;
    return Theme(
      data: theme.copyWith(focusColor: colors.primary.withValues(alpha: .22)),
      child: dropdown,
    );
  }
}

class _DarkMenuChoice extends StatelessWidget {
  const _DarkMenuChoice({
    required this.label,
    required this.selected,
    required this.accent,
  });

  final String label;
  final bool selected;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    // The menu's own InkWell owns focus and normal menu keyboard behavior.
    // Its selection mark remains separate when focus moves to another row.
    final hasFocus = Focus.maybeOf(context)?.hasFocus ?? false;
    final focused =
        hasFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    final edge = BorderSide(color: accent, width: 2);
    return Semantics(
      selected: selected,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: focused ? Border(top: edge, bottom: edge) : null,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: selected
                    ? const TextStyle(fontWeight: FontWeight.w700)
                    : null,
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 22,
              child: selected
                  ? ExcludeSemantics(
                      child: Icon(Icons.check, size: 22, color: accent),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
