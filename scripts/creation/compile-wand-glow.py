#!/usr/bin/env python3
"""Deterministic SVG palette and software halo derivatives of approved V26.

Foreground geometry remains byte-for-byte V26, or exactly a two-color swap.
The software fallback is a separately painted vector halo, not a foreground
fill, raster asset or mutation of the original transparency.
"""
from copy import deepcopy
from pathlib import Path
import argparse
import re
import xml.etree.ElementTree as ET

SVG = "{http://www.w3.org/2000/svg}"
ET.register_namespace("", SVG[1:-1])


def scale_at(transform):
    scale = 1.0
    for match in re.finditer(r"scale\(([^)]+)\)", transform or ""):
        values = [float(x) for x in re.split(r"[,\s]+", match.group(1).strip())]
        assert len(values) in (1, 2)
        assert len(values) == 1 or abs(values[0]) == abs(values[1])
        scale *= abs(values[0])
    return scale


def recolor(source):
    # Ordered independent replacement: never map blue back into itself.
    return re.sub(r"#FF981F|#00D7EB", lambda m: {
        "#FF981F": "#00D7EB", "#00D7EB": "#FF981F"}[m.group()], source)


def glow(source):
    original = ET.fromstring(source)
    root = ET.Element(SVG + "svg", original.attrib)
    root.append(ET.Comment(" V26 outline-derived RGB glow. Noto Music glyph: copyright 2018 Google Inc.; SIL OFL 1.1. "))
    paint = {SVG + "path", SVG + "ellipse", SVG + "rect", SVG + "circle"}

    def outline(el, inherited_fill, parent_scale, width, alpha):
        fill = el.get("fill", inherited_fill)
        scale = parent_scale * scale_at(el.get("transform"))
        if el.tag in paint:
            if fill is None or fill == "none":
                return
            el.set("fill", "none")
            el.set("stroke", fill)
            el.set("stroke-width", f"{width/scale:.9f}".rstrip("0").rstrip("."))
            el.set("stroke-opacity", str(alpha))
            el.set("stroke-linejoin", "round")
            el.set("stroke-linecap", "round")
        for child in list(el):
            if child.tag in (SVG + "title", SVG + "desc"):
                el.remove(child)
            else:
                outline(child, fill, scale, width, alpha)

    # At 48 px the widest outline extends 2.57 px from its source.
    # Descending soft bands keep the glow local and the crisp ink distinct.
    for width, alpha in ((12, 0.055), (8, 0.075), (5, 0.11), (2, 0.18)):
        band = ET.SubElement(root, SVG + "g")
        for child in original:
            if child.tag == SVG + "title":
                continue
            copied = deepcopy(child)
            outline(copied, None, 1, width, alpha)
            band.append(copied)
    return ET.tostring(root, encoding="unicode") + "\n"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    source = args.source.read_text(encoding="utf-8")
    swapped = recolor(source)
    magenta = re.sub(r"#E0E8EB|#FF981F|#00D7EB", "#FF27CD", source)
    args.output.mkdir(parents=True, exist_ok=True)
    (args.output / "wand-v26-blue.svg").write_text(swapped, encoding="utf-8")
    (args.output / "wand-v26-glow.svg").write_text(glow(source), encoding="utf-8")
    (args.output / "wand-v26-blue-glow.svg").write_text(glow(swapped), encoding="utf-8")
    (args.output / "wand-v26-open.svg").write_text(magenta, encoding="utf-8")
    (args.output / "wand-v26-open-glow.svg").write_text(glow(magenta), encoding="utf-8")


if __name__ == "__main__":
    main()
