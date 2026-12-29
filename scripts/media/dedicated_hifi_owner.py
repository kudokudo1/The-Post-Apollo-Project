#!/usr/bin/env python3
"""Independent Hi-Fi owner; local-only unless guarded Deck radio is explicitly enabled."""
from __future__ import annotations

import argparse
from contextlib import contextmanager, nullcontext
import fcntl
import json
import os
from pathlib import Path
import select
import signal
import socket
import stat
import struct
import subprocess
import tempfile
import time

from dedicated_hifi_gain import (CONFIG_NAME, OUTPUT_NAME, WEATHER_OUTPUT_NAME, DECK_RADIO_OUTPUT_NAME, OPTICAL_OUTPUT_NAME, SOCKET_NAME, MPD,
                                 DedicatedHifiGain, HifiGainError, dedicated_config)
from headless_mpd import MediaBackendError, MpdBackend
from optical_cue_position import position as optical_position, seek_owned as seek_optical_owned
from direct_stream_source import DirectHttpsStreamSource
from radio_stream_relay import RadioStreamRelay
from media_controller import MediaController
from owned_library_catalog import OwnedFolderCatalog
from media_controller_server import HiFiServer, default_socket, prepare_directory
from hifi_owner_identity import birth_ticks
from hifi_deck_out import DECK_OUT, Graph, LibraryDeckOut, deck_bus, publish_owned_audio_output, serial as graph_serial

PIPEWIRE = Path("/usr/bin/pipewire")
PW_DUMP = "/usr/bin/pw-dump"
SYSTEMCTL = "/usr/bin/systemctl"
DECK_PRESET = "https://ice5.somafm.com/groovesalad-128-mp3"


class OwnedMpdBackend(MpdBackend):
    def __init__(self, gain, guarded_radio=False):
        self.gain = gain
        if guarded_radio:
            self.required_kinds = (*self.required_kinds, "mpd-guarded-radio")
        self.timeout = 1.0

    def connect(self):
        try:
            return self.gain.connect_owned()
        except (HifiGainError, OSError):
            raise MediaBackendError("BACKEND_OFFLINE", "Dedicated Hi-Fi owner unavailable") from None

    required_kinds = ("mpd-local-track",)


class GuardedDeckPreset(DirectHttpsStreamSource):
    def __init__(self, backend, relay):
        super().__init__(backend)
        self.relay = relay

    def inspect(self, media_ref):
        item = super().inspect(media_ref)
        if item["ref"]["id"] != DECK_PRESET:
            raise MediaBackendError("UNSUPPORTED", "Only the built-in Deck preset is admitted")
        return item

    def prepare(self, media_ref):
        item = self.inspect(media_ref)
        return {"requiredKind": "mpd-guarded-radio", "uri": self.relay.register(DECK_PRESET),
                "item": item}


