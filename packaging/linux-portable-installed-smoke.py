#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Check visible installed App shell and Settings through Linux's AT-SPI."""
import argparse
import sys
import time

import pyatspi

WORDS = {
    "en": ("Listen", "Settings", "App language"),
    "es": ("Escuchar", "Ajustes", "Idioma de la aplicación"),
    "pt-BR": ("Ouvir", "Configurações", "Idioma do aplicativo"),
}


def nodes(root, budget=500):
    pending = [root]
    for _ in range(budget):
        if not pending:
            return
        node = pending.pop()
        try:
            yield node, node.name or ""
            pending.extend(reversed([node.getChildAtIndex(i) for i in range(node.childCount)]))
        except (AttributeError, LookupError, RuntimeError):
            continue


def find(label, predicate):
    available = set()
    until = time.monotonic() + 18
    while time.monotonic() < until:
        desktop = pyatspi.Registry.getDesktop(0)
        # The isolated D-Bus session has only this GUI app. GTK application
        # names vary by executable/bridge, so use actual exposed labels.
        for node, name in nodes(desktop):
            if predicate(name):
                return node
            if name and len(available) < 30:
                available.add(name[:100])
        time.sleep(0.2)
    raise RuntimeError(
        f"Expected installed {label!r}; observed {sorted(available)!r} "
        "in the disposable empty-profile desktop"
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("locale", choices=WORDS)
    args = parser.parse_args()
    listen, settings, language = WORDS[args.locale]
    find(listen, lambda name: name == listen)
    # GTK exposes Flutter tab captions and localized ordinal metadata on
    # separate lines, e.g. "Settings\nTab 4 of 4". Match the exact caption;
    # do not require an English ordinal or accept an English fallback.
    tab = find(settings, lambda name: name.partition("\n")[0] == settings)
    action = tab.queryAction()
    if not any(action.doAction(i) for i in range(action.nActions)
               if action.getName(i).casefold() in {"click", "activate", "press", "tap"}):
        raise RuntimeError("Could not activate installed Settings")
    find(language, lambda name: name == language or name.startswith(language + " "))
    print(f"Installed Linux App: {args.locale} Home and real Settings language control")


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, NotImplementedError) as exc:
        sys.exit(str(exc))
