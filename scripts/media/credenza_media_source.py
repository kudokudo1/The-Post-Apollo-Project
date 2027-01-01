#!/usr/bin/env python3
"""Verify one explicitly selected Credenza audio disc or folder cassette, read-only."""
from contextlib import ExitStack
from decimal import Decimal, InvalidOperation
import json
import os
from pathlib import Path

from local_embedded_cover import cover_from_fd
import stat
import subprocess
import sys

FLAGS = os.O_RDONLY | os.O_CLOEXEC | os.O_NOFOLLOW


def clean(path):
    raw = str(path)
    target = Path(path)
    if not target.is_absolute() or target == Path("/") or raw != target.as_posix() or ".." in target.parts:
        raise ValueError("invalid path")
    if len(os.fsencode(raw)) > 4096 or any(ord(c) < 32 for c in raw):
        raise ValueError("invalid path")
    return target


def open_absolute(stack, path, directory=False):
    parent = os.open("/", FLAGS | os.O_DIRECTORY)
    stack.callback(os.close, parent)
    for index, part in enumerate(path.parts[1:], start=1):
        flags = FLAGS | (os.O_DIRECTORY if index < len(path.parts) - 1 or directory else os.O_NONBLOCK)
        parent = os.open(part, flags, dir_fd=parent)
        stack.callback(os.close, parent)
    return parent


def fingerprint(info):
    return ":".join(str(x) for x in (info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns, info.st_ctime_ns))


# Match the existing Optical local-audio family; no new codec or network route.
AUDIO_FORMATS = {".mp3": ("mp3", "mp3"), ".flac": ("flac", "flac"),
                 ".wav": ("wav", "wav"), ".ogg": ("ogg", "ogg"), ".oga": ("ogg", "ogg")}


def inspect_audio(path, folder, expected):
    target, origin = clean(path), clean(folder)
    profile = AUDIO_FORMATS.get(target.suffix.lower())
    if target.parent != origin or not profile:
        raise ValueError("Audio must be the selected direct child")
    demux, format_name = profile
    with ExitStack() as stack:
        fd = open_absolute(stack, target)
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_size < 16 or info.st_mode & 0o111:
            raise ValueError("not ordinary local audio")
        exact = fingerprint(info)
        if isinstance(expected, str):
            if exact != expected:
                raise ValueError("Credenza audio changed")
        elif expected != (info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns):
            raise ValueError("Credenza selection changed")
        # Decode one frame through a fixed local audio demuxer, never playback.
        decoded = subprocess.run(["/usr/bin/ffmpeg", "-nostdin", "-v", "error", "-xerror",
                        "-protocol_whitelist", "file", "-f", demux, "-i", f"/proc/self/fd/{fd}",
                        "-map", "0:a:0", "-frames:a", "1", "-t", "0.1", "-ac", "2", "-ar", "48000", "-f", "s16le", "-"],
                       stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                       pass_fds=(fd,), check=True, timeout=5)
        if not 4 <= len(decoded.stdout) <= 19200:
            raise ValueError("Credenza audio did not decode an actual frame")
        # Preserve the separately defined Opus/cartridge routes: Ogg here is
        # Vorbis, FLAC is FLAC, and WAV is PCM. Do not make an extension proof.
        if format_name != "mp3":
            probe = subprocess.run(["/usr/bin/ffprobe", "-v", "error", "-protocol_whitelist", "file",
                                    "-f", demux, "-select_streams", "a:0", "-show_entries", "stream=codec_name",
                                    "-of", "json", f"/proc/self/fd/{fd}"],
                                   stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                                   pass_fds=(fd,), check=True, timeout=5)
            streams = json.loads(probe.stdout).get("streams", [])
            codec = streams[0].get("codec_name", "") if len(streams) == 1 else ""
            if not (codec == "flac" if format_name == "flac" else codec == "vorbis" if format_name == "ogg" else codec.startswith("pcm_")):
                raise ValueError("Unsupported Credenza audio codec")
        cover = cover_from_fd(fd, ["-f",demux]) if not isinstance(expected,str) else None
        check = open_absolute(stack, target)
        if fingerprint(os.fstat(fd)) != exact or fingerprint(os.fstat(check)) != exact:
            raise ValueError("Credenza audio changed")
        return {"path":str(target), "uri":target.as_uri(), "folder":str(origin), "name":target.name, "identity":exact, "bytes":info.st_size, "coverPng":cover or "", "format":format_name}


def inspect_mp3(path, folder, expected):
    # Retain the old operation as strictly MP3; new callers opt into audio.
    if clean(path).suffix.lower() != ".mp3":
        raise ValueError("MP3 must be the selected direct child")
    return inspect_audio(path, folder, expected)


def inspect_tape(path, expected=None, parent=None, *, desktop_proof=False):
    target = clean(path)
    if target == Path.home() or (parent is not None and target.parent != clean(parent)):
        raise ValueError("cassette must point to the directly selected folder")
    with ExitStack() as stack:
        fd = open_absolute(stack, target, directory=True)
        info = os.fstat(fd)
        if not stat.S_ISDIR(info.st_mode) or not os.access(f"/proc/self/fd/{fd}", os.R_OK | os.X_OK):
            raise ValueError("backing folder unavailable")
        identity=f"{info.st_dev}:{info.st_ino}"
        current=os.fstat(open_absolute(stack,target,directory=True))
        if (expected is not None and expected != identity) or (current.st_dev,current.st_ino)!=(info.st_dev,info.st_ino):
            raise ValueError("selected cassette folder changed")
        result = {"folder":str(target), "identity":identity}
        if desktop_proof:
            if current.st_ctime_ns != info.st_ctime_ns:
                raise ValueError("selected cassette folder changed during issuance")
            result["desktopIdentity"] = f"{identity}:{info.st_ctime_ns}"
        return result


if __name__ == "__main__":
    try:
        if len(sys.argv) == 8 and sys.argv[1] == "cd":
            _,_,path,folder,dev,ino,size,modified = sys.argv
            epoch_ns = Decimal(modified) * 1_000_000_000
            if epoch_ns != int(epoch_ns):
                raise ValueError("invalid timestamp")
            result = inspect_audio(path,folder,(int(dev),int(ino),int(size),int(epoch_ns)))
        elif len(sys.argv) == 5 and sys.argv[1] == "cd-recheck":
            result = inspect_audio(*sys.argv[2:])
        elif len(sys.argv) == 6 and sys.argv[1] == "tape-selected":
            result = inspect_tape(sys.argv[2],sys.argv[4]+":"+sys.argv[5],sys.argv[3],desktop_proof=True)
        elif len(sys.argv) == 4 and sys.argv[1] == "tape-exact":
            result = {"version":1, **inspect_tape(sys.argv[2],sys.argv[3])}
        elif len(sys.argv) == 3 and sys.argv[1] == "tape":
            result = inspect_tape(sys.argv[2])
        else:
            raise ValueError("invalid request")
        print(json.dumps(result,ensure_ascii=True))
    except (OSError, ValueError, InvalidOperation, OverflowError, subprocess.SubprocessError):
        raise SystemExit(65)