class OwnedLocalController(MediaController):
    def __init__(self, backend, dedicated_gain, radio_relay=None, *, music=None, deck_out=None, optical_take=None):
        super().__init__(backend=backend, dedicated_gain=dedicated_gain, radio_relay=radio_relay)
        self.allowed = {"local-mpd"}
        self.deck_out = deck_out
        self.optical_take = optical_take
        self.optical_take_deadline = 0
        self.folder_catalog = OwnedFolderCatalog(backend, music) if music is not None else None
        if self.folder_catalog is not None:
            self.sources["local-mpd"] = self.folder_catalog
        if radio_relay is not None:
            self.allowed.update(("radio-browser", "direct-stream"))
            self.sources["direct-stream"] = GuardedDeckPreset(backend, radio_relay)

    def tick_optical_take(self):
        lease = self.optical_take
        if lease and lease.ticket:
            if lease.expire_if_changed() or time.monotonic() > self.optical_take_deadline:
                lease.eject()

    def exchange_optical_take(self, args):
        lease = self.optical_take
        action = args.get("action")
        if lease and action in ("reserve-cdr", "write-cdr", "written-cdr-status"):
            expected = ({"action"} if action == "reserve-cdr" else
                        {"action","instance"} if action == "written-cdr-status" else
                        {"action","instance","path","folder","identity"})
            if set(args) != expected or not all(isinstance(args[k],str) and 0 < len(args[k]) <= 4096 for k in expected-{"action"}):
                raise MediaBackendError("INVALID_REQUEST", "EXACT DATA CD-R REQUEST REQUIRED")
            try:
                self.tick_optical_take()
                if self.loaded or self.owned_active:
                    raise ValueError("OPTICAL BUSY")
                if action == "reserve-cdr":
                    return {"instance":lease.reserve_write()}
                if action == "written-cdr-status":
                    return {"receipt":lease.written_status(args["instance"])}
                return {"receipt":lease.write_cdr(args["instance"],args["path"],args["folder"],args["identity"])}
            except (OSError,ValueError,EOFError,subprocess.SubprocessError) as exc:
                raise MediaBackendError("OPTICAL_WRITE_REFUSED", str(exc) if type(exc) is ValueError else "EXACT DATA CD-R WRITE FAILED") from None
        if not lease or action not in ("seat","seat-written-cdr", "seat-shelf-mp3", "seat-shelf-audio", "status", "play", "pause", "stop", "rewind5", "forward5", "seek-cue", "eject"):
            raise MediaBackendError("OPTICAL_TAKE_UNAVAILABLE", "Prepare a fresh Optical Line Out for PX-7 discs")
        expected = ({"action", "uri", "identity"} if action == "seat" else {"action","receipt"} if action == "seat-written-cdr" else
                    {"action", "path", "folder", "identity"} if action in ("seat-shelf-mp3", "seat-shelf-audio") else
                    {"action", "ticket", "positionMs"} if action == "seek-cue" else {"action", "ticket"})
        if set(args) != expected:
            raise MediaBackendError("INVALID_REQUEST", "Exact recorder disc arguments required")
        try:
            self.tick_optical_take()
            if action in ("seat", "seat-written-cdr", "seat-shelf-mp3", "seat-shelf-audio"):
                if self.loaded or self.owned_active or action != "seat-written-cdr" and not all(isinstance(args[k],str) and 0 < len(args[k]) <= 4096
                                                            for k in expected - {"action"}):
                    raise ValueError("OPTICAL ALREADY HAS A DISC OR THE TAKE IS UNKNOWN")
                if action == "seat":
                    lease.seat(args["uri"], args["identity"])
                elif action == "seat-written-cdr":
                    lease.seat_written(args["receipt"])
                elif action == "seat-shelf-mp3":
                    lease.seat_shelf_mp3(args["path"], args["folder"], args["identity"])
                else:
                    lease.seat_shelf_audio(args["path"], args["folder"], args["identity"])
            else:
                if not lease.ticket or args["ticket"] != list(lease.ticket):
                    raise ValueError("OPTICAL TAKE SEAT IS NO LONGER CURRENT")
                if action == "play":
                    lease.play(lease.ticket)
                elif action in ("pause", "stop", "rewind5", "forward5"):
                    lease.transport(lease.ticket, action)
                elif action == "seek-cue":
                    lease.seek_cue(lease.ticket,args["positionMs"])
                elif action == "eject":
                    lease.eject()
            self.optical_take_deadline = time.monotonic() + 6
            state = lease.backend.observe() if lease.ticket else {"state":"stop"}
            current_position=optical_position(state) if lease.ticket and lease._is_current(state) and lease._exact() else None
            return {"ticket": list(lease.ticket) if lease.ticket else None, "state":state["state"],
                    **(current_position or {"positionMs":None,"durationMs":None})}
        except (OSError, ValueError, EOFError, subprocess.SubprocessError) as exc:
            raise MediaBackendError("OPTICAL_TAKE_REFUSED", str(exc) if type(exc) is ValueError
                                    else "THE EXACT PX-7 TAKE COULD NOT BE OPENED") from None

    def eject_library_cassette(self, args):
        """Stop and unload exactly one verified local cue, not the player."""
        catalog = self.folder_catalog
        target = args.get("expectedLoaded")
        expected = args.get("expectedController")
        if (set(args) != {"folder", "expectedLoaded", "expectedController"}
                or not catalog or self.optical_take is not None or "radio-browser" in self.allowed
                or self.dedicated_gain is None or catalog.state != "ready"
                or args.get("folder") != str(catalog.active)
                or not isinstance(expected, dict) or type(expected.get("generation")) is not int
                or expected != {"ownerEpoch": self.owner_epoch, "generation": self.generation}
                or not isinstance(target, dict) or set(target) != {"queueId", "ref"}
                or not isinstance(target["queueId"], str) or not target["queueId"].isdecimal()
                or type(target["ref"]) is not dict
                or target["ref"].get("source") != "local-mpd" or target["ref"].get("kind") != "track"):
            raise MediaBackendError("STALE_TAPE_A", "The selected Library cassette is no longer current")

        loaded = self.loaded
        backend = self.backends["mpd"]
        if (not loaded or loaded.get("ref") != target["ref"] or loaded.get("queueId") != target["queueId"]
                or loaded.get("backend") != backend.id or self.active_backend != backend.id
                or not self._queue_matches(backend, loaded)):
            raise MediaBackendError("STALE_TAPE_A", "The exact Library cue is no longer owned")
        catalog.cassette_ref(target["ref"])
        prior = backend.observe()
        if prior.get("state") in ("play", "pause"):
            current = prior.get("current") or {}
            if (self.owned_active_id != target["queueId"] or self.owned_active != loaded
                    or str(current.get("queueId", "")) != target["queueId"] or current.get("ref") != target["ref"]):
                raise MediaBackendError("OTHER_LIBRARY_PLAYBACK", "Only the exact loaded cassette can be stopped")
            backend.transport("stop", None)
        observed = backend.observe()
        if (observed.get("state") not in ("stop", "unloaded") or self.loaded is not loaded
                or not self._queue_matches(backend, loaded)):
            raise MediaBackendError("TAPE_A_STOP_UNCONFIRMED", "The exact cassette stop could not be confirmed")
        backend.remove(target["queueId"])
        self.loaded = None
        if self.owned_active_id == target["queueId"]:
            self.owned_active_id = None
            self.owned_active = None
        if self.owned_active_id is None:
            self.active_backend = None
        self._advance()
        return {"ejected": target, "commandIssued": True, "session": self._session()}

    def play_library_cassette(self, args):
        """Only explicit Play may select or resume one cue from this exact cassette."""
        catalog = self.folder_catalog
        expected = args.get("expectedController")
        if (set(args) != {"folder", "expectedController"} or not catalog
                or self.optical_take is not None or "radio-browser" in self.allowed
                or catalog.state != "ready" or args.get("folder") != str(catalog.active)
                or not isinstance(expected, dict) or type(expected.get("generation")) is not int
                or expected != {"ownerEpoch": self.owner_epoch, "generation": self.generation}):
            raise MediaBackendError("STALE_TAPE_A", "This cassette is not the exact active Library")
        backend = self.backends["mpd"]
        loaded = self.loaded
        try:
            if (not loaded or loaded.get("backend") != backend.id or self.active_backend != backend.id
                    or not self._queue_matches(backend, loaded)):
                raise MediaBackendError("NO_EXACT_CUE", "No current cue for this cassette")
            catalog.cassette_ref(loaded["ref"])
        except MediaBackendError:
            loaded = None
        prior = backend.observe()
        if prior.get("state") in ("play", "pause"):
            current = prior.get("current") or {}
            if (loaded is None or self.owned_active != loaded
                    or str(current.get("queueId", "")) != loaded["queueId"]
                    or current.get("ref") != loaded["ref"]):
                raise MediaBackendError("OTHER_LIBRARY_PLAYBACK", "Stop the other playback before playing this cassette")
        elif prior.get("state") not in ("stop", "unloaded"):
            raise MediaBackendError("PLAY_NOT_CONFIRMED", "Current Library transport could not be verified")
        if loaded is None:
            # Preserve the user's queue. PLAY targets just the new verified cue,
            # never MPD's default resume position or a previous cassette.
            loaded = super().dispatch("load", {"ref": catalog.first_cassette_ref()})["loaded"]
            queued = [row["ref"] for row in backend.queue() if str(row.get("queueId")) == loaded["queueId"]]
            if len(queued) != 1 or catalog.cassette_ref(queued[0]) != catalog.cassette_ref(loaded["ref"]):
                raise MediaBackendError("CASSETTE_CUE_UNVERIFIED", "MPD did not queue the exact cassette file")
            if queued[0] != loaded["ref"]:
                # Keep the exact observed queue identity after canonical
                # same-file verification. Existing transport stays strict.
                loaded = {**loaded, "ref": queued[0], "item": {**loaded["item"], "ref": queued[0]}}
                self.loaded = loaded
                self._save_intent()
        result = super().dispatch("play", {"expectedLoaded": {
            "queueId": loaded["queueId"], "ref": loaded["ref"]}})
        return {"loaded": loaded, **result}

    def seek_library_optical_cue(self,args):
        if (self.optical_take is None or self.optical_take.ticket or self.dedicated_gain is None
                or set(args)!={"expectedController","expectedLoaded","positionMs"}
                or args["expectedController"]!={"ownerEpoch":self.owner_epoch,"generation":self.generation}
                or type(args["expectedController"].get("generation")) is not int):
            raise MediaBackendError("STALE_OPTICAL_CUE", "Exact Optical owner required")
        target=args["expectedLoaded"]
        own=self.owned_active
        if (not isinstance(target,dict) or set(target)!={"queueId","ref"} or not own
                or own.get("queueId")!=target["queueId"] or own.get("ref")!=target["ref"]
                or not self.loaded or self.loaded.get("queueId")!=target["queueId"]
                or self.loaded.get("ref")!=target["ref"] or target["ref"].get("source")!="local-mpd"):
            raise MediaBackendError("STALE_OPTICAL_CUE", "Exact seated active media required")
        backend=self._verify_current_ownership()
        def matches(state):
            current=state.get("current") or {}
            return current.get("ref")==target["ref"] and self._queue_matches(backend,own)
        try:
            actual=seek_optical_owned(backend,target["queueId"],args["positionMs"],matches)
        except ValueError as exc:
            raise MediaBackendError("OPTICAL_CUE_REFUSED",str(exc)) from None
        self._advance()
        return {"commandIssued":True,"session":self._session(),**actual}

    def dispatch(self, op, args=None):
        args = {} if args is None else args
        if not isinstance(args, dict):
            raise MediaBackendError("INVALID_REQUEST", "Expected object")
        if op == "library_cassette_eject":
            return self.eject_library_cassette(args)
        if op == "library_cassette_play":
            return self.play_library_cassette(args)
        if op == "optical_take":
            return self.exchange_optical_take(args)
        if op == "optical_cue_seek":
            return self.seek_library_optical_cue(args)
        # The seated take exclusively owns playback, not the private MPD
        # software line level. Gain still requires the exact owner epoch
        # in MediaController and never touches any other queue or sink.
        if self.optical_take and self.optical_take.ticket and op not in ("health", "sources", "snapshot", "hifi_gain_read", "hifi_gain_set"):
            raise MediaBackendError("OPTICAL_TAKE_SEATED", "Eject the PX-7 disc first")
        ref = args.get("ref") or {}
        if (not isinstance(ref, dict)
                or ref.get("source", "local-mpd") not in tuple(self.allowed)
                or args.get("source", "local-mpd") not in tuple(self.allowed)
                or args.get("client", "default") != "default"
                or op in ("audio_evidence", "list")
                or args.get("autoplay", False) is not False):
            raise MediaBackendError("UNSUPPORTED", "Source/action not admitted to this independent Deck owner")
        if op == "sources":
            return {"sources": [self.sources[source].describe() for source in sorted(self.allowed)]}
        if op == "library_px6_deck_out":
            from hifi_library_px6 import LibraryPx6Patch
            if not isinstance(self.deck_out, LibraryPx6Patch):
                raise MediaBackendError("UNSUPPORTED", "Library was not started in PX-6 LIB mode")
            try:
                return self.deck_out.exchange(args)
            except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
                raise MediaBackendError("PATCH_UNAVAILABLE", str(error) if type(error) is ValueError
                                        else "Exact Library speaker route is unavailable") from None
        if op == "library_deck_out":
            from hifi_library_px6 import LibraryPx6Patch
            if isinstance(self.deck_out, LibraryPx6Patch):
                raise MediaBackendError("UNSUPPORTED", "Use the exact PX-6 LIB path for this player")
            action = args.get("action")
            expected = {"status": {"action"}, "attach": {"action", "ticket", "socket"},
                        "renew": {"action", "ticket"}, "release": {"action", "ticket"}}
            if action not in expected or set(args) != expected[action]:
                raise MediaBackendError("INVALID_REQUEST", "Invalid Deck Out action")
            if self.deck_out is None:
                raise MediaBackendError("UNSUPPORTED", "Library was not started in Deck Out mode")
            try:
                if action == "attach":
                    self.deck_out.attach(args["socket"], args["ticket"])
                elif action == "renew":
                    self.deck_out.renew(args["ticket"])
                elif action == "release":
                    self.deck_out.release(args["ticket"])
                return self.deck_out.status()
            except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
                raise MediaBackendError("PATCH_UNAVAILABLE", str(error) if type(error) is ValueError
                                        else "Exact Deck Out route is unavailable") from None
        catalog = self.folder_catalog
        if op == "library_folder_set":
            if catalog is None or set(args) != {"folder"}:
                raise MediaBackendError("UNSUPPORTED", "Folder handoff requires the dedicated Library owner")
            catalog.request_folder(args["folder"])
            return {"libraryFolder": catalog.status()}
        if op == "library_favorite_play":
            if catalog is None or set(args) != {"folder", "file"}:
                raise MediaBackendError("UNSUPPORTED", "Favorites require the dedicated Library owner")
            if (catalog.state != "ready" or catalog.tracks is None
                    or str(catalog.active) != args["folder"]):
                raise MediaBackendError("LIBRARY_FOLDER_CHANGED", "The saved folder is not the active Library")
            ref = {"source": "local-mpd", "kind": "track", "id": args["file"]}
            catalog.inspect(ref)
            loaded = super().dispatch("load", {"ref": ref})["loaded"]
            played = super().dispatch("play", {"expectedLoaded": {
                "queueId": loaded["queueId"], "ref": loaded["ref"]}})
            return {"loaded": loaded, **played}
        if catalog and op in ("snapshot", "search") and catalog.collect():
            result = catalog.search("")
            self.browse_context = {"source": "local-mpd", "query": "", **result}
            self.selection = None
            self._advance()
        result = super().dispatch(op, args)
        if catalog and op == "snapshot":
            result["libraryFolder"] = catalog.status()
        if op == "snapshot" and self.optical_take is not None:
            try:
                result["opticalTakeReady"] = (not self.loaded and not self.owned_active
                                              and self.optical_take.can_seat())
            except (OSError, MediaBackendError):
                result["opticalTakeReady"] = False
        return result


