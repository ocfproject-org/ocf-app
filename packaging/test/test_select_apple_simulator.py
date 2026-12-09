# SPDX-License-Identifier: Apache-2.0
import importlib.util
import unittest
from pathlib import Path

path = Path(__file__).resolve().parents[1] / "select-apple-simulator.py"
spec = importlib.util.spec_from_file_location("apple_simulator", path)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)

A = "c510d0a5-75e9-46bb-bc00-696fd3cea06a"
B = "624342ee-4422-4e73-8e6c-816aaa38b816"
C = "481ba784-34bc-4bcb-b374-cd5f545fa20a"


def device(udid, *, available=True, state="Shutdown", name="iPhone 17"):
    return {"udid": udid, "isAvailable": available, "state": state, "name": name}


class SimulatorSelection(unittest.TestCase):
    def test_chooses_latest_usable_iphone_not_latest_other_runtime(self):
        devices = {
            "com.apple.CoreSimulator.SimRuntime.iOS-26-4": [device(A)],
            "com.apple.CoreSimulator.SimRuntime.iOS-26-5": [device(B)],
            "com.apple.CoreSimulator.SimRuntime.iOS-26-6": [
                device(C, available=False), device(C, state="Booted"),
                device(C, name="iPad"),
            ],
            "com.apple.CoreSimulator.SimRuntime.tvOS-28-0": [device(C)],
        }
        self.assertEqual(module.select({"devices": devices}), B.upper())

    def test_no_matching_runtime_stops(self):
        with self.assertRaisesRegex(ValueError, "No available shutdown iPhone"):
            module.select({"devices": {
                "com.apple.CoreSimulator.SimRuntime.iOS-18-3": [device(A)],
            }})
