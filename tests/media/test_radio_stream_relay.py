"""Contract and offline integration tests for guarded Radio Browser MP3 relay."""
import http.client
import io
import ipaddress
import socket
import ssl
import time
import sys
import threading
import unittest
import uuid
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts" / "media"))
from headless_mpd import MediaBackendError, MpdBackend
from radio_browser_catalog import RadioBrowserCatalogSource
from radio_stream_relay import (RadioStreamRelay, public_endpoint, open_public_mp3_stream)
from media_controller import MediaController
from test_headless_controller import FakeMpd

URL_A = "https://radio.example.net/jazz.mp3"
URL_B = "https://radio.example.net/ambient.mp3"


def station(url, name):
    return {"stationuuid": str(uuid.uuid5(uuid.NAMESPACE_URL, url)),
            "url_resolved": url, "codec": "MP3", "lastcheckok": True,
            "name": name, "countrycode": "US", "tags": "jazz",
            "bitrate": 128}


class StubResponse:
    def __init__(self, status=200, mime="audio/mpeg", content=b"MP3-CONTENT"):
        self.status = status
        self.mime = mime
        self.buffer = io.BytesIO(content)

    def getheader(self, name, default=""):
        return self.mime if name.lower() == "content-type" else default

    def read(self, n):
        return self.buffer.read(n)


class RelayFake:
    def __init__(self):
        self.registered = {}
        self.counter = 0

    def register(self, url):
        self.counter += 1
        endpoint = "http://127.0.0.1:38000/radio/" + ("%064x" % self.counter)
        self.registered[endpoint] = url
        return endpoint

    def owns(self, url):
        return url in self.registered

    def revoke(self, url):
        self.registered.pop(url, None)


class GuardedFakeMpd(FakeMpd):
    required_kinds = ("mpd-local-track", "mpd-https-stream", "mpd-guarded-radio")

    def queue(self):
        return [{"queueId": i["id"],
                 "ref": {"source": "local-mpd", "kind": "track", "id": i["uri"]}}
                for i in self.queue_items]


