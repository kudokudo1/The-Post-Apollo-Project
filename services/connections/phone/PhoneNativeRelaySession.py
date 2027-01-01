"""Host-private native notification relay exchange; not a grant or listener.

The installed protected Phone gateway must authenticate this exact socket
peer's release, process, seat, enrolled route and current independent C3e
history before submitting a custodian challenge. This component has no key
store, signer, deployment, permission API or provider Send.
"""
from dataclasses import dataclass, field
import json
import os
import re
import socket
import struct
import sys

from PhoneNotificationBinding import HEX64, parse_binding
from BlueFerryHostReadPort import _owner_valid
from BlueFerrySocialProjection import PROFILE

# Reuse the existing canonical kernel evidence primitives, not TimeW's
# purpose or any of its protected admission/consent/recovery decisions.
from services.connections.ConnectionsTimeWNativePacketObservation import (
    SO_PEERPIDFD, _live, _discard_unexpected_rights, ObservationHold,
)

SCHEMA = "post-apollo.phone.native-notification-relay.v1"
HOST_SOCKET = "/run/post-apollo/phone/notification-relay-v1.sock"
HEX32 = re.compile(r"[0-9a-f]{32}\Z")
CREDS = struct.Struct("=3i")
MAX_PACKET = 16384


class RelayRefused(ValueError):
    pass


def _deny():
    raise RelayRefused("PHONE_NATIVE_RELAY_HOLD")


def _pairs(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            _deny()
        result[key] = value
    return result


def _canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=False,
                      allow_nan=False).encode("utf-8") + b"\n"


def _parse(raw):
    try:
        if type(raw) is not bytes or not 0 < len(raw) <= MAX_PACKET:
            _deny()
        value = json.loads(raw.decode("utf-8"), object_pairs_hook=_pairs,
                           parse_constant=lambda _: _deny())
        if type(value) is not dict or _canonical(value) != raw:
            _deny()
        return value
    except (ValueError, UnicodeError, RecursionError, TypeError):
        _deny()


@dataclass(frozen=True, slots=True, repr=False)
class PrivateRelayRequest:
    request_id: str
    notification_id: int
    token: str = field(repr=False)
    profile: str = field(repr=False)
    provider_owner: str = field(repr=False)
    server_owner: str = field(repr=False)


def parse_request(raw):
    value = _parse(raw)
    if (set(value) != {"schema", "requestId", "kind", "notificationId", "token",
                      "profile", "providerOwner", "serverOwner"}
            or value["schema"] != SCHEMA or value["kind"] != "REQUEST"
            or type(value["requestId"]) is not str or not HEX32.fullmatch(value["requestId"])
            or type(value["notificationId"]) is not int or not 0 < value["notificationId"] < 2**32
            or type(value["token"]) is not str or not HEX64.fullmatch(value["token"])
            or type(value["profile"]) is not str or not PROFILE.fullmatch(value["profile"])
            or not _owner_valid(value["providerOwner"]) or not _owner_valid(value["serverOwner"])
            or value["providerOwner"] == value["serverOwner"]):
        _deny()
    return PrivateRelayRequest(value["requestId"], value["notificationId"], value["token"],
                               value["profile"], value["providerOwner"], value["serverOwner"])