def strict_mpd_env(root, serial, base=None, *, output_name=OUTPUT_NAME):
    if output_name not in (OUTPUT_NAME, WEATHER_OUTPUT_NAME, DECK_RADIO_OUTPUT_NAME, OPTICAL_OUTPUT_NAME):
        raise ValueError("Unrecognized independent output identity")
    # For the MPD child only. The native PipeWire stream sees these properties
    # before WirePlumber links it, including on any attempted reopen.
    config_home = root / "pw-config"
    rules = config_home / "pipewire/client.conf.d"
    rules.mkdir(parents=True)
    (rules / "90-hifi-strict.conf").write_text(f"""stream.rules = [
        {{ matches = [ {{ node.name = "mpd.{output_name}" }} ]
          actions = {{ update-props = {{
            target.object = "{serial}"
            node.dont-fallback = true
            node.dont-reconnect = true
            node.dont-move = true
          }} }} }}
    ]\n""", encoding="utf-8")
    env = {key: value for key, value in (os.environ if base is None else base).items()
           if not key.startswith("PIPEWIRE_CONFIG_") and key != "PIPEWIRE_PROPS"}
    env["XDG_CONFIG_HOME"] = str(config_home)
    return env


def peer(path: Path) -> tuple[int, int]:
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as client:
        client.settimeout(0.5)
        client.connect(str(path))
        return struct.unpack("3i", client.getsockopt(socket.SOL_SOCKET,
            socket.SO_PEERCRED, struct.calcsize("3i")))[:2]


