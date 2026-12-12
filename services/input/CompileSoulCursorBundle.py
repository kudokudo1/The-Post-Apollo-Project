#!/usr/bin/env python3
"""Development-only compiler for portable Soul cursor payloads."""
import argparse
import hashlib
import json
from pathlib import Path
import tempfile
from SoulCursorTheme import build, SIZES

def compile_bundle(output):
    output.mkdir(parents=True, exist_ok=False)
    entries = {}
    with tempfile.TemporaryDirectory() as tmp:
        for size in SIZES:
            for animated in (False, True):
                key = f"{size}-{'animated' if animated else 'static'}"
                theme = Path(tmp) / key
                build(theme, "default", size, animated)
                data = (theme / "cursors/left_ptr").read_bytes()
                filename = key + ".xcursor"
                (output / filename).write_bytes(data)
                entries[key] = {"file": filename, "bytes": len(data),
                                "sha256": hashlib.sha256(data).hexdigest()}
    (output / "manifest.json").write_text(json.dumps(
        {"version": 1, "artwork": "SC10J", "intensity": 75, "entries": entries},
        indent=2, sort_keys=True) + "\n")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    compile_bundle(parser.parse_args().output)
