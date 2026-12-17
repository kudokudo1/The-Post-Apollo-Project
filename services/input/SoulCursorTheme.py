#!/usr/bin/env python3
"""Build a conventional Xcursor theme from the accepted SC10J vector atlas.

Explicit build only. No install, IPC, shell, config edit or startup action.
The caller supplies a new output directory and a named fallback theme.
"""
import argparse
import copy
import ctypes
import os
import json
import re
import shutil
import struct
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

SVG = "http://www.w3.org/2000/svg"
XLINK = "http://www.w3.org/1999/xlink"
ET.register_namespace("", SVG)
ET.register_namespace("xlink", XLINK)
ATLAS = Path(__file__).resolve().parents[2] / "assets/prism/soul-sc10j-atlas.svg"
SIZES = (24, 32, 48, 64, 96)
POSES = 78
DELAY_MS = 33
TAG = lambda name: "{" + SVG + "}" + name
SAFE_THEME = re.compile(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,79}\Z")


def frame_svg(root, index):
    if not 0 <= index < POSES:
        raise ValueError("INVALID_POSE")
    defs = root.find(TAG("defs"))
    cells = root.findall(TAG("g"))
    if defs is None or len(cells) != POSES:
        raise ValueError("INVALID_ATLAS")
    pose = next((p for p in defs if p.get("id") == f"pose{index}"), None)
    expected = f"translate({index % 13 * 88 + 12} {index // 13 * 112 + 34})"
    if pose is None or cells[index].get("transform") != expected:
        raise ValueError("INVALID_POSE_LAYOUT")
    svg = ET.Element(TAG("svg"), width="88", height="112",
                     viewBox="-12 -34 88 112")
    gradients = ET.SubElement(svg, TAG("defs"))
    for child in defs:
        if not child.get("id", "").startswith("pose"):
            gradients.append(copy.deepcopy(child))
    cell = copy.deepcopy(cells[index])
    del cell.attrib["transform"]
    # Expand contour references to exact paths, preserving gradient coordinates.
    count = 0
    for parent in cell.iter():
        for child in parent:
            if child.tag == TAG("use"):
                if child.get("{" + XLINK + "}href") != f"#pose{index}":
                    raise ValueError("INVALID_CONTOUR_REFERENCE")
                child.tag = TAG("path")
                del child.attrib["{" + XLINK + "}href"]
                child.set("d", pose.attrib["d"])
                count += 1
    if count != 9:
        raise ValueError("INVALID_CONTOUR_LAYERS")
    svg.append(cell)
    return ET.tostring(svg, encoding="utf-8", xml_declaration=True)


def geometry(size):
    if not isinstance(size, int) or size < 24 or size > 288:
        raise ValueError("INVALID_SIZE")
    width = round(size * 88 / 112)
    # The fixed bright star is centered at SVG (32,43); viewBox origin (-12,-34).
    return width, size, round(width * 44 / 88), round(size * 77 / 112)


def validate_cursor_bytes(data, expected):
    if len(data) < 16:
        raise ValueError("SHORT_XCURSOR")
    magic, header, version, count = struct.unpack_from("<4I", data)
    if magic != 0x72756358 or header != 16 or version != 0x10000 or count != len(expected):
        raise ValueError("INVALID_XCURSOR_HEADER")
    if len(data) < header + count * 12:
        raise ValueError("SHORT_XCURSOR_TOC")
    for index, (size, width, height, xhot, yhot, delay) in enumerate(expected):
        kind, nominal, pos = struct.unpack_from("<3I", data, header + index * 12)
        if kind != 0xfffd0002 or nominal != size or pos < header + count * 12 or pos + 36 > len(data):
            raise ValueError("INVALID_XCURSOR_TOC")
        chunk, ctype, subtype, cversion, w, h, x, y, ms = struct.unpack_from("<9I", data, pos)
        if (chunk, ctype, subtype, cversion, w, h, x, y, ms) != (36, kind, size, 1, width, height, xhot, yhot, delay):
            raise ValueError("INVALID_XCURSOR_FRAME")
        if pos + chunk + w * h * 4 > len(data):
            raise ValueError("SHORT_XCURSOR_PIXELS")
        if not any(data[pos + chunk + 3:pos + chunk + w * h * 4:4]):
            raise ValueError("EMPTY_XCURSOR_FRAME")


def validate_cursor(path, expected):
    validate_cursor_bytes(path.read_bytes(), expected)


def pad_cursor_canvas(data, expected):
    """Right-pad every raster with transparent ARGB, preserving its anchor."""
    validate_cursor_bytes(data, expected)
    header = data[:16]
    offset = 16 + len(expected) * 12
    table, frames, padded = [], [], []
    for index, (size, width, height, xhot, yhot, delay) in enumerate(expected):
        if height != size or not 0 < width <= height or height % 8:
            raise ValueError("INVALID_CURSOR_CANVAS")
        kind, _, src_offset = struct.unpack_from("<3I", data, 16 + index * 12)
        src_offset += 36
        pitch = width * 4
        pad = bytes((height - width) * 4)
        rows = b"".join(data[src_offset + y * pitch:src_offset + (y + 1) * pitch] + pad
                        for y in range(height))
        chunk = struct.pack("<9I", 36, kind, size, 1, height, height, xhot, yhot, delay) + rows
        table.append(struct.pack("<3I", kind, size, offset))
        frames.append(chunk)
        offset += len(chunk)
        padded.append((size, height, height, xhot, yhot, delay))
    output = header + b"".join(table) + b"".join(frames)
    validate_cursor_bytes(output, padded)
    return output


