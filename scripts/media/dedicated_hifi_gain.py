"""Opt-in, controller-owned Hi-Fi MPD gain. Not wired into the shared daemon.

This adapter never starts MPD, assigns the default route, or opens a network
endpoint. The future owner must launch the exact dedicated config and retain
the foreground Popen handle. No public request may supply that handle.
"""
from __future__ import annotations

import os
from pathlib import Path
import re
import socket
import stat
import struct
import subprocess

MPD = Path("/usr/bin/mpd")
OUTPUT_NAME = "post-apollo-hifi-owned"
OPTICAL_OUTPUT_NAME = "post-apollo-hifi-optical-owned"
WEATHER_OUTPUT_NAME = "post-apollo-weather-radio-owned"
DECK_RADIO_OUTPUT_NAME = "post-apollo-hifi-radio-owned"
CONFIG_NAME = "hifi-mpd.conf"
SOCKET_NAME = "hifi-mpd.sock"


class HifiGainError(ValueError):
    """No authenticated dedicated gain control is currently available."""


def _runtime(path: Path) -> Path:
    original = Path(path)
    path = original.resolve(strict=True)
    st = path.stat()
    if (not original.is_absolute() or original != path or not stat.S_ISDIR(st.st_mode)
            or st.st_uid != os.getuid() or stat.S_IMODE(st.st_mode) != 0o700
            or not re.fullmatch(r"/[A-Za-z0-9_./-]+", str(path))):
        raise HifiGainError("Hi-Fi requires its own private runtime directory")
    return path


def dedicated_config(runtime: Path, *, target: str, music: Path | None = None,
                     output_name: str = OUTPUT_NAME) -> str:
    """Construct a one-output config, but do not write it or launch anything."""
    root = _runtime(runtime)
    if output_name not in (OUTPUT_NAME, WEATHER_OUTPUT_NAME, DECK_RADIO_OUTPUT_NAME, OPTICAL_OUTPUT_NAME):
        raise HifiGainError("Unrecognized independent output identity")
    if not isinstance(target, str) or not re.fullmatch(r"[A-Za-z0-9_.-]{1,128}", target):
        raise HifiGainError("Hi-Fi output target is not an explicit node name")
    directory = root / "music" if music is None else Path(music)
    if (not directory.is_absolute() or (music is not None and
            (directory.resolve(strict=True) != directory or not directory.is_dir()))
            or any(ch in str(directory) for ch in ('"', '\\', '\n', '\r'))):
        raise HifiGainError("Hi-Fi needs a canonical local music directory")
    return f"""music_directory "{directory}"
follow_inside_symlinks "no"
follow_outside_symlinks "no"
playlist_directory "{root}/playlists"
db_file "{root}/tag_cache"
log_file "{root}/mpd.log"
bind_to_address "{root}/{SOCKET_NAME}"
audio_output {{
    type "pipewire"
    name "{output_name}"
    target "{target}"
    mixer_type "software"
}}
"""


class DedicatedHifiGain:
    """MPD software gain, independent of the shared/default MPD and system sink."""

    def __init__(self, runtime: Path, process: subprocess.Popen, *, target: str,
                 music: Path | None = None, output_name: str = OUTPUT_NAME):
        self.runtime = _runtime(runtime)
        self.process = process
        self.expected_config = dedicated_config(
            self.runtime, target=target, music=music, output_name=output_name).encode()
        self.config = self.runtime / CONFIG_NAME
        self.sock = self.runtime / SOCKET_NAME

    def _attest(self) -> None:
        if (self.process.poll() is not None
                or self.process.args != [str(MPD), "--no-daemon", str(self.config)]
                or not os.path.samefile(f"/proc/{self.process.pid}/exe", MPD)):
            raise HifiGainError("Dedicated Hi-Fi process is not running")
        st = self.config.lstat()
        if (not stat.S_ISREG(st.st_mode) or st.st_uid != os.getuid()
                or st.st_mode & 0o077 or st.st_size != len(self.expected_config)
                or self.config.read_bytes() != self.expected_config):
            raise HifiGainError("Dedicated Hi-Fi config does not match the owner")
        st = self.sock.lstat()
        if not stat.S_ISSOCK(st.st_mode) or st.st_uid != os.getuid():
            raise HifiGainError("Dedicated Hi-Fi socket is not local and owned")

    @staticmethod
    def _reply(conn, stream, command):
        conn.sendall(command)
        lines = []
        for _ in range(128):
            raw = stream.readline(4097)
            if not raw or len(raw) > 4096 or not raw.endswith(b"\n"):
                break
            line = raw.rstrip(b"\r\n")
            if line == b"OK":
                return lines
            if line.startswith(b"ACK "):
                break
            lines.append(line)
        raise HifiGainError("Dedicated Hi-Fi volume response unavailable")

    @staticmethod
    def _volume(lines):
        observed = [line[8:] for line in lines if line.startswith(b"volume: ")]
        if len(observed) != 1 or not re.fullmatch(rb"[0-9]{1,3}", observed[0]):
            raise HifiGainError("Dedicated Hi-Fi software volume unavailable")
        value = int(observed[0])
        if not 0 <= value <= 100:
            raise HifiGainError("Dedicated Hi-Fi software volume out of range")
        return value

    def connect_owned(self) -> socket.socket:
        """Return a connected socket only after validating its kernel peer."""
        conn = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        try:
            self._attest()
            conn.settimeout(1.0)
            conn.connect(str(self.sock))
            raw = conn.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, struct.calcsize("3i"))
            pid, uid, _ = struct.unpack("3i", raw)
            if pid != self.process.pid or uid != os.getuid():
                raise HifiGainError("Dedicated socket peer does not match its owned process")
            return conn
        except BaseException:
            conn.close()
            raise

    def _observe(self, percent=None):
        try:
            with self.connect_owned() as conn, conn.makefile("rb") as stream:
                if not re.fullmatch(rb"OK MPD [0-9.]+\n", stream.readline(128)):
                    raise HifiGainError("Dedicated socket did not identify as MPD")
                previous = self._volume(self._reply(conn, stream, b"status\n"))
                if percent is None or percent == previous:
                    return previous
                self._reply(conn, stream, f"setvol {percent}\n".encode("ascii"))
                return self._volume(self._reply(conn, stream, b"status\n"))
        except OSError as exc:
            raise HifiGainError("Dedicated Hi-Fi gain endpoint unavailable") from exc

    def read(self) -> int:
        return self._observe()

    def set_percent(self, percent: int) -> int:
        if type(percent) is not int or not 0 <= percent <= 100:
            raise HifiGainError("Hi-Fi volume must be an integer from 0 to 100")
        return self._observe(percent)
