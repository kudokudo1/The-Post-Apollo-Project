"""Bounded, read-only picture-to-color-source candidate for Hologram.

Own deterministic histogram algorithm; Pillow is only the image decoder.
A preview is NOT an applied theme, wallpaper copy, owner grant or trust root.
No remote fetch, shell hooks, template execution, persistence or host mutation.
"""
from collections import Counter
from contextlib import ExitStack
import hashlib
import io
import json
import os
from pathlib import Path
import re
import stat
import warnings

from PIL import Image, ImageFile, UnidentifiedImageError, __version__ as PILLOW_VERSION

FORMAT = "hologram-picture-color-source-v1"
GENERATOR = "local-rgb-histogram"
GENERATOR_VERSION = 1
MAX_FILE_BYTES = 16 * 1024 * 1024
MAX_PIXELS = 16_000_000
MAX_DIMENSION = 8192
GRID_LIMIT = 96
ALPHA_MIN = 128
MAX_SWATCHES = 12
MAX_PREVIEW_BYTES = 16 * 1024
SUPPORTED_FORMATS = ("PNG", "JPEG", "WEBP")


class Rejected(ValueError):
    pass


def require(condition, reason):
    if not condition:
        raise Rejected(reason)


def _sha(raw):
    return hashlib.sha256(raw).hexdigest()


def _digest(value):
    return type(value) is str and re.fullmatch(r"[0-9a-f]{64}", value) is not None


def _encode(value):
    try:
        return json.dumps(value, ensure_ascii=True, sort_keys=True,
                          separators=(",", ":"), allow_nan=False).encode("ascii")
    except (TypeError, ValueError, OverflowError, RecursionError):
        raise Rejected("INVALID_PREVIEW") from None


def read_picture(path):
    """Read one explicitly selected absolute regular local file, once.

    No directory scans, symlink resolution, URI handling or fallback path.
    Descriptor walk prevents intermediate symlinks; the final nonblocking
    open plus fstat avoids FIFO/device reads. No writes are ever attempted.
    """
    require(type(path) is str and len(path) <= 4096 and "\x00" not in path
            and path.startswith("/") and not path.startswith("//") and path != "/"
            and path == os.path.normpath(path), "INVALID_LOCAL_PATH")
    try:
        with ExitStack() as stack:
            folder = os.open("/", os.O_RDONLY | os.O_DIRECTORY)
            stack.callback(os.close, folder)
            parts = Path(path).parts[1:]
            for name in parts[:-1]:
                folder = os.open(name, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW,
                                 dir_fd=folder)
                stack.callback(os.close, folder)
            # Linux O_PATH inspects the inode before opening it for I/O,
            # including hostile FIFO/device types. /proc fd is a kernel
            # reference to exactly that inode, not a user-supplied symlink.
            checked = os.open(parts[-1], os.O_PATH | os.O_NOFOLLOW, dir_fd=folder)
            stack.callback(os.close, checked)
            checked_stat = os.fstat(checked)
            require(stat.S_ISREG(checked_stat.st_mode) and checked_stat.st_nlink == 1,
                    "UNSAFE_FILE")
            require(0 < checked_stat.st_size <= MAX_FILE_BYTES, "INVALID_FILE_SIZE")
            fd = os.open(f"/proc/self/fd/{checked}", os.O_RDONLY | os.O_NONBLOCK)
            inp = stack.enter_context(os.fdopen(fd, "rb"))
            before = os.fstat(inp.fileno())
            require(stat.S_ISREG(before.st_mode) and before.st_nlink == 1,
                    "UNSAFE_FILE")
            stamp = lambda st: (st.st_dev, st.st_ino, st.st_size,
                                st.st_mtime_ns, st.st_ctime_ns, st.st_nlink)
            require(stamp(before) == stamp(checked_stat), "PICTURE_CHANGED")
            require(0 < before.st_size <= MAX_FILE_BYTES, "INVALID_FILE_SIZE")
            raw = inp.read(MAX_FILE_BYTES + 1)
            after = os.fstat(inp.fileno())
            require(len(raw) == before.st_size and len(raw) <= MAX_FILE_BYTES
                    and stamp(before) == stamp(after), "PICTURE_CHANGED")
            return raw
    except OSError:
        raise Rejected("PICTURE_UNAVAILABLE") from None


