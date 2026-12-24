#!/usr/bin/env python3
"""Explicit, recoverable live Xcursor theme changes; never edits Sway config."""
import fcntl
import importlib.util
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import zipfile

NAME = re.compile(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,79}\Z")
PREFIX = "PostApollo-Soul-"
SIZES = (24, 32, 48, 64, 96)


def require(condition, code):
    if not condition:
        raise ValueError(code)


def session():
    path = os.environ.get("SWAYSOCK", "")
    require(os.path.isabs(path), "NO_SWAY_SOCKET")
    meta = os.stat(path)
    require(stat.S_ISSOCK(meta.st_mode) and meta.st_uid == os.getuid(),
            "UNSAFE_SWAY_SOCKET")
    return [path, meta.st_dev, meta.st_ino]


def ipc(identity, args):
    require(session() == identity, "SESSION_CHANGED")
    result = subprocess.run(["swaymsg", "-s", identity[0], *args],
                            capture_output=True, text=True, timeout=5)
    require(result.returncode == 0 and len(result.stdout) <= 262144,
            "SWAY_IPC_FAILED")
    require(session() == identity, "SESSION_CHANGED")
    return json.loads(result.stdout)


def valid_cursor(value):
    return (isinstance(value, dict) and set(value) == {"name", "size"}
            and (value["name"] is None or
                 isinstance(value["name"], str) and NAME.fullmatch(value["name"]))
            and type(value["size"]) is int and 1 <= value["size"] <= 512)


def seat_state(identity):
    seats = ipc(identity, ["-t", "get_seats"])
    require(isinstance(seats, list) and len(seats) == 1, "SINGLE_SEAT_REQUIRED")
    seat = seats[0]
    require(isinstance(seat, dict) and seat.get("name") == "seat0",
            "SEAT0_REQUIRED")
    value = seat.get("cursor_theme")
    require(valid_cursor(value), "CURSOR_MANAGER_READBACK_REQUIRED")
    return value, seat.get("cursor_default_reset_supported") is True


def observe(identity):
    value, reset_supported = seat_state(identity)
    require(value["name"] is not None or reset_supported,
            "DEFAULT_CURSOR_RESET_REQUIRES_SWAYPX_UPDATE")
    return value


def is_soul(value):
    return isinstance(value["name"], str) and value["name"].startswith(PREFIX)


def owned_directory(path):
    path.mkdir(mode=0o700, parents=True, exist_ok=True)
    meta = path.lstat()
    require(stat.S_ISDIR(meta.st_mode) and meta.st_uid == os.getuid()
            and not meta.st_mode & 0o022, "UNSAFE_DIRECTORY")
    return path


def locations():
    home = Path.home().resolve()
    state = Path(os.environ.get("XDG_STATE_HOME", str(home / ".local/state")))
    require(state.is_absolute() and state.resolve().is_relative_to(home),
            "UNSAFE_STATE_DIRECTORY")
    return state / "post-apollo" / "cursor", home / ".icons"


def load_journal(path):
    try:
        fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_CLOEXEC)
    except FileNotFoundError:
        return None
    with os.fdopen(fd, "rb") as file:
        meta = os.fstat(file.fileno())
        require(stat.S_ISREG(meta.st_mode) and meta.st_uid == os.getuid()
                and meta.st_nlink == 1 and meta.st_size <= 4096, "UNSAFE_JOURNAL")
        value = json.load(file)
    require(isinstance(value, dict) and value.get("version") in (1, 2)
            and valid_cursor(value.get("original")) and valid_cursor(value.get("target"))
            and not is_soul(value["original"])
            and is_soul(value["target"])
            and isinstance(value.get("session"), list)
            and (value["version"] == 1 and "pending" not in value or
                 value["version"] == 2 and valid_cursor(value.get("pending"))
                 and is_soul(value["pending"])), "INVALID_JOURNAL")
    return value


def save_journal(path, value):
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
    with os.fdopen(fd, "w") as file:
        json.dump(value, file)
        file.flush()
        os.fsync(file.fileno())
    sync_directory(path.parent)


