#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Open the installed app's actual offline Browse/Preparation routes via GTK."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import time

from importlib import util

spec = util.spec_from_file_location(
    "installed_smoke", Path(__file__).with_name("linux-portable-installed-smoke.py"),
)
smoke = util.module_from_spec(spec)
spec.loader.exec_module(smoke)

COPY = {
    "en": ("Browse official recordings", "Search sessions", "Preparation Learning", None, None),
    "es": ("Explorar grabaciones oficiales", "Buscar sesiones", "Aprendizaje de preparación",
           "Leer el guion en español",
           "En esta preparación, te familiarizarás con Enfoque Diez y Enfoque Once."),
    "pt-BR": ("Explorar gravações oficiais", "Buscar sessões", "Aprendizado de preparação",
              "Ler o roteiro em português",
              "Nesta preparação, você vai se familiarizar com o Foco Dez e o Foco Onze."),
}

CUE_ROW = {
    "es": ("Activa la zona despejada", "Activa la observación de insectos",
           "Activa la suspensión de la zona despejada"),
    "pt-BR": ("Ative o espaço livre", "Ative a observação de insetos",
              "Ative a suspensão do espaço livre"),
}


def matches(name, label):
    return name == label or name.startswith(label + "\n")


def named(label):
    return smoke.find(label, lambda name: matches(name, label))


def keys(*names):
    subprocess.run(["xdotool", "key", "--clearmodifiers", *names], check=True, timeout=3)


def focus_by_keyboard(label):
    registry = smoke.pyatspi.Registry
    for _ in range(24):
        keys("Tab")
        time.sleep(0.12)
        for node, _ in smoke.nodes(registry.getDesktop(0)):
            try:
                if not node.getState().contains(smoke.pyatspi.STATE_FOCUSED):
                    continue
                if any(matches(name, label) for _, name in smoke.nodes(node, budget=12)):
                    return
            except (AttributeError, LookupError, RuntimeError):
                continue
    raise RuntimeError(f"Could not reach installed {label!r} by keyboard focus")


def search(label, text):
    # The exact product IDs and cache search term are deliberately ASCII.
    print(f"Installed offline search: {text}", flush=True)
    focus_by_keyboard(label)
    keys("ctrl+a")
    subprocess.run(["xdotool", "type", "--", text], check=True, timeout=3)


def test_preparation(locale, pid):
    namespace = os.readlink("/proc/self/ns/net")
    if namespace == os.environ["OCF_RUNNER_NETNS"]:
        raise RuntimeError("The installed app was not isolated from the runner network")
    links = json.loads(subprocess.check_output(["ip", "-j", "link", "show"], text=True))
    routes = [json.loads(subprocess.check_output(
        ["ip", "-j", family, "route", "show", "default"], text=True,
    )) for family in ("-4", "-6")]
    if {link["ifname"] for link in links} != {"lo"} or any(routes):
        raise RuntimeError("External network available in the offline fixture")
    print("Installed offline fixture: private namespace, only loopback, no IPv4/IPv6 default route")
    browse, search_name, prep, reader, phrase = COPY[locale]
    print(f"Installed offline {locale}: opening Browse", flush=True)
    window = subprocess.check_output([
        "xdotool", "search", "--sync", "--onlyvisible", "--pid", str(pid),
    ], text=True, timeout=7).splitlines()[0]
    subprocess.run(["xdotool", "windowfocus", "--sync", window], check=True, timeout=3)
    focus_by_keyboard(browse)
    keys("Return")
    print(f"Installed offline {locale}: Browse click sent", flush=True)
    if locale in CUE_ROW:
        search(search_name, "OCF-EXP-005")
        cues = " · ".join(CUE_ROW[locale])
        smoke.find(cues, lambda name: cues in name)
    # "Preparation" is also the stable English asset identity for the
    # authorized translation. It matches the same bundled catalog on all OSes.
    search(search_name, "preparation")
    smoke.find(prep, lambda name: matches(name, prep) or prep in name)
    focus_by_keyboard(prep)
    keys("Return")
    named(prep)
    if reader is not None:
        focus_by_keyboard(reader)
        keys("Return")
        # AT-SPI names can carry the whole SelectableText. Read a focused text
        # prefix through the Text interface as well if GTK names only its role.
        deadline = time.monotonic() + 15
        while time.monotonic() < deadline:
            for node, name in smoke.nodes(smoke.pyatspi.Registry.getDesktop(0)):
                if phrase in name:
                    break
                try:
                    if phrase in node.queryText().getText(0, 220):
                        break
                except (NotImplementedError, LookupError, RuntimeError):
                    continue
            else:
                time.sleep(0.2)
                continue
            print(f"Installed Linux offline {locale}: ordered Browse cues and standalone Preparation script")
            return
        raise RuntimeError("Localized standalone Preparation script opening not observed")
    print("Installed Linux offline en: original Preparation detail unchanged")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("locale", choices=COPY)
    parser.add_argument("pid", type=int)
    args = parser.parse_args()
    try:
        test_preparation(args.locale, args.pid)
    except (RuntimeError, NotImplementedError, subprocess.SubprocessError) as exc:
        sys.exit(str(exc))
