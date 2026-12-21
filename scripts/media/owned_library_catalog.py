"""Bounded, browse-only folder index for the independent local Library owner."""
from __future__ import annotations

import os
import stat
from pathlib import Path
from threading import Event, Thread
from time import monotonic

from headless_mpd import LocalMpdSource, MediaBackendError, track_item


_AUDIO_SUFFIXES = frozenset(".aac .aif .aiff .alac .ape .flac .m4a .m4b .mp2 .mp3 .mp4 .mpc .oga .ogg .opus .wav .wma .wv".split())
_MAX_ENTRIES = 30000
_MAX_TRACKS = 10000
_MAX_SECONDS = 15
_WINDOW = 100


def approved_folder(value):
    if not isinstance(value, str) or not value or len(value) > 4096 or any(ord(c) < 32 for c in value):
        raise MediaBackendError("INVALID_FOLDER", "Choose a local music subfolder")
    try:
        value.encode("utf-8")
        root = Path(value)
        if (not root.is_absolute() or root.resolve(strict=True) != root
                or root in (Path("/"), Path.home().resolve()) or not root.is_dir()):
            raise ValueError()
    except (ValueError, OSError, UnicodeError, RuntimeError):
        raise MediaBackendError("INVALID_FOLDER", "Choose a readable, canonical music subfolder") from None
    return root


def index(root, cancel):
    tracks = {}
    visited = 0
    deadline = monotonic() + _MAX_SECONDS
    todo = [root]
    root_stat = root.stat()
    identity = (root_stat.st_dev, root_stat.st_ino)
    while todo:
        folder = todo.pop()
        # Never descend symlinks; recheck discovered directories ahead of use.
        if folder.resolve(strict=True) != folder or not folder.is_relative_to(root):
            raise ValueError("Directory changed")
        with os.scandir(folder) as children:
            for child in children:
                visited += 1
                if cancel.is_set():
                    raise InterruptedError()
                if visited > _MAX_ENTRIES or monotonic() > deadline:
                    raise ValueError("Folder scan limit")
                if child.name.startswith(".") or any(ord(c) < 32 for c in child.name):
                    continue
                path = Path(child.path)
                try:
                    path.as_posix().encode("utf-8")
                except UnicodeError:
                    continue
                if len(str(path)) > 4096:
                    continue
                if child.is_dir(follow_symlinks=False):
                    todo.append(path)
                elif child.is_file(follow_symlinks=False) and path.suffix.lower() in _AUDIO_SUFFIXES:
                    st = child.stat(follow_symlinks=False)
                    tracks[str(path)] = (st.st_dev, st.st_ino)
                    if len(tracks) > _MAX_TRACKS:
                        raise ValueError("Folder track limit")
    after = root.stat()
    if (after.st_dev, after.st_ino) != identity or root.resolve(strict=True) != root:
        raise ValueError("Folder changed while indexing")
    return dict(sorted(tracks.items(), key=lambda pair: pair[0].casefold()))


class FolderScan:
    # One worker per owner. New choices cancel superseded scans; only the
    # controller thread can commit completed results to the selected catalog.
    def __init__(self, folder):
        self.folder = folder
        self.cancel = Event()
        self.ready = Event()
        self.tracks = None
        self.failed = False
        Thread(target=self.run, daemon=True, name="library-folder-index").start()

    def run(self):
        try:
            self.tracks = index(self.folder, self.cancel)
        except (ValueError, OSError, UnicodeError, RuntimeError):
            self.failed = True
        finally:
            self.ready.set()


class OwnedFolderCatalog(LocalMpdSource):
    def __init__(self, backend, initial_folder):
        super().__init__(backend)
        self.initial_root = Path(initial_folder)
        self.active = self.initial_root
        self.tracks = None  # Preserve the existing MPD tag + filename index until the first swap.
        self.wanted = None
        self.job = None
        self.state = "ready"

    def request_folder(self, value):
        folder = approved_folder(value)
        if folder == self.wanted and self.state != "failed":
            return
        self.wanted = folder
        self.state = "indexing"
        if self.job:
            self.job.cancel.set()
        else:
            self.job = FolderScan(folder)

    def collect(self):
        job = self.job
        if not job or not job.ready.is_set():
            return False
        self.job = None
        if job.cancel.is_set() or job.folder != self.wanted:
            self.job = FolderScan(self.wanted)
            return False
        if job.failed or job.tracks is None:
            self.state = "failed"
            return False
        self.active, self.tracks, self.state = job.folder, job.tracks, "ready"
        return True

    def status(self):
        return {"state": self.state, "activeFolder": str(self.active),
                "requestedFolder": str(self.wanted) if self.wanted else ""}

    def search(self, query):
        if self.tracks is None:
            return super().search(query)
        if not isinstance(query, str) or len(query) > 256:
            raise MediaBackendError("INVALID_ARGUMENT", "Search accepts up to 256 characters")
        term = query.strip().casefold()
        matched = [name for name in self.tracks if term in str(Path(name).relative_to(self.active)).casefold()]
        return {"items": [track_item({"file": name}) for name in matched[:_WINDOW]],
                "totalObserved": len(matched), "truncated": len(matched) > _WINDOW}

    def inspect(self, media_ref):
        if self.tracks is None:
            return super().inspect(media_ref)
        raw = self._valid_ref(media_ref)
        identity = self.tracks.get(raw)
        path = Path(raw)
        try:
            if not identity or not path.is_relative_to(self.active) or path.resolve(strict=True) != path:
                raise ValueError()
            info = path.stat()
            if (info.st_dev, info.st_ino) != identity or not stat.S_ISREG(info.st_mode):
                raise ValueError()
        except (OSError, ValueError, RuntimeError):
            raise MediaBackendError("LIBRARY_TRACK_CHANGED", "Track no longer belongs to the selected folder index") from None
        return track_item({"file": raw})

    def cassette_ref(self, ref):
        """Require that this cue actually belongs to the exact active cassette."""
        raw = self._valid_ref(ref)
        if self.tracks is not None and not Path(raw).is_absolute():
            # MPD presents items under its boot music_directory relatively,
            # even when this cassette catalogue was indexed with absolute IDs.
            ref = {**ref, "id": str(self.initial_root / raw)}
        item = self.inspect(ref)
        raw = item["ref"]["id"]
        if self.tracks is None:
            # The initial MPD catalogue is relative to its verified root.
            # Verify the actual file rather than treating any queued URI as local.
            path = self.active / raw
            try:
                if (not path.is_relative_to(self.active) or path.resolve(strict=True) != path
                        or not path.is_file() or path.suffix.lower() not in _AUDIO_SUFFIXES):
                    raise ValueError()
            except (OSError, ValueError, RuntimeError):
                raise MediaBackendError("LIBRARY_TRACK_CHANGED", "Cue is not inside this cassette") from None
        return item["ref"]

    def first_cassette_ref(self):
        if self.tracks is None:
            refs = (row["ref"] for row in self.search("")["items"])
        else:
            refs = ({"source": "local-mpd", "kind": "track", "id": raw} for raw in self.tracks)
        for ref in refs:
            try:
                return self.cassette_ref(ref)
            except MediaBackendError:
                continue
        raise MediaBackendError("EMPTY_CASSETTE", "This cassette has no playable tracks")

    def prepare(self, media_ref):
        item = self.inspect(media_ref)
        raw = item["ref"]["id"]
        # MPD's local socket strips file:// but treats the rest as a
        # literal filesystem path. It does not URL-decode spaces or percent.
        return {"requiredKind": "mpd-local-track",
                "uri": "file://" + raw if self.tracks is not None else raw, "item": item}
