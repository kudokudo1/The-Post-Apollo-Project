#!/usr/bin/env python3
"""Development compiler for Kudo's SC8I role artwork; no runtime renderer required.

Preserve the original four Xcursor rasters byte-for-byte. Render larger sizes
from the archived original SVG; the two roles without SVG use the original
64px raster, scaled without changing the design or hotspot.
"""
import argparse
import json
from pathlib import Path
import struct
import zipfile

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/prism/soul-cursor-roles-source.zip"
SIZES = (24, 32, 48, 64, 72, 96, 128, 144, 192, 288)

def compile_roles(output):
    import cairo
    import gi
    gi.require_version("Rsvg", "2.0")
    from gi.repository import Rsvg

    def pixels(raw, svg, size):
        surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, size, size)
        context = cairo.Context(surface)
        if svg:
            handle = Rsvg.Handle.new_from_data(svg)
            rect = Rsvg.Rectangle()
            rect.x = rect.y = 0
            rect.width = rect.height = size
            handle.render_document(context, rect)
        else:
            image = cairo.ImageSurface.create_for_data(bytearray(raw), cairo.FORMAT_ARGB32, 64, 64)
            context.scale(size / 64, size / 64)
            context.set_source_surface(image)
            context.get_source().set_filter(cairo.FILTER_BEST)
            context.paint()
        surface.flush()
        return bytes(surface.get_data())

    def encode(base, svg):
        original = {}
        for i in range(4):
            kind, size, offset = struct.unpack_from("<3I", base, 16 + 12*i)
            assert kind == 0xfffd0002 and size in (24, 32, 48, 64)
            original[size] = base[offset:offset + 36 + 4*size*size]
        chunks, table = [], []
        offset = 16 + 12 * len(SIZES)
        for size in SIZES:
            if size in original:
                chunk = original[size]
            else:
                raw = pixels(original[64][36:], svg, size)
                chunk = struct.pack("<9I", 36, 0xfffd0002, size, 1, size, size, size//2, size//2, 0) + raw
            table.append(struct.pack("<3I", 0xfffd0002, size, offset))
            chunks.append(chunk)
            offset += len(chunk)
        return struct.pack("<4I", 0x72756358, 16, 0x10000, len(SIZES)) + b"".join(table + chunks)

    with zipfile.ZipFile(SOURCE) as src, zipfile.ZipFile(output, "x") as dst:
        manifest = json.loads(src.read("roles.json"))
        for name, role in sorted(manifest.items()):
            svg = src.read("source/" + role["svg"]) if role["svg"] else None
            data = encode(src.read("cursors/" + name), svg)
            info = zipfile.ZipInfo(name + ".xcursor", (2026,12,23,0,0,0))
            info.compress_type = zipfile.ZIP_DEFLATED
            dst.writestr(info, data)

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    compile_roles(parser.parse_args().output)