def owned_socket(path: Path) -> tuple[int, int]:
    info = path.lstat()
    if not stat.S_ISSOCK(info.st_mode) or info.st_uid != os.getuid():
        raise RuntimeError("PipeWire socket is not a local user-owned socket")
    return info.st_dev, info.st_ino


def pipewire_executable(pid: int) -> bool:
    try:
        return os.path.samefile(f"/proc/{pid}/exe", PIPEWIRE)
    except (FileNotFoundError, ProcessLookupError, PermissionError):
        return False


def service_properties(runtime: Path, unit: str, *fields: str) -> dict[str, str]:
    env = {"PATH": "/usr/bin", "LC_ALL": "C", "XDG_RUNTIME_DIR": str(runtime),
           "DBUS_SESSION_BUS_ADDRESS": f"unix:path={runtime}/bus"}
    reply = subprocess.run([SYSTEMCTL, "--user", "--no-pager", "show",
                            *["--property=" + field for field in fields], unit],
                           env=env, capture_output=True, text=True, timeout=2, check=True)
    result = {}
    for line in reply.stdout.splitlines():
        key, sep, value = line.partition("=")
        if sep:
            if key == "Listen" and key in result:
                result[key] += "\n" + value
            elif key not in result:
                result[key] = value
            else:
                raise RuntimeError("Ambiguous PipeWire service identity")
    return result


