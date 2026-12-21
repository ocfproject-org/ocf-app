#!/usr/bin/env python3
"""Stage native notification copy only in the guarded Android locale Preview."""
import argparse
from pathlib import Path
import re
import sys
import xml.etree.ElementTree as ET

JAVA = "android/app/src/main/java/org/ocfproject/ocf/preview/OcfNotificationText.java"
BRIDGE = "android/app/src/main/kotlin/org/ocfproject/ocf/preview/AndroidLocaleCanary.kt"
GRADLE = "android/app/build.gradle.kts"
VALUES = "android/app/src/main/res"
PACKS = {
    "ocf_reminders.xml": "android-reminders-draft",
    "ocf_playback.xml": "android-playback-draft",
}
LOCALES = {"es": "values-es", "pt-BR": "values-pt-rBR"}
ORIGINAL = """    static Context forApp(Context context) {
        return resolve(context, APPROVED, COMPLETE);
    }"""
STAGED = """    static Context forApp(Context context) {
        // This branch exists only in the guarded Preview staging tree.
        // Never let Android's ambient device locale select qualified strings
        // when the package, signer or embedded locale receipt is not approved.
        Set<Choice> approved = EnumSet.copyOf(APPROVED);
        Set<Choice> complete = EnumSet.copyOf(COMPLETE);
        java.util.Map<String, String> receipt = AndroidLocaleCanary.INSTANCE.read(context);
        String locale = receipt == null ? "" : receipt.get("locale");
        if ("es".equals(locale) || "es,pt-BR".equals(locale)) {
            approved.add(Choice.SPANISH);
            complete.add(Choice.SPANISH);
        }
        if ("pt-BR".equals(locale) || "es,pt-BR".equals(locale)) {
            approved.add(Choice.BRAZILIAN_PORTUGUESE);
            complete.add(Choice.BRAZILIAN_PORTUGUESE);
        }
        if (approved.size() == APPROVED.size()) {
            Configuration english = new Configuration(context.getResources().getConfiguration());
            english.setLocale(Locale.ENGLISH);
            return context.createConfigurationContext(english);
        }
        return resolve(context, approved, complete);
    }"""


def safe_read(root, relative):
    path = root / relative
    if not path.resolve().is_relative_to(root) or not path.is_file():
        raise ValueError(f"Missing or out-of-tree staging input: {relative}")
    return path.read_text(encoding="utf-8")


def keys(content):
    parsed = ET.fromstring(content)
    rows = {}
    for element in parsed:
        if element.tag not in {"string", "plurals"}:
            continue
        name = element.attrib["name"]
        if name in rows:
            raise ValueError(f"Duplicate native copy ID: {name}")
        values = (
            {"text": element.text}
            if element.tag == "string"
            else {item.attrib["quantity"]: item.text for item in element}
        )
        if not values or any(not text or not text.strip() for text in values.values()):
            raise ValueError(f"Empty native copy: {name}")
        rows[name] = {
            amount: tuple(sorted(re.findall(r"%\d+\$[a-z]", text)))
            for amount, text in values.items()
        }
    return rows


def stage(root, locale, copy_source):
    root, copy_source = root.resolve(), copy_source.resolve()
    if root == copy_source:
        raise ValueError("Notification staging needs a separate isolated build tree")
    requested = ("es", "pt-BR") if locale == "es,pt-BR" else (locale,)
    bridge = safe_read(root, BRIDGE)
    gradle = safe_read(root, GRADLE)
    if not (
        "fun read(context: Context)" in bridge
        and "context.packageName != preview" in bridge
        and "BuildConfig.DEBUG" in bridge
        and "digest != expectedReceipt" in bridge
        and "OCF_PREVIEW_LOCALE_CANARY" in gradle
        and "OCF_PREVIEW_LOCALE_RECEIPT_SHA256" in gradle
    ):
        raise ValueError("Native copy requires the guarded Preview runtime bridge and receipt")
    java = safe_read(root, JAVA)
    if java.count(ORIGINAL) != 1:
        raise ValueError("Unexpected notification helper source; review the staging patch")
    writes = {}
    for name, source in PACKS.items():
        expected = keys(safe_read(root, f"{VALUES}/values/{name}"))
        for lang in requested:
            material = safe_read(copy_source, f"localization/{source}/{lang}.xml")
            if keys(material) != expected:
                raise ValueError(f"Native resource contract mismatch for {lang}/{name}")
            target = root / VALUES / LOCALES[lang] / name
            if target.exists() or target.is_symlink() or not target.parent.resolve().is_relative_to(root):
                raise ValueError(f"Native resource output already exists or is out of tree: {target}")
            writes[target] = material
    writes[root / JAVA] = java.replace(ORIGINAL, STAGED)
    for target, data in writes.items():
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(data, encoding="utf-8")
    return sorted(str(path.relative_to(root)) for path in writes)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--staging-root", type=Path, required=True)
    parser.add_argument("--copy-source", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--locale", choices=("es", "pt-BR", "es,pt-BR"), required=True)
    args = parser.parse_args()
    try:
        for path in stage(args.staging_root, args.locale, args.copy_source):
            print(path)
    except (OSError, ValueError, ET.ParseError) as exc:
        print(f"Notification staging refused: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
