# SPDX-License-Identifier: Apache-2.0
"""Fail-closed receipt and owned MSAA harness wiring controls."""
import importlib.util
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
TEST = ROOT / "packaging/test"
SPEC = importlib.util.spec_from_file_location("receipt", TEST / "check-windows-guided-ordinary-ui.py")
receipt = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(receipt)


def valid():
    return dict(schema=1, kind="held-windows-main-guided-ui-only", source="a"*40,
                phase="complete", terminal=True, passed=True, lastControl="Detailed 3D",
                controlDiagnostic=dict(caption="Detailed 3D", accessibilityApi="MSAA",
                                       ownedWindows=1, ownedNodes=10, exactVisible=1, exactEnabled=1,
                                       ownedWindowTitleExact=True,
                                       screen={x: 0 for x in ("OCF Preview", "Play", "Listen", "Library",
                                                               "Create", "Settings", "Visual practice",
                                                               "Detailed 3D", "3D unavailable on this device.")}),
                nativeActions=40, menuPointerActions=6, readFailures=0, lastReadHresult=0, errorKind=None,
                errorType=None, errorHresult=None, errorLine=None,
                scenes=[dict(scene=name, pixels=dict(samples=2304, lit=200, varied=200,
                                                     distinct=30, changed=100),
                             actions=receipt.ACTIONS[name]) for name in receipt.SCENES],
                coldAppearanceSaved=True, coldPathsOptionObserved=True,
                **{k: False for k in receipt.FALSE})


