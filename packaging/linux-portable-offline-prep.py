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


def pointer_click(node):
    bounds = node.queryComponent().getExtents(smoke.pyatspi.DESKTOP_COORDS)
    if min(bounds.x, bounds.y) < 0 or min(bounds.width, bounds.height) <= 0:
        raise RuntimeError(f"Installed control is not visible: {node.name[:100]}")
    subprocess.run([
        "xdotool", "mousemove", str(bounds.x + bounds.width // 2),
        str(bounds.y + bounds.height // 2), "click", "1",
    ], check=True)


def activate(node):
    # GTK can expose a text leaf separately from its button action. Prefer
    # the actual enclosing action, then click the leaf's known visible bounds.
    current = node
    for _ in range(3):
        if current is None:
            break
        try:
            action = current.queryAction()
            if any(action.doAction(i) for i in range(action.nActions)
                   if action.getName(i).casefold() in {"click", "activate", "press", "tap"}):
                return
        except NotImplementedError:
            pass
        current = current.parent
    pointer_click(node)


def search(label, text):
    # The exact source IDs are deliberately ASCII, independent of input locale.
    field = named(label)
    pointer_click(field)
    subprocess.run(["xdotool", "key", "ctrl+a"], check=True)
    subprocess.run(["xdotool", "type", "--", text], check=True)


def test_preparation(locale):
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
    activate(named(browse))
    if locale in CUE_ROW:
        search(search_name, "OCF-EXP-005")
        cues = " · ".join(CUE_ROW[locale])
        smoke.find(cues, lambda name: cues in name)
    # "Preparation" is also the stable English asset identity for the
    # authorized translation. It matches the same bundled catalog on all OSes.
    search(search_name, "preparation")
    prep_row = smoke.find(prep, lambda name: matches(name, prep) or prep in name)
    activate(prep_row)
    named(prep)
    if reader is not None:
        activate(named(reader))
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
    try:
        test_preparation(parser.parse_args().locale)
    except (RuntimeError, NotImplementedError, subprocess.CalledProcessError) as exc:
        sys.exit(str(exc))
