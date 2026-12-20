"""CUE-only command boundary for the already-running PX-6 owner."""
import json
import os
import re
import socket
import struct
import subprocess
import time
from pathlib import Path

from px6_cue_private import OwnedCue

STEREO_OUTPUT = "px6:cue-out"
MONITOR_INPUT = "px6:cue-monitor-in"


class CueControl:
    """One explicit, immutable CUE selection; peer EOF or owner loss retires it."""

    def __init__(self, graph, mix, main):
        self.graph, self.mix, self.main = graph, mix, main
        self.path = Path(mix.session.directory) / "cue.sock"
        self.listener = self.client = self.route = self.identity = None
        self.deadline = 0

    def __enter__(self):
        self.listener = socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET)
        try:
            self.listener.bind(str(self.path))
        except BaseException:
            self.listener.close()
            raise
        try:
            entry = self.path.lstat()
            self.identity = (entry.st_dev, entry.st_ino)
            self.path.chmod(0o600)
            self.listener.listen(1)
            self.listener.setblocking(False)
        except BaseException:
            self.__exit__()
            raise
        return self

    def release(self):
        if self.route is not None:
            self.route.__exit__()
            self.route = None
        if self.client is not None:
            self.client.close()
            self.client = None

    def __exit__(self, *_):
        self.release()
        if self.listener is not None:
            self.listener.close()
            self.listener = None
        try:
            entry = self.path.lstat()
            if (entry.st_dev, entry.st_ino) == self.identity:
                self.path.unlink()
        except FileNotFoundError:
            pass

    def reply(self, ok):
        self.client.send(json.dumps({"ok": ok}, separators=(",", ":")).encode())

    def request(self, raw):
        data = json.loads(raw)
        if (type(data) is not dict or set(data) != {"socket", "monitor", "ticket", "outputSerial", "source", "tracks", "level"}
                or data["socket"] != STEREO_OUTPUT or data["monitor"] != MONITOR_INPUT
                or type(data["ticket"]) is not str or not re.fullmatch(r"[0-9a-f]{32}", data["ticket"])
                or type(data["tracks"]) is not list or len(data["tracks"]) > 6
                or any(type(track) is not str for track in data["tracks"])):
            raise ValueError("Invalid explicit PX-6 CUE selection")
        return OwnedCue(self.graph, self.mix, self.main, output_serial=data["outputSerial"],
                        source=data["source"], tracks=data["tracks"], level=data["level"])

    def tick(self):
        """Driven by the existing PX-6 owner clock; never stops MAIN."""
        try:
            if self.client is None:
                try:
                    client, _ = self.listener.accept()
                except BlockingIOError:
                    return
                _, uid, _ = struct.unpack("3i", client.getsockopt(
                    socket.SOL_SOCKET, socket.SO_PEERCRED, struct.calcsize("3i")))
                if uid != os.getuid():
                    client.close()
                    return
                self.client = client
                self.client.setblocking(False)
                self.deadline = time.monotonic() + 2
            try:
                packet = self.client.recv(2049)
            except BlockingIOError:
                if self.route is not None:
                    if not self.route.ready():
                        self.release()
                elif time.monotonic() > self.deadline:
                    self.release()
                return
            if not packet:
                self.release()
                return
            if self.route is not None or len(packet) > 2048:
                raise ValueError("Only one CUE assignment per lease")
            self.route = self.request(packet)
            self.route.__enter__()
            # Detect a peer disappearing during registration before success.
            try:
                self.client.recv(1, socket.MSG_PEEK)
            except BlockingIOError:
                self.reply(True)
            else:
                self.release()
        except (OSError, RuntimeError, ValueError, TypeError, subprocess.SubprocessError):
            if self.client is not None:
                try:
                    self.reply(False)
                except OSError:
                    pass
            self.release()
