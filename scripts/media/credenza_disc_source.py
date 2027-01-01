#!/usr/bin/env python3
"""Issue a passive Credenza object for one explicitly selected local file.

The ordinary disc and recheck commands remain metadata-only. The separate
explicit photo-disc command reads a bounded preview of an exact PNG/JPEG;
no player or device authority is implied.
"""
from contextlib import ExitStack
from decimal import Decimal, InvalidOperation
import base64
import io
import json
import os
import stat
from statistics import median
import sys

from credenza_media_source import clean, fingerprint, open_absolute


def timestamp_ns(raw):
    epoch = Decimal(raw) * 1_000_000_000
    if not epoch.is_finite() or abs(epoch) >= 2**63 or epoch != epoch.to_integral_value():
        raise ValueError("invalid listing timestamp")
    return int(epoch)


def inspect_file(path, folder, expected):
    target, origin = clean(path), clean(folder)
    if target.parent != origin:
        raise ValueError("file must be a direct child of the selected folder")

    def open_child(stack, parent):
        # O_PATH identifies the inode without opening its data/device.
        # NOFOLLOW yields a symlink inode, which the regular-file check rejects.
        fd = os.open(target.name, os.O_PATH | os.O_NOFOLLOW | os.O_CLOEXEC, dir_fd=parent)
        stack.callback(os.close, fd)
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or not os.access(f"/proc/self/fd/{fd}", os.R_OK, effective_ids=True):
            raise ValueError("not a readable ordinary local file")
        return fd, info

    with ExitStack() as stack:
        original_dir = open_absolute(stack, origin, directory=True)
        original_dir_info = os.fstat(original_dir)
        fd, info = open_child(stack, original_dir)
        exact = fingerprint(info)
        row = (info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns)
        if (expected != exact if isinstance(expected, str) else expected != row):
            raise ValueError("original file identity changed")

        # Rewalk the current path without following symlinks. A rename,
        # replacement, or change to the original while issuing cannot be
        # disguised by retaining the old descriptor.
        current_dir = open_absolute(stack, origin, directory=True)
        current_dir_info = os.fstat(current_dir)
        if ((current_dir_info.st_dev, current_dir_info.st_ino)
                != (original_dir_info.st_dev, original_dir_info.st_ino)):
            raise ValueError("original folder identity changed")
        _, current = open_child(stack, current_dir)
        if fingerprint(current) != exact or fingerprint(os.fstat(fd)) != exact:
            raise ValueError("original file identity changed")

        return {
            "kind": "shelf-file",
            "name": target.name,
            "path": str(target),
            "uri": target.as_uri(),
            "folder": str(origin),
            "identity": exact,
            "bytes": info.st_size,
            "extension": target.suffix[1:],
        }


def photo_palette(rgba):
    # Classify the already-decoded small thumbnail; transparent pixels do
    # not bias paper. Median is robust against extreme small highlights.
    pixels=rgba.get_flattened_data() if hasattr(rgba,"get_flattened_data") else rgba.getdata()
    opaque=[(r,g,b) for r,g,b,a in pixels if a>=128]
    if len(opaque)<16:
        return "cream"
    luminance=median((2126*r+7152*g+722*b)/10000 for r,g,b in opaque)
    cool=median((g+b)/2-r for r,g,b in opaque)
    return "cool" if luminance<120 and cool>=12 else "cream"


def photo_preview(proof, max_edge=192, max_encoded=262144):
    """Bounded passive photo print from precisely the issued inode; no copy."""
    ext = str(proof["extension"]).lower()
    expected = {"png": "PNG", "jpg": "JPEG", "jpeg": "JPEG"}.get(ext)
    if not expected or not 0 < proof["bytes"] <= 64 * 1024 * 1024:
        return None
    try:
        from PIL import Image, ImageOps
    except ImportError:
        return None
    target, origin = clean(proof["path"]), clean(proof["folder"])
    with ExitStack() as stack:
        fd = open_absolute(stack, target)
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or fingerprint(info) != proof["identity"]:
            raise ValueError("original photo changed")
        if info.st_mode & 0o111:
            return None
        with os.fdopen(os.dup(fd), "rb") as source:
            try:
                with Image.open(source, formats=[expected]) as image:
                    w,h=image.size
                    if w <= 0 or h <= 0 or w*h > 32_000_000 or max(w,h)>16000:
                        return None
                    # Record the verified original dimensions before JPEG draft
                    # or thumbnail downsampling; EXIF orientation is physical.
                    sw,sh=(h,w) if image.getexif().get(274,1) in (5,6,7,8) else (w,h)
                    image.draft("RGB", (max_edge,max_edge))
                    image=ImageOps.exif_transpose(image)
                    image.thumbnail((max_edge,max_edge), Image.Resampling.LANCZOS)
                    # The ordinary 192px receipt remains unchanged. A deliberate
                    # look may use a larger transient image, still bounded.
                    # Keep palette classification cheap and exactly thumbnail-based.
                    palette_image=image.copy()
                    palette_image.thumbnail((192,192),Image.Resampling.LANCZOS)
                    with palette_image.convert("RGBA") as rgba:palette=photo_palette(rgba)
                    palette_image.close()
                    while True:
                        with image.convert("RGBA") as rgba, io.BytesIO() as buf:
                            rgba.save(buf, format="PNG")
                            encoded=base64.b64encode(buf.getvalue()).decode("ascii")
                        if len(encoded)<=max_encoded:break
                        if max_edge<=192 or max(image.size)<=192:return None
                        limit=max(192,int(max(image.size)*.75))
                        image.thumbnail((limit,limit),Image.Resampling.LANCZOS)
                    photo={"format": expected.lower(), "width":image.width, "height":image.height,
                           "png":encoded,"palette":palette,"sourceWidth":sw,"sourceHeight":sh}
            except (OSError, ValueError, Image.DecompressionBombError):
                return None
        if fingerprint(os.fstat(fd)) != proof["identity"]:
            raise ValueError("original photo changed")
        return photo


def main(argv):
    try:
        if len(argv) == 7 and argv[0] == "disc":
            _, path, folder, dev, ino, size, modified = argv
            result = inspect_file(path, folder, (int(dev), int(ino), int(size), timestamp_ns(modified)))
        elif len(argv) == 8 and argv[0] == "photo-disc":
            _, path, folder, dev, ino, size, modified, changed = argv
            exact = ":".join(str(v) for v in (int(dev),int(ino),int(size),timestamp_ns(modified),timestamp_ns(changed)))
            result = inspect_file(path,folder,exact)
            result["photo"] = photo_preview(result)
            # Even on unsupported/failed decoding, do not issue a stale
            # descriptor if the selected local file changed in the meantime.
            inspect_file(path,folder,exact)
        elif len(argv) == 4 and argv[0] == "photo-look":
            result=inspect_file(*argv[1:])
            result["photo"]=photo_preview(result,1200,1572864)
            inspect_file(*argv[1:])
        elif len(argv) == 4 and argv[0] == "disc-recheck":
            result = inspect_file(*argv[1:])
        else:
            raise ValueError("invalid request")
        print(json.dumps(result, ensure_ascii=True))
        return 0
    except (OSError, ValueError, InvalidOperation, OverflowError, UnicodeError):
        return 65


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
