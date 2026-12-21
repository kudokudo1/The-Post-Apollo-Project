"""Single recorder-owned cue for the private Optical MPD socket.

This component is not a general source catalog. The authorized recorder
directory and private owner runtime are supplied by the owning service.
"""
from __future__ import annotations

import os
from pathlib import Path
import stat
import sys
import tempfile
from urllib.parse import unquote, urlsplit
import wave

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "audio"))
from hifi_record_take import TAKE_NAME, is_private_take, take_identity
from headless_mpd import properties


class OpticalTakeLease:
    def __init__(self, backend, recorder_root: Path, runtime: Path):
        self.backend = backend
        self.recorder_root = recorder_root
        self.runtime = runtime
        self.fd = None
        self.alias_root = None
        self.alias = None
        self.queue_id = None
        self.source = None
        self.identity = None
        self.prior_single = None

    @staticmethod
    def _private_dir(path):
        info = path.lstat()
        if path.resolve(strict=True) != path or not stat.S_ISDIR(info.st_mode) \
                or info.st_uid != os.getuid() or info.st_mode & 0o077:
            raise ValueError("NOT A PRIVATE OWNER DIRECTORY")

    def _exact(self):
        if self.fd is None:
            return False
        try:
            opened = os.fstat(self.fd)
            current = self.source.lstat()
            return is_private_take(opened) and is_private_take(current) \
                and take_identity(opened) == take_identity(current) == self.identity
        except OSError:
            return False

    def _queue_matches(self):
        return any(str(row["queueId"]) == self.queue_id
                   and row.get("ref", {}).get("id") == str(self.alias)
                   for row in self.backend.queue())

    def _is_current(self, status):
        current = status.get("current") or {}
        return str(current.get("queueId")) == self.queue_id \
            and current.get("ref", {}).get("id") == str(self.alias)

    def can_seat(self):
        observed = self.backend.observe()
        return (self.fd is None and observed.get("state") in ("stop", "unloaded")
                and observed.get("queueLength") == 0)

    def seat(self, uri: str, identity: str):
        if not self.can_seat() or self.backend.queue():
            raise ValueError("OPTICAL BUSY")
        self._private_dir(self.recorder_root)
        self._private_dir(self.runtime)
        name = Path(unquote(urlsplit(uri).path)).name
        source = self.recorder_root / name
        if not TAKE_NAME.fullmatch(name) or source.as_uri() != uri:
            raise ValueError("NOT THE AUTHORIZED PX-7 TAKE")
        self.source, self.identity = source, identity
        try:
            self.fd = os.open(source, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
            if not self._exact():
                raise ValueError("PX-7 TAKE CHANGED")
            with os.fdopen(os.dup(self.fd), "rb") as check, wave.open(check, "rb") as wav:
                if not 0 < wav.getnframes() or wav.getnchannels() not in (1, 2):
                    raise ValueError("INVALID PX-7 WAV")
            self.alias_root = tempfile.TemporaryDirectory(prefix="exact-take-", dir=self.runtime)
            self.alias = Path(self.alias_root.name) / "take.wav"
            self.alias.symlink_to(f"/proc/{os.getpid()}/fd/{self.fd}")
            self.queue_id = self.backend.add(self.alias.as_uri())
            if not self._queue_matches() or not self._exact():
                raise ValueError("OPTICAL CUE DID NOT VERIFY")
            return self.ticket
        except BaseException:
            self.eject()
            raise

    @property
    def ticket(self):
        return (self.queue_id, self.source.as_uri(), self.identity) if self.queue_id else None

    def play(self, ticket):
        state = self.backend.observe()
        if (not self.ticket or self.ticket != ticket or not self._exact()
                or not self._queue_matches() or len(self.backend.queue()) != 1
                or state["state"] not in ("stop", "unloaded")
                and not (state["state"] == "pause" and self._is_current(state))):
            raise ValueError("OPTICAL TAKE NOT AVAILABLE")
        # Even single mode can leave a foreign next item selected at EOF.
        # Hold an exclusive Optical queue; never clear or repurpose another cue.
        if self.prior_single is None:
            mode = properties(self.backend.command("status")).get("single")
            if mode not in ("0", "1", "oneshot"):
                raise ValueError("OPTICAL SINGLE MODE NOT OBSERVED")
            self.prior_single = mode
        self.backend.command("single", "1")
        self.backend.play_id(self.queue_id)
        if not self._is_current(self.backend.observe()):
            raise ValueError("OPTICAL DID NOT START THE SEATED TAKE")

    def transport(self, ticket, action):
        state = self.backend.observe()
        if not self.ticket or self.ticket != ticket or not self._is_current(state) \
                or action not in ("pause", "stop"):
            raise ValueError("NOT THE ACTIVE OPTICAL TAKE")
        if state["state"] in ("play", "pause"):
            self.backend.transport(action)

    def expire_if_changed(self):
        if self.ticket and not self._exact():
            self.eject()
            return True
        return False

    def eject(self):
        if self.queue_id:
            state = self.backend.observe()
            if self._is_current(state) and state["state"] in ("play", "pause"):
                self.backend.transport("stop")
            if self._queue_matches():
                self.backend.remove(self.queue_id)
        if self.prior_single is not None:
            self.backend.command("single", self.prior_single)
            self.prior_single = None
        if self.alias_root:
            self.alias_root.cleanup()
        if self.fd is not None:
            os.close(self.fd)
        self.fd = self.alias = self.alias_root = self.queue_id = self.source = self.identity = None
