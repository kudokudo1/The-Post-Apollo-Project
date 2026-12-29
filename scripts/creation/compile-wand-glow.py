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


def dock_rendition(source):
    """Optical compensation only for the 48px control, not the approved art."""
    def one(old, new, count=1):
        nonlocal source
        assert source.count(old) == count, old
        source = source.replace(old, new)

    # Native V26 occupied y=1..38 at 48px. Center its occupied bounds while
    # retaining a square aperture and all of the original silhouette.
    one('viewBox="0 0 112 112"', 'viewBox="5 -8 108 108"')
    one('wand V26</title>', 'wand V26 // 48px optical rendition</title>')
    # Collar is under one projected pixel wide in V26. Widen only the band,
    # and start the tapered shaft at its new right edge; handle/tip stay put.
    one('M 23.45 -1.95 Q 23.45 -2.55 24.0 -2.55 L 24.5 -2.55 Q 25.0 -2.55 25.0 -1.95 L 25.0 1.95 Q 25.0 2.55 24.5 2.55 L 24.0 2.55 Q 23.45 2.55 23.45 1.95 Z',
        'M 23.35 -2.15 Q 23.35 -3.0 24.15 -3.0 L 27.35 -3.0 Q 28.15 -3.0 28.15 -2.15 L 28.15 2.15 Q 28.15 3.0 27.35 3.0 L 24.15 3.0 Q 23.35 3.0 23.35 2.15 Z')
    one('M 24.9 -1.6 L 106 -0.75 Q 107.5 0 106 0.75 L 24.9 1.6 Z',
        'M 28.05 -1.6 L 106 -0.75 Q 107.5 0 106 0.75 L 28.05 1.6 Z')
    # Keep the same Noto outline and negative-space topology: modestly
    # enlarge it about its own center and give only this glyph a fine stroke.
    one('translate(62 53) scale(0.020785219399538105)',
        'translate(61.1 50.5) scale(0.0236)')
    one('Z" fill="#FF27CD"/></g><path transform="translate(67 21)',
        'Z" fill="#FF27CD" stroke="#FF27CD" stroke-width="24" stroke-linejoin="round"/></g><path transform="translate(67 21)')
    # Point lengths and positions are retained, but the curved star waist
    # gets enough coverage to read as a four-point star after reduction.
    original_star = 'M0 -5 Q.7 -.7 5 0 Q.7 .7 0 5 Q-.7 .7 -5 0 Q-.7 -.7 0 -5Z'
    # Large star needs only a slight waist increase; medium and smallest
    # sparks need more coverage to resist subpixel collapse. Tip locations
    # remain unchanged, preserving the characteristic four-way silhouette.
    for transform, waist in (
        ('translate(67 21) scale(2.2)', '1.0'),
        ('translate(91.67 8.89) scale(1.2)', '1.3'),
        ('translate(87 39.5) scale(0.8)', '1.5'),
        ('translate(40 39) scale(0.8)', '1.5'),
        ('translate(51 54.04) scale(1.4)', '1.3'),
        ('translate(28 57) scale(1.25)', '1.3'),
    ):
        prefix = f'transform="{transform}" d="'
        compensated = f'M0 -5 Q{waist} -{waist} 5 0 Q{waist} {waist} 0 5 Q-{waist} {waist} -5 0 Q-{waist} -{waist} 0 -5Z'
        one(prefix + original_star, prefix + compensated)
    one('translate(87 39.5) scale(0.8)', 'translate(87 39.5) scale(1.02)')
    one('translate(40 39) scale(0.8)', 'translate(40 39) scale(1.02)')
    # Preserve the different micro-cross types: disconnected at (52,34),
    # continuous elsewhere. The tiny arms get local, not global, weight.
    one('translate(52 34) scale(.125)', 'translate(52 34) scale(.14)')
    one('x="-4.25" y="-24" width="8.5" height="17.75"',
        'x="-6.5" y="-24" width="13" height="17.75"', 4)
    one('translate(49 68) scale(.083333)', 'translate(49 68) scale(.112)')
    one('translate(82 61) scale(.12)', 'translate(82 61) scale(.13)')
    one('x="-4.25" y="-24" width="8.5" height="48"',
        'x="-6.5" y="-24" width="13" height="48"', 2)
    one('x="-24" y="-4.25" width="48" height="8.5"',
        'x="-24" y="-6.5" width="48" height="13"', 2)
    one('cx="26" cy="40.5" r="1.2"', 'cx="26" cy="40.5" r="1.55"')
    # Keep the actual holes; the wider rim is readable as a hollow mark.
    one('M-1.05 -1.75 H1.05 V-1.05 H1.75 V1.05 H1.05 V1.75 H-1.05 V1.05 H-1.75 V-1.05 H-1.05 Z M-1.05 -1.05 H1.05 V1.05 H-1.05 Z',
        'M-1.35 -2.5 H1.35 V-1.35 H2.5 V1.35 H1.35 V2.5 H-1.35 V1.35 H-2.5 V-1.35 H-1.35 Z M-1.25 -1.25 H1.25 V1.25 H-1.25 Z', 2)
    return source


def glow(source, compact=False):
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
    bands = ((9, 0.035), (6, 0.055), (3.5, 0.085), (1.5, 0.14)) if compact else ((12, 0.055), (8, 0.075), (5, 0.11), (2, 0.18))
    for width, alpha in bands:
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
    dock = dock_rendition(source)
    for suffix, foreground in (("", dock), ("-blue", recolor(dock)),
            ("-open", re.sub(r"#E0E8EB|#FF981F|#00D7EB", "#FF27CD", dock))):
        (args.output / f"wand-v26-dock{suffix}.svg").write_text(foreground, encoding="utf-8")
        (args.output / f"wand-v26-dock{suffix}-glow.svg").write_text(glow(foreground, compact=True), encoding="utf-8")



if __name__ == "__main__":
    main()
