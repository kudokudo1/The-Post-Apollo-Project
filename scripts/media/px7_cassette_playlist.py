#!/usr/bin/env python3
"""PX-7 WAV references in app-owned storage. Never opens a transport."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import sqlite3
import sys
from urllib.parse import unquote, urlsplit
import wave

from cassette_playlist import CassettePlaylist, Folder, WavTrack
from hifi_choose_directory import checked_directory

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "audio"))
from hifi_record_take import TAKE_NAME, is_private_take, private_folder, take_identity


def folder_identity(path: str) -> Folder | None:
    if not checked_directory(path) or not os.access(path, os.R_OK | os.X_OK):
        return None
    try:
        real = Path(path).resolve(strict=True)
        info = real.stat()
        return Folder(f"{info.st_dev}:{info.st_ino}:{real}")
    except (OSError, RuntimeError, ValueError):
        return None


def saved_take(takes: Path, name: str) -> WavTrack | None:
    if not TAKE_NAME.fullmatch(name):
        return None
    try:
        source = private_folder(takes, create=False) / name
        # Open only an exact approved candidate and refuse symlinks and special files.
        fd = os.open(source, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
        with os.fdopen(fd, "rb") as stream:
            info = os.fstat(stream.fileno())
            if not is_private_take(info):
                return None
            with wave.open(stream, "rb") as wav:
                if wav.getnframes() <= 0:
                    return None
            if take_identity(info) != take_identity(os.fstat(stream.fileno())):
                return None
        return WavTrack("recorder", name, take_identity(info), label=source.stem)
    except (OSError, ValueError, EOFError, wave.Error):
        return None


def run(data: Path, folder: str, take: str | None, identity: str | None) -> dict:
    exact = folder_identity(folder)
    if exact is None:
        return {"state": "cassette-unverified"}
    take_root = data / "hi-fi-takes"
    name = ""
    if take is not None:
        if not identity or not re.fullmatch(r"[0-9]+(?::[0-9]+){4}", identity):
            return {"state": "disc-unverified"}
        name = Path(unquote(urlsplit(take).path)).name
        if not TAKE_NAME.fullmatch(name) or (take_root / name).as_uri() != take:
            return {"state": "disc-unverified"}
        track = saved_take(take_root, name)
        if track is None or track.file_key != identity:
            return {"state": "disc-unverified"}
    else:
        track = None
    store_root = data / "px7-cassette-playlists"
    if take is None and not store_root.exists():
        return {"state": "listed", "entries": []}
    db = private_folder(store_root, create=take is not None) / "references.sqlite"
    if db.is_symlink():
        return {"state": "store-unavailable"}
    if take is None and not db.is_file():
        return {"state": "listed", "entries": []}
    with sqlite3.connect(db, timeout=2) as conn:
        store = CassettePlaylist(
            conn, lambda receipt: exact if receipt == exact and folder_identity(folder) == exact else None,
            lambda receipt: track if receipt == (name, identity) else None,
            lambda owner, ref: saved_take(take_root, ref) if owner == "recorder" else None,
        )
        state = store.append(exact, (name, identity)) if take is not None else "listed"
        entries = store.entries(exact)
        if entries is None:
            return {"state": state if state == "added" else "cassette-unverified"}
        return {"state": state,
                "entries": [{"label": row.track.label, "available": row.available} for row in entries]}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--data", required=True, type=Path)
    parser.add_argument("--folder", required=True)
    parser.add_argument("--take")
    parser.add_argument("--identity")
    args = parser.parse_args()
    try:
        result = run(args.data, args.folder, args.take, args.identity)
    except (OSError, ValueError, sqlite3.Error):
        result = {"state": "store-unavailable"}
    print(json.dumps(result, ensure_ascii=True))


if __name__ == "__main__":
    main()
