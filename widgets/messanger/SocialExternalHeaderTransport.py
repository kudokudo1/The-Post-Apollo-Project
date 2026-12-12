#!/usr/bin/env python3
"""DW7c.3b.3b: opt-in, one-session Social header transport.

No production caller yet. Exact native IPC only; never launches a provider,
clears a global pair, or replays a mutation. Accepts an unpaired V1 slot or
an exact in-process owned legacy transaction; CLI remains unpaired only.
The QML owner remains responsible for context, exclusion and recovery.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
import time

from DiscordGeometry import (
    IPC_COMMAND, SOCIAL_HEADER_RESERVE, OwnedHeaderIPC,
    OwnedHeaderTransaction, header_pair_rect,
)


class OwnerTransport:
    OPS = {
        "NEW": "probe", "PROBED": ("releaseLegacy", "cancelLegacy"),
        "RELEASED": ("redockV2", "cancelLegacy"), "REDOCKED": ("admit", "restoreLegacy"),
        "ACTIVE": ("heartbeat", "revoke"), "REVOKED": "restoreLegacy",
    }

    def __init__(self, *, ipc=None, settle_seconds=.65, legacy_owner=None):
        if legacy_owner is not None and (legacy_owner.reserve != 0 or legacy_owner.state != "ACTIVE"
                                        or (ipc is not None and ipc is not legacy_owner.ipc)):
            raise ValueError("Invalid legacy owner transfer")
        self.legacy_owner = legacy_owner
        self.restored_legacy = None
        self.ipc = (legacy_owner.ipc if legacy_owner is not None else
                    ipc if ipc is not None else OwnedHeaderIPC())
        self.settle_seconds = settle_seconds
        self.tx = None
        self.key = None
        self.sequence = 0
        self.phase = "NEW"

    def _no_pair(self):
        # The capability has already been confirmed on this connection.
        # Only the documented *specific* absence reply is accepted.
        r = self.ipc.request(IPC_COMMAND, "stage_director_social status")
        return (isinstance(r, list) and len(r) == 1 and isinstance(r[0], dict)
                and r[0].get("success") is False
                and r[0].get("error") == "Stage Director Social has no current native pair")

    def _sample(self, top):
        geometry = self.tx._geometry(reserve=top)
        if geometry is None:
            return None
        h, g = geometry
        return dict(open=True, external=True, hostVisible=True, guestVisible=True,
                    hostShell="xdg_shell", guestShell="xdg_shell", host=h, guest=g,
                    epoch=self.tx.epoch, requestId=self.tx.request_id,
                    hostId=self.tx.host_id, guestId=self.tx.guest_id,
                    rail=self.tx.rail, inset=self.tx.inset)

    def _at_envelope(self, envelope, top):
        s = self._sample(top)
        return s if s and s["host"] == envelope.get("host") and s["guest"] == envelope.get("guest") else None

    def _move(self, envelope, source, target):
        # Re-observe the exact source and require no current native pair.
        # Same-UID IPC clients can still race this sequence: this is not
        # an atomic compositor compare-and-swap or a new security boundary.
        if not self._no_pair():
            return None
        s = self._at_envelope(envelope, source)
        if s is None:
            return None
        host = s["host"]
        desired = header_pair_rect(host, self.tx.rail, self.tx.inset)
        if target == 0:
            desired = dict(desired, y=desired["y"]-SOCIAL_HEADER_RESERVE,
                           height=desired["height"]+SOCIAL_HEADER_RESERVE)
        # Only the exact already-docked guest moves. No setup/focus/raise.
        crit = f'[con_id="{self.tx.guest_id}"]'
        cmd = (f'{crit} resize set width {desired["width"]} px height {desired["height"]} px; '
               f'{crit} move absolute position {desired["x"]} px {desired["y"]} px')
        result = self.ipc.request(IPC_COMMAND, cmd)
        if (not isinstance(result, list) or len(result) != 2
                or any(not isinstance(x, dict) or x.get("success") is not True for x in result)):
            return None
        # Wait only for observation, never repeat the command.
        deadline = time.monotonic() + self.settle_seconds
        while True:
            observed = self._sample(target)
            if observed and observed["host"] == host and observed["guest"] == desired:
                return observed if self._no_pair() else None
            if time.monotonic() >= deadline:
                return None
            time.sleep(.02)

    def dispatch(self, op, envelope):
        if not isinstance(envelope, dict):
            return {"operation":op, "ok":False}
        reply = dict(operation=op, ok=False,
                     **{k:envelope.get(k) for k in ("epoch","requestId","sequence")})
        fields = ("epoch","requestId","hostId","guestId","rail","inset")
        key = tuple(envelope.get(k) for k in fields)
        sequence = envelope.get("sequence")
        if (type(sequence) is not int or not self.sequence < sequence < 2**53
                or any(type(v) is not int for v in key)
                or (self.key is not None and key != self.key)):
            return reply
        allowed = self.OPS.get(self.phase, ())
        if op not in ((allowed,) if isinstance(allowed,str) else allowed):
            return reply
        self.sequence = sequence
        try:
            if op == "probe":
                self.tx = OwnedHeaderTransaction(*key, ipc=self.ipc)
                self.key = key
                if self.legacy_owner is None:
                    self.ipc.connect()
                else:
                    legacy = self.legacy_owner
                    if (legacy.host_id, legacy.guest_id, legacy.rail, legacy.inset) != key[2:]:
                        raise ValueError("legacy identity mismatch")
                    if legacy.receipt() is None:
                        raise ValueError("legacy ownership lost")
                s = self._at_envelope(envelope, 0)
                if s is None:
                    raise ValueError("initial geometry")
                if not self.tx._command("supports header-owner-v2"):
                    self.phase = "CLOSED"
                    if self.legacy_owner is None:
                        self.ipc.close()
                    else:
                        # No mutation: return the still-owned original V1.
                        self.restored_legacy = self.legacy_owner
                        self.legacy_owner = None
                    return dict(reply, sample=s, unchanged=True)
                self.phase = "PROBED"
            elif op == "releaseLegacy":
                s = self._at_envelope(envelope, 0)
                if s is None:
                    raise ValueError("legacy geometry changed")
                if self.legacy_owner is not None:
                    ack = self.legacy_owner.receipt()
                    if (ack is None or ack["host"] != s["host"] or ack["guest"] != s["guest"]
                            or not self.legacy_owner.clear(keep_connection=True)):
                        raise ValueError("conditional legacy release uncertain")
                if not self._no_pair():
                    raise ValueError("legacy pair still active or unknown")
                self.phase = "RELEASED"
            elif op == "cancelLegacy":
                s = self._at_envelope(envelope, 0)
                if s is None:
                    raise ValueError("cancel geometry uncertain")
                if self.legacy_owner is not None:
                    if self.phase == "PROBED":
                        ack = self.legacy_owner.receipt()
                        if ack is None or ack["host"] != s["host"] or ack["guest"] != s["guest"]:
                            raise ValueError("cancel ownership uncertain")
                        self.restored_legacy = self.legacy_owner
                    else:
                        if not self._no_pair():
                            raise ValueError("cancel pair uncertain")
                        fresh = OwnedHeaderTransaction(*self.key, ipc=self.ipc, reserve=0)
                        ack = fresh.begin(connected=True)
                        if ack is None or ack["host"] != s["host"] or ack["guest"] != s["guest"]:
                            raise ValueError("cancel restoration uncertain")
                        self.restored_legacy = fresh
                    self.legacy_owner = None
                else:
                    if not self._no_pair():
                        raise ValueError("cancel pair uncertain")
                    self.ipc.close()
                self.phase = "CLOSED"
            elif op == "redockV2":
                s = self._move(envelope,0,SOCIAL_HEADER_RESERVE)
                self.phase = "REDOCKED"
            elif op == "admit":
                s = self._at_envelope(envelope,SOCIAL_HEADER_RESERVE)
                if s is None or not self._no_pair():
                    raise ValueError("admission precondition")
                ack = self.tx.begin(connected=True)
                if ack is None or ack["host"] != s["host"] or ack["guest"] != s["guest"]:
                    raise ValueError("admission uncertain")
                self.phase = "ACTIVE"
                reply["ack"] = ack
            elif op == "heartbeat":
                ack = self.tx.receipt()
                if ack is None:
                    raise ValueError("receipt lost")
                # Receipt itself carries fresh status/tree/status geometry.
                s = dict(open=True, external=True, hostVisible=True, guestVisible=True,
                         hostShell="xdg_shell", guestShell="xdg_shell",
                         **{k:ack[k] for k in ("epoch","requestId","hostId","guestId",
                                               "rail","inset","host","guest")})
                reply["ack"] = ack
            elif op == "revoke":
                ack = self.tx.receipt()
                if ack is None or not self.tx.clear(keep_connection=True):
                    raise ValueError("conditional revoke uncertain")
                s = self._sample(SOCIAL_HEADER_RESERVE)
                if s is None or not self._no_pair():
                    raise ValueError("revocation observation")
                self.phase = "REVOKED"
            elif op == "restoreLegacy":
                s = self._move(envelope,SOCIAL_HEADER_RESERVE,0)
                if s is None:
                    raise ValueError("legacy restoration uncertain")
                if self.legacy_owner is not None:
                    fresh = OwnedHeaderTransaction(*self.key, ipc=self.ipc, reserve=0)
                    ack = fresh.begin(connected=True)
                    if ack is None or ack["host"] != s["host"] or ack["guest"] != s["guest"]:
                        raise ValueError("restored legacy admission uncertain")
                    self.restored_legacy = fresh
                    self.legacy_owner = None
                else:
                    self.ipc.close()
                self.phase = "CLOSED"
            else:
                raise ValueError("unexpected operation")
            if s is None:
                raise ValueError("missing exact observation")
            return dict(reply, ok=True, sample=s)
        except (OSError, ConnectionError, ValueError, TypeError, KeyError, OverflowError):
            self.phase = "HOLD"
            # A lost/partial mutation may have succeeded. No retries, no
            # cleanup mutation on this failure path, no implicit recovery.
            self.ipc.close()
            return reply

    def take_restored_legacy(self):
        if self.phase != "CLOSED":
            return None
        tx = self.restored_legacy
        self.restored_legacy = None
        return tx

    def close(self):
        # A completed owned transfer hands the connection to the bridge.
        # The caller must not close the returned transaction's connection.
        # EOF in the standalone unowned lane authorizes no mutation.
        self.ipc.close()


def main():
    parser = argparse.ArgumentParser(description="Isolated Social header transport candidate")
    parser.add_argument("--owner-candidate", action="store_true", required=True)
    parser.parse_args()
    if not (os.environ.get("SWAYSOCK") or os.environ.get("I3SOCK")):
        return 2
    transport = OwnerTransport()
    try:
        for line in sys.stdin:
            if len(line) > 65536:
                return 2
            try:
                request = json.loads(line)
                if not isinstance(request, dict):
                    return 2
                op = request.get("operation")
                if not isinstance(op, str):
                    return 2
                reply = transport.dispatch(op, request.get("envelope"))
            except (ValueError, TypeError):
                return 2
            print(json.dumps(reply,separators=(",",":")),flush=True)
            if transport.phase in ("CLOSED","HOLD"):
                break
    finally:
        transport.close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