def expected_rasters(size, animated):
    delay = DELAY_MS if animated else 0
    count = POSES if animated else 1
    return [(nominal, *geometry(nominal), delay)
            for nominal in (size, size * 2, size * 3)
            for _ in range(count)]


def publish_new_directory(source, target):
    # Fedora/Linux: do not replace even an empty target created concurrently.
    renameat2 = ctypes.CDLL(None, use_errno=True).renameat2
    renameat2.argtypes = (ctypes.c_int, ctypes.c_char_p, ctypes.c_int,
                          ctypes.c_char_p, ctypes.c_uint)
    renameat2.restype = ctypes.c_int
    if renameat2(-100, os.fsencode(source), -100, os.fsencode(target), 1) != 0:
        error = ctypes.get_errno()
        raise OSError(error, os.strerror(error), str(target))


def build(output, fallback, size, animated):
    if size not in SIZES or not SAFE_THEME.fullmatch(fallback):
        raise ValueError("INVALID_THEME_PARAMETERS")
    if fallback.startswith("PostApollo-Soul"):
        raise ValueError("RECURSIVE_FALLBACK")
    output = Path(output).absolute()
    if output.exists() or output.is_symlink():
        raise ValueError("OUTPUT_EXISTS")
    if not output.parent.is_dir():
        raise ValueError("OUTPUT_PARENT_MISSING")
    tools = {name: shutil.which(name) for name in ("rsvg-convert", "xcursorgen")}
    if not all(tools.values()):
        raise ValueError("MISSING_RSVG_CONVERT_OR_XCURSORGEN")
    root = ET.parse(ATLAS).getroot()
    indices = range(POSES) if animated else (0,)
    # Keep native nominal sizes for 1x, 2x and 3x outputs.
    with tempfile.TemporaryDirectory(prefix=".soul-build-", dir=output.parent) as tmp:
        work = Path(tmp)
        theme = work / "theme"
        cursors = theme / "cursors"
        cursors.mkdir(parents=True)
        lines, expected = [], []
        for nominal in (size, size * 2, size * 3):
            width, height, xhot, yhot = geometry(nominal)
            for index in indices:
                png = work / f"{nominal}-{index}.png"
                subprocess.run([tools["rsvg-convert"], "-w", str(width), "-h", str(height),
                                "-o", str(png)], input=frame_svg(root, index),
                               check=True, timeout=10, stdout=subprocess.DEVNULL,
                               stderr=subprocess.PIPE)
                delay = DELAY_MS if animated else 0
                lines.append(f"{nominal} {xhot} {yhot} {png.name} {delay}")
                expected.append((nominal, width, height, xhot, yhot, delay))
        config = work / "cursor.conf"
        config.write_text("\n".join(lines) + "\n", encoding="utf-8")
        target = cursors / "left_ptr"
        subprocess.run([tools["xcursorgen"], str(config), str(target)],
                       cwd=work, check=True, timeout=30, stdout=subprocess.DEVNULL,
                       stderr=subprocess.PIPE)
        # SceneFX/wlroots cursor-buffer rendering on llvmpipe faults on
        # widths such as 38px. Every square nominal canvas has a 32-byte
        # aligned ARGB row without scaling or moving any of the artwork.
        target.write_bytes(pad_cursor_canvas(target.read_bytes(), expected))
        for alias in ("default", "arrow", "top_left_arrow", "left-arrow"):
            (cursors / alias).symlink_to("left_ptr")
        (theme / "index.theme").write_text(
            "[Icon Theme]\nName=Post Apollo Soul\nComment=SC10J 75 percent\nInherits=" + fallback + "\n",
            encoding="utf-8")
        # No replacing existing user themes. Publish a complete build at once.
        if output.exists() or output.is_symlink():
            raise ValueError("OUTPUT_EXISTS")
        publish_new_directory(theme, output)
    return {"status": "built", "frames": len(expected), "size": size,
            "animated": animated, "intensity": 75, "fallback": fallback}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--fallback", required=True)
    parser.add_argument("--size", required=True, type=int, choices=SIZES)
    parser.add_argument("--animation", choices=("on", "off"), default="on")
    args = parser.parse_args()
    try:
        result = build(args.output, args.fallback, args.size, args.animation == "on")
    except (OSError, ValueError, ET.ParseError, subprocess.SubprocessError) as error:
        print(json.dumps({"status": "unavailable", "code": str(error)[:200]}))
        return 1
    print(json.dumps(result))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
