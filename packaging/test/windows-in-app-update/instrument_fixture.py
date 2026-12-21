#!/usr/bin/env python3
"""Private fixture only: add sanitized breadcrumbs without replacing app operations."""
from pathlib import Path

p = Path("lib/windows_setup_update.dart")
s = p.read_text()
def unique(old: str, new: str) -> None:
    global s
    if s.count(old) != 1:
        raise ValueError("Exact fixture trace anchor changed")
    s = s.replace(old, new, 1)

unique("const _cleanupGrace", """void _fixtureBreadcrumb(String phase) {
  final path = Platform.environment['OCF_PRIVATE_UPDATER_QA_TRACE'];
  if (path != null) File(path).writeAsStringSync(
    '$phase\\n', mode: FileMode.append, flush: true,
  );
}
const _cleanupGrace""")
unique("  final slot = await _allocateSetupSlot", """  _fixtureBreadcrumb('receipt-verified');
  final slot = await _allocateSetupSlot""")
unique("  final file = File('${slot.directory.path}", """  _fixtureBreadcrumb('slot-allocated');
  final file = File('${slot.directory.path}""")
unique("    final saved = await _attachment.invokeMethod<bool>('attachmentSave',", """    _fixtureBreadcrumb('setup-bytes-verified');
    final saved = await _attachment.invokeMethod<bool>('attachmentSave',""")
unique("    if (saved != true || !await setup.stillVerified())", """    _fixtureBreadcrumb(saved == true ? 'attachment-allowed' : 'attachment-denied');
    if (saved != true || !await setup.stillVerified())""")
unique("    return setup;","    _fixtureBreadcrumb('setup-ready');\n    return setup;")
p.write_text(s)

native = Path("windows/runner/flutter_window.cpp")
source = native.read_text()
anchor = "        result->Success(flutter::EncodableValue(SUCCEEDED(hr)));"
if source.count(anchor) != 1:
    raise ValueError("Exact native attachment result anchor changed")
trace = r'''
        wchar_t fixture_trace[MAX_PATH + 1]{};
        const DWORD trace_len = GetEnvironmentVariableW(
            L"OCF_PRIVATE_UPDATER_QA_TRACE", fixture_trace, MAX_PATH + 1);
        if (trace_len != 0 && trace_len <= MAX_PATH) {
          const HANDLE log = CreateFileW(fixture_trace, FILE_APPEND_DATA,
              FILE_SHARE_READ, nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
          if (log != INVALID_HANDLE_VALUE) {
            char code[40]{};
            const int code_len = sprintf_s(code, "attachment-hr-%08lX\n",
                static_cast<unsigned long>(hr));
            DWORD recorded = 0;
            if (code_len > 0)
              WriteFile(log, code, static_cast<DWORD>(code_len), &recorded, nullptr);
            CloseHandle(log);
          }
        }
'''
native.write_text(source.replace(anchor, trace + "\n" + anchor, 1))

action = Path("lib/windows_setup_update_action.dart")
text = action.read_text()
boundaries = {
    "        _phase = offer == null ? _UpdatePhase.none : _UpdatePhase.offer;":
        "        _traceUpdateAction('dialog-download-shown');",
    "    setState(() => _phase = _UpdatePhase.download);":
        "    _traceUpdateAction('download-activated');",
    "      final setup = await action.stage(_offer!, action.version);":
        "      _traceUpdateAction('stage-entered');",
    "        _phase = _UpdatePhase.verified;":
        "        _traceUpdateAction('dialog-open-shown');",
    "      if (!await setup.stillVerified()) {":
        "      _traceUpdateAction('pre-open-rehash-start');",
    "      _handoffAttempted = true;":
        "      _traceUpdateAction('pre-open-rehash-passed');",
    "    setState(() => _phase = _UpdatePhase.opening);":
        "    _traceUpdateAction('open-activated');",
}
for anchor, trace_line in boundaries.items():
    if text.count(anchor) != 1:
        raise ValueError("Exact route-owned dialog trace anchor changed")
    text = text.replace(anchor, trace_line + "\n" + anchor, 1)
text = text.replace(
    "if (mounted) setState(() => _phase = _UpdatePhase.failure);",
    "_traceUpdateAction('app-catch');\n      "
    "if (mounted) setState(() => _phase = _UpdatePhase.failure);",
)
text += r'''
void _traceUpdateAction(String phase) {
  final path = Platform.environment['OCF_PRIVATE_UPDATER_QA_TRACE'];
  if (path != null) File(path).writeAsStringSync(
    '$phase\n', mode: FileMode.append, flush: true,
  );
}
'''
needle = "      if (!await action.open(setup.file)) {"
if text.count(needle) != 1:
    raise ValueError("Exact shell-open trace anchor changed")
text = text.replace(needle, """      _traceUpdateAction('shell-request-entered');
      final initiated = await action.open(setup.file);
      _traceUpdateAction(initiated ? 'shell-open-accepted' : 'shell-open-denied');
      if (!initiated) {""")
action.write_text(text)