def replace_journal(path, previous, value):
    # All writers hold the existing session lock. Preserve the old journal
    # until the replacement is fully written and fsynced.
    require(load_journal(path) == previous, "RECOVERY_CHANGED")
    fd, filename = tempfile.mkstemp(prefix=".cursor-recovery-", dir=path.parent)
    try:
        with os.fdopen(fd, "w") as file:
            json.dump(value, file)
            file.flush()
            os.fsync(file.fileno())
        require(load_journal(path) == previous, "RECOVERY_CHANGED")
        os.replace(filename, path)
        sync_directory(path.parent)
    finally:
        Path(filename).unlink(missing_ok=True)


def recovery_states(saved):
    return [saved["original"], saved["target"]] + (
        [saved["pending"]] if saved["version"] == 2 else [])


def sync_directory(path):
    fd = os.open(path, os.O_RDONLY | os.O_DIRECTORY)
    try:
        os.fsync(fd)
    finally:
        os.close(fd)


def set_cursor(identity, expected, target):
    require(valid_cursor(expected) and valid_cursor(target), "INVALID_CURSOR")
    require(observe(identity) == expected, "STALE_CURSOR_STATE")
    if target["name"] is None:
        current, supported = seat_state(identity)
        require(current == expected, "STALE_CURSOR_STATE")
        require(supported, "DEFAULT_CURSOR_RESET_REQUIRES_SWAYPX_UPDATE")
        command = ["seat", "seat0", "xcursor_theme_reset", str(target["size"])]
    else:
        command = ["seat", "seat0", "xcursor_theme", target["name"], str(target["size"])]
    reply = ipc(identity, command)
    require(isinstance(reply, list) and len(reply) == 1
            and isinstance(reply[0], dict) and reply[0].get("success") is True,
            "SWAY_REJECTED_CURSOR")
    require(observe(identity) == target, "CURSOR_CHANGE_NOT_VERIFIED")


def bundle_installer():
    spec = importlib.util.spec_from_file_location(
        "soul_bundle", Path(__file__).with_name("InstallSoulCursorBundle.py"))
    installer = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(installer)
    return installer


def bundle_available():
    installer = bundle_installer()
    return installer.BUNDLE.is_file() and installer.ROLE_BUNDLE.is_file()


def package(icons, original, size, animated):
    owned_directory(icons)
    configured = os.environ.get("XCURSOR_PATH")
    if configured:
        paths = [Path(os.path.expanduser(p)).resolve()
                 for p in configured.split(":") if p]
        require(icons.resolve() in paths, "CURSOR_PATH_EXCLUDES_USER_ICONS")
    installer = bundle_installer()
    fallback = original["name"] or "default"
    name = installer.package_name(fallback, size, animated)
    output = icons / name
    # The cap bounds new allocations only. Existing verified variants remain usable.
    if not output.exists() and not output.is_symlink():
        require(sum(1 for p in icons.iterdir() if p.name.startswith(PREFIX)) < 16,
                "CURSOR_PACKAGE_LIMIT")
    spec = importlib.util.spec_from_file_location(
        "soul_theme", Path(__file__).with_name("SoulCursorTheme.py"))
    builder = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(builder)
    installer.install(output, fallback, size, animated, builder, reuse=True)
    return {"name": name, "size": size}


def ended_session_recovery(saved, current, identity):
    """A previous session may be retired only when its exact socket is gone.

    Do not infer cessation merely from a different socket inode, a failed IPC
    request, or a currently managed Soul cursor. A live old session remains
    authoritative and a new session's verified non-Soul baseline is independent.
    """
    if saved is None or saved["session"] == identity or is_soul(current):
        return False
    old = saved["session"]
    if len(old) != 3 or not isinstance(old[0], str) or any(
            type(x) is not int or x <= 0 for x in old[1:]):
        return False
    previous = Path(old[0])
    active = Path(identity[0])
    socket_name = re.compile(r"sway-ipc\." + str(os.getuid()) + r"\.[0-9]+\.sock\Z")
    if (not previous.is_absolute() or previous == active
            or previous.parent != active.parent
            or not socket_name.fullmatch(previous.name)
            or not socket_name.fullmatch(active.name)):
        return False
    try:
        previous.lstat()
    except FileNotFoundError:
        return True
    except OSError:
        return False
    return False


