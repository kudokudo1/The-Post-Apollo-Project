#!/usr/bin/env python3
"""Keep an explicit deck patch only while the UI's exact player lease is alive."""
from __future__ import annotations
import argparse
import json
import os
import re
import secrets
import select
import signal
import stat
import sys
from media_controller_cli import send
from media_controller_server import default_socket


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("peer")
    parser.add_argument("socket")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--radio", action="store_true")
    mode.add_argument("--weather", action="store_true")
    mode.add_argument("--library-speaker", action="store_true")
    options = parser.parse_args()
    if not re.fullmatch(r"[1-9][0-9]*:[1-9][0-9]*", options.peer):
        return 2
    ticket = secrets.token_hex(16)
    basename = "owned-weather-radio.sock" if options.weather else "owned-deck-radio.sock" if options.radio else "owned-hifi.sock"
    operation = ("weather_deck_out" if options.weather else "radio_deck_out" if options.radio
                 else "library_px6_deck_out" if options.library_speaker else "library_deck_out")
    address = default_socket().with_name(basename)

    def end(*_):
        raise KeyboardInterrupt

    signal.signal(signal.SIGTERM, end)
    signal.signal(signal.SIGINT, end)

    def exchange(action, **fields):
        envelope = {"action": action, "ticket": ticket, **fields}
        if options.weather:
            envelope["client"] = "weather-radio"
        result = send(address, operation, envelope, owner_peer=options.peer)
        if not result.get("ok"):
            raise RuntimeError(result.get("error", {}).get("reason", "No Deck Out reply"))
        return result["result"]

    try:
        # The widget never writes to stdin. It is a shell-lifetime capability:
        # EOF also revokes an orphan if QuickShell died without emitting SIGTERM.
        if not stat.S_ISFIFO(os.fstat(sys.stdin.fileno()).st_mode):
            raise RuntimeError("Deck Out requires its shell lifetime pipe")
        if select.select([sys.stdin], [], [], 0)[0]:
            return 0
        proof = {"send": "weather:radio-out", "strip": "px6:wx-in"} if options.weather else (
            {"send": "receiver:send-2", "strip": "px6:rad-in"} if options.radio else
            {"send": "receiver:send-1", "strip": "px6:lib-in"} if options.library_speaker else {})
        previous = exchange("attach", socket=options.socket, **proof)
        print(json.dumps(previous), flush=True)
        while True:
            if select.select([sys.stdin], [], [], .45)[0]:
                break
            status = exchange("renew")
            if status != previous:
                print(json.dumps(status), flush=True)
                previous = status
    except KeyboardInterrupt:
        return 0
    except (OSError, ValueError, KeyError, RuntimeError) as exc:
        print(json.dumps({"state": "failed", "message": str(exc)[:160]}), flush=True)
        return 1
    finally:
        # A killed UI or failed release still loses the server-side lease.
        try:
            exchange("release")
        except (OSError, ValueError, KeyError, RuntimeError):
            pass


if __name__ == "__main__":
    sys.exit(main())
