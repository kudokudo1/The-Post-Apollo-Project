"""Compose a display-only DataPlay face from approved shell + verified track details."""
import base64
from pathlib import Path
import re
import unicodedata
import xml.etree.ElementTree as ET

SVG = "http://www.w3.org/2000/svg"
XLINK = "http://www.w3.org/1999/xlink"
ET.register_namespace("", SVG)
ET.register_namespace("xlink", XLINK)
ASSETS = Path(__file__).resolve().parents[2] / "assets/media"


def compact_name(value):
    value = " ".join("".join(x for x in value if not unicodedata.category(x).startswith("C")).split())
    return value if len(value) <= 10 else value[:9] + "…"


def readable_size(size):
    if size < 1_000:
        return f"{size} B"
    if size < 1_000_000:
        return f"{size / 1_000:.1f} KB"
    if size < 1_000_000_000:
        return f"{size / 1_000_000:.1f} MB"
    return f"{size / 1_000_000_000:.1f} GB"


def make_face(title, size, cover, variant="orange"):
    if variant not in ("orange", "cyan", "magenta"):
        raise ValueError("Unknown DataPlay finish")
    if cover is not None and (len(cover) > 214_000 or not re.fullmatch(r"[a-zA-Z0-9+/]+={0,2}", cover)):
        cover = None
    root = ET.parse(ASSETS/f"aac-apollo-dataplay-{variant}.svg").getroot()
    labelled = {element.get("id"): element for element in root.iter() if "id" in element.attrib}
    labelled["track-title"].text = compact_name(title)
    labelled["file-size"].text = readable_size(size)
    if cover:
        disc = labelled["disc"]
        # Below prismatic wedges, grooves, hub, print and the molded shell.
        disc.insert(2, ET.Element(f"{{{SVG}}}image", {
            "id": "embedded-album-cover", "x": "1.25", "y": ".85",
            "width": "31.8", "height": "31.8", "clip-path": "url(#discClip)",
            "opacity": ".80", f"{{{XLINK}}}href": "data:image/png;base64," + cover,
        }))
    return "data:image/svg+xml;base64," + base64.b64encode(ET.tostring(root, encoding="utf-8")).decode("ascii")