def archive_ended_recovery(journal, saved, current, identity):
    # The caller holds the existing recovery writer lock. Recheck both live
    # cursor state and old session absence immediately before retiring.
    require(load_journal(journal) == saved, "RECOVERY_CHANGED")
    require(observe(identity) == current, "STALE_CURSOR_STATE")
    require(ended_session_recovery(saved, current, identity),
            "RECOVERY_SESSION_MISMATCH")
    fd, name = tempfile.mkstemp(prefix="recovery.retired-", suffix=".json",
                               dir=journal.parent)
    os.close(fd)
    moved = False
    try:
        os.replace(journal, name)
        moved = True
        sync_directory(journal.parent)
    finally:
        if not moved:
            Path(name).unlink(missing_ok=True)


def load_preference(path):
    try:
        fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_CLOEXEC)
    except FileNotFoundError:
        return None
    with os.fdopen(fd, "rb") as file:
        meta = os.fstat(file.fileno())
        require(stat.S_ISREG(meta.st_mode) and meta.st_uid == os.getuid()
                and not meta.st_mode & 0o077 and meta.st_nlink == 1
                and meta.st_size <= 1024, "UNSAFE_CURSOR_PREFERENCE")
        value = json.load(file)
    require(isinstance(value, dict) and set(value) == {"version", "size", "animated"}
            and value["version"] == 1 and type(value["size"]) is int
            and value["size"] in SIZES and type(value["animated"]) is bool,
            "INVALID_CURSOR_PREFERENCE")
    return value


def save_preference(path, value):
    # Caller holds the existing cursor writer lock.
    load_preference(path)
    fd, filename = tempfile.mkstemp(prefix=".cursor-selection-", dir=path.parent)
    try:
        with os.fdopen(fd, "w") as file:
            json.dump(value, file)
            file.flush()
            os.fsync(file.fileno())
        os.replace(filename, path)
        sync_directory(path.parent)
    finally:
        Path(filename).unlink(missing_ok=True)


def forget_preference(path):
    if load_preference(path) is not None:
        path.unlink()
        sync_directory(path.parent)


def preference_for_current(saved, current, identity):
    require(saved is not None and saved["version"] == 1
            and saved["session"] == identity and current == saved["target"],
            "VERIFIED_SOUL_SELECTION_REQUIRED")
    fallback = saved["original"]["name"] or "default"
    installer = bundle_installer()
    matches = [animated for animated in (True, False)
               if installer.package_name(fallback, current["size"], animated) == current["name"]]
    require(current["size"] in SIZES and len(matches) == 1, "UNKNOWN_SOUL_VARIANT")
    return {"version": 1, "size": current["size"], "animated": matches[0]}


def resume_preference(preference, current, saved, identity, journal, icons):
    if preference is None:
        return {"status": "not-configured", "persistent": False}
    if saved is not None and saved["session"] == identity:
        require(saved["version"] == 1, "RECOVERY_PENDING")
        if current == saved["target"]:
            return {"status": "already-applied", "persistent": True, "current": current}
        # A Sway reload can restore the original configured cursor. Do not
        # override an unrelated explicit theme change during the session.
        require(current == saved["original"], "EXTERNAL_CURSOR_CHANGE")
        original = saved["original"]
    else:
        require(not is_soul(current), "UNOWNED_SOUL_CURSOR")
        original = current
        if saved is not None:
            require(ended_session_recovery(saved, current, identity),
                    "RECOVERY_SESSION_MISMATCH")
    target = package(icons, original, preference["size"], preference["animated"])
    require(observe(identity) == current, "STALE_CURSOR_STATE")
    committed = {"version": 1, "session": identity, "original": original, "target": target}
    if saved is not None and saved["session"] != identity:
        archive_ended_recovery(journal, saved, current, identity)
        saved = None
    if saved is None:
        save_journal(journal, committed)
    else:
        replace_journal(journal, saved, committed)
    set_cursor(identity, current, target)
    return {"status": "applied", "persistent": True, "current": target}


