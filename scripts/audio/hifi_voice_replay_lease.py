#!/usr/bin/env python3
"""Hold one exact previously verified private PX-7 recording for the Qt decoder."""

import json
import os
import re
import stat
import subprocess
import sys
from pathlib import Path

from hifi_record_take import is_private_take, private_folder, take_identity
from hifi_cd_wav_profile import CD_WAV_MODES, valid_name, verify_pcm


def lease(directory: str, path: str, identity: str, codec: str = "opus") -> int:
    profile = {"opus": ("ogg", {".opus", ".ogg"}, "voice-o-graph-opus"),
               "vorbis": ("ogg", {".ogg"}, "px7-ogg-vorbis"),
               "flac": ("flac", {".flac"}, "px7-flac-recorded"),
               "mp3": ("mp3", {".mp3"}, "px7-mp3-recorded")}.get(codec)
    cd_mode = codec if codec in CD_WAV_MODES else None
    if cd_mode:
        profile = ("wav", {".wav"}, CD_WAV_MODES[cd_mode][1])
        codec = "pcm_s16le"
    if not profile:
        return 1
    container, extensions, receipt_kind = profile
    folder = private_folder(Path(directory), create=False)
    target = Path(path)
    if (not target.is_absolute() or target.parent != folder
            or target.suffix not in extensions or (cd_mode and not valid_name(target, cd_mode)) or any(ord(c) < 32 for c in path)
            or not re.fullmatch(r"[0-9]+(?::[0-9]+){4}", identity)):
        return 1
    nofollow = os.O_RDONLY | os.O_CLOEXEC | os.O_NOFOLLOW
    parent = os.open(folder, nofollow | os.O_DIRECTORY)
    try:
        info = os.fstat(parent)
        if info.st_uid != os.getuid() or info.st_mode & 0o077:
            return 1
        fd = os.open(target.name, nofollow | os.O_NONBLOCK, dir_fd=parent)
        try:
            info = os.fstat(fd)
            if not stat.S_ISREG(info.st_mode) or not is_private_take(info) or take_identity(info) != identity:
                return 1
            if cd_mode:
                with os.fdopen(os.dup(fd), "rb") as raw:
                    verified = verify_pcm(raw)
                os.lseek(fd, 0, os.SEEK_SET)
                if not verified:
                    return 1
            else:
                check = subprocess.run([
                    "/usr/bin/ffprobe", "-v", "error", "-protocol_whitelist", "file", "-f", container,
                    "-show_entries", "stream=codec_name,codec_type", "-of", "json", f"/proc/self/fd/{fd}",
                ], pass_fds=(fd,), capture_output=True, timeout=5, check=True)
                streams = json.loads(check.stdout).get("streams")
                if streams != [{"codec_name": codec, "codec_type": "audio"}]:
                    return 1
            if take_identity(os.fstat(fd)) != identity:
                return 1
            print(json.dumps({"kind": receipt_kind, "codec": codec, "format": container,
                              "identity": identity, "leaseUri": f"file:///proc/{os.getpid()}/fd/{fd}"}), flush=True)
            # QML owns this pipe only while the existing recorder uses the lease.
            sys.stdin.buffer.read(1)
            return 0
        finally:
            os.close(fd)
    finally:
        os.close(parent)


if __name__ == "__main__":
    try:
        sys.exit(lease(*sys.argv[1:]) if len(sys.argv) in (4,5) else 1)
    except (OSError, ValueError, TypeError, subprocess.SubprocessError):
        sys.exit(1)
