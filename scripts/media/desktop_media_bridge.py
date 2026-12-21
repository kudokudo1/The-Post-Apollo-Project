#!/usr/bin/env python3
"""Fixed JSON worker for an explicit Desktop media action from Quickshell."""
import json
import os
from pathlib import Path
import sys

from desktop_media_store import DesktopMedia, default_path, invoke


MAX_REQUEST = 16 * 1024


def main() -> int:
    try:
        if len(sys.argv) != 1:
            raise ValueError("Unexpected CLI arguments")
        # Set by the trusted QML host from the same Quickshell.dataDir constant
        # as MediaDeckTakeCapture, never from JSON or an external media path.
        data = os.environ.get("POST_APOLLO_QS_DATA_DIR", "")
        root = Path(data)
        if not data or not root.is_absolute() or str(root) != data or ".." in root.parts:
            raise ValueError("Recorder location unavailable")
        raw = sys.stdin.buffer.readline(MAX_REQUEST + 1)
        if len(raw) > MAX_REQUEST or not raw.endswith(b"\n"):
            raise ValueError("Missing or oversized request")
        reply = invoke(DesktopMedia(default_path(), root / "hi-fi-takes"), json.loads(raw))
        code = 0
    except (OSError, RuntimeError, ValueError, OverflowError):
        # Don't expose filesystem paths, media identifiers or exception data.
        reply = {"state": "refused"}
        code = 2
    print(json.dumps(reply, ensure_ascii=True, allow_nan=False, separators=(",", ":")))
    return code


if __name__ == "__main__":
    sys.exit(main())
