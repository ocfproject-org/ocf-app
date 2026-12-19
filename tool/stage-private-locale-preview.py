#!/usr/bin/env python3
"""Stage exact personal-script assets only in a disposable private App archive."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import tempfile

HERE = Path(__file__).resolve().parent
ENGLISH_SHA = "fbd4553eab68d4988d7d77342c2fa47ef35e220cc15d05b6df0a26f624f7ce8c"
PUBSPEC_SHA = "27893e0fa1e4882a7f8c39cb7bb0e2214ecfe851fc7a28f37b20f31742cd56a9"
MAIN_SHA = "fa6d1f5209071e2f58b4af2da8379eb6c63466a664bd8ae8421580199bfd1cb9"
PINS = {
    "es": (
        "549df6b013cf59916b47242603bd9d3717dd8293",
        "9eec1258cdff1a3276e7faada8b23377fbb2ef24deee58e0b763c46851bd97d2",
    ),
    "pt-BR": (
        "4acd4c7617cea502bd81eee006473b10a12b33f0",
        "d64fb2fc22545b74fe7d4e105a954052340d8fc3ae977da05ef61cb9f3dd2f9c",
    ),
}
STARTUP = "  runApp(const OcfPreview());\n  startLinuxStallPulse();"
EXPLICIT_STARTUP = """  if (const bool.fromEnvironment('OCF_PRIVATE_PROVISIONAL_LOCALES')) {
    WidgetsFlutterBinding.ensureInitialized();
    unawaited(resolvePrivateLocalePreview(enabled: true).then((preview) {
      runApp(OcfPreview(
        languageChoices: preview.choices,
        personalDraftLoader: preview.loader,
      ));
      startLinuxStallPulse();
    }));
    return;
  }
""" + STARTUP
ASSET_LINE = "    - assets/personal/en-US.json\n"
IMPORT_LINE = "import 'personal_draft_catalog.dart';\n"


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def read_regular(path: Path, limit: int) -> bytes:
    if path.is_symlink() or not path.is_file():
        raise ValueError(f"expected regular file: {path.name}")
    with path.open("rb") as handle:
        data = handle.read(limit + 1)
    if len(data) > limit:
        raise ValueError(f"file exceeds size guard: {path.name}")
    return data


def once(data: str, old: str, new: str) -> str:
    if data.count(old) != 1:
        raise ValueError("exact staging anchor changed")
    return data.replace(old, new, 1)


def stage(archive: Path, receipts: Path) -> None:
    if archive.is_symlink() or receipts.is_symlink():
        raise ValueError("archive and receipt directory must not be symlinks")
    root = archive.resolve(strict=True)
    tmp = Path(tempfile.gettempdir()).resolve()
    if (root.parent != tmp or not root.name.startswith("ocf-private-locale.")
            or not root.is_dir() or any((p / ".git").exists() for p in (root, *root.parents))):
        raise ValueError("use a freshly extracted git archive in mktemp -d /tmp/ocf-private-locale.XXXXXXXX")
    assets = root / "assets/personal"
    lib = root / "lib"
    if any(p.is_symlink() for p in (root / "assets", assets, lib)):
        raise ValueError("refusing symlinked project paths")
    private = assets / "provisional"
    helper = lib / "private_locale_preview_gate.dart"
    if os.path.lexists(private) or os.path.lexists(helper):
        raise ValueError("expected unmodified private staging targets")
    english = read_regular(assets / "en-US.json", 4 << 20)
    pubspec = read_regular(root / "pubspec.yaml", 64 << 10)
    main = read_regular(lib / "main.dart", 256 << 10)
    for data, digest, label in ((english, ENGLISH_SHA, "English asset"),
                                (pubspec, PUBSPEC_SHA, "public pubspec"),
                                (main, MAIN_SHA, "app main")):
        if sha256(data) != digest:
            raise ValueError(f"{label} differs from pinned source")
    prepared = {}
    for locale, (core, digest) in PINS.items():
        raw = read_regular(receipts / f"{locale}.json", 4 << 20)
        if sha256(raw) != digest:
            raise ValueError(f"{locale} receipt bytes do not match the validated bundle")
        pack = json.loads(raw)
        if (pack.get("locale") != locale or pack.get("core_revision") != core
                or pack.get("status") != "provisional"
                or pack.get("production_authorized") is not False
                or pack.get("official_audio_available") is not False
                or len(pack.get("functions", ())) != 59):
            raise ValueError(f"{locale} receipt metadata is invalid")
        prepared[locale] = raw
    data = read_regular(HERE / "private_locale_preview_gate.dart.in", 64 << 10)
    new_main = once(main.decode(), IMPORT_LINE, IMPORT_LINE + "import 'private_locale_preview_gate.dart';\n")
    new_main = once(new_main, STARTUP, EXPLICIT_STARTUP)
    declarations = "".join(f"    - assets/personal/provisional/{loc}.json\n" for loc in PINS)
    new_pubspec = once(pubspec.decode(), ASSET_LINE, ASSET_LINE + declarations)
    private.mkdir(mode=0o700)
    for locale, raw in prepared.items():
        with (private / f"{locale}.json").open("xb") as dst:
            dst.write(raw)
    with helper.open("xb") as dst:
        dst.write(data)
    (lib / "main.dart").write_text(new_main, encoding="utf-8")
    (root / "pubspec.yaml").write_text(new_pubspec, encoding="utf-8")
    print("Private personal-script stage ready (es, pt-BR); standard Settings remain English without the explicit Dart flag.")


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--private-provisional", required=True, action="store_true")
    p.add_argument("archive", type=Path)
    p.add_argument("receipt_directory", type=Path)
    args = p.parse_args()
    try:
        stage(args.archive, args.receipt_directory)
    except (OSError, ValueError) as exc:
        p.error(str(exc))


if __name__ == "__main__":
    main()
