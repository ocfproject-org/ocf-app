// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

typedef _EditorBuilder = Widget Function(
  FocusNode? focus,
  bool readOnly,
  bool autofocus,
  VoidCallback? begin,
  VoidCallback? complete,
);

/// Keep the ordinary Material field and its original key/controller/form
/// behavior, adding a separate remote traversal stop only on television.
Widget televisionTextField({
  Key? key,
  TextEditingController? controller,
  InputDecoration? decoration = const InputDecoration(),
  TextInputType? keyboardType,
  TextInputAction? textInputAction,
  TextCapitalization textCapitalization = TextCapitalization.none,
  bool autofocus = false,
  bool readOnly = false,
  bool? autocorrect,
  bool enableSuggestions = true,
  bool obscureText = false,
  bool enableIMEPersonalizedLearning = true,
  int? maxLines = 1,
  int? minLines,
  int? maxLength,
  ValueChanged<String>? onChanged,
  ValueChanged<String>? onSubmitted,
  List<TextInputFormatter>? inputFormatters,
  bool? enabled,
  ScrollController? scrollController,
  Iterable<String>? autofillHints = const <String>[],
}) => _TelevisionInput(
  key: key == null ? null : ValueKey(('tv-input', key)),
  enabled: enabled ?? decoration?.enabled ?? true,
  readOnly: readOnly,
  autofocus: autofocus,
  submit: onSubmitted,
  builder: (focus, remoteReadOnly, auto, begin, complete) => TextField(
    key: key,
    focusNode: focus,
    controller: controller,
    decoration: decoration,
    keyboardType: keyboardType,
    textInputAction: textInputAction,
    textCapitalization: textCapitalization,
    autofocus: auto,
    readOnly: remoteReadOnly,
    canRequestFocus: focus == null || !remoteReadOnly,
    autocorrect: autocorrect,
    enableSuggestions: enableSuggestions,
    obscureText: obscureText,
    enableIMEPersonalizedLearning: enableIMEPersonalizedLearning,
    maxLines: maxLines,
    minLines: minLines,
    maxLength: maxLength,
    onChanged: onChanged,
    onSubmitted: onSubmitted,
    onEditingComplete: complete,
    onTap: begin,
    inputFormatters: inputFormatters,
    enabled: enabled,
    scrollController: scrollController,
    autofillHints: autofillHints,
  ),
);

Widget televisionTextFormField({
  Key? key,
  TextEditingController? controller,
  String? initialValue,
  InputDecoration? decoration = const InputDecoration(),
  TextInputType? keyboardType,
  TextInputAction? textInputAction,
  TextCapitalization textCapitalization = TextCapitalization.none,
  bool autofocus = false,
  bool readOnly = false,
  int? maxLines = 1,
  int? minLines,
  int? maxLength,
  ValueChanged<String>? onChanged,
  ValueChanged<String>? onFieldSubmitted,
  FormFieldSetter<String>? onSaved,
  FormFieldValidator<String>? validator,
  bool? enabled,
  AutovalidateMode? autovalidateMode,
  List<TextInputFormatter>? inputFormatters,
  Iterable<String>? autofillHints,
}) => _TelevisionInput(
  key: key == null ? null : ValueKey(('tv-input', key)),
  enabled: enabled ?? decoration?.enabled ?? true,
  readOnly: readOnly,
  autofocus: autofocus,
  submit: onFieldSubmitted,
  builder: (focus, remoteReadOnly, auto, begin, complete) => TextFormField(
    key: key,
    focusNode: focus,
    controller: controller,
    initialValue: initialValue,
    decoration: decoration,
    keyboardType: keyboardType,
    textInputAction: textInputAction,
    textCapitalization: textCapitalization,
    autofocus: auto,
    readOnly: remoteReadOnly,
    canRequestFocus: focus == null || !remoteReadOnly,
    maxLines: maxLines,
    minLines: minLines,
    maxLength: maxLength,
    onChanged: onChanged,
    onFieldSubmitted: onFieldSubmitted,
    onSaved: onSaved,
    validator: validator,
    onEditingComplete: complete,
    onTap: begin,
    enabled: enabled,
    autovalidateMode: autovalidateMode,
    inputFormatters: inputFormatters,
    autofillHints: autofillHints,
  ),
);

class _TvEditExitIntent extends Intent {
  const _TvEditExitIntent(this.key);
  final LogicalKeyboardKey key;
}

class _TelevisionInput extends StatefulWidget {
  const _TelevisionInput({
    super.key,
    required this.enabled,
    required this.readOnly,
    required this.autofocus,
    required this.builder,
    this.submit,
  });
  final bool enabled, readOnly, autofocus;
  final _EditorBuilder builder;
  final ValueChanged<String>? submit;
  @override
  State<_TelevisionInput> createState() => _TelevisionInputState();
}