def listener_inode(path: Path) -> str:
    # /proc/net/unix reports kernel socket inodes, not the filesystem inode
    # above. Require exactly one STREAM listener (not an accepted connection)
    # under the name that systemd bound.
    with open("/proc/net/unix", encoding="utf-8", errors="replace") as table:
        rows = [line.rstrip("\n").split(None, 7) for line in table]
    matches = [fields[6] for fields in rows if len(fields) == 8
               and fields[7] == str(path) and fields[3:6] == ["00010000", "0001", "01"]]
    if len(matches) != 1:
        raise RuntimeError("Expected one PipeWire listening socket")
    return "socket:[" + matches[0] + "]"


def activated_pipewire(runtime: Path, creator: tuple[int, int]) -> tuple[int, ...]:
    # SO_PEERCRED identifies who called listen(), which on the stock user unit
    # is systemd. Establish that it is this session's real manager and that
    # it handed this exact listening socket to the installed PipeWire binary.
    manager = runtime / "systemd" / "private"
    owned_socket(manager)
    if peer(manager) != creator:
        raise RuntimeError("PipeWire listener is not the user manager's socket")
    sock = service_properties(runtime, "pipewire.socket",
                              "ActiveState", "SubState", "Accept", "Triggers", "Listen")
    svc = service_properties(runtime, "pipewire.service",
                             "ActiveState", "SubState", "TriggeredBy", "MainPID", "ControlGroup")
    path = runtime / "pipewire-0"
    if (sock.get("ActiveState") != "active" or sock.get("SubState") != "running"
            or sock.get("Accept") != "no" or sock.get("Triggers", "").split() != ["pipewire.service"]
            or str(path) + " (Stream)" not in sock.get("Listen", "").splitlines()
            or svc.get("ActiveState") != "active" or svc.get("SubState") != "running"
            or svc.get("TriggeredBy", "").split() != ["pipewire.socket"]):
        raise RuntimeError("PipeWire's activated service is not running with the expected socket")
    pid = int(svc.get("MainPID", "0"))
    if pid <= 1 or pid == creator[0] or not pipewire_executable(pid):
        raise RuntimeError("PipeWire service executable could not be verified")
    with open(f"/proc/{pid}/status", encoding="utf-8") as status:
        process = dict(line.split(":", 1) for line in status if ":" in line)
    if (int(process["PPid"]) != creator[0]
            or [int(value) for value in process["Uid"].split()] != [os.getuid()] * 4):
        raise RuntimeError("PipeWire service is not owned by the expected user manager")
    cgroup = svc.get("ControlGroup", "")
    if not cgroup or f"0::{cgroup}" not in Path(f"/proc/{pid}/cgroup").read_text().splitlines():
        raise RuntimeError("PipeWire service control group changed")
    inode = listener_inode(path)
    with os.scandir(f"/proc/{pid}/fd") as fds:
        for fd in fds:
            try:
                if os.readlink(fd.path) == inode:
                    return pid, int(inode[8:-1]), birth_ticks(pid)
            except FileNotFoundError:
                continue
    raise RuntimeError("PipeWire service does not hold the activated listening socket")