def _decode(raw):
    require(type(raw) is bytes and 0 < len(raw) <= MAX_FILE_BYTES, "INVALID_FILE_SIZE")
    # Do not weaken Pillow's default malformed-file policy in a shared process.
    require(not ImageFile.LOAD_TRUNCATED_IMAGES, "UNSAFE_DECODER_CONFIGURATION")
    try:
        with warnings.catch_warnings():
            warnings.simplefilter("error", Image.DecompressionBombWarning)
            with Image.open(io.BytesIO(raw), formats=SUPPORTED_FORMATS) as picture:
                fmt = picture.format
                width, height = picture.size
                require(fmt in SUPPORTED_FORMATS, "UNSUPPORTED_PICTURE")
                require(1 <= width <= MAX_DIMENSION and 1 <= height <= MAX_DIMENSION
                        and width * height <= MAX_PIXELS, "PICTURE_PIXEL_LIMIT")
                require(getattr(picture, "n_frames", 1) == 1, "ANIMATED_PICTURE")
                picture.verify()
            with Image.open(io.BytesIO(raw), formats=SUPPORTED_FORMATS) as picture:
                require(picture.format == fmt and picture.size == (width, height),
                        "PICTURE_DECODE_MISMATCH")
                picture.load()
                with picture.convert("RGBA") as rgba:
                    # Nearest evenly spaced sample; no interpolation, RNG,
                    # generated pixels, ICC conversion or external program.
                    sw = min(width, GRID_LIMIT)
                    sh = min(height, GRID_LIMIT)
                    points = []
                    for y in range(sh):
                        py = ((2 * y + 1) * height) // (2 * sh)
                        for x in range(sw):
                            px = ((2 * x + 1) * width) // (2 * sw)
                            points.append(rgba.getpixel((px, py)))
                    return fmt, width, height, sw, sh, points
    except Rejected:
        raise
    except (Image.DecompressionBombError, Image.DecompressionBombWarning):
        raise Rejected("PICTURE_PIXEL_LIMIT") from None
    except (OSError, ValueError, EOFError, UnidentifiedImageError, SyntaxError):
        raise Rejected("MALFORMED_OR_UNSUPPORTED_PICTURE") from None


def _hex(rgb):
    return "#%02X%02X%02X" % rgb


def _luma(rgb):
    r, g, b = rgb
    return (2126 * r + 7152 * g + 722 * b) // 10000


def _chroma(rgb):
    return max(rgb) - min(rgb)


