"""Exercise app-private storage through the live Swift/Dart channel twice."""
import pathlib
import plistlib
import subprocess
import sys
import tempfile
import time

mode, *args = sys.argv[1:]
if mode == "macos":
    apps = sorted(pathlib.Path("build/macos/Build/Products/Debug").glob("*.app"))
    assert len(apps) == 1, apps
    app = apps[0]
    with (app / "Contents/Info.plist").open("rb") as handle:
        executable = plistlib.load(handle)["CFBundleExecutable"]
    command = [str(app / "Contents/MacOS" / executable)]
    terminate = None
else:
    assert mode == "ios" and len(args) == 1
    udid = args[0]
    app = pathlib.Path("build/ios/iphonesimulator/Runner.app")
    with (app / "Info.plist").open("rb") as handle:
        bundle = plistlib.load(handle)["CFBundleIdentifier"]
    subprocess.run(["xcrun", "simctl", "install", udid, str(app)], check=True)
    data = pathlib.Path(subprocess.check_output(
        ["xcrun", "simctl", "get_app_container", udid, bundle, "data"], text=True
    ).strip())
    receipt = data / "tmp/ocf-apple-storage-receipt.txt"
    for expected in ("OCF_APPLE_STORAGE_COLD_PASS", "OCF_APPLE_STORAGE_RELAUNCH_PASS"):
        receipt.unlink(missing_ok=True)
        subprocess.run(["xcrun", "simctl", "launch", udid, bundle], check=True, timeout=90)
        try:
            end = time.monotonic() + 150
            while time.monotonic() < end:
                log = receipt.read_text(errors="replace") if receipt.exists() else ""
                if expected in log:
                    print(f"ios: {expected}", flush=True)
                    break
                if "OCF_APPLE_STORAGE_FAILED:" in log:
                    raise RuntimeError(log)
                time.sleep(0.4)
            else:
                raise RuntimeError(f"No Simulator storage receipt for {expected}:\n{log}")
        finally:
            subprocess.run(["xcrun", "simctl", "terminate", udid, bundle], check=False, timeout=20)
    sys.exit(0)

for expected in ("OCF_APPLE_STORAGE_COLD_PASS", "OCF_APPLE_STORAGE_RELAUNCH_PASS"):
    with tempfile.TemporaryFile("w+b") as capture:
        process = subprocess.Popen(command, stdout=capture, stderr=subprocess.STDOUT)
        try:
            end = time.monotonic() + 90
            log = ""
            while time.monotonic() < end:
                capture.seek(0)
                log = capture.read().decode(errors="replace")
                if expected in log:
                    print(f"{mode}: {expected}", flush=True)
                    break
                if "OCF_APPLE_STORAGE_FAILED:" in log or process.poll() is not None:
                    raise RuntimeError(log)
                time.sleep(0.25)
            else:
                raise RuntimeError(f"Timed out waiting for {expected}:\n{log}")
        finally:
            if terminate:
                subprocess.run(terminate, check=True, timeout=15)
            if process.poll() is None:
                process.terminate()
            process.wait(timeout=15)
