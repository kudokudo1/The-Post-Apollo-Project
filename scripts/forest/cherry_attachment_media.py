#!/usr/bin/env python3
"""Detached media validation; no selected-file access, renderer or model."""
import base64
import binascii
import hashlib
import importlib.util
import json
from pathlib import Path
import sys

# Reuse the repository's existing restricted Notes media policy, not the
# notebook storage or any operator-selected module. Works with python -I.
_POLICY = Path(__file__).resolve().parents[1] / "notes" / "attachment_media.py"
_SPEC = importlib.util.spec_from_file_location("_cherry_notes_media", _POLICY)
_MEDIA = importlib.util.module_from_spec(_SPEC)
_SPEC.loader.exec_module(_MEDIA)
MAX_BYTES = _MEDIA.MAX_BYTES
MAX_ENCODED = 4 * ((MAX_BYTES + 2) // 3)
MAX_FRAME = MAX_ENCODED + 256
RASTER = {"jpg", "jpeg", "webp", "gif", "bmp", "tif", "tiff"}

def prepare(request):
    if type(request) is not dict or set(request) != {"kind", "data"}:
        raise ValueError("INVALID_REQUEST")
    kind, encoded = request["kind"], request["data"]
    if type(kind) is not str or type(encoded) is not str or not 0 < len(encoded) <= MAX_ENCODED:
        raise ValueError("INVALID_MEDIA")
    raw = base64.b64decode(encoded, validate=True)
    if not 0 < len(raw) <= MAX_BYTES:
        raise ValueError("INVALID_MEDIA")
    original_digest = hashlib.sha256(raw).hexdigest()
    if kind == "svg":
        _MEDIA.validate("svg", raw)
        output, mime = raw, "image/svg+xml"
    elif kind == "png":
        output, mime = _MEDIA.normalize_selected_png(raw), "image/png"
    elif kind in RASTER:
        output, mime = _MEDIA.normalize_raster(kind, raw), "image/png"
    else:
        raise ValueError("UNSUPPORTED_MEDIA")
    # Detached validated bytes only. Mount must bind source identity/digest,
    # owner lease and attachment id before rendering. Never treat as a grant.
    return {"ok": True, "mime": mime,
            "source_sha256": original_digest,
            "preview_sha256": hashlib.sha256(output).hexdigest(),
            "data": base64.b64encode(output).decode("ascii")}

def main():
    try:
        frame = sys.stdin.buffer.readline(MAX_FRAME + 1)
        if len(frame) > MAX_FRAME or not frame.endswith(b"\n"):
            raise ValueError("INVALID_FRAME")
        result = prepare(json.loads(frame))
    except (ValueError, TypeError, OverflowError, UnicodeError, binascii.Error):
        result = {"ok": False, "code": "MEDIA_NOT_ADMITTED"}
    print(json.dumps(result, ensure_ascii=True))
    return 0 if result["ok"] else 1

if __name__ == "__main__":
    sys.exit(main())