@contextmanager
def pin_graph(runtime: Path, root: Path):
    # Pin the socket inode, not a pathname pointing to a potentially restarted
    # daemon. A Unix socket hard link cannot point to its replacement listener.
    original = runtime / "pipewire-0"
    pin = root / "pipewire-0"
    inode = owned_socket(original)
    os.link(original, pin, follow_symlinks=False)
    if owned_socket(pin) != inode:
        raise RuntimeError("PipeWire socket changed during selection")
    creator = peer(pin)
    pid, uid = creator
    if uid != os.getuid() or pid <= 1:
        raise RuntimeError("The selected graph is not this user's PipeWire daemon")
    direct = pipewire_executable(pid)
    try:
        identity = (pid, birth_ticks(pid)) if direct else activated_pipewire(runtime, creator)
        pidfd = os.pidfd_open(identity[0])
        try:
            verified = ((pid, birth_ticks(pid)) if direct and pipewire_executable(pid)
                        else activated_pipewire(runtime, creator) if not direct else ())
            if (verified != identity or exited(pidfd) or peer(pin) != creator
                    or owned_socket(original) != inode or owned_socket(pin) != inode):
                raise RuntimeError("PipeWire owner changed during selection")
        except BaseException:
            os.close(pidfd)
            raise
    except (OSError, KeyError, ValueError, RuntimeError, subprocess.SubprocessError) as exc:
        raise RuntimeError("Can't verify the PipeWire output service; check PipeWire and reopen OUT. "
                           + str(exc)) from exc
    try:
        yield pidfd
    finally:
        os.close(pidfd)


def selected_sink(env, name: str, serial: int) -> None:
    if not 0 < serial < (1 << 64):
        raise RuntimeError("Expected an exact positive PipeWire object.serial")
    report = subprocess.run([PW_DUMP], env=env, capture_output=True,
                            timeout=3, check=True)
    if len(report.stdout) > 8 * 1024 * 1024:
        raise RuntimeError("PipeWire inventory exceeds the owner limit")
    matches = []
    for entry in json.loads(report.stdout):
        if entry.get("type") != "PipeWire:Interface:Node":
            continue
        props = (entry.get("info") or {}).get("props") or {}
        if props.get("media.class") == "Audio/Sink" and props.get("node.name") == name:
            matches.append(props.get("object.serial"))
    if len(matches) != 1 or type(matches[0]) is not int or matches[0] != serial:
        raise RuntimeError("Selected PipeWire output is missing, ambiguous or changed")


