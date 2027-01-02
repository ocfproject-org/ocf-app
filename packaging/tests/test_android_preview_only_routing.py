# SPDX-License-Identifier: Apache-2.0
"""Exercise the actual simple routing predicates in the release workflow."""
import itertools
import json
from pathlib import Path
import re
import unittest


WORKFLOW = Path(__file__).resolve().parents[2] / ".github/workflows/app-release-candidates.yml"


def evaluate(expression, **fields):
    # Evaluate only the small boolean/string grammar used by these routing
    # expressions; workflow source is local, never GitHub event data.
    tokens = re.compile(
        r"inputs\.[a-z_]+|github\.[a-z_]+|needs\.plan\.outputs\.(?:preview-only|android-abi-profile|guided-android-mode)|"
        r"'[^']*'|&&|\|\||!=|==|!|[()]|\s+"
    )
    operators = {"&&": " and ", "||": " or ", "!": " not ", "!=": "!=", "==": "=="}
    cursor, translated = 0, []
    for match in tokens.finditer(expression):
        if cursor != match.start():
            raise ValueError("Unexpected workflow expression syntax")
        token = match[0]
        cursor = match.end()
        if token in operators:
            translated.append(operators[token])
        elif token.startswith("'") or token.isspace() or token in "()":
            translated.append(token)
        else:
            translated.append(repr(fields[token]))
    if cursor != len(expression):
        raise ValueError("Unexpected trailing workflow expression syntax")
    return eval("".join(translated).strip(), {"__builtins__": {}}, {})


class PreviewOnlyGraphTest(unittest.TestCase):
    def test_actual_workflow_gate_and_matrix_preserve_other_routes(self):
        source = WORKFLOW.read_text(encoding="utf-8")
        gate = re.search(r"preview-only: \$\{\{ (.+) \}\}", source)[1]
        matrix = re.search(r"format: \$\{\{ fromJSON\((.+)\) \}\}", source)[1]
        for event, ref, preview, linux in itertools.product(
            ("push", "workflow_dispatch"),
            ("refs/heads/main", "refs/heads/fix/release-frozen-history-rehearsal",
             "refs/heads/fix/release-ordinary-capability-rehearsal-20261224",
             "refs/heads/fix/release-desktop-locale-activation-20261224"),
            (False, True),
            (False, True),
        ):
            with self.subTest(event=event, ref=ref, preview=preview, linux=linux):
                if event == "push" and (preview or linux):
                    continue  # Push events do not have workflow_dispatch inputs.
                fields = {
                    "github.event_name": event,
                    "github.ref": ref,
                    "inputs.android_eyes_open_preview": preview,
                    "inputs.linux_legacy_no_renderer": linux,
                }
                expected = event == "workflow_dispatch" and ref == "refs/heads/main" and preview and not linux
                mode = evaluate(gate, **fields)
                self.assertEqual(mode, "true" if expected else "false")
                self.assertEqual(
                    json.loads(evaluate(matrix, **fields, **{"needs.plan.outputs.preview-only": mode, "needs.plan.outputs.android-abi-profile": "arm64-x64", "needs.plan.outputs.guided-android-mode": "ordinary"})),
                    ["preview-apk"] if expected else
                    ["apk", "aab", "preview-arm64", "preview-x64"] if event == "push" and ref in (
                        "refs/heads/main", "refs/heads/fix/release-ordinary-capability-rehearsal-20261224") else
                    ["apk", "aab"] + (["preview-apk"] if preview else []),
                )

        triple = {"github.event_name": "push", "github.ref": "refs/heads/main",
                  "inputs.android_eyes_open_preview": False, "inputs.linux_legacy_no_renderer": False,
                  "needs.plan.outputs.preview-only": "false", "needs.plan.outputs.android-abi-profile": "armv7-arm64-x64", "needs.plan.outputs.guided-android-mode": "ordinary"}
        self.assertEqual(json.loads(evaluate(matrix, **triple)),
                         ["apk", "aab", "preview-arm64", "preview-x64", "preview-armv7"])
        pending={**triple, "needs.plan.outputs.guided-android-mode": "guided-existing-preview-alpha-candidate"}
        self.assertEqual(json.loads(evaluate(matrix, **pending)),
                         ["aab", "preview-arm64", "preview-x64", "preview-armv7"])
        # A held/rehearsal ref never gets the protected pending-store route.
        pending["github.ref"]="refs/heads/fix/release-ordinary-capability-rehearsal-20261224"
        self.assertEqual(json.loads(evaluate(matrix, **pending)), ["apk", "aab", "preview-arm64", "preview-x64"])
        triple["github.ref"] = "refs/heads/fix/release-ordinary-capability-rehearsal-20261224"
        self.assertEqual(json.loads(evaluate(matrix, **triple)),
                         ["apk", "aab", "preview-arm64", "preview-x64"])

        for job in ("linux", "windows"):
            block = re.search(rf"^  {job}:\n(.*?)(?=^  [a-z-]+:)", source, re.M | re.S)[1]
            self.assertIn("&& needs.plan.outputs.preview-only != 'true' &&", block)
        verify = re.search(r"^  verify-desktop:\n(.*?)(?=^  [a-z-]+:)", source, re.M | re.S)[1]
        self.assertIn("needs.linux.result == 'success' || (needs.windows.result == 'success' && needs.windows.outputs.audio-runtime-pending != 'true')", verify)
        publish = source.split("  publish-desktop:\n", 1)[1]
        self.assertIn("github.event_name == 'push'", publish)
        android = re.search(r"^  android:\n(.*?)(?=^  [a-z-]+:)", source, re.M | re.S)[1]
        self.assertIn("Read the existing frozen Preview release", android)
        self.assertIn('replay-preview-release.py', android)
        self.assertIn('Verify unsigned package, keep only signing inputs', android)
