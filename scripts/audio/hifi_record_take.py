#!/usr/bin/env python3
"""Capture one explicit source; publish a verified private WAV or typed PX-7 recording."""
from __future__ import annotations

import argparse
import ctypes
from datetime import datetime
import json
from heapq import nlargest
import re
import os
from pathlib import Path
import selectors
import select
import signal
import stat
import struct
import subprocess
import sys
import tempfile
import time
from urllib.parse import unquote, urlsplit
from uuid import uuid4
import wave
from hifi_cd_wav_profile import CD_WAV_MODES, verify_pcm

from audio_io_owner import resolve_output, record_link
from patch_channel_mode import apply_mode

RATE = 48000
CHANNELS = 2
FRAME_BYTES = 4
MAX_SECONDS = 30 * 60
# Optional installed capability; never search PATH or fall back to another codec.
OPUS_ENCODER = "/usr/bin/ffmpeg"
ATRAC_ENCODER = "/usr/bin/atracdenc"
ATRAC_LOCAL_ENCODER = "/usr/local/bin/atracdenc"
RESAMPLER = "/usr/bin/ffmpeg"
MEDIA_PROBE = "/usr/bin/ffprobe"


METER_WINDOW_MS = 85
WAVEFORM_BINS = 32
WAVEFORM_BYTES = RATE * METER_WINDOW_MS // 1000 * FRAME_BYTES


def signed_envelope(pcm):
    """One min/max per contiguous chunk of actual stereo sample frames."""
    frames = len(pcm) // FRAME_BYTES
    bins = min(WAVEFORM_BINS, frames)
    result = []
    for i in range(bins):
        left = i * frames // bins * FRAME_BYTES
        right = (i + 1) * frames // bins * FRAME_BYTES
        window = [sample for pair in struct.iter_unpack("<hh", pcm[left:right]) for sample in pair]
        result.append([min(window), max(window)])
    return result


def replay_sample_request(line):
    if re.fullmatch(r"[0-9]{1,7}", line):
        return int(line), None, None
    match = re.fullmatch(r"W ([0-9]{1,9}) ([0-9]{1,7}) ([0-9]{1,20}(?::[0-9]{1,20}){4})", line)
    if not match:
        return None
    epoch, position, identity = match.groups()
    return int(position), int(epoch), identity


def stereo_peaks(pcm):
    """Independent normalized peaks of complete interleaved s16 frames."""
    left = right = 0
    for l, r in struct.iter_unpack("=hh", pcm):
        left = max(left, abs(l))
        right = max(right, abs(r))
    return left / 32768, right / 32768


