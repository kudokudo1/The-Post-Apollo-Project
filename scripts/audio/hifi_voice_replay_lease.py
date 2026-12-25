#!/usr/bin/env python3
"""Hold one exact previously verified private PX-7 recording for the Qt decoder."""

import json
import os
import re
import stat
import subprocess
import sys
from pathlib import Path

from hifi_record_take import EXTRA_TYPED_OUTPUTS, is_private_take, private_folder, take_identity
from hifi_cd_wav_profile import CD_WAV_MODES, valid_name, verify_pcm


def lease(directory: str, path: str, identity: str, codec: str = "opus") -> int:
    profile = {"opus": ("ogg", {".opus", ".ogg"}, "voice-o-graph-opus"),
               "vorbis": ("ogg", {".ogg"}, "px7-ogg-vorbis"),
               "flac": ("flac", {".flac"}, "px7-flac-recorded"),
               "mp3": ("mp3", {".mp3"}, "px7-mp3-recorded")}.get(codec)
    extra = EXTRA_TYPED_OUTPUTS.get(codec)
    if extra:
        codec, extra_container, extension, demuxer, kind = extra
        profile = (extra_container, {"." + extension.split(".")[-1]}, kind)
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
            or target.suffix not in extensions or (cd_mode and not valid_name(target, cd_mode))
            or (extra and not re.fullmatch(r"Hi-Fi Take [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{6} [0-9a-f]{8}"+re.escape("."+extension),target.name))
            or any(ord(c) < 32 for c in path)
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
                input_format = demuxer if extra else container
                flags = ["-enable_drefs", "0", "-use_absolute_path", "0"] if input_format == "mov" else []
                entries = "stream=codec_name,codec_type,sample_rate,channels,bits_per_sample,bits_per_raw_sample,bit_rate:format=format_name" if extra else "stream=codec_name,codec_type"
                check = subprocess.run([
                    "/usr/bin/ffprobe", "-v", "error", "-protocol_whitelist", "file", "-f", input_format, *flags,
                    "-show_entries", entries, "-of", "json", f"/proc/self/fd/{fd}",
                ], pass_fds=(fd,), capture_output=True, timeout=5, check=True)
                media = json.loads(check.stdout)
                streams = media.get("streams")
                if extra:
                    if not isinstance(streams, list) or len(streams) != 1:
                        return 1
                    audio=streams[0]
                    if (container not in media.get("format",{}).get("format_name","").split(",")
                            or (audio.get("codec_name"),audio.get("codec_type"),audio.get("sample_rate"),audio.get("channels"))
                            != (codec,"audio","48000",2)
                            or (codec=="pcm_s16be" and audio.get("bits_per_sample")!=16)
                            or (codec=="alac" and audio.get("bits_per_raw_sample")!="16")
                            or (codec=="wmav2" and audio.get("bit_rate")!="192000")):
                        return 1
                elif streams != [{"codec_name": codec, "codec_type": "audio"}]:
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