def operate(action, args, identity, journal, icons):
    current = observe(identity)
    saved = load_journal(journal)
    retired = ended_session_recovery(saved, current, identity)
    preference_path = journal.with_name("selection.json")
    preference = load_preference(preference_path)
    if action == "resume-persisted":
        require(not args, "INVALID_ACTION")
        return resume_preference(preference, current, saved, identity, journal, icons)
    if action in ("remember", "forget"):
        require(len(args) == 1 and json.loads(args[0]) ==
                {"current": current, "session": identity}, "STALE_REVIEW")
        if action == "remember":
            selection = preference_for_current(saved, current, identity)
            save_preference(preference_path, selection)
        else:
            forget_preference(preference_path)
        return operate("inspect", [], identity, journal, icons)
    if action == "inspect":
        same = saved is not None and saved["session"] == identity
        restorable = same and current in recovery_states(saved)
        return {"status": "observed", "current": current,
                "session": identity, "recovery": saved is not None,
                "can_restore": restorable,
                "recovery_retirable": retired,
                "can_apply": ((saved is None and not is_soul(current)) or retired or
                              (restorable and is_soul(current))) and bundle_available(),
                "persistent": preference is not None,
                "scope": "manager_readback_only"}
    if action == "apply":
        require(len(args) == 3, "INVALID_ACTION")
        expected = json.loads(args[0])
        require(expected == {"current": current, "session": identity}, "STALE_REVIEW")
        if saved is None or retired:
            require(not is_soul(current), "UNOWNED_SOUL_CURSOR")
            original = current
        else:
            require(saved["session"] == identity, "RECOVERY_SESSION_MISMATCH")
            require(current in recovery_states(saved) and is_soul(current),
                    "RESTORE_BEFORE_APPLY")
            original = saved["original"]
        size = int(args[1])
        require(size in SIZES and args[2] in ("on", "off"), "INVALID_DRAFT")
        target = package(icons, original, size, args[2] == "on")
        require(observe(identity) == current, "STALE_CURSOR_STATE")
        if retired:
            archive_ended_recovery(journal, saved, current, identity)
            saved = None
        committed = {"version": 1, "session": identity,
                     "original": original, "target": target}
        if saved is not None and target == current:
            # Same verified package: no compositor write. Normalize any pending journal.
            if saved != committed:
                replace_journal(journal, saved, committed)
        elif saved is None:
            save_journal(journal, committed)
            set_cursor(identity, current, target)
        else:
            # Both possible live states remain recoverable across a crash,
            # timeout or failed readback. Never replace the original baseline.
            pending = {"version": 2, "session": identity,
                       "original": original, "target": current, "pending": target}
            replace_journal(journal, saved, pending)
            set_cursor(identity, current, target)
            replace_journal(journal, pending, committed)
        if preference is not None:
            save_preference(preference_path, {"version": 1, "size": size, "animated": args[2] == "on"})
        return {"status": "applied", "current": target, "recovery": True,
                "persistent": preference is not None,
                "can_restore": True, "can_apply": bundle_available(), "session": identity}
    if action == "restore":
        require(len(args) == 1 and json.loads(args[0]) ==
                {"current": current, "session": identity}, "STALE_REVIEW")
        require(saved is not None and saved["session"] == identity,
                "RECOVERY_SESSION_MISMATCH")
        require(current in recovery_states(saved), "EXTERNAL_CURSOR_CHANGE")
        # Explicit restore cancels future login application even if the live
        # compositor operation fails; the recovery journal remains intact.
        forget_preference(preference_path)
        if current != saved["original"]:
            set_cursor(identity, current, saved["original"])
        journal.unlink()
        sync_directory(journal.parent)
        return {"status": "restored", "current": saved["original"],
                "recovery": False, "can_restore": False,
                "can_apply": bundle_available(),
                "session": identity}
    raise ValueError("INVALID_ACTION")


def main():
    try:
        action, *args = sys.argv[1:]
        identity = session()
        state, icons = locations()
        # Inspection never creates directories or files.
        if action == "inspect":
            require(not state.is_symlink(), "UNSAFE_STATE_DIRECTORY")
            result = operate(action, args, identity, state / "recovery.json", icons)
        else:
            owned_directory(state)
            fd = os.open(state / "lock", os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600)
            try:
                meta = os.fstat(fd)
                require(stat.S_ISREG(meta.st_mode) and meta.st_uid == os.getuid()
                        and meta.st_nlink == 1, "UNSAFE_LOCK")
                fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
                result = operate(action, args, identity, state / "recovery.json", icons)
            finally:
                os.close(fd)
        print(json.dumps(result))
        return 0
    except (OSError, ValueError, TypeError, KeyError, IndexError,
            subprocess.SubprocessError, zipfile.BadZipFile) as error:
        print(json.dumps({"status": "unavailable", "code": str(error)[:180]}))
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
