#!/usr/bin/env python3
"""Inventory and lifetime client for a deliberate PX-6 CUE patch."""
import argparse
import json
import os
import secrets
import select
import socket
import sys

from px6_speaker_session import UserGraph, eligible_output, exact_sink
from media_deck_patch import props


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--list", action="store_true")
    parser.add_argument("--lease")
    args = parser.parse_args()
    if args.list == bool(args.lease):
        parser.error("choose exactly one command")
    graph = UserGraph()
    control = graph.directory / "cue.sock"
    if args.list:
        if not control.is_socket():
            print('{"devices":[]}', flush=True)
            return
        data = json.loads((graph.directory / "mix.json").read_text())
        inventory = graph.graph()
        main_serial = int(data["output"])
        exact_sink(inventory, main_serial)
        outputs = []
        for item in inventory:
            p = props(item)
            if eligible_output(inventory, item) and p.get("object.serial") != main_serial:
                outputs.append({"serial": str(p["object.serial"]),
                                "name": str(p.get("node.description") or p["node.name"])})
        print(json.dumps({"devices": outputs}), flush=True)
        return
    request = json.loads(args.lease)
    request["outputSerial"] = int(request["outputSerial"])
    request["ticket"] = secrets.token_hex(16)
    with socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET) as owner:
        owner.settimeout(6)
        owner.connect(str(control))
        owner.send(json.dumps(request).encode())
        if not json.loads(owner.recv(2048)).get("ok"):
            raise RuntimeError("CUE output is unavailable")
        print("CONNECTED", flush=True)
        # The GUI owns stdin and ends the lease by closing the client process.
        ready, _, _ = select.select([owner, sys.stdin], [], [])
        if owner in ready and not owner.recv(1):
            raise RuntimeError("CUE connection lost")


if __name__ == "__main__":
    try:
        main()
    except (OSError, TypeError, KeyError, ValueError, RuntimeError) as error:
        raise SystemExit(f"PX-6 CUE: {error}") from error
