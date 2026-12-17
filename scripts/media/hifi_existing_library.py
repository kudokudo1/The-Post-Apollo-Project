#!/usr/bin/env python3
"""Suggest only the configured root of the known local MPD, not any track or DB."""
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path
from headless_mpd import MediaBackendError, MpdBackend


def canonical_root(lines):
    roots = []
    current = None
    for line in lines:
        if line == "mount:" or line.startswith("mount: "):
            current = line.partition(":")[2].strip()
        elif line.startswith("storage: ") and current == "":
            roots.append(line[len("storage: "):])
            current = None
    if len(roots) != 1:
        return ""
    return safe_root(roots[0])


def safe_root(value):
    if len(value) > 2000 or any(ord(ch) < 32 or ch in '"\\' for ch in value):
        return ""
    path = Path(value)
    if not path.is_absolute():
        return ""
    try:
        verified = path.resolve(strict=True)
        if verified in (Path("/"),Path.home().resolve()) or not verified.is_dir():
            return ""
        return str(verified)
    except OSError:
        return ""


def config_root(contents, home):
    if any(re.match(r"^\s*include(?:_optional)?\s+", line) for line in contents):
        return ""
    choices = [line for line in contents if re.match(r"^\s*music_directory(?:\s|$)", line)]
    if len(choices) != 1:
        return ""
    match = re.fullmatch(r'\s*music_directory\s+"([^"\\]+)"\s*(?:#.*)?', choices[0])
    if not match:
        return ""
    value = match[1]
    if value.startswith("~/"):
        value = str(home / value[2:])
    return safe_root(value)


def verified_user_config_root():
    """Fallback only for a same-user, standard MPD with the documented config search."""
    command = ["/usr/sbin/ss", "-H", "-ltnp", "sport = :6600"]
    def listener():
        output = subprocess.check_output(command, text=True, timeout=1, stderr=subprocess.DEVNULL)
        matches = re.findall(r'127\.0\.0\.1:6600\s+[^\n]*\("mpd",pid=(\d+),', output)
        return matches[0] if len(matches) == 1 else None
    pid = listener()
    if not pid:
        return ""
    proc = Path("/proc") / pid
    if proc.stat().st_uid != os.getuid() or (proc / "exe").resolve(strict=True) != Path("/usr/bin/mpd"):
        return ""
    def birth():
        return int((proc / "stat").read_text().rsplit(")", 1)[1].split()[19])
    exact_birth = birth()
    started = time.time() - time.clock_gettime(time.CLOCK_BOOTTIME) + exact_birth / os.sysconf("SC_CLK_TCK")
    argv = (proc / "cmdline").read_bytes().rstrip(b"\0").split(b"\0")
    if any(arg not in (b"--systemd", b"--no-daemon", b"--stdout", b"--verbose") for arg in argv[1:]):
        return ""
    env = dict(field.split(b"=", 1) for field in (proc / "environ").read_bytes().split(b"\0")
               if field.startswith((b"HOME=", b"XDG_CONFIG_HOME=")))
    home = Path(os.fsdecode(env.get(b"HOME", b"")))
    base = Path(os.fsdecode(env[b"XDG_CONFIG_HOME"])) if env.get(b"XDG_CONFIG_HOME") else home / ".config"
    if not home.is_absolute() or home.resolve() != Path.home().resolve() or not base.is_absolute():
        return ""
    # MPD tries XDG, ~/.mpdconf, then system config. Never infer the
    # system fallback or skip a present-but-unverifiable user config.
    for path in (base / "mpd/mpd.conf", home / ".mpdconf"):
        if not path.exists():
            continue
        if path.is_symlink() or not path.is_file():
            return ""
        with path.open("r", encoding="utf-8") as fd:
            before = os.fstat(fd.fileno())
            if before.st_uid != os.getuid() or max(before.st_ctime, before.st_mtime) > started or before.st_size > 131072:
                return ""
            data = fd.read(131073)
            after = os.fstat(fd.fileno())
        if (before.st_ino, before.st_ctime_ns, before.st_mtime_ns) != (after.st_ino, after.st_ctime_ns, after.st_mtime_ns):
            return ""
        if birth() != exact_birth or listener() != pid or path.stat() != after:
            return ""
        return config_root(data.splitlines(), home)
    return ""


def main():
    try:
        folder = canonical_root(MpdBackend(timeout=0.7).command("listmounts"))
    except (OSError, MediaBackendError, ValueError):
        folder = ""
    if not folder:
        try:
            folder = verified_user_config_root()
        except (OSError, subprocess.SubprocessError, ValueError, IndexError):
            folder = ""
    stopped = False
    if sys.argv[1:] == ["--auto"]:
        try:
            # Exact state, not paused; the old player is never stopped or migrated.
            stopped = MpdBackend(timeout=0.7).command("status").count("state: stop") == 1
        except (OSError, MediaBackendError, ValueError):
            pass
    print(json.dumps({"folder": folder, "sharedStopped": stopped}))


if __name__ == "__main__":
    main()
