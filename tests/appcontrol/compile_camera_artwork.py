#!/usr/bin/env python3
"""Compile the actual CameraGlyph paths to launcher Image SVGs, never hand-copy art."""
import argparse
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]


def compile_svg(qml: str, compact: bool) -> str:
    paths = []
    for block in re.findall(r"ShapePath\s*\{(.*?)\n\s{8}\}", qml, re.S):
        if compact and 'glyph.compact?"transparent"' in block:
            continue
        choices = re.findall(r'path:\s*(?:glyph.compact\?)?"([^"]+)"(?::"([^"]+)")?', block)
        assert len(choices) == 1
        first, second = choices[0]
        geometry = first if compact or not second else second
        width, scale = re.search(r'strokeWidth:\s*([\d.]+)(\*glyph.compactStroke)?', block).groups()
        ink_width = float(width) * (3.4 if compact and scale else 1)
        join = "round" if "ShapePath.RoundJoin" in block else "bevel"
        paths.append(f'  <path stroke-width="{ink_width:g}" stroke-linejoin="{join}" d="{geometry}"/>')
    assert len(paths) == (3 if compact else 9), len(paths)
    return ('<!-- Generated from components/CameraGlyph.qml; regenerate with compile_camera_artwork.py. -->\n'
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 96" width="128" height="96" '
            'fill="none" stroke="#DCF3FA" stroke-linecap="round">\n'
            + '\n'.join(paths) + '\n</svg>\n')


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--write", action="store_true")
    args = parser.parse_args()
    source = (ROOT / "components/CameraGlyph.qml").read_text()
    for compact in (False, True):
        dest = ROOT / "assets/icons" / ("camera-glyph-compact.svg" if compact else "camera-glyph.svg")
        result = compile_svg(source, compact)
        if args.write:
            dest.write_text(result)
        else:
            assert dest.read_text() == result, f"Canonical Camera artwork drift: {dest}"
    print("Camera canonical SVG exports match exact QML geometry")
