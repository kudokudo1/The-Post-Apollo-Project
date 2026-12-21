#!/usr/bin/env python3
"""Start or reconnect to a fixed, dedicated player outside QuickShell's lifetime."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import select
import signal
import stat
import subprocess
import time

from hifi_owner_identity import birth_ticks
from media_controller_cli import send
from media_controller_server import default_socket


MEDIA = Path(__file__).resolve().parent
PROFILES = {
    "library": ("post-apollo-hifi-library", "owned-hifi.sock", "dedicated_hifi_owner.py", "local-mpd"),
    "optical": ("post-apollo-hifi-optical", "owned-optical.sock", "dedicated_hifi_owner.py", "local-mpd"),
    "radio": ("post-apollo-hifi-deck-radio", "owned-deck-radio.sock", "dedicated_deck_radio_owner.py", "radio-browser"),
}
SINK = re.compile(r"[A-Za-z0-9_.-]{1,128}")


def runtime():
    root = default_socket().parent.parent
    st = root.lstat()
    if (not root.is_absolute() or root.resolve() != root or not stat.S_ISDIR(st.st_mode)
            or st.st_uid != os.getuid() or st.st_mode & 0o077):
        raise RuntimeError("Dedicated players require the private user runtime")
    return root


def status_of(unit):
    reply = subprocess.run(["/usr/bin/systemctl", "--user", "show", unit,
                            "--property=MainPID", "--property=ActiveState"],
                           text=True, capture_output=True, timeout=3)
    return dict(line.split("=", 1) for line in reply.stdout.splitlines() if "=" in line)


def process_command(pid):
    path = Path(f"/proc/{pid}")
    if path.stat().st_uid != os.getuid():
        raise RuntimeError("Dedicated player belongs to a different user")
    return (path / "cmdline").read_bytes().rstrip(b"\0").decode().split("\0")


def inspect(role):
    name, filename, script, source = PROFILES[role]
    endpoint = runtime() / "post-apollo-media" / filename
    unit = name + ".service"
    state = status_of(unit)
    pid = int(state.get("MainPID") or "0")
    if pid <= 1:
        if os.path.lexists(endpoint):
            return {"state": "existing-unverified", "message": "Existing player untouched; not the managed player"}
        return {"state": "idle", "message": "Dedicated player not started"}
    if state.get("ActiveState") not in ("active", "activating"):
        return {"state": "starting", "message": "Waiting for dedicated player"}
    command = process_command(pid)
    if (len(command) < 4 or command[:4] != ["/usr/bin/python3", "-B", str(MEDIA / script), "--run"]
            or "--guarded-deck-radio" in command
            or ("--optical-line-out" in command) != (role == "optical")):
        return {"state": "existing-unverified", "message": "Managed unit does not match the expected player"}
    if not os.path.lexists(endpoint):
        return {"state": "starting", "message": "Waiting for dedicated player socket"}
    socket_info = endpoint.lstat()
    if not stat.S_ISSOCK(socket_info.st_mode) or socket_info.st_uid != os.getuid() or socket_info.st_mode & 0o077:
        return {"state": "existing-unverified", "message": "Dedicated socket is not private and owned"}
    token = f"{pid}:{birth_ticks(pid)}"
    try:
        answer = send(endpoint, "sources", owner_peer=token)
    except (ConnectionRefusedError, FileNotFoundError):
        return {"state": "starting", "message": "Waiting for dedicated player socket"}
    except RuntimeError:
        return {"state": "existing-unverified", "message": "The socket is not owned by this managed player"}
    if not answer.get("ok") or [item.get("id") for item in answer["result"]["sources"]] != [source]:
        return {"state": "existing-unverified", "message": "Dedicated player advertises an unexpected profile"}
    if status_of(unit).get("MainPID") != str(pid):
        return {"state": "starting", "message": "Player identity changed while connecting"}
    result = {"state": "ready", "peer": token, "message": "Dedicated player ready"}
    if role == "library" and "--px6-lib" in command:
        result["librarySpeaker"] = True
    if role == "library" and "--speaker-aux" in command:
        result["speakerAux"] = True
        # Silent/not yet playing is an ordinary ready owner, not an error.
        try:
            manifest = endpoint.with_suffix(".aux-audio.json")
            fd = os.open(manifest, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
            with os.fdopen(fd, "rb") as data:
                info = os.fstat(data.fileno())
                if (not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid()
                        or stat.S_IMODE(info.st_mode) != 0o600 or not 0 < info.st_size < 16384):
                    raise ValueError("Unverified Hi-Fi AUX export")
                export = json.loads(data.read(16384))
            row = export["audioOutputs"]["hifi:speaker-aux"]
            if (export["version"] == 1 and re.fullmatch(r"[a-f0-9]{32}", row["epoch"])
                    and row["name"] == "post-apollo-hifi-library-speaker-source"
                    and row["kind"] == "stereo-sink-monitor"):
                result["audioEpoch"] = row["epoch"]
        except (OSError, ValueError, KeyError, TypeError):
            pass
    if role == "optical":
        manifest = endpoint.with_suffix(".audio.json")
        info = manifest.lstat()
        if (not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid()
                or stat.S_IMODE(info.st_mode) != 0o600 or not 0 < info.st_size < 16384):
            return {"state": "existing-unverified", "message": "Optical Line Out export is not private"}
        row = json.loads(manifest.read_text())["audioOutputs"]["optical:line-out"]
        if not re.fullmatch(r"[a-f0-9]{32}", row["epoch"]):
            return {"state": "existing-unverified", "message": "Optical Line Out export is invalid"}
        result["audioEpoch"] = row["epoch"]
    return result


def ensure(role, sink, serial, folder=None, deck_out=False, radio_patch=False, library_speaker=False, recorder_root=None, speaker_aux=False):
    if speaker_aux and (role != "library" or deck_out or radio_patch or library_speaker):
        raise RuntimeError("Hi-Fi speaker AUX requires a fresh Library with an explicit speaker")
    if deck_out and (role != "library" or sink is not None or serial is not None):
        raise RuntimeError("Deck Out is available only for a new dedicated Library")
    if library_speaker and (role != "library" or deck_out or radio_patch or sink is not None or serial is not None):
        raise RuntimeError("PX-6 LIB mode requires an explicit fresh Library start")
    if radio_patch and (role != 'radio' or sink is not None or serial is not None or folder or deck_out):
        raise RuntimeError('Radio PX-6 mode requires an explicit fresh Radio start')
    if role == "optical" and (sink is not None or serial is not None or deck_out or radio_patch or library_speaker):
        raise RuntimeError("Optical only accepts its dedicated Line Out")
    if role != "optical" and not deck_out and not radio_patch and not library_speaker and (not SINK.fullmatch(sink or "") or type(serial) is not int or serial <= 0):
        raise RuntimeError("Choose a verified audio output before starting")
    if role == "library" or (role == "optical" and folder):
        if not folder:
            raise RuntimeError("Choose a Library folder before starting")
        directory = Path(folder).resolve(strict=True)
        if not directory.is_dir() or directory in (Path("/"), Path.home().resolve()):
            raise RuntimeError("Choose a music subfolder")
    elif folder:
        raise RuntimeError("Radio does not accept a Library folder")
    current = inspect(role)
    if radio_patch and current["state"] != "idle":
        raise RuntimeError("Existing Radio left untouched; start patch mode only when Radio is idle")
    if (deck_out or library_speaker or speaker_aux) and current["state"] != "idle":
        raise RuntimeError("Existing Library left untouched; the requested route requires a fresh Library start")
    if current["state"] in ("ready", "existing-unverified"):
        return current
    name, _, script, _ = PROFILES[role]
    if current["state"] == "idle":
        command = ["/usr/bin/systemd-run", "--user", "--quiet", "--collect", f"--unit={name}",
                   "--property=Type=exec", "--property=KillMode=mixed",
                   f"--setenv=XDG_RUNTIME_DIR={runtime()}",
                   "/usr/bin/python3", "-B", str(MEDIA / script),
                   "--run"]
        command.extend(["--optical-line-out"] if role == "optical" else ["--px6-lib"] if library_speaker else ["--deck-out"] if deck_out else ["--px6-deck-out"] if radio_patch
                       else ["--sink-node", sink, "--sink-serial", str(serial)])
        if speaker_aux:
            command.append("--speaker-aux")
        if role == "library" or (role == "optical" and folder):
            command.extend(["--music-directory", str(directory)])
        if role == "optical" and recorder_root:
            trusted = Path(recorder_root)
            if not trusted.is_absolute() or trusted.name != "hi-fi-takes":
                raise RuntimeError("Optical requires the exact private PX-7 take folder")
            command.extend(["--recorder-take-root",str(trusted)])
        result = subprocess.run(command, text=True, capture_output=True, timeout=5)
        if result.returncode and inspect(role)["state"] == "idle":
            return {"state": "unavailable", "message": "Could not start the dedicated player"}
    until = time.monotonic() + 6
    while time.monotonic() < until:
        current = inspect(role)
        if current["state"] in ("ready", "existing-unverified"):
            if deck_out and (current["state"] != "ready" or "--deck-out" not in
                             process_command(int(current["peer"].split(":")[0]))):
                raise RuntimeError("Another Library started; its output was left untouched")
            if library_speaker and (current["state"] != "ready" or current.get("librarySpeaker") is not True):
                raise RuntimeError("Another Library started; its output was left untouched")
            if speaker_aux and (current["state"] != "ready" or current.get("speakerAux") is not True):
                raise RuntimeError("Another Library started; its output was left untouched")
            if radio_patch and (current["state"] != "ready" or "--px6-deck-out" not in
                                process_command(int(current["peer"].split(":")[0]))):
                raise RuntimeError("Another Radio started; its route was left untouched")
            return current
        time.sleep(0.10)
    return {"state": "unavailable", "message": "Dedicated player did not become ready"}


def restart_radio(expected_peer):
    """Only explicit recovery of the exact managed Radio owner; no autoplay."""
    if not re.fullmatch(r"[1-9][0-9]*:[1-9][0-9]*", expected_peer or ""):
        raise RuntimeError("RADIO PLAYER IDENTITY NOT VERIFIED")
    pid = int(expected_peer.split(":", 1)[0])
    unit, filename, script, _ = PROFILES["radio"]
    endpoint = runtime() / "post-apollo-media" / filename

    def exact_owner():
        actual = inspect("radio")
        if actual.get("state") != "ready" or actual.get("peer") != expected_peer:
            raise RuntimeError("RADIO PLAYER CHANGED // CHECK AGAIN")
        cmd = process_command(pid)
        if (len(cmd) != 8 or cmd[:4] != ["/usr/bin/python3", "-B", str(MEDIA / script), "--run"]
                or cmd[4] != "--sink-node" or cmd[6] != "--sink-serial"
                or not SINK.fullmatch(cmd[5]) or not cmd[7].isascii() or not cmd[7].isdecimal()):
            raise RuntimeError("RADIO OUTPUT WAS NOT VERIFIED")
        return cmd[5], int(cmd[7])

    sink, serial = exact_owner()
    # Don't interrupt a station unless the same previously chosen destination
    # still exists. Never infer a replacement from the desktop default.
    from dedicated_hifi_owner import selected_sink
    selected_sink({**os.environ, "XDG_RUNTIME_DIR": str(runtime())}, sink, serial)
    fd = os.pidfd_open(pid)
    try:
        if select.select([fd], [], [], 0)[0] or exact_owner() != (sink, serial):
            raise RuntimeError("RADIO PLAYER CHANGED // CHECK AGAIN")
        signal.pidfd_send_signal(fd, signal.SIGTERM)
        if not select.select([fd], [], [], 5)[0]:
            raise RuntimeError("RADIO STOP NOT CONFIRMED // NO FORCE STOP")
    finally:
        os.close(fd)
    deadline = time.monotonic() + 3
    while time.monotonic() < deadline:
        if not os.path.lexists(endpoint) and inspect("radio")["state"] == "idle":
            break
        if status_of(unit + ".service").get("MainPID") not in (None, "0", str(pid)):
            raise RuntimeError("ANOTHER RADIO PLAYER STARTED // LEFT UNTOUCHED")
        time.sleep(.1)
    else:
        raise RuntimeError("OLD RADIO PLAYER DID NOT FULLY RELEASE // NOT RESTARTED")
    result = ensure("radio", sink, serial)
    if result.get("state") == "ready" and result.get("peer") != expected_peer:
        return {**result, "message": "RADIO RESTARTED // SELECT, LOAD, THEN PLAY"}
    raise RuntimeError("RADIO STOPPED // COULD NOT START AGAIN; TRY SEARCH")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("probe", "ensure", "restart"))
    parser.add_argument("role", choices=PROFILES)
    parser.add_argument("--sink")
    parser.add_argument("--serial", type=int)
    parser.add_argument("--folder")
    parser.add_argument("--recorder-take-root")
    parser.add_argument("--deck-out", action="store_true")
    parser.add_argument("--expected-peer")
    parser.add_argument("--px6-deck-out", action="store_true")
    parser.add_argument("--px6-lib", action="store_true")
    parser.add_argument("--speaker-aux", action="store_true")
    args = parser.parse_args()
    try:
        if (args.px6_deck_out or args.px6_lib or args.speaker_aux) and args.action != "ensure":
            raise RuntimeError("PX-6 modes are explicit start only")
        if args.action == "restart":
            if args.role != "radio" or args.sink or args.serial or args.folder or args.deck_out:
                raise RuntimeError("RESTART ONLY ADMITS THE VERIFIED RADIO PLAYER")
            result = restart_radio(args.expected_peer)
        else:
            result = (inspect(args.role) if args.action == "probe"
                      else ensure(args.role, args.sink, args.serial, args.folder, args.deck_out, args.px6_deck_out, args.px6_lib, args.recorder_take_root, args.speaker_aux))
    except (OSError, ValueError, KeyError, RuntimeError, subprocess.SubprocessError) as error:
        result = {"state": "unavailable",
                  "message": str(error) if type(error) is RuntimeError else "Dedicated player could not be verified"}
    print(json.dumps(result))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
