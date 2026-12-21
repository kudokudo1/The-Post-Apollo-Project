"""Bounded album pixels from a verified local descriptor; no scans, network or cache files."""
import base64
import subprocess

MAX_COVER_PIXELS = 16_777_216
SIDE = 192


def is_attached_cover(stream):
    return (stream.get("codec_type") == "video"
            and stream.get("disposition", {}).get("attached_pic") == 1)


def extract_attached_cover(fd, demux, stream):
    """Optional JPEG/PNG cover from pinned media, center-cropped to bounded PNG."""
    index, width, height = (stream.get(key) for key in ("index", "width", "height"))
    if (not is_attached_cover(stream) or stream.get("codec_name") not in ("png", "mjpeg")
            or type(index) is not int or index < 0
            or type(width) is not int or type(height) is not int
            or not 1 <= width <= 8192 or not 1 <= height <= 8192
            or width * height > MAX_COVER_PIXELS):
        return None
    try:
        result = subprocess.run([
            "/usr/bin/ffmpeg", "-nostdin", "-v", "error", "-protocol_whitelist", "file",
            "-max_alloc", "100663296", "-threads", "1", *demux, "-i", f"/proc/self/fd/{fd}",
            "-map", f"0:{index}", "-frames:v", "1", "-filter_threads", "1", "-vf",
            f"crop=min(iw\\,ih):min(iw\\,ih),scale={SIDE}:{SIDE}", "-c:v", "png",
            "-threads", "1", "-f", "image2pipe", "-",
        ], stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL, stdout=subprocess.PIPE,
            pass_fds=(fd,), check=True, timeout=3)
    except (OSError, subprocess.SubprocessError):
        return None
    image = result.stdout
    if not 24 <= len(image) <= 160_000 or not image.startswith(b"\x89PNG\r\n\x1a\n"):
        return None
    return base64.b64encode(image).decode("ascii")


def cover_from_fd(fd, demux):
    """Inspect only the already-open selected file; normal video is not artwork."""
    import json
    try:
        found = subprocess.run([
            "/usr/bin/ffprobe", "-v", "error", "-protocol_whitelist", "file",
            "-probesize", "1048576", "-analyzeduration", "1000000", *demux,
            "-show_entries", "stream=index,width,height,codec_name,codec_type:stream_disposition=attached_pic",
            "-of", "json", f"/proc/self/fd/{fd}",
        ], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
            pass_fds=(fd,), timeout=3, check=True)
        if len(found.stdout) > 32768:
            return None
        streams = [s for s in json.loads(found.stdout).get("streams", []) if is_attached_cover(s)]
        return extract_attached_cover(fd, demux, streams[0]) if len(streams) == 1 else None
    except (OSError, ValueError, TypeError, subprocess.SubprocessError):
        return None