class RadioRelayTests(unittest.TestCase):
    def test_dns_pin_refuses_private_loopback_linklocal_mixed_and_empty(self):
        def fake(*addresses):
            return [((socket.AF_INET6 if ":" in a else socket.AF_INET),
                     socket.SOCK_STREAM, 6, "", (a, 443))
                    for a in addresses]
        for samples in [("127.0.0.1",), ("10.0.0.2",),
                        ("192.168.1.4", "8.8.8.8"), ("169.254.1.1",),
                        ("224.0.0.1",), ("ff02::1",)]:
            with self.assertRaises(MediaBackendError) as e:
                public_endpoint("radio.example.net", resolve=lambda *a, x=samples, **k: fake(*x))
            self.assertEqual(e.exception.code, "STREAM_DNS_BLOCKED")
        self.assertEqual(public_endpoint("radio.example.net",
                         resolve=lambda *a, **k: fake("8.8.8.8")), "8.8.8.8")
        with self.assertRaises(MediaBackendError):
            public_endpoint("radio.example.net", resolve=lambda *a, **k: [])

    def test_pinned_request_rejects_redirect_wrong_mime_and_non_https(self):
        class StubConnection:
            def __init__(self, host, pinned_ip):
                self.host, self.ip = host, pinned_ip
                self.response = StubResponse()
                self.requests = []
                self.closed = False

            def request(self, method, target, headers):
                self.requests.append((method, target, headers))

            def getresponse(self):
                return self.response

            def close(self):
                self.closed = True

        with patch("radio_stream_relay._PinnedHTTPSConnection", StubConnection):
            connection, response = open_public_mp3_stream(
                URL_A, resolver=lambda host: "8.8.8.8")
            self.assertEqual(connection.host, "radio.example.net")
            self.assertEqual(connection.ip, "8.8.8.8")
            self.assertEqual(connection.requests[0][1], "/jazz.mp3")
            self.assertEqual(connection.requests[0][2]["Icy-MetaData"], "0")
            self.assertEqual(response.status, 200)
            connection.close()
        for bad in ["http://radio.example.net/audio",
                    "https://127.0.0.1/audio",
                    "https://radio.example.net:1234/audio",
                    "https://radio.example.net/audio?secret=1"]:
            with self.assertRaises(MediaBackendError):
                open_public_mp3_stream(bad, resolver=lambda host: "8.8.8.8")

        class RedirectConnection(StubConnection):
            def __init__(self, host, pinned_ip):
                super().__init__(host, pinned_ip)
                self.response = StubResponse(status=302)
        with patch("radio_stream_relay._PinnedHTTPSConnection", RedirectConnection):
            with self.assertRaises(MediaBackendError) as e:
                open_public_mp3_stream(URL_A, resolver=lambda host: "8.8.8.8")
            self.assertEqual(e.exception.code, "STREAM_HTTP")

        class WrongMimeConnection(StubConnection):
            def __init__(self, host, pinned_ip):
                super().__init__(host, pinned_ip)
                self.response = StubResponse(mime="text/html")
        with patch("radio_stream_relay._PinnedHTTPSConnection", WrongMimeConnection):
            with self.assertRaises(MediaBackendError) as e:
                open_public_mp3_stream(URL_A, resolver=lambda host: "8.8.8.8")
            self.assertEqual(e.exception.code, "STREAM_FORMAT")

    def test_loopback_relay_serves_only_registered_tokens_and_closes(self):
        opened = []
        class StubConn:
            def close(self):
                pass
        def opener(uri):
            opened.append(uri)
            return StubConn(), StubResponse(content=b"example mp3 bytes")
        relay = RadioStreamRelay(opener=opener)
        try:
            endpoint = relay.register(URL_A)
            self.assertTrue(endpoint.startswith("http://127.0.0.1:"))
            self.assertNotIn("example.net", endpoint)
            self.assertTrue(relay.owns(endpoint))
            from urllib.request import urlopen
            with urlopen(endpoint, timeout=2) as response:
                self.assertEqual(response.read(), b"example mp3 bytes")
            self.assertEqual(opened, [URL_A])
            evidence = relay.health(endpoint)
            self.assertEqual(evidence["state"], "ended")
            self.assertEqual(evidence["bytesReceived"], len(b"example mp3 bytes"))
            self.assertIsNone(evidence["errorCode"])
            self.assertNotIn("token", str(evidence).lower())
            self.assertNotIn("example.net", str(evidence))
            with self.assertRaises(Exception):
                urlopen(endpoint + "?redirect=http://127.0.0.1/", timeout=2)
            self.assertFalse(relay.owns(endpoint.replace("127.0.0.1", "localhost")))
        finally:
            relay.close()
        self.assertFalse(relay.owns(endpoint))

    def test_relay_records_failed_connection_without_leaking_origin(self):
        def failing(uri):
            raise MediaBackendError("STREAM_DNS_BLOCKED", "private destination")
        relay = RadioStreamRelay(opener=failing)
        try:
            endpoint = relay.register(URL_A)
            from urllib.error import HTTPError
            from urllib.request import urlopen
            with self.assertRaises(HTTPError) as err:
                urlopen(endpoint, timeout=2)
            self.assertEqual(err.exception.code, 502)
            observed = relay.health(endpoint)
            self.assertEqual(observed["state"], "failed")
            self.assertEqual(observed["errorCode"], "STREAM_DNS_BLOCKED")
            self.assertEqual(observed["bytesReceived"], 0)
            self.assertNotIn(URL_A, str(observed))
        finally:
            relay.close()
        self.assertIsNone(relay.health(endpoint))

    def test_active_delivery_keeps_token_valid_but_idle_tokens_expire(self):
        from urllib.request import urlopen
        clock = [0]
        chunk_ready = [threading.Event() for _ in range(3)]
        proceed = [threading.Event() for _ in range(2)]
        outgoing = []
        errors = []
        class Noop:
            def close(self):
                pass
        class PacedAudio:
            index = 0
            def read(self, n):
                step = self.index
                self.index += 1
                if step:
                    chunk_ready[step-1].set()
                    if not proceed[step-1].wait(5):
                        raise TimeoutError("fixture stalled")
                return b"a" * 16384 if step < 2 else b""
        relay = RadioStreamRelay(opener=lambda uri: (Noop(), PacedAudio()), now=lambda:clock[0])
        peer = None
        try:
            active = relay.register(URL_A)
            idle = relay.register(URL_B)
            def consume():
                try:
                    with urlopen(active, timeout=5) as res:
                        outgoing.append(res.read())
                except BaseException as exc:
                    errors.append(exc)
            peer = threading.Thread(target=consume)
            peer.start()
            self.assertTrue(chunk_ready[0].wait(3))
            clock[0] = 12 * 3600 - 10
            proceed[0].set()
            self.assertTrue(chunk_ready[1].wait(3))
            clock[0] += 11
            self.assertFalse(relay.owns(idle))
            self.assertEqual(relay.health(active)["state"], "streaming")
            proceed[1].set()
            peer.join(4)
            self.assertEqual(errors, [])
            self.assertEqual(outgoing, [b"a" * 32768])
            clock[0] += 12 * 3600
            self.assertFalse(relay.owns(active), "idle-after-play expires again")
        finally:
            for event in proceed:
                event.set()
            if peer is not None:
                peer.join(5)
            relay.close()

    def test_dedicated_retry_keeps_one_local_response_and_caps_attempts(self):
        from urllib.request import urlopen
        calls = []
        class Connection:
            def close(self):
                pass
        class Interrupted(StubResponse):
            def read(self, n):
                chunk = super().read(n)
                if not chunk:
                    raise TimeoutError("synthetic upstream stall")
                return chunk
        def opener(uri):
            calls.append(uri)
            if len(calls) == 2:
                raise ConnectionResetError("synthetic reconnect failure")
            return Connection(), Interrupted(content=b"audio-A" if len(calls) == 1 else b"audio-B")
        with patch("radio_stream_relay._RETRY_BACKOFF", (.01, .01, .01)):
            relay = RadioStreamRelay(opener=opener, retry=True)
            try:
                endpoint = relay.register(URL_A)
                with urlopen(endpoint, timeout=2) as response:
                    self.assertEqual(response.read(), b"audio-Aaudio-Baudio-B")
                self.assertEqual(calls, [URL_A] * 4)
                self.assertEqual(relay.health(endpoint), {"state": "failed",
                    "errorCode": "STREAM_RETRY_EXHAUSTED", "bytesReceived": 21})
            finally:
                relay.close()

    def test_nontransient_reconnect_and_initial_failure_are_not_retried(self):
        from urllib.request import urlopen
        from urllib.error import HTTPError
        class Connection:
            def close(self):
                pass
        for failure in (MediaBackendError("STREAM_DNS_BLOCKED", "restricted"),
                        MediaBackendError("STREAM_HTTP", "redirect"),
                        MediaBackendError("STREAM_FORMAT", "wrong format"),
                        ssl.SSLCertVerificationError("bad certificate")):
            calls = []
            def opener(uri):
                calls.append(uri)
                if len(calls) == 2:
                    raise failure
                return Connection(), StubResponse(content=b"MP3")
            with patch("radio_stream_relay._RETRY_BACKOFF", (.01, .01, .01)):
                relay = RadioStreamRelay(opener=opener, retry=True)
                try:
                    endpoint = relay.register(URL_A)
                    with urlopen(endpoint, timeout=2) as response:
                        self.assertEqual(response.read(), b"MP3")
                    self.assertEqual(calls, [URL_A, URL_A])
                    self.assertEqual(relay.health(endpoint)["state"], "failed")
                finally:
                    relay.close()
        calls = []
        def initial_failure(uri):
            calls.append(uri)
            raise TimeoutError("synthetic first connection failure")
        relay = RadioStreamRelay(opener=initial_failure, retry=True)
        try:
            with self.assertRaises(HTTPError) as err:
                urlopen(relay.register(URL_A), timeout=2)
            err.exception.close()
            self.assertEqual(calls, [URL_A])
        finally:
            relay.close()

    def test_stop_or_decoder_disconnect_cancels_retry_and_explicit_replay_works(self):
        from urllib.request import urlopen
        class Connection:
            def close(self):
                pass
        for action in ("stop", "disconnect"):
            calls = []
            def opener(uri):
                calls.append(uri)
                return Connection(), StubResponse(content=b"A")
            with self.subTest(action=action), patch("radio_stream_relay._RETRY_BACKOFF", (.45,)):
                relay = RadioStreamRelay(opener=opener, retry=True)
                try:
                    endpoint = relay.register(URL_A)
                    with urlopen(endpoint, timeout=2) as response:
                        self.assertEqual(response.read(1), b"A")
                        deadline = time.monotonic() + 2
                        while relay.health(endpoint)["state"] != "reconnecting":
                            self.assertLess(time.monotonic(), deadline)
                            time.sleep(.005)
                        if action == "stop":
                            relay.cancel_delivery(endpoint)
                            self.assertEqual(response.read(), b"")
                    deadline = time.monotonic() + 2
                    while relay._readers:
                        self.assertLess(time.monotonic(), deadline)
                        time.sleep(.005)
                    self.assertEqual(calls, [URL_A])
                    self.assertTrue(relay.owns(endpoint))
                    with urlopen(endpoint, timeout=2) as response:
                        self.assertEqual(response.read(1), b"A")
                        relay.cancel_delivery(endpoint)
                    self.assertEqual(calls, [URL_A, URL_A])
                finally:
                    relay.close()

    def test_empty_stream_has_explicit_status(self):
        class Noop:
            def close(self):
                pass
        relay = RadioStreamRelay(opener=lambda uri: (Noop(), StubResponse(content=b"")))
        try:
            endpoint = relay.register(URL_A)
            from urllib.request import urlopen
            with urlopen(endpoint, timeout=2) as response:
                self.assertEqual(response.read(), b"")
            self.assertEqual(relay.health(endpoint)["errorCode"], "STREAM_EMPTY")
            self.assertEqual(relay.health(endpoint)["state"], "empty")
        finally:
            relay.close()

    def test_mpd_requires_active_registered_loopback_capability(self):
        backend = MpdBackend()
        with self.assertRaises(MediaBackendError):
            backend.cue({"requiredKind": "mpd-guarded-radio",
                         "uri": "http://127.0.0.1:33000/radio/token"})
        backend.radio_relay = RelayFake()
        endpoint = backend.radio_relay.register(URL_A)
        with patch.object(backend, "command", return_value=["Id: 100"]) as cmd:
            self.assertEqual(backend.cue({
                "requiredKind": "mpd-guarded-radio", "uri": endpoint
            }), "100")
            cmd.assert_called_once_with("addid", endpoint)
        with self.assertRaises(MediaBackendError):
            backend.cue({"requiredKind": "mpd-guarded-radio",
                         "uri": "http://127.0.0.1:9999/private"})
        failed_uri = backend.radio_relay.register(URL_B)
        with patch.object(backend, "command",
                          side_effect=MediaBackendError("BACKEND_OFFLINE", "MPD down")):
            with self.assertRaises(MediaBackendError):
                backend.cue({"requiredKind": "mpd-guarded-radio", "uri": failed_uri})
        self.assertFalse(backend.radio_relay.owns(failed_uri))

    def test_two_station_switch_load_then_play_without_autoplay(self):
        backend = GuardedFakeMpd()
        relay = RelayFake()
        controller = MediaController(backend=backend, radio_relay=relay)
        catalog = RadioBrowserCatalogSource(
            fetch=lambda params: [station(URL_A, "Jazz Station"),
                                  station(URL_B, "Ambient Station")],
            relay=relay)
        controller.sources["radio-browser"] = catalog
        response = controller.dispatch("search", {"source": "radio-browser",
                                                   "query": ""})
        self.assertEqual(response["browse"]["items"][0]["ref"]["source"], "radio-browser")
        jazz, ambient = (x["ref"] for x in response["browse"]["items"])
        controller.dispatch("select", {"ref": jazz})
        self.assertFalse(any(c[0] == "addid" for c in backend.calls))
        loaded_a = controller.dispatch("load")
        self.assertFalse(loaded_a["autoplay"])
        self.assertEqual(backend.status, "stop")
        self.assertEqual(loaded_a["loaded"]["item"]["title"], "Jazz Station")
        self.assertEqual(loaded_a["loaded"]["ref"], jazz)
        self.assertTrue(controller.loaded["cueUri"].startswith("http://127.0.0.1:"))
        self.assertNotIn(URL_A, controller.loaded["cueUri"])
        controller.dispatch("play")
        self.assertEqual(backend.playing_id, loaded_a["loaded"]["queueId"])

        controller.dispatch("select", {"ref": ambient})
        loaded_b = controller.dispatch("load")
        self.assertEqual(loaded_b["loaded"]["item"]["title"], "Ambient Station")
        self.assertFalse(loaded_b["autoplay"])
        self.assertEqual(backend.playing_id, loaded_a["loaded"]["queueId"],
                         "LOAD must not interrupt first station")
        controller.dispatch("play")
        self.assertEqual(backend.playing_id, loaded_b["loaded"]["queueId"])
        self.assertTrue(controller.snapshot()["session"]["ownedByController"])
        backend.queue_items[-1]["uri"] = "http://127.0.0.1:38000/radio/tampered"
        with self.assertRaises(MediaBackendError):
            controller.dispatch("play")

    def test_repeated_guarded_deck_load_reuses_one_verified_cue(self):
        from dedicated_hifi_owner import OwnedLocalController

        # Both ordinary controller (shared MPD), and the dedicated owner policy:
        # no playback/queue mutation outside the exact controller LOAD.
        for dedicated in (False, True):
            with self.subTest(dedicated=dedicated):
                backend, relay = GuardedFakeMpd(), RelayFake()
                ctl = (OwnedLocalController(backend, None, relay) if dedicated
                       else MediaController(backend=backend, radio_relay=relay))
                ctl.sources["radio-browser"] = RadioBrowserCatalogSource(
                    fetch=lambda params: [station(URL_A, "Jazz Station"),
                                          station(URL_B, "Ambient Station")], relay=relay)
                items = ctl.dispatch("search", {"source": "radio-browser", "query": ""})["browse"]["items"]

                # A foreign selected/paused track must not be touched.
                backend.queue_items.append({"id": "71", "uri": "shared/other.ogg"})
                backend.playing_id, backend.status = "71", "pause"
                target = items[0]["ref"]
                first = ctl.dispatch("load", {"ref": target})
                calls = len(backend.calls)
                for _ in range(9):
                    reused = ctl.dispatch("load", {"ref": target})
                    self.assertTrue(reused["commandIssued"])
                    self.assertTrue(reused["reusedCue"])
                    self.assertEqual(reused["loaded"]["queueId"], first["loaded"]["queueId"])
                self.assertEqual(relay.counter, 1)
                self.assertEqual(backend.calls[calls:], [])
                self.assertEqual(len(backend.queue_items), 2)
                self.assertEqual((backend.playing_id, backend.status), ("71", "pause"))

                # A different cue is still a new LOAD, never an implicit DELETE.
                another = ctl.dispatch("load", {"ref": items[1]["ref"]})
                self.assertNotEqual(first["loaded"]["queueId"], another["loaded"]["queueId"])
                self.assertEqual(relay.counter, 2)
                self.assertEqual(len(backend.queue_items), 3)
                backend.queue_items[-1]["uri"] = "changed.ogg"
                with self.assertRaisesRegex(MediaBackendError, "no longer matches"):
                    ctl.dispatch("load", {"ref": items[1]["ref"]})
                self.assertEqual(relay.counter, 2)
                self.assertEqual(len(backend.queue_items), 3)
                self.assertEqual((backend.playing_id, backend.status), ("71", "pause"))
                self.assertFalse(any(call[0] in ("deleteid", "playid")
                                     for call in backend.calls))

    def test_scoped_clients_keep_station_identity_and_staged_selection_isolated(self):
        backend = GuardedFakeMpd()
        relay = RelayFake()
        ctl = MediaController(backend=backend, radio_relay=relay)
        def fetch(params):
            if params.get("tag") == "news":
                return [station(URL_B, "News Station")]
            return [station(URL_A, "Jazz Station")]
        ctl.sources["radio-browser"] = RadioBrowserCatalogSource(
            fetch=fetch, relay=relay
        )

        # Legacy Hi-Fi, then new Weather RADIO browse, via one controller.
        jazz = ctl.dispatch("search", {"source": "radio-browser",
                                      "query": "tag:jazz"})["browse"]["items"][0]["ref"]
        ctl.dispatch("select", {"ref": jazz})
        news = ctl.dispatch("search", {"source": "radio-browser",
                                      "query": "tag:news",
                                      "client": "weather-radio"})["browse"]["items"][0]["ref"]
        self.assertEqual(ctl.snapshot()["browse"]["query"], "tag:jazz")
        self.assertEqual(ctl.snapshot()["selection"], jazz)
        self.assertEqual(ctl.snapshot("weather-radio")["browse"]["query"], "tag:news")
        self.assertIsNone(ctl.snapshot("weather-radio")["selection"])

        # A station only belongs to the exact client that searched for it.
        denied = ctl.request({"version": 1, "op": "inspect",
                              "args": {"client": "weather-radio", "ref": jazz}})
        self.assertFalse(denied["ok"])
        self.assertEqual(denied["error"]["code"], "INVALID_REF")
        denied = ctl.request({"version": 1, "op": "load",
                              "args": {"ref": news}})
        self.assertFalse(denied["ok"])
        self.assertEqual(denied["error"]["code"], "INVALID_REF")

        ctl.dispatch("select", {"client": "weather-radio", "ref": news})
        self.assertEqual(ctl.snapshot()["selection"], jazz)
        self.assertEqual(ctl.snapshot("weather-radio")["selection"], news)
        self.assertFalse(any(cmd[0] in ("addid", "playid") for cmd in backend.calls))

        # The weather client loads its OWN selected station, without autoplay.
        queued = ctl.dispatch("load", {"client": "weather-radio"})
        self.assertFalse(queued["autoplay"])
        self.assertEqual(queued["loaded"]["ref"], news)
        self.assertEqual(queued["loaded"]["item"]["title"], "News Station")
        self.assertEqual(backend.status, "stop")
        self.assertFalse(any(cmd[0] == "playid" for cmd in backend.calls))
        self.assertNotIn(URL_B, str(queued["loaded"]))
        ctl.dispatch("play")
        self.assertEqual(backend.playing_id, queued["loaded"]["queueId"])
        self.assertTrue(ctl.snapshot()["session"]["ownedByController"])

        # Hi-Fi can still inspect and reselect its earlier station.
        self.assertEqual(ctl.dispatch("inspect", {"ref": jazz})["item"]["title"],
                         "Jazz Station")
        self.assertEqual(ctl.snapshot()["browse"]["query"], "tag:jazz")
        self.assertEqual(ctl.snapshot("weather-radio")["selection"], news)

    def test_scoped_catalog_is_bounded_and_a_search_does_not_interrupt_audio(self):
        backend = GuardedFakeMpd()
        relay = RelayFake()
        ctl = MediaController(backend=backend, radio_relay=relay)
        ctl.sources["radio-browser"] = RadioBrowserCatalogSource(
            fetch=lambda p: [station(URL_A, "News Station")], relay=relay
        )
        ref = ctl.dispatch("search", {"source": "radio-browser",
                                      "query": "tag:news",
                                      "client": "weather-radio"})["browse"]["items"][0]["ref"]
        ctl.dispatch("load", {"client": "weather-radio", "ref": ref,
                              "autoplay": True})
        owned = ctl.owned_active_id
        before = len([c for c in backend.calls if c[0] == "playid"])
        for client in ("default", "hifi-alt", "station-check"):
            ctl.dispatch("search", {"source": "radio-browser",
                                    "query": "tag:news", "client": client})
        self.assertEqual(ctl.owned_active_id, owned)
        self.assertEqual(len([c for c in backend.calls if c[0] == "playid"]), before)
        denied = ctl.request({"version": 1, "op": "search", "args": {
            "source": "radio-browser", "query": "tag:news",
            "client": "fifth-client"}})
        self.assertEqual(denied["error"]["code"], "CLIENT_LIMIT")
        self.assertTrue(ctl.snapshot("weather-radio")["session"]["ownedByController"])
        for invalid in ("", "a/b", "a" * 33, 5, None):
            denied = ctl.request({"version": 1, "op": "snapshot",
                                  "args": {"client": invalid}})
            self.assertFalse(denied["ok"])
            self.assertEqual(denied["error"]["code"], "INVALID_CLIENT")
        self.assertEqual(ctl.request({"version": 1, "op": "search",
            "args": {"client": "weather-radio", "source": "local-mpd",
                     "query": "test"}})["error"]["code"], "UNSUPPORTED")

    def test_without_relay_directory_browsing_stays_catalog_only(self):
        catalog = RadioBrowserCatalogSource(fetch=lambda p: [station(URL_A, "Jazz")])
        ref = catalog.search("")["items"][0]["ref"]
        self.assertFalse(catalog.describe()["playback"]["available"])
        with self.assertRaises(MediaBackendError):
            catalog.prepare(ref)
        self.assertNotIn("url", str(catalog.inspect(ref)))


if __name__ == "__main__":
    unittest.main()