class _TelevisionInputState extends State<_TelevisionInput> {
  final _stop = FocusNode(debugLabel: 'TV input traversal');
  final _editor = FocusNode(
    debugLabel: 'TV explicit editor',
    canRequestFocus: false,
    skipTraversal: true,
  );
  bool _editing = false;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _editor.addListener(_editorFocusChanged);
  }

  void _editorFocusChanged() {
    if (!mounted || !_editing || _starting || _editor.hasFocus) return;
    // A separate control was selected independently. Do not steal its focus.
    _editor.canRequestFocus = false;
    setState(() => _editing = false);
  }

  void _begin() {
    if (!mounted || _editing || !widget.enabled || widget.readOnly) return;
    setState(() {
      _editing = true;
      _starting = true;
      _editor.canRequestFocus = true;
    });
    // Let the actual field rebuild writable before opening the editor.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_editing) return;
      _editor.requestFocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _starting = false;
        if (_editing && !_editor.hasFocus) _editorFocusChanged();
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    });
  }

  void _finish({TraversalDirection? direction, bool? forwards}) {
    if (!mounted || !_editing) return;
    _starting = false;
    setState(() => _editing = false);
    _editor.canRequestFocus = false;
    // Leave the editor before requesting the next route control. The actual
    // input focus loss closes its IME connection without an extra Back press.
    _stop.requestFocus();
    if (direction == null && forwards == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _editing || !_stop.hasPrimaryFocus) return;
      if (direction != null && _stop.focusInDirection(direction)) return;
      if (forwards != null) {
        forwards ? _stop.nextFocus() : _stop.previousFocus();
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _complete() {
    // Match the ordinary editor's completion behavior before focus leaves.
    _editor.context
        ?.findAncestorStateOfType<EditableTextState>()
        ?.widget
        .controller
        .clearComposing();
    _finish(direction: TraversalDirection.down, forwards: true);
  }

  KeyEventResult _key(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final activate =
        key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.browserSearch;
    if (!_editing) {
      if (_stop.hasPrimaryFocus &&
          activate &&
          event is KeyDownEvent &&
          widget.enabled &&
          !widget.readOnly) {
        _begin();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    return _editExit(key, repeated: event is KeyRepeatEvent)
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  bool _editExit(LogicalKeyboardKey key, {bool repeated = false}) {
    if (!_editing) return false;
    // Vertical navigation is always an escape from edit mode on TV. Left
    // and right remain normal cursor editing; ordinary handheld is untouched.
    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown) {
      _finish(
        direction: key == LogicalKeyboardKey.arrowUp
            ? TraversalDirection.up
            : TraversalDirection.down,
      );
      return true;
    }
    if (key == LogicalKeyboardKey.tab) {
      _finish(forwards: !HardwareKeyboard.instance.isShiftPressed);
      return true;
    }
    if (key == LogicalKeyboardKey.escape ||
        key == LogicalKeyboardKey.goBack ||
        key == LogicalKeyboardKey.browserBack) {
      _finish();
      return true;
    }
    if (key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.browserSearch) {
      if (!repeated) {
        final value = _editor.context
            ?.findAncestorStateOfType<EditableTextState>()
            ?.widget
            .controller
            .text;
        _complete();
        if (value != null) widget.submit?.call(value);
      }
      return true;
    }
    return false;
  }

  Widget _editorShortcuts(Widget child) => Shortcuts(
    shortcuts: const {
      SingleActivator(LogicalKeyboardKey.arrowUp): _TvEditExitIntent(
        LogicalKeyboardKey.arrowUp,
      ),
      SingleActivator(LogicalKeyboardKey.arrowDown): _TvEditExitIntent(
        LogicalKeyboardKey.arrowDown,
      ),
      SingleActivator(LogicalKeyboardKey.tab): _TvEditExitIntent(
        LogicalKeyboardKey.tab,
      ),
      SingleActivator(LogicalKeyboardKey.tab, shift: true): _TvEditExitIntent(
        LogicalKeyboardKey.tab,
      ),
      SingleActivator(LogicalKeyboardKey.escape, includeRepeats: false):
          _TvEditExitIntent(LogicalKeyboardKey.escape),
      SingleActivator(LogicalKeyboardKey.goBack, includeRepeats: false):
          _TvEditExitIntent(LogicalKeyboardKey.goBack),
      SingleActivator(LogicalKeyboardKey.browserBack, includeRepeats: false):
          _TvEditExitIntent(LogicalKeyboardKey.browserBack),
      SingleActivator(LogicalKeyboardKey.enter, includeRepeats: false):
          _TvEditExitIntent(LogicalKeyboardKey.enter),
      SingleActivator(LogicalKeyboardKey.numpadEnter, includeRepeats: false):
          _TvEditExitIntent(LogicalKeyboardKey.numpadEnter),
      SingleActivator(LogicalKeyboardKey.select, includeRepeats: false):
          _TvEditExitIntent(LogicalKeyboardKey.select),
      SingleActivator(LogicalKeyboardKey.browserSearch, includeRepeats: false):
          _TvEditExitIntent(LogicalKeyboardKey.browserSearch),
    },
    child: Actions(
      actions: {
        _TvEditExitIntent: CallbackAction<_TvEditExitIntent>(
          onInvoke: (intent) {
            _editExit(intent.key);
            return null;
          },
        ),
      },
      child: child,
    ),
  );

  @override
  void didUpdateWidget(covariant _TelevisionInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_editing && (!widget.enabled || widget.readOnly)) {
      _editing = false;
      _starting = false;
      _editor.canRequestFocus = false;
    }
  }

  @override
  void dispose() {
    _editor.removeListener(_editorFocusChanged);
    _editor.dispose();
    _stop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.navigationModeOf(context) != NavigationMode.directional) {
      return widget.builder(
        null,
        widget.readOnly,
        widget.autofocus,
        null,
        null,
      );
    }
    return Focus(
      focusNode: _stop,
      canRequestFocus: widget.enabled,
      autofocus: widget.autofocus,
      onKeyEvent: _key,
      child: PopScope(
        canPop: !_editing,
        onPopInvokedWithResult: (popped, _) {
          if (!popped && _editing) _finish();
        },
        child: Semantics(
          onTap: !_editing && widget.enabled && !widget.readOnly
              ? _begin
              : null,
          child: _editorShortcuts(
            widget.builder(
              _editor,
              !_editing || widget.readOnly,
              false,
              _begin,
              _complete,
            ),
          ),
        ),
      ),
    );
  }
}