@contextmanager
def owner_socket(destination: Path):
    prepare_directory(destination)
    fd = os.open(destination.with_suffix(".lock"), os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600)
    try:
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o077:
            raise RuntimeError("Invalid dedicated owner lock")
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise RuntimeError("DEDICATED PLAYER ALREADY RUNNING // EXISTING PLAYBACK UNCHANGED") from None
        # Do not replace an existing socket or process, even if another app
        # claims it is stale. The normal shared controller is a distinct path.
        if os.path.lexists(destination):
            raise RuntimeError("Dedicated owner socket is already present; not replacing it")
        yield
    finally:
        os.close(fd)


def exited(pidfd: int) -> bool:
    return bool(select.select([pidfd], [], [], 0)[0])


OPTICAL_BUS = "post-apollo-hifi-optical-line-out"

def run(music: Path, name: str, serial: int, guarded_radio=False, use_deck_out=False, use_px6_lib=False, *, optical=False, recorder_root=None, use_speaker_aux=False) -> None:
    if use_speaker_aux and (guarded_radio or use_deck_out or use_px6_lib or optical or recorder_root is not None
                            or not name or serial is None):
        raise RuntimeError("Choose only the explicit Library speaker/AUX mode and one exact speaker")
    speaker_selection = (name, serial) if use_speaker_aux else None
    if optical and (guarded_radio or use_deck_out or use_px6_lib or name is not None or serial is not None):
        raise RuntimeError("Optical Line Out is isolated and cannot target another output")
    if (music is None and not optical) or (music is not None and music.resolve(strict=True) in (Path("/"), Path.home().resolve(strict=True))):
        raise RuntimeError("Choose a music subfolder, not the whole home directory")
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    info = runtime.lstat()
    if (runtime.resolve(strict=True) != runtime or not stat.S_ISDIR(info.st_mode)
            or info.st_uid != os.getuid() or info.st_mode & 0o077):
        raise RuntimeError("Expected an absolute private XDG_RUNTIME_DIR")
    role = "owned-optical" if optical else "owned-hifi"
    destination = default_socket().with_name(role + ".sock")
    output_name = OPTICAL_OUTPUT_NAME if optical else OUTPUT_NAME
    with owner_socket(destination), tempfile.TemporaryDirectory(prefix=role + "-", dir=runtime) as temp:
        root = Path(temp)
        (root / "playlists").mkdir()
        if music is None:
            music = root / "empty-catalog"
            music.mkdir(mode=0o700)
        config = root / CONFIG_NAME
        base = {"PATH": "/usr/bin", "HOME": str(root), "XDG_RUNTIME_DIR": str(runtime),
                "PIPEWIRE_RUNTIME_DIR": str(root), "PIPEWIRE_REMOTE": "pipewire-0",
                "LC_ALL": "C.UTF-8"}
        graph = Graph(base)
        bus_name = (OPTICAL_BUS if optical else "post-apollo-hifi-library-speaker-source"
                    if use_speaker_aux else DECK_OUT)
        with pin_graph(runtime, root) as pidfd, (deck_bus(graph, bus_name=bus_name)
                           if optical or use_deck_out or use_px6_lib or use_speaker_aux else nullcontext()) as provision:
            if speaker_selection:
                selected_sink(base,*speaker_selection)
            bridge = None
            if use_px6_lib:
                from hifi_library_px6 import LibrarySpeakerBridge, LibraryPx6Patch
                bridge = LibrarySpeakerBridge(runtime)
                bridge.verify_output(graph.snapshot())
            if provision:
                name, serial = bus_name, graph_serial(provision[0])
            selected_sink(base, name, serial)
            config.write_text(dedicated_config(root, target=name, music=music, output_name=output_name), encoding="utf-8")
            config.chmod(0o600)
            mpd = subprocess.Popen([str(MPD), "--no-daemon", str(config)],
                env=strict_mpd_env(root, serial, base, output_name=output_name), stdin=subprocess.DEVNULL)
            relay = RadioStreamRelay() if guarded_radio else None
            deck_out = speaker_aux = None
            try:
                if speaker_selection:
                    from hifi_speaker_aux_feed import SpeakerAuxFeed
                    speaker_aux = SpeakerAuxFeed(graph,provision,mpd,speaker_name=speaker_selection[0],
                        speaker_serial=speaker_selection[1],manifest=destination.with_suffix(".aux-audio.json"))
                deck_out = (LibraryPx6Patch(graph, *provision, mpd, speaker_bridge=bridge) if bridge is not None
                            else LibraryDeckOut(graph, *provision, mpd) if provision and not optical and not use_speaker_aux else None)
                for _ in range(100):
                    if exited(pidfd) or mpd.poll() is not None:
                        raise RuntimeError("Dedicated daemon or PipeWire stopped")
                    if (root / SOCKET_NAME).is_socket():
                        break
                    time.sleep(0.03)
                else:
                    raise RuntimeError("Dedicated MPD did not start")
                gain = DedicatedHifiGain(root, mpd, target=name, music=music, output_name=output_name)
                backend = OwnedMpdBackend(gain, guarded_radio)
                backend.command("update")  # indexes only the explicitly selected local directory
                export = (publish_owned_audio_output(destination.with_suffix(".audio.json"),
                                                     "optical:line-out", provision[0])
                          if optical else nullcontext())
                optical_take = None
                if optical and recorder_root is not None:
                    from optical_take_lease import OpticalTakeLease
                    optical_take = OpticalTakeLease(backend,recorder_root,root)
                controller = OwnedLocalController(backend=backend, dedicated_gain=gain, radio_relay=relay,
                                                  music=music, deck_out=deck_out, optical_take=optical_take)
                with export, HiFiServer(str(destination), controller) as server:
                    os.chmod(destination, 0o600)
                    identity = owned_socket(destination)
                    server.timeout = 0.20
                    print("HI-FI DEDICATED OWNER // READY // " + ("GUARDED DECK RADIO" if relay else "LOCAL ONLY"), flush=True)
                    print(f"HI-FI OWNER PEER {os.getpid()}:{birth_ticks(os.getpid())}", flush=True)
                    try:
                        while not exited(pidfd) and mpd.poll() is None:
                            server.handle_request()
                            controller.tick_optical_take()
                            if deck_out:
                                deck_out.tick()
                            if speaker_aux:
                                speaker_aux.tick()
                    finally:
                        try:
                            if owned_socket(destination) == identity:
                                destination.unlink()
                        except FileNotFoundError:
                            pass
            finally:
                if speaker_aux:
                    speaker_aux.close()
                if deck_out:
                    deck_out.unpatch()
                if relay is not None:
                    relay.close()
                if mpd.poll() is None:
                    mpd.terminate()
                    try:
                        mpd.wait(timeout=2)
                    except subprocess.TimeoutExpired:
                        mpd.kill()
                        mpd.wait()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run", action="store_true", help="Explicitly run the separate local owner")
    parser.add_argument("--guarded-deck-radio", action="store_true",
                        help="Opt in to Deck Radio and the exact built-in preset through the guarded relay")
    parser.add_argument("--music-directory", type=Path)
    parser.add_argument("--deck-out", action="store_true", help="Explicit opt-in: start local Library into a silent private Deck Out bus")
    parser.add_argument("--px6-lib", action="store_true", help="Explicit opt-in: dedicated Library through Receiver into PX-6 LIB")
    parser.add_argument("--recorder-take-root", type=Path)
    parser.add_argument("--speaker-aux", action="store_true",
                        help="Explicit isolated Library speaker mode, still requires exact --sink-node and --sink-serial")
    parser.add_argument("--optical-line-out", action="store_true",
                        help="Explicit opt-in: separate local Optical player, silent line out only")
    parser.add_argument("--sink-node", help="Exact current PipeWire output node.name")
    parser.add_argument("--sink-serial", type=int, help="Exact current PipeWire output object.serial")
    args = parser.parse_args()
    if not args.run:
        parser.error("requires explicit --run; does not start with the shell")
    if sum((args.deck_out, args.px6_lib, args.speaker_aux, args.optical_line_out)) > 1:
        parser.error("Choose only one Library patch mode")
    if (args.deck_out or args.px6_lib) and (args.guarded_deck_radio or args.sink_node is not None or args.sink_serial is not None):
        parser.error("Deck Out is Library-only and cannot also target an ordinary output")
    if not args.deck_out and not args.px6_lib and not args.optical_line_out and (not args.sink_node or args.sink_serial is None):
        parser.error("choose an exact output or explicitly opt into Deck Out")
    os.umask(0o077)
    def stop(_signal, _frame):
        raise KeyboardInterrupt
    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    try:
        run(args.music_directory, args.sink_node, args.sink_serial, args.guarded_deck_radio, args.deck_out, args.px6_lib, optical=args.optical_line_out, recorder_root=args.recorder_take_root, use_speaker_aux=args.speaker_aux)
    except KeyboardInterrupt:
        return 0
    except (OSError, KeyError, ValueError, RuntimeError, subprocess.SubprocessError) as exc:
        print("HI-FI DEDICATED OWNER // " + str(exc), flush=True)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
