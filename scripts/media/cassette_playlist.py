"""App-owned ordered references; no media I/O and no transport commands.

The two resolvers are trusted owner adapters, NOT path selectors. They must
resolve an exact active receipt against the cassette/Library/Recorder owner's
catalogue and return None for stale receipts, blank discs, or unsafe paths.
The caller must give this module its own private app database connection.
"""

from dataclasses import dataclass
import sqlite3
from typing import Callable


@dataclass(frozen=True)
class Folder:
    # Owner-verified durable directory identity, not session cassette:N.
    key: str


@dataclass(frozen=True)
class WavTrack:
    owner: str
    reference: str
    # Owner-verified canonical file identity shared by both adapters, e.g.
    # (device, inode) under the same approved root; not the display label.
    file_key: str
    format: str = "wav"
    label: str = ""


@dataclass(frozen=True)
class PlaylistEntry:
    track: WavTrack
    available: bool


class CassettePlaylist:
    def __init__(
        self,
        database: sqlite3.Connection,
        resolve_cassette: Callable[[object], Folder | None],
        resolve_disc: Callable[[object], WavTrack | None],
        resolve_reference: Callable[[str, str], WavTrack | None],
    ):
        self._db = database
        self._cassette = resolve_cassette
        self._disc = resolve_disc
        self._reference = resolve_reference
        self._db.execute("""
            CREATE TABLE IF NOT EXISTS cassette_wav_refs_v1 (
                ordinal INTEGER PRIMARY KEY,
                folder_key TEXT NOT NULL,
                file_key TEXT NOT NULL,
                owner TEXT NOT NULL CHECK (owner IN ('library', 'recorder')),
                reference TEXT NOT NULL,
                label TEXT NOT NULL,
                UNIQUE(folder_key, file_key),
                UNIQUE(folder_key, owner, reference)
            )
        """)

    def append(self, cassette_receipt: object, disc_receipt: object) -> str:
        folder = self._cassette(cassette_receipt)
        if not isinstance(folder, Folder) or not folder.key:
            return "cassette-unverified"
        track = self._disc(disc_receipt)
        if (not isinstance(track, WavTrack) or track.format != "wav"
                or track.owner not in ("library", "recorder")
                or not track.file_key or not track.reference):
            return "disc-unverified"
        with self._db:
            row = self._db.execute("""
                INSERT INTO cassette_wav_refs_v1(folder_key,file_key,owner,reference,label)
                VALUES (?,?,?,?,?) ON CONFLICT DO NOTHING
            """, (folder.key, track.file_key, track.owner, track.reference, track.label))
        return "added" if row.rowcount == 1 else "already-listed"

    def entries(self, cassette_receipt: object) -> tuple[PlaylistEntry, ...] | None:
        folder = self._cassette(cassette_receipt)
        if not isinstance(folder, Folder) or not folder.key:
            return None
        rows = self._db.execute("""
            SELECT owner,reference,file_key,label FROM cassette_wav_refs_v1
            WHERE folder_key=? ORDER BY ordinal
        """, (folder.key,))
        entries = []
        for owner, reference, file_key, label in rows:
            stored = WavTrack(owner, reference, file_key, label=label)
            current = self._reference(owner, reference)
            available = (isinstance(current, WavTrack)
                         and current.format == "wav"
                         and (current.owner, current.reference, current.file_key)
                         == (owner, reference, file_key))
            entries.append(PlaylistEntry(stored, available))
        return tuple(entries)