def _representatives(points):
    counts = Counter()
    sums = {}
    for r, g, b, alpha in points:
        if alpha < ALPHA_MIN:
            continue
        # Fixed 5-bit RGB bins. Emit average of actual observed RGB samples,
        # not an invented bin-center color. Integer rounding is deterministic.
        key = (r >> 3, g >> 3, b >> 3)
        counts[key] += 1
        sr, sg, sb = sums.get(key, (0, 0, 0))
        sums[key] = (sr + r, sg + g, sb + b)
    total = sum(counts.values())
    require(total > 0, "NO_VISIBLE_COLOR_SAMPLES")
    rows = []
    for key, count in counts.items():
        rgb = tuple((value + count // 2) // count for value in sums[key])
        rows.append((rgb, count))
    rows.sort(key=lambda row: (-row[1], row[0]))
    substantial = [row for row in rows if row[1] >= max(1, total // 200)]
    neutral = [row for row in substantial if _chroma(row[0]) <= 24]
    accent = [row for row in substantial if _chroma(row[0]) >= 48]
    # Preserve eight dominant bins; use up to four reserve slots for
    # representative dark/light neutrals and strong accents when present.
    chosen = list(rows[:8])
    for row in ([min(neutral, key=lambda x: (_luma(x[0]), -x[1], x[0])),
                 max(neutral, key=lambda x: (_luma(x[0]), x[1], x[0]))]
                if neutral else []):
        if row not in chosen:
            chosen.append(row)
    for row in sorted(accent, key=lambda x: (-x[1], -_chroma(x[0]), x[0]))[:2]:
        if row not in chosen:
            chosen.append(row)
    chosen.sort(key=lambda row: (-row[1], row[0]))
    swatches = []
    for index, (rgb, count) in enumerate(chosen, 1):
        swatches.append({"id": f"s{index:02d}", "color": _hex(rgb),
                         "sampleCount": count, "luma": _luma(rgb),
                         "chroma": _chroma(rgb)})
    neutrals = [s["id"] for s in sorted(swatches, key=lambda s: (s["luma"], -s["sampleCount"], s["id"]))
                if s["chroma"] <= 24 and s["sampleCount"] >= max(1, total // 200)]
    accents = [s["id"] for s in sorted(swatches, key=lambda s: (-s["sampleCount"], -s["chroma"], s["id"]))
               if s["chroma"] >= 48 and s["sampleCount"] >= max(1, total // 200)]
    return swatches, neutrals, accents, total


def preview_image(raw):
    """Produce only an immutable-by-digest color-source preview.

    Source and wallpaper references are independent of any semantic role
    or currently selected appearance. The reference is a content locator
    candidate, not an installed wallpaper path or a copy of the image.
    """
    fmt, width, height, sw, sh, points = _decode(raw)
    swatches, neutrals, accents, visible = _representatives(points)
    image_sha = _sha(raw)
    payload = {
        "kind": FORMAT,
        "generator": {"id": GENERATOR, "version": GENERATOR_VERSION,
                      "decoder": "Pillow", "decoderVersion": PILLOW_VERSION},
        "source": {"imageSha256": image_sha, "format": fmt, "width": width,
                   "height": height, "sampleWidth": sw, "sampleHeight": sh,
                   "visibleSamples": visible},
        "wallpaperReference": {"kind": "picture-content-sha256", "sha256": image_sha},
        "swatches": swatches,
        "neutralCandidates": neutrals,
        "accentCandidates": accents,
    }
    return {**payload, "previewSha256": _sha(_encode(payload))}


def preview_file(path):
    return preview_image(read_picture(path))


def map_color_draft(preview, reviewed_sha256, base_document, role_mapping):
    """Explicitly map selected swatch IDs onto exact H2a/H2b palette roles.

    A draft contains only canonical owner fields; the picture provenance
    stays in the preview because H2b has no wallpaper/source section.
    Existing role keys, schema version, identity and unmapped values remain
    unchanged. The caller still must preview/publish/select through H2b.
    """
    import profile_store_candidate as owner

    require(type(preview) is dict and set(preview) == {
        "kind", "generator", "source", "wallpaperReference", "swatches",
        "neutralCandidates", "accentCandidates", "previewSha256"},
        "INVALID_PREVIEW")
    payload = {k: v for k, v in preview.items() if k != "previewSha256"}
    encoded = _encode(payload)
    require(len(encoded) <= MAX_PREVIEW_BYTES, "INVALID_PREVIEW")
    require(_digest(reviewed_sha256) and preview["previewSha256"] == reviewed_sha256
            and _sha(encoded) == reviewed_sha256, "PREVIEW_CHANGED")
    require(preview["kind"] == FORMAT and type(preview["generator"]) is dict
            and preview["generator"].get("id") == GENERATOR
            and type(preview["generator"].get("version")) is int
            and preview["generator"]["version"] == GENERATOR_VERSION,
            "UNSUPPORTED_GENERATOR")
    source = preview["source"]
    require(type(source) is dict and set(source) == {
        "imageSha256", "format", "width", "height", "sampleWidth", "sampleHeight", "visibleSamples"}
        and _digest(source.get("imageSha256")) and source.get("format") in SUPPORTED_FORMATS
        and all(type(source[k]) is int and source[k] > 0 for k in
                ("width", "height", "sampleWidth", "sampleHeight", "visibleSamples"))
        and source["width"] <= MAX_DIMENSION and source["height"] <= MAX_DIMENSION
        and source["width"] * source["height"] <= MAX_PIXELS
        and source["sampleWidth"] == min(source["width"], GRID_LIMIT)
        and source["sampleHeight"] == min(source["height"], GRID_LIMIT)
        and source["visibleSamples"] <= source["sampleWidth"] * source["sampleHeight"]
        and preview["wallpaperReference"] == {"kind": "picture-content-sha256",
                                               "sha256": source["imageSha256"]},
        "INVALID_PREVIEW")
    swatches = preview["swatches"]
    require(type(swatches) is list and 1 <= len(swatches) <= MAX_SWATCHES,
            "INVALID_PREVIEW")
    values = {}
    for index, swatch in enumerate(swatches, 1):
        ident = f"s{index:02d}"
        require(type(swatch) is dict and set(swatch) == {
            "id", "color", "sampleCount", "luma", "chroma"}
            and swatch.get("id") == ident and type(swatch.get("color")) is str
            and re.fullmatch(r"#[0-9A-F]{6}", swatch["color"]) is not None
            and type(swatch["sampleCount"]) is int
            and 1 <= swatch["sampleCount"] <= source["visibleSamples"]
            and type(swatch["luma"]) is int and 0 <= swatch["luma"] <= 255
            and type(swatch["chroma"]) is int and 0 <= swatch["chroma"] <= 255,
            "INVALID_PREVIEW")
        values[ident] = swatch["color"]
    require(sum(s["sampleCount"] for s in swatches) <= source["visibleSamples"],
            "INVALID_PREVIEW")
    for family in ("neutralCandidates", "accentCandidates"):
        items = preview[family]
        require(type(items) is list and len(items) <= MAX_SWATCHES
                and all(type(ident) is str and ident in values for ident in items)
                and len(set(items)) == len(items), "INVALID_PREVIEW")
    # Use established owner normalization; never translate source ordering
    # into semantic roles by index or guess which role the artist intended.
    normalized = owner.normalize_color(base_document)
    require(type(role_mapping) is dict and 1 <= len(role_mapping) <= len(normalized["palette"]),
            "EXPLICIT_ROLE_MAPPING_REQUIRED")
    require(all(type(role) is str and role in normalized["palette"]
                and type(ident) is str and ident in values
                for role, ident in role_mapping.items()), "INVALID_ROLE_MAPPING")
    palette = dict(normalized["palette"])
    for role, ident in role_mapping.items():
        palette[role] = values[ident]
    return owner.normalize_color({**normalized, "palette": palette})


def derive_color_draft(preview, reviewed_sha256, base_document, role_mapping):
    """Data-only explicit mapping and separate reproducibility receipt."""
    import profile_store_candidate as owner

    base = owner.normalize_color(base_document)
    draft = map_color_draft(preview, reviewed_sha256, base, role_mapping)
    return {"draft": draft, "derivation": {
        "kind": "hologram-picture-color-derivation-v1",
        "generator": dict(preview["generator"]),
        "sourcePreviewSha256": reviewed_sha256,
        "imageSha256": preview["source"]["imageSha256"],
        "wallpaperReference": dict(preview["wallpaperReference"]),
        "roleMapping": dict(role_mapping),
        "baseDocumentSha256": owner.digest(owner.encode(base)),
        "draftSha256": owner.digest(owner.encode(draft)),
    }}
