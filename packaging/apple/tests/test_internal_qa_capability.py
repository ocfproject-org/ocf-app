import contextlib
import importlib.util
import io
import pathlib
import unittest

spec = importlib.util.spec_from_file_location(
    "capability", pathlib.Path(__file__).resolve().parents[1] / "internal-qa-capability.py"
)
capability = importlib.util.module_from_spec(spec)
spec.loader.exec_module(capability)


class CapabilityTest(unittest.TestCase):
    def report(self, xcode, altool, status=0):
        capture = io.StringIO()
        with contextlib.redirect_stdout(capture):
            capability.inspect(xcode, altool, status)
        return capture.getvalue()

    def test_declared_option_is_evidence_not_upload(self):
        report = self.report("\ttestFlightInternalTestingOnly : Bool\n\t\tRestricts distribution.\n\tmethod : String\n", "--upload-app")
        self.assertIn("XCODE_INTERNAL_ONLY_OPTION_ADVERTISED_NOT_UPLOAD_PROOF", report)
        self.assertNotIn("method : String", report)
        self.assertIn("ALTOOL_INTERNAL_ONLY_OPTION_NOT_ADVERTISED", report)
        self.assertIn("INTERNAL_ONLY_HELP_INSPECTED_NO_SIGNING_OR_UPLOAD", report)

    def test_incidental_text_not_option(self):
        report = self.report("Use testFlightInternalTestingOnly in a different product", "internal-only candidate mention", 64)
        self.assertIn("XCODE_INTERNAL_ONLY_OPTION_NOT_ADVERTISED", report)
        self.assertIn("ALTOOL_INTERNAL_ONLY_TEXT_REQUIRES_REVIEW", report)
        self.assertIn("ALTOOL_HELP_EXIT=64", report)


if __name__ == "__main__":
    unittest.main()