class WindowsOrdinaryProof(unittest.TestCase):
    def test_valid_full_native_receipt(self):
        self.assertTrue(receipt.check(valid(), "a"*40, 0))

    def test_discarded_read_still_requires_complete_route(self):
        row = valid()
        row.update(readFailures=1, lastReadHresult=-2147467259)
        self.assertTrue(receipt.check(row, "a"*40, 0))
        row["nativeActions"] = 2
        with self.assertRaises(ValueError):
            receipt.check(row, "a"*40, 0)

    def test_terminal_failed_observation_stays_failed(self):
        row = valid()
        row.update(phase="home", passed=False, scenes=[], coldAppearanceSaved=False,
                   coldPathsOptionObserved=False, nativeActions=0, menuPointerActions=0, errorKind="observation-deadline")
        self.assertFalse(receipt.check(row, "a"*40, 1))

    def test_fail_closed(self):
        for key, value in (("nativeActions", 39), ("nativeActions", 0), ("menuPointerActions", 5), ("scenes", []),
                           ("readFailures", -1), ("lastReadHresult", -1), ("errorType", "COMException"),
                           ("coldAppearanceSaved", False), ("controlDiagnostic", None),
                           ("productionAdmission", True), ("distributionAuthorized", True)):
            with self.subTest(key=key, value=value):
                row = valid()
                row[key] = value
                with self.assertRaises(ValueError):
                    receipt.check(row, "a"*40, 0)
        for key, value in (("accessibilityApi", "UIA"), ("ownedWindows", 2), ("ownedWindows", 0),
                           ("ownedNodes", 0), ("exactVisible", 11), ("screen", {"arbitrary": 1})):
            with self.subTest(key=key, value=value):
                row = valid()
                row["controlDiagnostic"][key] = value
                with self.assertRaises(ValueError):
                    receipt.check(row, "a"*40, 0)
        with self.assertRaises(ValueError):
            receipt.check(valid(), "b"*40, 0)
        with self.assertRaises(ValueError):
            receipt.check(valid(), "a"*40, 1)

    def test_bounded_failure_diagnostic_keeps_real_endpoint_gate(self):
        script = (TEST / "windows-guided-ordinary-ui.ps1").read_text(encoding="utf-8-sig")
        meter = (TEST / "windows-guided-silent-meter.cs").read_text()
        line = next(line for line in script.splitlines() if "OCF_GUIDED_FAILURE phase=" in line)
        self.assertIn("Save-Checkpoint $r.phase;Write-Host", line)
        self.assertIn("$r.errorHresult,$r.errorLine,$r.nativeActions,$r.readFailures", line)
        self.assertIn("throw 'Held ordinary Windows UI observation failed'", line)
        self.assertNotIn("$_.Exception.Message)", line.split("Write-Host", 1)[1])
        self.assertIn("0BD7A1BE-7A1A-44DB-8397-CC5392387B5E", meter)
        self.assertNotIn("0BD7A1BE-7A1A-44DB-8397-C0B4F32E35F4", meter)
        self.assertIn("if(failed!=null||count<50||maximum>0.001f)throw", meter)
        self.assertIn('"Actual hosted render endpoint meter unavailable",failed', meter)
        self.assertIn('"Hosted visual-only endpoint silence not verified",failed', meter)

    def test_exact_owned_harness_and_compiler_preflight(self):
        script = (TEST / "windows-guided-ordinary-ui.ps1").read_bytes()
        self.assertTrue(script.startswith(b"\xef\xbb\xbf"))
        script = script.decode("utf-8-sig")
        helper = (TEST / "windows-guided-owned-msaa.cs").read_text()
        workflow = (ROOT / ".github/workflows/guided-desktop-native-proof.yml").read_text()
        for marker in ("AccessibleObjectFromWindow(hwnd, 0xfffffffcU", "EnumChildWindows(root",
                       "Owned(hwnd, root, pid)", "GetForegroundWindow() != root",
                       "accDoDefaultAction(child)", "accLocation(out x", 'name.ToString() == "FLUTTERVIEW"', "Bounded owned tree exceeded"):
            self.assertIn(marker, helper)
        self.assertNotIn("GetDesktopWindow", helper)
        self.assertNotIn("accessible.get_accDefaultAction(child)", helper)
        self.assertIn("get_accDefaultAction returns S_FALSE", helper)
        self.assertIn("catch (COMException err) { readHresult = err.ErrorCode; }", helper)
        self.assertIn('catch (ArgumentException err)', helper)
        self.assertIn('if (err.HResult != unchecked((int)0x80070057)) throw;', helper)
        self.assertIn('readHresult = err.HResult;', helper)
        self.assertIn('ReadTree(views[0], root, pid, true)', helper)
        self.assertIn('p.Acc.get_accChild(index)', helper)
        self.assertIn('p.Acc.accChildCount != count', helper)
        self.assertIn('OCF_GUIDED_MSAA direct-child-complete', script)
        self.assertIn('InvalidNodeRead = true; IsOffscreen = true; IsEnabled = false;', helper)
        self.assertIn('OCF_GUIDED_MSAA invalid-nonactionable-nodes ', script)
        self.assertIn('caption + ". " + caption', helper)
        self.assertIn("MatchesCaption($_.Name,$Caption)", script)
        self.assertIn("Save appearance. Other control", workflow)
        self.assertIn("SamplePoints($x,$y,$w,$h)", script)
        self.assertIn("Find-StableExact $Caption", script)
        self.assertIn("Start-Sleep -Milliseconds 450", script)
        self.assertIn("return $fresh", script)
        self.assertIn("ActivateMenuPointer()", script)
        self.assertIn('MenuHitKind()', script)
        self.assertIn('accessible.accHitTest(at.X, at.Y)', helper)
        self.assertIn('OCF_GUIDED_MENU_HIT ', script)
        self.assertIn("'box-3d'", script)
        self.assertIn('OCF_GUIDED_ROUTE box-3d requested', (ROOT / 'lib/visual_practice_modules.dart').read_text())
        self.assertIn('OCF_GUIDED_ROUTE energy-bar requested', (ROOT / 'lib/visual_practice_modules.dart').read_text())
        self.assertIn('desktopGuidedHostProof && !desktopGuidedHostProduction', (ROOT / 'lib/visual_practice_modules.dart').read_text())
        self.assertIn("Owned(WindowFromPoint(at), root, pid)", helper)
        self.assertIn("SendInput(2, inputs", helper)
        self.assertIn("return sent == 2", helper)
        self.assertIn("10,20;39,20;10,59;39,59;25,40", workflow)
        self.assertNotIn("@($x+$w-1,$y)", script)
        self.assertIn("OwnsPoint($script:window", script)
        self.assertIn("$n.Activate()", script)
        self.assertNotIn("AutomationElement]::RootElement", script)
        self.assertIn("windows-guided-owned-msaa.cs", workflow)
        self.assertLess(workflow.index("MSAA client before build"), workflow.index("Official WebView2 SDK, independently pinned", workflow.index("MSAA client before build")))


if __name__ == "__main__":
    unittest.main()