def meter_saved_take(directory, uri):
    folder = private_folder(directory, create=False)
    name = Path(unquote(urlsplit(uri).path)).name
    if not TAKE_NAME.fullmatch(name) or (folder / name).as_uri() != uri:
        raise ValueError("NOT A PX-7 TAKE")
    with os.fdopen(os.open(folder / name, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK), "rb") as raw:
        info = os.fstat(raw.fileno())
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o077:
            raise ValueError("NOT A PRIVATE PX-7 TAKE")
        with wave.open(raw, "rb") as take:
            if (take.getnchannels(), take.getsampwidth(), take.getframerate()) != (CHANNELS, 2, RATE):
                raise ValueError("UNSUPPORTED PX-7 TAKE")
            def exact_wave(identity):
                if not identity:
                    return False
                try:
                    mounted = (folder / name).lstat()
                    opened = os.fstat(raw.fileno())
                    return all(is_private_take(node) and take_identity(node) == identity
                               for node in (mounted, opened))
                except OSError:
                    return False

            while line := sys.stdin.readline(140):
                request = replay_sample_request(line.strip())
                if request is None:
                    return 2
                position, epoch, identity = request
                exact_before = exact_wave(identity)
                start = min(take.getnframes(), position * RATE // 1000)
                take.setpos(start)
                pcm = take.readframes(RATE * METER_WINDOW_MS // 1000)
                left, right = stereo_peaks(pcm)
                extra = {"waveEpoch": epoch, "waveform": signed_envelope(pcm)} \
                    if exact_before and exact_wave(identity) else {}
                emit(state="level", position=position, left=left, right=right, **extra)
    return 0


def emit(**payload):
    print(json.dumps(payload, ensure_ascii=False), flush=True)


def nodes():
    return json.loads(subprocess.check_output(["/usr/bin/pw-dump"], timeout=1.2, stderr=subprocess.DEVNULL))


def props(row):
    return row.get("info", {}).get("props", {})


def is_node(row):
    return row.get("type") == "PipeWire:Interface:Node"


def exact_playback(graph, serial):
    matched = [r for r in graph if is_node(r) and str(props(r).get("object.serial", "")) == serial]
    if len(matched) != 1 or props(matched[0]).get("media.class") != "Stream/Output/Audio":
        raise ValueError("SELECTED PLAYBACK STREAM UNAVAILABLE")
    return matched[0]["id"]


def microphone_node(row):
    p = props(row)
    return (is_node(row) and p.get("media.class") == "Audio/Source"
            and p.get("device.class") != "monitor"
            and str(p.get("stream.monitor", "")).lower() != "true"
            and not str(p.get("node.name", "")).endswith(".monitor"))


def default_microphone():
    description = subprocess.check_output(
        ["/usr/bin/wpctl", "inspect", "@DEFAULT_AUDIO_SOURCE@"],
        timeout=1.2, stderr=subprocess.DEVNULL, text=True)
    match = re.match(r"\s*id ([0-9]+),", description)
    if not match:
        raise ValueError("NO VERIFIED DEFAULT MICROPHONE")
    target = int(match.group(1))
    matches = [row for row in nodes() if row.get("id") == target and microphone_node(row)]
    if len(matches) != 1:
        raise ValueError("DEFAULT INPUT IS NOT A MICROPHONE")
    serial = str(props(matches[0]).get("object.serial", ""))
    if not serial.isascii() or not serial.isdecimal() or not 0 < int(serial) < 1 << 64:
        raise ValueError("NO VERIFIED DEFAULT MICROPHONE")
    return serial, target


def exact_microphone(graph, serial):
    matches = [row for row in graph if microphone_node(row)
               and str(props(row).get("object.serial", "")) == serial]
    if len(matches) != 1:
        raise ValueError("SELECTED MICROPHONE UNAVAILABLE")
    return matches[0]["id"]


def linked(graph, serial, target, capture_name, *, memo=False):
    exact = exact_microphone if memo else exact_playback
    if exact(graph, serial) != target:
        raise ValueError("RECORDING SOURCE CHANGED")
    clients = [r for r in graph if is_node(r) and props(r).get("node.name") == capture_name]
    if not clients:
        return False
    if len(clients) != 1:
        raise ValueError("CAPTURE NODE AMBIGUOUS")
    capture = clients[0]["id"]
    links = [row["info"] for row in graph if row.get("type") == "PipeWire:Interface:Link"
             and row.get("info", {}).get("input-node-id") == capture]
    if any(row.get("output-node-id") != target for row in links):
        raise ValueError("CAPTURE LINK IS NOT THE CHOSEN STREAM")
    return bool(links)


def private_folder(path, *, create=True):
    if not path.is_absolute() or path.resolve() != path:
        raise ValueError("RECORDING LOCATION IS NOT A LOCAL DIRECTORY")
    if create:
        path.mkdir(mode=0o700, parents=True, exist_ok=True)
    info = path.lstat()
    if not stat.S_ISDIR(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o077:
        raise ValueError("RECORDING FOLDER MUST BE PRIVATE")
    return path


def take_name(memo=False, extension="wav"):
    prefix = "PX-7 Memo " if memo else "Hi-Fi Take "
    return prefix + datetime.now().strftime("%Y-%m-%d %H%M%S ") + uuid4().hex[:8] + "." + extension


TAKE_NAME = re.compile(r"(?:Hi-Fi Take|PX-7 Memo) [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{6} [0-9a-f]{8}[.]wav")
MAX_LISTED_TAKES = 500


def take_identity(info):
    return ":".join(str(value) for value in (
        info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns, info.st_ctime_ns
    ))


def is_private_take(info):
    return (stat.S_ISREG(info.st_mode) and info.st_uid == os.getuid()
            and not info.st_mode & 0o077 and info.st_size > 44)


def trash_saved_take(directory, uri, identity):
    folder = private_folder(directory, create=False)
    name = Path(unquote(urlsplit(uri).path)).name
    candidate = folder / name
    if not TAKE_NAME.fullmatch(name) or candidate.as_uri() != uri:
        raise ValueError("NOT A PX-7 TAKE")
    info = candidate.lstat()
    if not is_private_take(info) or take_identity(info) != identity:
        raise ValueError("TAKE CHANGED // SELECT IT AGAIN")
    # Desktop Trash only. Never fall back to unlink or force.
    subprocess.run(["/usr/bin/gio", "trash", "--", str(candidate)], check=True,
                   stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                   stderr=subprocess.DEVNULL, timeout=4)
    emit(state="trashed", take=uri)


def recent_takes(path):
    try:
        folder = private_folder(path, create=False)
    except FileNotFoundError:
        return [], {}

    def saved_files():
        with os.scandir(folder) as entries:
            for item in entries:
                if not TAKE_NAME.fullmatch(item.name):
                    continue
                try:
                    info = item.stat(follow_symlinks=False)
                except FileNotFoundError:
                    continue
                if is_private_take(info):
                    yield info.st_mtime_ns, item.name, take_identity(info)

    newest = [((folder / name).as_uri(), identity)
              for _, name, identity in reversed(nlargest(MAX_LISTED_TAKES, saved_files()))]
    return [uri for uri, _ in newest], dict(newest)


def end_child(child):
    if child is not None and child.poll() is None:
        child.terminate()
        try:
            child.wait(timeout=.4)
        except subprocess.TimeoutExpired:
            child.kill()
            child.wait()


def ogg_encoder_available(encoder, muxer):
    if not all(os.path.isfile(tool) and os.access(tool, os.X_OK)
               for tool in (OPUS_ENCODER, MEDIA_PROBE)):
        return False
    try:
        def advertised(option, pattern):
            raw = subprocess.check_output([OPUS_ENCODER, "-hide_banner", option],
                stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3, text=True)
            return any(re.match(pattern, line) for line in raw.splitlines())
        return (advertised("-encoders", rf"\s*A[.A-Z]{{5}}\s+{encoder}(?:\s|$)")
                and advertised("-muxers", rf"\s*E\s+{muxer}(?:\s|$)"))
    except (OSError, subprocess.SubprocessError):
        return False


def opus_available():
    return ogg_encoder_available("libopus", "opus")


def vorbis_available():
    return ogg_encoder_available("libvorbis", "ogg")


# Fixed typed FFmpeg outputs, including uncompressed PCM AIFF.
# They encode the captured PCM only, never another source or higher fidelity.
# The extra profiles below are backend capability candidates; no blank stock
# or UI authority is established by encoder availability.
COMPRESSED_PROFILES = {
    "flac": ("flac", "flac", ["-compression_level", "5"]),
    "mp3": ("libmp3lame", "mp3", ["-b:a", "320k"]),
    "aac": ("aac", "ipod", ["-profile:a", "aac_low", "-b:a", "256k"]),
    "aiff": ("pcm_s16be", "aiff", []),
    "alac": ("alac", "ipod", ["-sample_fmt", "s16p"]),
    "wma2": ("wmav2", "asf", ["-b:a", "192k"]),
}


# Logical mode is distinct from the exact encoded stream and container.
# A descriptive ALAC suffix separates its private output from AAC/M4A.
# Receipt kinds refer to file evidence only, not allocated physical stock.
EXTRA_TYPED_OUTPUTS = {
    "aiff": ("pcm_s16be", "aiff", "aiff", "aiff", "px7-aiff-recorded"),
    "alac": ("alac", "m4a", "alac.m4a", "mov", "px7-alac-recorded"),
    "wma2": ("wmav2", "asf", "wma", "asf", "px7-wma2-recorded"),
}


def compressed_output(mode):
    extra = EXTRA_TYPED_OUTPUTS.get(mode)
    if extra:
        return extra[:3]
    return mode, "m4a" if mode == "aac" else mode, "m4a" if mode == "aac" else mode


def compressed_available(codec):
    profile = COMPRESSED_PROFILES.get(codec)
    return bool(profile and ogg_encoder_available(profile[0], profile[1]))


def run_conversion(argv, guard_parent, cancelled, seconds, label="OPUS"):
    with subprocess.Popen(argv, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                          stderr=subprocess.DEVNULL, preexec_fn=guard_parent) as child:
        try:
            deadline = time.monotonic() + seconds
            while child.poll() is None:
                if cancelled():
                    return False
                if time.monotonic() >= deadline:
                    raise ValueError(f"{label} ENCODER TIMED OUT")
                time.sleep(.025)
            if cancelled():
                return False
            if child.returncode:
                raise ValueError(f"{label} ENCODING FAILED")
            return True
        finally:
            end_child(child)


def encode_opus(source, output, guard_parent, cancelled, frames):
    # FFmpeg reads the already captured private stereo PCM, not the system graph.
    if not run_conversion(
        [OPUS_ENCODER, "-nostdin", "-v", "error", "-f", "wav", "-i", source,
         "-map", "0:a:0", "-ar", "48000", "-ac", "2", "-c:a", "libopus",
         "-b:a", "128k", "-f", "opus", "-y", output], guard_parent, cancelled, 120
    ):
        return False
    if not is_private_take(Path(output).lstat()):
        raise ValueError("OPUS OUTPUT IS NOT A PRIVATE TAKE")
    try:
        media = json.loads(subprocess.check_output(
            [MEDIA_PROBE, "-v", "error", "-show_entries",
             "stream=codec_name,sample_rate,channels:format=format_name,duration",
             "-of", "json", output], stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            timeout=4, preexec_fn=guard_parent))
        kind = media["format"]
        [audio] = media["streams"]
        if (kind["format_name"], audio["codec_name"], audio["sample_rate"], audio["channels"]) != (
                "ogg", "opus", "48000", 2
        ) or not abs(float(kind["duration"]) - frames / RATE) < .15:
            raise ValueError
    except (KeyError, TypeError, ValueError, subprocess.SubprocessError):
        raise ValueError("OPUS OUTPUT DID NOT VERIFY") from None
    return not cancelled()


def encode_vorbis(source, output, guard_parent, cancelled, frames):
    # Preserve the captured 48kHz stereo PCM rate/channel count. Vorbis q5
    # is a lossy encoding profile, not a claim of recovered fidelity.
    if not run_conversion(
        [OPUS_ENCODER, "-nostdin", "-v", "error", "-f", "wav", "-i", source,
         "-map", "0:a:0", "-c:a", "libvorbis", "-q:a", "5", "-f", "ogg", "-y", output],
        guard_parent, cancelled, 120, "VORBIS"
    ):
        return False
    if not is_private_take(Path(output).lstat()):
        raise ValueError("VORBIS OUTPUT IS NOT A PRIVATE TAKE")
    try:
        media = json.loads(subprocess.check_output(
            [MEDIA_PROBE, "-v", "error", "-show_entries",
             "stream=codec_name,codec_type,sample_rate,channels:format=format_name,duration",
             "-of", "json", output], stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            timeout=4, preexec_fn=guard_parent))
        [audio] = media["streams"]
        kind = media["format"]
        if (kind["format_name"], audio["codec_type"], audio["codec_name"], audio["sample_rate"], audio["channels"]) != (
                "ogg", "audio", "vorbis", str(RATE), 2
        ) or not abs(float(kind["duration"]) - frames / RATE) < .15:
            raise ValueError
    except (KeyError, TypeError, ValueError, subprocess.SubprocessError):
        raise ValueError("VORBIS OUTPUT DID NOT VERIFY") from None
    return not cancelled()


def encode_compressed(codec, source, output, guard_parent, cancelled, frames):
    encoder, container, options = COMPRESSED_PROFILES[codec]
    label = codec.upper()
    if not run_conversion(
        [OPUS_ENCODER, "-nostdin", "-v", "error", "-f", "wav", "-i", source,
         "-map", "0:a:0", "-c:a", encoder, *options, "-f", container, "-y", output],
        guard_parent, cancelled, 120, label
    ):
        return False
    if not is_private_take(Path(output).lstat()):
        raise ValueError(f"{label} OUTPUT IS NOT A PRIVATE TAKE")
    try:
        media = json.loads(subprocess.check_output(
            [MEDIA_PROBE, "-v", "error", "-show_entries",
             "stream=codec_name,codec_type,sample_rate,channels,bits_per_raw_sample,bits_per_sample,bit_rate,profile:format=format_name,duration",
             "-of", "json", output], stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            timeout=4, preexec_fn=guard_parent))
        [audio] = media["streams"]
        kind = media["format"]
        expected_codec, expected_container, _ = compressed_output(codec)
        if expected_container not in kind["format_name"].split(",") or (audio["codec_type"], audio["codec_name"], audio["sample_rate"], audio["channels"]) != (
                "audio", expected_codec, str(RATE), CHANNELS
        ) or (codec == "aac" and audio.get("profile") != "LC") or (codec in ("flac", "alac") and audio.get("bits_per_raw_sample") != "16") \
                or (codec == "aiff" and audio.get("bits_per_sample") != 16) \
                or (codec == "wma2" and audio.get("bit_rate") != "192000") \
                or abs(float(kind["duration"]) - frames / RATE) >= .15:
            raise ValueError
    except (KeyError, TypeError, ValueError, subprocess.SubprocessError):
        raise ValueError(f"{label} OUTPUT DID NOT VERIFY") from None
    return not cancelled()


def trusted_atrac_executable(path):
    """Only a fixed, administrator-owned, non-substitutable executable."""
    try:
        leaf = os.lstat(path)
        if (not stat.S_ISREG(leaf.st_mode) or leaf.st_uid != 0
                or leaf.st_mode & (stat.S_IWGRP | stat.S_IWOTH | stat.S_ISUID | stat.S_ISGID)
                or not os.access(path, os.X_OK)):
            return False
        # Fedora Silverblue maps /usr/local into /var/usrlocal. Check both
        # logical and resolved directory chains, including any link owners.
        parents = set(Path(path).parents) | set(Path(os.path.realpath(path, strict=True)).parents)
        for parent in parents:
            link = os.lstat(parent)
            directory = os.stat(parent)
            if (link.st_uid != 0 or directory.st_uid != 0
                    or not stat.S_ISDIR(directory.st_mode)
                    or directory.st_mode & (stat.S_IWGRP | stat.S_IWOTH)):
                return False
        return True
    except (OSError, ValueError):
        return False


def atrac_encoder_path():
    # Preserve the system package preference; no ambient PATH or user
    # directory may grant capability. Both approved locations are fixed.
    return next((path for path in (ATRAC_ENCODER, ATRAC_LOCAL_ENCODER)
                 if trusted_atrac_executable(path)), None)


def atrac_available():
    return bool(atrac_encoder_path()) and all(
        os.path.isfile(tool) and os.access(tool, os.X_OK)
        for tool in (RESAMPLER, MEDIA_PROBE))


def encode_atrac(source, pcm441, output, guard_parent, cancelled, frames):
    # Resolve once under the fixed trust policy before conversion. A
    # missing or unsafe encoder cannot silently substitute another codec.
    encoder = atrac_encoder_path()
    if not encoder:
        raise ValueError("ATRAC1 ENCODER NOT AVAILABLE")
    # Convert the already captured private stereo PCM, never open another device.
    if not run_conversion(
        [RESAMPLER, "-nostdin", "-v", "error", "-f", "wav", "-i", source,
         "-map", "0:a:0", "-ar", "44100", "-ac", "2", "-c:a", "pcm_s16le",
         "-f", "wav", "-y", pcm441], guard_parent, cancelled, 90, "ATRAC1"
    ) or not run_conversion(
        [encoder, "-e", "atrac1", "-i", pcm441, "-o", output],
        guard_parent, cancelled, 120, "ATRAC1"
    ):
        return False
    if not is_private_take(Path(output).lstat()):
        raise ValueError("ATRAC1 OUTPUT IS NOT A PRIVATE TAKE")
    try:
        media = json.loads(subprocess.check_output(
            [MEDIA_PROBE, "-v", "error", "-show_entries",
             "stream=codec_name,sample_rate,channels:format=format_name,duration",
             "-of", "json", output], stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            timeout=4, preexec_fn=guard_parent))
        kind = media["format"]
        [audio] = media["streams"]
        if (kind["format_name"], audio["codec_name"], audio["sample_rate"], audio["channels"]) != (
                "aea", "atrac1", "44100", 2
        ) or not abs(float(kind["duration"]) - frames / RATE) < .15:
            raise ValueError
    except (KeyError, TypeError, ValueError, subprocess.SubprocessError):
        raise ValueError("ATRAC1 OUTPUT DID NOT VERIFY") from None
    return not cancelled()


def main():
    parser = argparse.ArgumentParser()
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--serial")
    mode.add_argument("--record-patch", nargs=2, metavar=("PORT", "OWNER_EPOCH"))
    mode.add_argument("--mic-memo", action="store_true")
    mode.add_argument("--mic-record", action="store_true")
    mode.add_argument("--list-takes", action="store_true")
    mode.add_argument("--opus-capability", action="store_true")
    mode.add_argument("--vorbis-capability", action="store_true")
    mode.add_argument("--atrac-capability", action="store_true")
    for encoded_mode in COMPRESSED_PROFILES:
        mode.add_argument("--" + encoded_mode + "-capability", action="store_true")
    for cd_mode in CD_WAV_MODES:
        mode.add_argument("--" + cd_mode + "-capability", action="store_true")
    mode.add_argument("--meter-take")
    mode.add_argument("--trash-take")
    parser.add_argument("--take-identity")
    parser.add_argument("--directory", type=Path, required=True)
    parser.add_argument("--format", choices=("wav", "opus", "atrac1", "vorbis", *COMPRESSED_PROFILES, *CD_WAV_MODES), action="append", default=[])
    parser.add_argument("--channel-mode", choices=("stereo", "mono"), default="stereo")
    args = parser.parse_args()
    if args.channel_mode != "stereo" and not args.record_patch:
        parser.error("MONO requires an exact patch source")
    if len(args.format) > 1:
        parser.error("Specify exactly one capture format, or omit it for WAV.")
    args.format = args.format[0] if args.format else "wav"
    if args.opus_capability:
        # Read only fixed executable capability paths. Never create the directory.
        emit(state="opus-capability", available=opus_available())
        return 0
    if args.vorbis_capability:
        emit(state="vorbis-capability", available=vorbis_available())
        return 0
    if args.atrac_capability:
        emit(state="atrac-capability", available=atrac_available())
        return 0
    for codec in COMPRESSED_PROFILES:
        if getattr(args, codec + "_capability"):
            emit(state=codec + "-capability", available=compressed_available(codec))
            return 0
    for cd_mode in CD_WAV_MODES:
        if getattr(args, cd_mode.replace("-", "_") + "_capability"):
            emit(state=cd_mode + "-capability", available=True)
            return 0
    cd_wav = args.format in CD_WAV_MODES
    typed = args.format != "wav"
    opus = args.format == "opus"
    vorbis = args.format == "vorbis"
    compressed = args.format in COMPRESSED_PROFILES
    label = args.format.upper()
    if typed and (args.mic_memo or args.list_takes or args.meter_take is not None
                  or args.trash_take is not None):
        parser.error(f"{label} is only available for an explicit new recording.")
    if typed and not cd_wav and not (opus_available() if opus else vorbis_available() if vorbis else compressed_available(args.format) if compressed else atrac_available()):
        emit(state="error", reason=f"{label} ENCODER NOT AVAILABLE")
        return 1
    if args.meter_take is not None:
        try:
            return meter_saved_take(args.directory, args.meter_take)
        except (OSError, ValueError, EOFError, wave.Error):
            return 1
    if args.trash_take is not None:
        try:
            trash_saved_take(args.directory, args.trash_take, args.take_identity)
            return 0
        except (OSError, ValueError, subprocess.SubprocessError) as exc:
            emit(state="trash-error", reason=str(exc) if isinstance(exc, ValueError) else "TRASH UNAVAILABLE")
            return 1
    if args.list_takes:
        try:
            takes, identities = recent_takes(args.directory)
            emit(state="takes", takes=takes, identities=identities)
            return 0
        except (OSError, ValueError):
            emit(state="takes", takes=[])
            return 1
    microphone = args.mic_memo or args.mic_record
    patch = args.record_patch
    if not microphone and not patch and not (args.serial.isascii() and args.serial.isdecimal() and
            0 < len(args.serial) <= 20 and 0 < int(args.serial) < 1 << 64):
        return 2

    stop = False
    def end(_sig, _frame):
        nonlocal stop
        stop = True
    signal.signal(signal.SIGINT, end)
    signal.signal(signal.SIGTERM, end)

    child = None
    partial = None
    pcm441 = None
    encoded = None
    explicit_stop = False
    try:
        folder = private_folder(args.directory)
        folder_info = folder.stat() if typed else None
        memo = args.mic_memo
        output = None
        if microphone:
            serial, target = default_microphone()
            # A release queued during source discovery must not arm the mic.
            if stop or select.select([sys.stdin], [], [], 0)[0]:
                emit(state="cancelled")
                return 0
        elif patch:
            output = resolve_output(nodes(), *patch)
            serial, target = output.serial, output.node_id
        else:
            serial, target = args.serial, exact_playback(nodes(), args.serial)
        capture_name = "post-apollo-hifi-take-" + uuid4().hex
        config = {"node.name": capture_name, "node.dont-fallback": True, "node.dont-reconnect": True,
                  "node.dont-move": True, "node.passive": True,
                  "stream.capture.sink": bool(patch), "stream.monitor": not microphone}
        parent = os.getpid()
        libc = ctypes.CDLL(None, use_errno=True)

        def guard_parent():
            if libc.prctl(1, signal.SIGKILL, 0, 0, 0) or os.getppid() != parent:
                os._exit(126)

        child = subprocess.Popen(["/usr/bin/pw-cat", "--record", "--target", serial,
                                  "--properties", json.dumps(config), "--raw", "--format", "s16",
                                  "--rate", str(RATE), "--channels", str(CHANNELS)]
                                 + (["--channel-map", "FL,FR"] if patch else []) + ["-"],
                                 stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                 stderr=subprocess.DEVNULL, preexec_fn=guard_parent)

        def verify_capture():
            latest = nodes()
            return (record_link(latest, output, capture_name) if patch
                    else linked(latest, serial, target, capture_name, memo=microphone))

        started_at = time.monotonic()
        next_verify = 0
        frames = 0
        approved = False
        paused = False
        chunks = b""
        left_peak = right_peak = 0.0
        next_meter = started_at
        control_buffer = b""
        waveform_epoch = None
        waveform_pcm = b""
        fd, partial = tempfile.mkstemp(prefix=".take-", suffix=".wav", dir=folder)
        with os.fdopen(fd, "wb") as raw, wave.open(raw, "wb") as take, selectors.DefaultSelector() as poll:
            take.setnchannels(CHANNELS)
            take.setsampwidth(2)
            take.setframerate(RATE)
            poll.register(child.stdout, selectors.EVENT_READ, "audio")
            poll.register(sys.stdin, selectors.EVENT_READ, "control")
            while not stop and not explicit_stop and child.poll() is None and (now := time.monotonic()) - started_at < MAX_SECONDS:
                if now >= next_verify:
                    try:
                        verified = verify_capture()
                    except ValueError:
                        if approved:
                            break  # finish only frames already read under the pinned link
                        raise
                    if not verified and (approved or now - started_at > 3):
                        if approved:
                            break
                        raise ValueError("COULD NOT VERIFY PRIVATE RECORDING LINK")
                    if verified and not approved:
                        approved = True
                        chunks = b""
                        emit(state="recording", micSerial=serial if microphone else None)
                    next_verify = now + .35
                for key, _ in poll.select(.10):
                    if key.data == "control":
                        control = os.read(sys.stdin.fileno(), 512)
                        if not control:
                            stop = True
                            break
                        commands = (control_buffer + control).split(b"\n")
                        control_buffer = commands.pop()
                        if len(control_buffer) > 80:
                            stop = True
                            break
                        for command in commands:
                            command = command.strip()
                            if command == b"stop":
                                explicit_stop = True
                                if not typed:
                                    stop = True
                                break
                            if typed and command == b"cancel":
                                stop = True
                                break
                            if command == b"waveform off":
                                waveform_epoch = None
                                waveform_pcm = b""
                            wave_request = re.fullmatch(rb"waveform ([0-9]{1,9})", command)
                            if wave_request:
                                waveform_epoch = int(wave_request[1])
                                waveform_pcm = b""
                            if approved and not memo and command in {b"pause", b"resume"}:
                                paused = command == b"pause"
                                left_peak = right_peak = 0.0
                                waveform_pcm = b""
                                emit(state="paused" if paused else "recording", micSerial=serial if microphone else None)
                        if stop or explicit_stop:
                            break
                    else:
                        data = os.read(child.stdout.fileno(), 32768)
                        if not data:
                            stop = True
                            break
                        chunks += data
                        used = len(chunks) - len(chunks) % FRAME_BYTES
                        if approved and not paused and used:
                            pcm = apply_mode(chunks[:used], args.channel_mode)
                            take.writeframesraw(pcm)
                            frames += used // FRAME_BYTES
                            left, right = stereo_peaks(pcm)
                            left_peak, right_peak = max(left_peak, left), max(right_peak, right)
                            if waveform_epoch is not None:
                                waveform_pcm = (waveform_pcm + pcm)[-WAVEFORM_BYTES:]
                            if now >= next_meter:
                                extra = {"waveEpoch": waveform_epoch, "waveform": signed_envelope(waveform_pcm)} \
                                    if waveform_epoch is not None else {}
                                emit(state="level", left=left_peak, right=right_peak, **extra)
                                left_peak = right_peak = 0.0
                                next_meter = now + METER_WINDOW_MS / 1000
                        chunks = chunks[used:]
        if typed:
            if stop or not explicit_stop or not frames:
                emit(state="cancelled")
                return 0
            if child.poll() is not None or not verify_capture():
                raise ValueError(f"{label} SOURCE CHANGED BEFORE STOP")
            end_child(child)
            child = None
            extension = CD_WAV_MODES[args.format][0] if cd_wav else "opus" if opus else "ogg" if vorbis else compressed_output(args.format)[2] if compressed else "aea"
            if not cd_wav:
                fd, encoded = tempfile.mkstemp(prefix=".take-", suffix="." + extension, dir=folder)
                os.close(fd)
            if cd_wav:
                verified = verify_pcm(partial, frames)
                if not verified:
                    raise ValueError(f"{label} PCM OUTPUT DID NOT VERIFY")
                encoded, partial = partial, None
            elif opus:
                verified = encode_opus(partial, encoded, guard_parent, lambda: stop, frames)
            elif vorbis:
                verified = encode_vorbis(partial, encoded, guard_parent, lambda: stop, frames)
            elif compressed:
                verified = encode_compressed(args.format, partial, encoded, guard_parent, lambda: stop, frames)
            else:
                fd, pcm441 = tempfile.mkstemp(prefix=".take-", suffix=".wav", dir=folder)
                os.close(fd)
                verified = encode_atrac(partial, pcm441, encoded, guard_parent, lambda: stop, frames)
            if not verified or stop:
                emit(state="cancelled")
                return 0
            current = private_folder(folder, create=False).stat()
            if (folder_info.st_dev, folder_info.st_ino) != (current.st_dev, current.st_ino):
                raise ValueError(f"{label} SAVE LOCATION CHANGED")
            final = folder / take_name(extension=extension)
            os.link(encoded, final, follow_symlinks=False)
            Path(encoded).unlink()
            encoded = None
            emit(state="saved", take=final.as_uri(), seconds=round(frames / RATE, 2),
                 format=("wav" if cd_wav else "ogg" if opus or vorbis else compressed_output(args.format)[1] if compressed else "aea"), codec="pcm_s16le" if cd_wav else compressed_output(args.format)[0] if compressed else args.format, path=str(final), identity=take_identity(final.lstat()))
            return 0
        if frames == 0:
            if microphone and stop:
                emit(state="cancelled")
                return 0
            raise ValueError("NO VERIFIED AUDIO CAPTURED")
        final = folder / take_name(memo)
        os.replace(partial, final)
        partial = None
        emit(state="saved", take=final.as_uri(), seconds=round(frames / RATE, 2))
        return 0
    except (OSError, subprocess.SubprocessError, ValueError, wave.Error) as exc:
        emit(state="error", reason=str(exc) if isinstance(exc, ValueError) else "RECORDING UNAVAILABLE")
        return 1
    finally:
        end_child(child)
        for temporary in (partial, pcm441, encoded):
            if temporary:
                Path(temporary).unlink(missing_ok=True)


if __name__ == "__main__":
    raise SystemExit(main())