class PrivateRelaySession:
    """One accepted, bounded Linux SEQPACKET exchange; observations only.

    Caller passes an already accepted connection (SO_PASSCRED enabled before
    acceptance/first packet). The exact kernel-origin pidfd and each packet's
    SCM_CREDENTIALS are checked, never caller-supplied PID or UID. The caller
    owns independent authentication; these observations do not grant access.
    """

    def __init__(self, conn):
        self._pidfd = None
        self._request = None
        self._challenge = None
        self._finished = False
        if (sys.platform != "linux" or type(conn) is not socket.socket
                or conn.family != socket.AF_UNIX or (conn.type & 15) != socket.SOCK_SEQPACKET
                or type(conn.gettimeout()) not in (float, int)
                or not 0 < conn.gettimeout() <= 5
                or conn.getsockopt(socket.SOL_SOCKET, socket.SO_PASSCRED) != 1):
            _deny()
        self._conn = conn
        try:
            self._pidfd = struct.unpack("=i", conn.getsockopt(socket.SOL_SOCKET, SO_PEERPIDFD, 4))[0]
            self._peer = CREDS.unpack(conn.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, CREDS.size))
            if not self.peer_current() or self._peer[0] <= 1 or self._peer[1] < 0 or self._peer[2] < 0:
                _deny()
        except BaseException:
            self.close()
            _deny()

    @property
    def kernel_peer(self):
        """Actual PID, UID, GID; no signed host/seat authority."""
        if not self.peer_current():
            _deny()
        return self._peer

    def peer_current(self):
        try:
            return (self._pidfd is not None and _live(self._pidfd)
                    and CREDS.unpack(self._conn.getsockopt(socket.SOL_SOCKET,
                         socket.SO_PEERCRED, CREDS.size)) == self._peer)
        except (OSError, ValueError, struct.error, AttributeError):
            return False

    def close(self):
        self._finished = True
        if self._pidfd is not None:
            fd, self._pidfd = self._pidfd, None
            os.close(fd)

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.close()

    def _read(self):
        if self._finished or not self.peer_current() or not hasattr(socket, "MSG_CMSG_CLOEXEC"):
            _deny()
        try:
            payload, controls, flags, _ = self._conn.recvmsg(
                MAX_PACKET + 1, socket.CMSG_SPACE(CREDS.size) + socket.CMSG_SPACE(64),
                socket.MSG_CMSG_CLOEXEC)
            # Exact existing descriptor cleanup, even on malformed packet.
            _discard_unexpected_rights(controls)
            if (flags & (socket.MSG_TRUNC | socket.MSG_CTRUNC)
                    or not 0 < len(payload) <= MAX_PACKET or len(controls) != 1):
                _deny()
            level, kind, data = controls[0]
            if (level != socket.SOL_SOCKET or kind != socket.SCM_CREDENTIALS
                    or len(data) != CREDS.size or CREDS.unpack(data) != self._peer
                    or not self.peer_current()):
                _deny()
            return payload
        except (OSError, ValueError, ObservationHold, struct.error):
            self._finished = True
            _deny()

    def read_request(self):
        if self._request is not None or self._finished:
            _deny()
        try:
            self._request = parse_request(self._read())
            return self._request
        except RelayRefused:
            self._finished = True
            raise

    def send_challenge(self, challenge):
        """Forward an owner-supplied challenge, not issuing independent trust."""
        if (self._request is None or self._challenge is not None or self._finished
                or not self.peer_current() or type(challenge) is not str or not HEX64.fullmatch(challenge)):
            _deny()
        raw = _canonical({"schema": SCHEMA, "kind": "CHALLENGE",
                          "requestId": self._request.request_id, "challenge": challenge})
        try:
            if self._conn.send(raw) != len(raw) or not self.peer_current():
                _deny()
        except (OSError, ValueError):
            self._finished = True
            _deny()
        self._challenge = challenge

    def read_binding(self):
        if self._challenge is None or self._finished:
            _deny()
        try:
            result = _parse(self._read())
            if (result.get("schema") != SCHEMA or result.get("kind") != "OUTCOME"
                    or result.get("requestId") != self._request.request_id):
                _deny()
            fields = {"schema", "requestId", "kind", "state"}
            if result.get("state") == "REFUSED" and set(result) == fields:
                return None
            if result.get("state") != "BINDING_OBSERVED" or set(result) != fields | {"bindingJson"}:
                _deny()
            req = self._request
            binding = parse_binding(result["bindingJson"], notification_id=req.notification_id,
                token=req.token, challenge=self._challenge, profile=req.profile,
                provider_owner=req.provider_owner, server_owner=req.server_owner)
            if binding is None or not self.peer_current():
                _deny()
            return binding
        finally:
            self._finished = True
