#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Offline stationary TV focus contrast screening; never a device receipt by itself."""
import argparse
import json
import re
import xml.etree.ElementTree as ET
from pathlib import Path

from PIL import Image


def luminance(rgb):
    def linear(n):
        x = n / 255
        return x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4
    return sum(w * linear(n) for w, n in zip((.2126, .7152, .0722), rgb))


def contrast(a, b):
    return (max(a, b) + .05) / (min(a, b) + .05)


def locate(xml, package, label, web, focused):
    hits = []

    def visit(node, in_web=False):
        a = node.attrib
        in_web = in_web or a.get('class') == 'android.webkit.WebView'
        if (node.tag == 'node' and a.get('package') == package and
                in_web == web and label in (a.get('text'), a.get('content-desc')) and
                a.get('enabled') == 'true'):
            hits.append(a)
        for child in node:
            visit(child, in_web)
    visit(ET.parse(xml).getroot())
    if len(hits) != 1:
        raise ValueError('Expected one exact enabled target in correct native/Flutter ancestry')
    a = hits[0]
    if a.get('focused') != ('true' if focused else 'false'):
        raise ValueError('Target actual input focus does not match frame')
    rect = re.fullmatch(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', a.get('bounds', ''))
    if not rect:
        raise ValueError('Missing target bounds')
    return tuple(map(int, rect.groups()))


def screen(before, before_repeat, after, after_repeat, rect, band):
    """Find changed, locally contrasting edge pixels on stationary paired frames.

    Search a physical-pixel band around the accessibility rectangle; no guessed
    renderer colors, no arbitrary screen-wide difference, no motion comparison.
    """
    images = [im.convert('RGB') for im in (before, before_repeat, after, after_repeat)]
    if len({im.size for im in images}) != 1:
        raise ValueError('Frame sizes differ')
    w, h = images[0].size
    x1, y1, x2, y2 = rect
    if not (0 <= x1 < x2 <= w and 0 <= y1 < y2 <= h and
            2 <= band <= 32 and min(x2-x1, y2-y1) >= 4*band):
        raise ValueError('Target geometry or calibrated physical-pixel band invalid')
    p = [im.load() for im in images]
    lookup = {}

    def lum(i, point):
        rgb = p[i][point]
        if rgb not in lookup:
            lookup[rgb] = luminance(rgb)
        return lookup[rgb]

    def inside(point):
        return 0 <= point[0] < w and 0 <= point[1] < h

    # Trim rounded corners; sample every along-edge pixel. Require a visible
    # contiguous contrast witness across most of at least three sides.
    lines = [
        [[(x1+d, y) for d in range(-band, band+1)] for y in range(y1+band, y2-band)],
        [[(x2-1+d, y) for d in range(-band, band+1)] for y in range(y1+band, y2-band)],
        [[(x, y1+d) for d in range(-band, band+1)] for x in range(x1+band, x2-band)],
        [[(x, y2-1+d) for d in range(-band, band+1)] for x in range(x1+band, x2-band)],
    ]
    sides = []
    stable = set()
    for side in lines:
        count = run = longest = 0
        for ray in side:
            ray = [q for q in ray if inside(q)]
            stable.update(ray)
            found = False
            # Require two adjacent pixels on a stroke, rather than isolated
            # compression noise, and local contrast against adjacent surround.
            for i in range(len(ray)-1):
                q, r = ray[i:i+2]
                if min(contrast(lum(0, z), lum(2, z)) for z in (q, r)) < 3:
                    continue
                neighbors = ray[max(0, i-2):i] + ray[i+2:i+4]
                if any(min(contrast(lum(2, z), lum(2, n)) for z in (q, r)) >= 3
                       for n in neighbors):
                    found = True
                    break
            count += found
            run = run+1 if found else 0
            longest = max(longest, run)
        sides.append({'coverage': count/len(side), 'continuous': longest/len(side)})
    # Reject changing backgrounds/animated focus during stationary captures.
    # Also check center (outside ring); same-state recaptures must be stable.
    stable.update((x, y) for y in range(y1+band, y2-band, 2)
                  for x in range(x1+band, x2-band, 2))
    instability = sum(any(contrast(lum(a,q), lum(b,q)) > 1.1
                          for a,b in ((0,1),(2,3))) for q in stable)/len(stable)
    passed = instability <= .01 and sum(
        s['coverage'] >= .70 and s['continuous'] >= .50 for s in sides) >= 3
    return {'passed': passed, 'same_state_instability': instability,
            'sides_left_right_top_bottom': sides,
            'scope': 'stationary edge contrast screening only; no device provenance or selection proof'}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--surface', choices=('regular', 'guided-webview'), required=True)
    parser.add_argument('--package', required=True)
    parser.add_argument('--label', required=True)
    parser.add_argument('--band-px', type=int, required=True)
    parser.add_argument('--unfocused', type=Path, required=True, nargs=2)
    parser.add_argument('--focused', type=Path, required=True, nargs=2)
    # Each corresponding frame requires a fresh hierarchy.
    parser.add_argument('--unfocused-xml', type=Path, required=True, nargs=2)
    parser.add_argument('--focused-xml', type=Path, required=True, nargs=2)
    a = parser.parse_args()
    web = a.surface == 'guided-webview'
    rects = [locate(x, a.package, a.label, web, focused)
             for paths, focused in ((a.unfocused_xml, False), (a.focused_xml, True))
             for x in paths]
    if len(set(rects)) != 1:
        raise ValueError('Target moved between paired captures; recapture after scroll settles')
    images = [Image.open(p) for p in a.unfocused + a.focused]
    result = screen(*images, rects[0], a.band_px)
    print(json.dumps(result, indent=2))
    return 0 if result['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
