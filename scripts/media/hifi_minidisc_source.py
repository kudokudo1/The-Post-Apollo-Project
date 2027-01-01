#!/usr/bin/env python3
"""Issue/verify exact user-selected, audio-only PX-7 cartridge media; no writes or playback."""
from __future__ import annotations

import json
import os
from pathlib import Path
import stat
import subprocess
import sys

from dataplay_face import make_face
from local_embedded_cover import extract_attached_cover, is_attached_cover
from hifi_choose_directory import CANCEL, INVALID, UNAVAILABLE, prefer_native_wayland, show_over_deck


def fingerprint(info: os.stat_result) -> str:
    return ":".join(str(x) for x in (info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns, info.st_ctime_ns))


def verify(path: str, expected: str | None = None, *, decorate=False) -> dict:
    target = Path(path)
    suffix = target.suffix.lower()
    if (suffix not in (".aea", ".aac", ".m4a") or not target.is_absolute()
            or any(ord(c) < 32 for c in path) or len(os.fsencode(path)) > 4096
            or target.resolve(strict=True) != target):
        raise ValueError("local AEA, AAC or M4A required")
    fd = os.open(target, os.O_RDONLY | os.O_CLOEXEC | os.O_NOFOLLOW | os.O_NONBLOCK)
    try:
        info = os.fstat(fd)
        receipt = fingerprint(info)
        if not stat.S_ISREG(info.st_mode) or info.st_size < 16 or (expected and receipt != expected):
            raise ValueError("source identity changed")
        # Typed fixed demuxers; never enable external MP4 data references.
        demuxers = {
            ".aea": (["-f", "aea"], "aea", "atrac1", "minidisc-atrac1"),
            ".aac": (["-f", "aac"], "aac", "aac", "dataplay-aac"),
            ".m4a": (["-f", "mov", "-enable_drefs", "0", "-use_absolute_path", "0"],
                     "m4a", "aac", "dataplay-aac"),
        }
        demux, container, codec, kind = demuxers[suffix]
        probe = subprocess.run([
            "/usr/bin/ffprobe", "-v", "error", "-protocol_whitelist", "file",
            *demux, "-show_entries", "format=format_name:format_tags=title:stream=index,codec_name,codec_type,width,height:stream_disposition=attached_pic",
            "-of", "json", f"/proc/self/fd/{fd}",
        ], stdin=subprocess.DEVNULL, capture_output=True, pass_fds=(fd,), check=True, timeout=5)
        media = json.loads(probe.stdout)
        streams = media.get("streams", [])
        audio = [s for s in streams if s.get("codec_type") == "audio"]
        covers = [s for s in streams if kind == "dataplay-aac" and is_attached_cover(s)]
        if (container not in media.get("format", {}).get("format_name", "").split(",")
                or len(audio) != 1 or audio[0].get("codec_name") != codec
                or len(covers) > 1 or len(streams) != 1 + len(covers)):
            raise ValueError("expected exactly one supported audio stream")
        # Decode a bounded first frame privately to reject well-labeled corrupt
        # media that exposes headers but cannot be played at all.
        subprocess.run([
            "/usr/bin/ffmpeg", "-nostdin", "-v", "error", "-xerror",
            "-protocol_whitelist", "file", *demux, "-i", f"/proc/self/fd/{fd}",
            "-map", "0:a:0", "-frames:a", "1", "-f", "null", "-",
        ], stdin=subprocess.DEVNULL, capture_output=True, pass_fds=(fd,), check=True, timeout=5)
        display = {}
        if decorate and kind == "dataplay-aac":
            title = media.get("format", {}).get("tags", {}).get("title") or target.stem
            if not isinstance(title, str):
                title = target.stem
            image = extract_attached_cover(fd, demux, covers[0]) if covers else None
            display["face"] = make_face(title[:250], info.st_size, image)
        if fingerprint(os.fstat(fd)) != receipt or fingerprint(target.lstat()) != receipt:
            raise ValueError("source changed during verification")
        return {"kind": kind, "path": str(target), "uri": target.as_uri(),
                "name": target.name, "identity": receipt, "codec": codec, "format": container, **display}
    finally:
        os.close(fd)


def play_lease(path: str, expected: str) -> int:
    proof = verify(path, expected)
    fd = os.open(path, os.O_RDONLY | os.O_CLOEXEC | os.O_NOFOLLOW | os.O_NONBLOCK)
    try:
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or fingerprint(info) != proof["identity"]:
            return INVALID
        proof["leaseUri"] = f"file:///proc/{os.getpid()}/fd/{fd}"
        print(json.dumps(proof, ensure_ascii=True), flush=True)
        # The PX-7 keeps this pipe only while it owns playback. Closing the
        # player/route or killing QML closes it; there is no background daemon.
        sys.stdin.buffer.read(1)
        return 0
    finally:
        os.close(fd)


def choose():
    prefer_native_wayland()
    try:
        import gi
        gi.require_version("Gtk", "3.0")
        from gi.repository import Gtk
        if not Gtk.init_check([])[0]:
            return UNAVAILABLE, None
    except (ImportError, RuntimeError, ValueError):
        return UNAVAILABLE, None
    dialog = Gtk.FileChooserDialog(title="Choose audio for a PX-7 cartridge",
                                   action=Gtk.FileChooserAction.OPEN)
    dialog.add_buttons("_Cancel", Gtk.ResponseType.CANCEL, "_Choose", Gtk.ResponseType.OK)
    dialog.set_local_only(True)
    audio = Gtk.FileFilter()
    audio.set_name("MiniDisc ATRAC1 (.aea)")
    audio.add_pattern("*.[aA][eE][aA]")
    dialog.add_filter(audio)
    dataplay = Gtk.FileFilter()
    dataplay.set_name("DataPlay AAC audio (.aac or .m4a)")
    dataplay.add_pattern("*.[aA][aA][cC]")
    dataplay.add_pattern("*.[mM]4[aA]")
    dialog.add_filter(dataplay)
    show_over_deck(dialog)
    try:
        if dialog.run() != Gtk.ResponseType.OK:
            return CANCEL, None
        return 0, verify(dialog.get_filename(), decorate=True)
    finally:
        dialog.destroy()


def main(args) -> int:
    try:
        if args == ["--choose"]:
            status, receipt = choose()
        elif len(args)==2 and args[0]=="--inspect-uri":
            from credenza_picker_uri import local_path
            status,receipt=0,verify(local_path(args[1]),decorate=True)
        elif len(args) == 3 and args[0] == "--play-lease" and args[2]:
            return play_lease(args[1], args[2])
        elif len(args) == 3 and args[0] == "--verify" and args[2]:
            status, receipt = 0, verify(args[1], args[2])
        else:
            return INVALID
        if status == 0:
            print(json.dumps(receipt, ensure_ascii=True))
        return status
    except (OSError, ValueError, TypeError, KeyError, RuntimeError, subprocess.SubprocessError):
        return INVALID


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
