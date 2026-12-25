"""Single recorder-owned cue for the private Optical MPD socket.

This component is not a general source catalog. The authorized recorder
directory and private owner runtime are supplied by the owning service.
"""
from __future__ import annotations

from contextlib import ExitStack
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
from shelf_media_source import clean, fingerprint, inspect_audio, open_absolute
from optical_cue_position import seek_owned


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
        self.media_kind = "take"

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
            if self.media_kind == "shelf-audio":
                with ExitStack() as stack:
                    current = os.fstat(open_absolute(stack, self.source))
                    return (stat.S_ISREG(opened.st_mode) and stat.S_ISREG(current.st_mode)
                            and fingerprint(opened) == fingerprint(current) == self.identity)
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
            return self._cue("wav")
        except BaseException:
            self.eject()
            raise

    def _cue(self, extension):
        self.alias_root = tempfile.TemporaryDirectory(prefix="exact-disc-", dir=self.runtime)
        self.alias = Path(self.alias_root.name) / ("disc." + extension)
        self.alias.symlink_to(f"/proc/{os.getpid()}/fd/{self.fd}")
        self.queue_id = self.backend.add(self.alias.as_uri())
        if not self._queue_matches() or not self._exact():
            raise ValueError("OPTICAL CUE DID NOT VERIFY")
        return self.ticket

    def seat_shelf_mp3(self, path, folder, identity):
        if clean(path).suffix.lower() != ".mp3":
            raise ValueError("SHELF MP3 REQUIRED")
        return self.seat_shelf_audio(path, folder, identity)

    def seat_shelf_audio(self, path, folder, identity):
        if not self.can_seat() or self.backend.queue():
            raise ValueError("OPTICAL BUSY")
        self._private_dir(self.runtime)
        # Revalidate the exact user-selected file with the fixed local decoder.
        # This opens one file, not an MPD music directory or a network URL.
        verified = inspect_audio(path, folder, identity)
        self.source, self.identity, self.media_kind = clean(path), identity, "shelf-audio"
        try:
            with ExitStack() as stack:
                self.fd = os.dup(open_absolute(stack, self.source))
            if not self._exact():
                raise ValueError("SHELF AUDIO CHANGED")
            return self._cue(verified["format"])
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
        if not self.ticket or self.ticket != ticket or not self._exact() \
                or not self._is_current(state) or not self._queue_matches() \
                or action not in ("pause", "stop", "rewind5", "forward5"):
            raise ValueError("NOT THE ACTIVE OPTICAL TAKE")
        if action in ("rewind5", "forward5"):
            # Relative jog applies only to the exclusive, exactly seated
            # private disc; no arbitrary offset or general-player command.
            if state["state"] not in ("play", "pause") or len(self.backend.queue()) != 1:
                raise ValueError("OPTICAL TAKE IS NOT SEEKABLE")
            self.backend.transport("seek_relative", -5 if action == "rewind5" else 5)
        elif state["state"] in ("play", "pause"):
            self.backend.transport(action)

    def seek_cue(self,ticket,position_ms):
        if not self.ticket or self.ticket!=ticket or not self._exact() or len(self.backend.queue())!=1:
            raise ValueError("NOT THE ACTIVE OPTICAL TAKE")
        return seek_owned(self.backend,self.queue_id,position_ms,
            lambda state:self._exact() and self._queue_matches() and self._is_current(state))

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
        self.media_kind = "take"
