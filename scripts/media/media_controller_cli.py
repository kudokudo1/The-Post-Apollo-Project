#!/usr/bin/env python3
"""Terminal client for the shared Hi-Fi JSON API; does not spawn playback."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import socket
import sys

from media_controller_server import default_socket
from hifi_owner_identity import verify_socket_peer


def send(socket_path: Path, op: str, args: dict | None = None, *, owner_peer: str | None = None, timeout: float = 5) -> dict:
    message = {"version": 1, "id": "cli", "op": op, "args": args or {}}
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as client:
        client.settimeout(timeout)
        client.connect(str(socket_path))
        if owner_peer is not None:
            verify_socket_peer(client, owner_peer)
        client.sendall((json.dumps(message, ensure_ascii=False) + "\n").encode("utf-8"))
        with client.makefile("r", encoding="utf-8") as reply:
            line = reply.readline(5_000_001)
        if not line or not line.endswith("\n"):
            raise RuntimeError("Controller returned no complete response")
    result = json.loads(line)
    if not isinstance(result, dict) or result.get("version") != 1:
        raise RuntimeError("Unsupported controller response")
    return result


def ref(uri: str, source: str = "local-mpd") -> dict:
    return {"source": source,
            "kind": "video" if source == "youtube" else
                    "stream" if source == "direct-stream" else
                    "station" if source == "radio-browser" else "track",
            "id": uri}


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Hi-Fi // Universal Controller v0 (local MPD source)"
    )
    endpoint = parser.add_mutually_exclusive_group()
    endpoint.add_argument("--socket", type=Path, default=None)
    endpoint.add_argument("--owned-hifi", action="store_true")
    endpoint.add_argument("--owned-optical", action="store_true")
    endpoint.add_argument("--owned-deck-radio", action="store_true")
    parser.add_argument("--owned-optical-peer", help="Require the exact Optical PID and birth ticks")
    parser.add_argument("--owned-deck-radio-peer", help="Require the exact Hi-Fi Radio PID and birth ticks")
    parser.add_argument("--owned-hifi-peer", help="Require the Deck-launched process PID and birth ticks")

    parser.add_argument("--hifi-antenna", action="store_true", help=argparse.SUPPRESS)
    parser.add_argument("--optical-seat", action="store_true", help=argparse.SUPPRESS)
    parser.add_argument("--expect-owner-epoch")
    parser.add_argument("--expect-generation", type=int)
    subs = parser.add_subparsers(dest="action", required=True)
    def exact_target(command):
        target = command.add_mutually_exclusive_group()
        target.add_argument("--expect-queue-id")
        target.add_argument("--expect-stage-id")
        command.add_argument("--expect-source", choices=["local-mpd", "direct-stream", "radio-browser"])
        command.add_argument("--expect-media-id")

    for name in ("health", "sources", "snapshot", "audio-evidence", "queue", "play",
                 "pause", "stop", "next", "previous"):
        command = subs.add_parser(name)
        if name == "snapshot":
            command.add_argument("--client", default="default")
        if name in ("play", "pause", "stop"):
            exact_target(command)
    queue_play = subs.add_parser("queue-play")
    queue_play.add_argument("--queue-id", required=True)
    queue_play.add_argument("--file", required=True)
    folder = subs.add_parser("library-folder-set")
    folder.add_argument("--folder", required=True)
    subs.add_parser("library-cassette-play").add_argument("--folder", required=True)
    cassette_eject = subs.add_parser("library-cassette-eject")
    cassette_eject.add_argument("--folder", required=True)
    exact_target(cassette_eject)
    favorite_play = subs.add_parser("library-favorite-play")
    favorite_play.add_argument("--folder", required=True)
    favorite_play.add_argument("--file", required=True)
    subs.add_parser("hifi-gain-read")
    gain = subs.add_parser("hifi-gain-set")
    gain.add_argument("epoch")
    gain.add_argument("percent", type=int)
    search = subs.add_parser("search")
    search.add_argument("--client", default="default", help="Radio browse client scope")
    search.add_argument("query")
    search.add_argument("--source", choices=["local-mpd", "youtube", "radio-browser"], default="local-mpd")
    search.add_argument("--cursor", default=None, help="YouTube or Radio Browser pagination token")
    playlist = subs.add_parser("playlist")
    playlist.add_argument("playlist_id", help="YouTube playlist ID")
    playlist.add_argument("--cursor", default=None)
    for name in ("inspect", "select", "queue-add"):
        sub = subs.add_parser(name)
        sub.add_argument("--client", default="default", help="Radio browse client scope")
        sub.add_argument("uri", help="Exact source-qualified media ID returned by search")
        sub.add_argument("--source", choices=["local-mpd", "youtube", "direct-stream", "radio-browser"], default="local-mpd")
    load = subs.add_parser("load")
    exact_target(load)
    load.add_argument("--client", default="default", help="Radio selection scope")
    load.add_argument("--uri", default=None,
                      help="Exact MPD library file or approved HTTPS stream URL; otherwise selected media")
    load.add_argument("--source", choices=["local-mpd", "youtube", "direct-stream", "radio-browser"], default="local-mpd")
    load.add_argument("--favorite", action="store_true", help="Resolve the exact saved station UUID")
    load.add_argument("--autoplay", action="store_true",
                      help="Explicitly start after loading (default is NO autoplay)")
    seek = subs.add_parser("seek")
    seek.add_argument("seconds", type=int, help="Relative seconds, e.g. -5 or +5")
    exact_target(seek)
    cue_seek=subs.add_parser("optical-cue-seek")
    cue_seek.add_argument("milliseconds",type=int)
    exact_target(cue_seek)
    remove = subs.add_parser("queue-remove")
    remove.add_argument("queue_id")
    args = parser.parse_args()

    op = args.action.replace("-", "_")
    data: dict = {}
    if op == "search":
        data = {"source": args.source, "query": args.query}
        if args.cursor is not None:
            data["cursor"] = args.cursor
    elif op == "playlist":
        op = "list"
        data = {"source": "youtube", "collection": {
            "source": "youtube", "kind": "playlist", "id": args.playlist_id}}
        if args.cursor is not None:
            data["cursor"] = args.cursor
    elif op in ("inspect", "select", "queue_add"):
        data = {"ref": ref(args.uri, args.source)}
    elif op == "load":
        data = {"autoplay": args.autoplay}
        if args.favorite:
            data["favorite"] = True
        if args.uri is not None:
            data["ref"] = ref(args.uri, args.source)
    elif op == "seek":
        op = "seek_relative"
        data = {"seconds": args.seconds}
    elif op == "queue_remove":
        data = {"queueId": args.queue_id}

    if op == "optical_cue_seek":
        if not args.owned_optical or not args.owned_optical_peer:
            parser.error("Cue seek requires the exact Optical owner")
        data={"positionMs":args.milliseconds}

    if op == "queue_play":
        data = {"queueId": args.queue_id, "ref": ref(args.file)}
    if op in ("library_folder_set", "library_favorite_play", "library_cassette_eject", "library_cassette_play"):
        if not args.owned_hifi or not args.owned_hifi_peer or args.owned_deck_radio:
            parser.error("Folder handoff requires an exact dedicated Library owner")
        data = {"folder": args.folder}
        if op == "library_favorite_play":
            data["file"] = args.file
    if op == "hifi_gain_set":
        data = {"epoch": args.epoch, "percent": args.percent}

    if args.action in ("search", "snapshot", "inspect", "select", "queue-add", "load"):
        if args.client != "default":
            data["client"] = args.client

    if args.expect_owner_epoch is not None or args.expect_generation is not None:
        if not args.expect_owner_epoch or args.expect_generation is None or args.expect_generation < 0:
            parser.error("Expected controller owner and generation must be supplied together")
        data["expectedController"] = {
            "ownerEpoch": args.expect_owner_epoch, "generation": args.expect_generation}
    if (op in ("play", "pause", "stop", "seek_relative", "library_cassette_eject", "optical_cue_seek") or (op == "load" and args.optical_seat)) and any(x is not None for x in
                            (args.expect_queue_id, args.expect_stage_id, args.expect_source, args.expect_media_id)):
        if not (args.expect_queue_id or args.expect_stage_id) or not args.expect_source or not args.expect_media_id:
            parser.error("Expected target requires exact queue or stage ID, source and media ID")
        data["expectedLoaded"] = {
            ("stageId" if args.expect_stage_id else "queueId"): args.expect_stage_id or args.expect_queue_id,
            "ref": ref(args.expect_media_id, args.expect_source)}

    if args.optical_seat:
        if not (args.owned_hifi or args.owned_optical) or op not in ("load", "play", "pause", "stop", "seek_relative"):
            parser.error("Optical transport requires an exact owned local player route")
        if "expectedController" not in data or (op != "load" and "expectedLoaded" not in data):
            parser.error("Optical transport requires its exact controller and media identity")
        data["opticalSeat"] = True
    elif op not in ("play", "library_cassette_eject", "optical_cue_seek") and "expectedLoaded" in data:
        parser.error("Exact non-Play targets require the optical seat guard")

    if op == "optical_cue_seek" and ("expectedController" not in data or "queueId" not in data.get("expectedLoaded",{})):
        parser.error("Cue seek requires exact current Optical item and owner")
    if op == "library_cassette_play" and "expectedController" not in data:
        parser.error("Cassette play requires the exact Library owner")
    if op == "library_cassette_eject" and ("expectedController" not in data
            or "queueId" not in data.get("expectedLoaded", {}) or args.expect_source != "local-mpd"):
        parser.error("Cassette eject requires the exact Library owner, local cue, and queue ID")
    if args.owned_hifi_peer is not None and not args.owned_hifi:
        parser.error("--owned-hifi-peer requires --owned-hifi")
    if args.owned_deck_radio != bool(args.owned_deck_radio_peer):
        parser.error("--owned-deck-radio requires its exact --owned-deck-radio-peer")
    if args.owned_optical != bool(args.owned_optical_peer):
        parser.error("--owned-optical requires its exact --owned-optical-peer")
    if args.owned_optical:
        destination = default_socket().with_name("owned-optical.sock")
        owner_peer = args.owned_optical_peer
    elif args.owned_deck_radio:
        destination = default_socket().with_name("owned-deck-radio.sock")
        owner_peer = args.owned_deck_radio_peer
    else:
        destination = default_socket().with_name("owned-hifi.sock") if args.owned_hifi else args.socket or default_socket()
        owner_peer = args.owned_hifi_peer
    if args.hifi_antenna:
        from hifi_internet_lease import current
        grant=current()
        if grant is None:
            print("HI-FI // INTERNET OFF // RAISE ANTENNA", file=sys.stderr)
            return 2
        # Never ask the legacy shared backend to load/replay internet audio;
        # it has no per-antenna streaming lifetime and can also serve Weather.
        if op in ("load","play","queue_add") and not args.owned_deck_radio:
            print("HI-FI // INTERNET AUDIO REQUIRES THE PRIVATE RADIO OWNER", file=sys.stderr)
            return 2
    try:
        result = send(destination, op, data, owner_peer=owner_peer)
        if args.hifi_antenna and current()!=grant:
            print("HI-FI // INTERNET WAS WITHDRAWN", file=sys.stderr)
            return 2
    except (OSError, RuntimeError, ValueError) as exc:
        print("HI-FI // CONNECTION ERROR // " + str(exc), file=sys.stderr)
        return 2
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0 if result.get("ok") else 1


if __name__ == "__main__":
    sys.exit(main())
