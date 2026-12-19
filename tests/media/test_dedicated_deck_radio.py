#!/usr/bin/env python3
"""Exact CLI/Unix peer isolation for fake Library and Hi-Fi Radio owners."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest
from unittest.mock import Mock, call

ROOT = Path(__file__).resolve().parents[2]
MEDIA = ROOT / "scripts/media"
sys.path.insert(0, str(MEDIA))
from dedicated_deck_radio_owner import DeckRadioController, DeckRadioMpdBackend, DeckRadioServer, endpoint
from headless_mpd import MediaBackendError
from dedicated_hifi_owner import OwnedLocalController, owner_socket, strict_mpd_env
from dedicated_hifi_gain import DECK_RADIO_OUTPUT_NAME, OUTPUT_NAME, WEATHER_OUTPUT_NAME, dedicated_config
from hifi_owner_identity import birth_ticks
from media_controller_server import default_socket
from test_owned_hifi_radio_profile import Backend, Relay

STATION = dict(stationuuid="c3082509-4676-4a65-8113-09a0444935e0",
               lastcheckok=1, hls=0, codec="MP3", name="Fictional station",
               url_resolved="https://example.org/station.mp3")
LIBRARY = {"source": "local-mpd", "kind": "track", "id": "fictional.flac"}


class Gain:
    def __init__(self, value):
        self.value = value

    def read(self):
        return self.value

    def set_percent(self, value):
        self.value = value
        return value


def serve(role):
    backend = Backend()
    if role == "radio":
        controller = DeckRadioController(backend, Gain(63), Relay())
        controller.sources["radio-browser"]._fetch = lambda _: [STATION]
        destination = endpoint()
    else:
        controller = OwnedLocalController(backend, Gain(29))
        controller.loaded = {"ref": LIBRARY, "item": {"title": "Fixture"}, "queueId": "42"}
        controller.active_backend = "mpd"
        controller.owned_active = controller.loaded.copy()
        controller.owned_active_id = "42"
        backend.played = "42"
        destination = default_socket().with_name("owned-hifi.sock")
    with owner_socket(destination), DeckRadioServer(str(destination), controller) as server:
        server.serve_forever()


class TestDedicatedDeckRadio(unittest.TestCase):
    def test_explicit_play_pins_private_radio_to_one_station(self):
        backend = DeckRadioMpdBackend(None)
        backend.command = Mock()
        with self.assertRaises(MediaBackendError):
            backend.play_id("invalid")
        backend.command.assert_not_called()
        backend.play_id("7")
        self.assertEqual(backend.command.call_args_list, [call("single", "1"), call("playid", "7")])

    def test_uses_distinct_native_names_and_only_private_empty_music_directory(self):
        with tempfile.TemporaryDirectory(prefix="deck-radio-output-") as directory:
            root = Path(directory)
            names = (OUTPUT_NAME, WEATHER_OUTPUT_NAME, DECK_RADIO_OUTPUT_NAME)
            self.assertEqual(len(set(names)), 3)
            config = dedicated_config(root, target="fixture-sink", output_name=DECK_RADIO_OUTPUT_NAME)
            self.assertIn(f'music_directory "{root / "music"}"', config)
            self.assertIn(f'name "{DECK_RADIO_OUTPUT_NAME}"', config)
            self.assertNotIn(f'name "{OUTPUT_NAME}"', config)
            environment = strict_mpd_env(root, 63, {}, output_name=DECK_RADIO_OUTPUT_NAME)
            rules = (Path(environment["XDG_CONFIG_HOME"]) / "pipewire/client.conf.d/90-hifi-strict.conf").read_text()
            self.assertIn(f'mpd.{DECK_RADIO_OUTPUT_NAME}', rules)
            self.assertNotIn(f'mpd.{OUTPUT_NAME}', rules)
            for expected in ('target.object = "63"', 'node.dont-fallback = true',
                             'node.dont-reconnect = true', 'node.dont-move = true'):
                self.assertIn(expected, rules)

    def test_uses_exact_peer_stage_and_gain_without_touching_library(self):
        with tempfile.TemporaryDirectory(prefix="private-deck-radio-test-") as path:
            env = dict(os.environ, XDG_RUNTIME_DIR=path)
            children = {}
            try:
                for role, basename in (("library", "owned-hifi.sock"),
                                       ("radio", "owned-deck-radio.sock")):
                    child = subprocess.Popen([sys.executable, "-B", __file__, "--serve-fixture", role],
                                             env=env, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
                    children[role] = child
                    target = Path(path) / "post-apollo-media" / basename
                    for _ in range(100):
                        if target.is_socket():
                            break
                        if child.poll() is not None:
                            self.fail((child.returncode, child.stderr.read()))
                        time.sleep(.02)
                    self.assertTrue(target.is_socket(), role)

                def call(role, *args, expected=True, stamp=None, peer_role=None):
                    switch = "owned-deck-radio" if role == "radio" else "owned-hifi"
                    process = children[peer_role or role]
                    peer = f"{process.pid}:{birth_ticks(process.pid)}"
                    command = [sys.executable, "-B", str(MEDIA / "media_controller_cli.py"),
                               "--" + switch, "--" + switch + "-peer", peer]
                    if stamp is not None:
                        command += ["--expect-owner-epoch", stamp["ownerEpoch"],
                                    "--expect-generation", str(stamp["generation"])]
                    r = subprocess.run(command + list(args), env=env, capture_output=True,
                                       text=True, timeout=5)
                    if not expected:
                        self.assertNotEqual(r.returncode, 0, r.stdout)
                        return json.loads(r.stdout).get("error", {}).get("code") if r.stdout else None
                    self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
                    return json.loads(r.stdout)["result"]

                library = call("library", "snapshot")
                self.assertEqual(library["session"]["state"], "play")
                self.assertEqual(library["loaded"]["ref"], LIBRARY)
                self.assertEqual(call("radio", "sources")["sources"][0]["id"], "radio-browser")
                self.assertIsNone(call("radio", "snapshot", peer_role="library", expected=False))
                for args in (("queue",), ("queue-add", "fictional.flac"),
                             ("queue-remove", "42"), ("next",), ("search", "noise")):
                    self.assertEqual(call("radio", *args, expected=False), "UNSUPPORTED")
                found = call("radio", "search", "Fictional", "--source", "radio-browser")
                station = found["browse"]["items"][0]["ref"]["id"]
                stamp = call("radio", "snapshot")
                load = ("load", "--source", "radio-browser", "--uri", station)
                self.assertEqual(call("radio", *load, expected=False, stamp=library), "STALE_CONTROLLER")
                self.assertEqual(call("radio", *load, "--autoplay", expected=False, stamp=stamp), "UNSUPPORTED")
                stage = call("radio", *load, stamp=stamp)["loaded"]
                self.assertTrue(stage["stageId"])
                self.assertIsNone(stage["queueId"])
                status = call("radio", "snapshot")
                self.assertNotEqual(status["session"]["state"], "play")
                self.assertEqual(call("radio", "play", stamp=status, expected=False), "RADIO_STAGE_CHANGED")
                played = call("radio", "play", "--expect-source", "radio-browser",
                              "--expect-stage-id", stage["stageId"], "--expect-media-id", station,
                              stamp=status)
                self.assertEqual(played["session"]["state"], "play")
                self.assertTrue(played["session"]["ownedByController"])
                self.assertEqual(played["session"]["current"]["ref"]["id"], station)
                self.assertNotIn("127.0.0.1", json.dumps(call("radio", "snapshot")))
                gain = call("radio", "hifi-gain-read")
                self.assertEqual(gain["percent"], 63)
                self.assertEqual(call("radio", "hifi-gain-set", gain["epoch"], "44")["percent"], 44)
                self.assertEqual(call("library", "hifi-gain-read")["percent"], 29)
                self.assertEqual(call("library", "snapshot")["loaded"]["ref"], LIBRARY)
                self.assertEqual(call("library", "snapshot")["session"]["state"], "play")
            finally:
                for child in children.values():
                    child.terminate()
                    child.communicate(timeout=5)


if __name__ == "__main__":
    if sys.argv[1:2] == ["--serve-fixture"]:
        serve(sys.argv[2])
    else:
        unittest.main()
