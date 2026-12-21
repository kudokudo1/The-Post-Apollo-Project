"""Port-local antenna gates; never contact a real station or set host networking."""
from pathlib import Path
import http.client
import os
import socket
import subprocess
import sys
import tempfile
import unittest
from urllib.parse import urlparse

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/media"))
from headless_mpd import MediaBackendError
from hifi_internet_lease import current
from radio_browser_catalog import RadioBrowserCatalogSource
from radio_stream_relay import RadioStreamRelay
from dedicated_deck_radio_owner import DeckRadioController
from test_dedicated_deck_radio import Backend, Gain
from hifi_jamendo_discovery import Discovery, Refuse


class InternetLease(unittest.TestCase):
    def test_hold_and_close_default_off(self):
        with tempfile.TemporaryDirectory() as runtime:
            self.assertIsNone(current(runtime))
            home={**os.environ,"XDG_RUNTIME_DIR":runtime}
            worker=subprocess.Popen([sys.executable,"-B",str(ROOT/"scripts/media/hifi_internet_lease.py"),"hold"],
                                    env=home,stdin=subprocess.PIPE,stdout=subprocess.PIPE)
            try:
                self.assertEqual(worker.stdout.readline(),b"HIFI INTERNET READY\n")
                first=current(runtime)
                self.assertIsNotNone(first)
            finally:
                worker.stdin.close()
                self.assertEqual(worker.wait(timeout=2),0)
                worker.stdout.close()
            self.assertIsNone(current(runtime))

    def test_network_catalog_and_download_owner_refuse_without_grant(self):
        hits=[]
        denied=lambda: None
        radio=RadioBrowserCatalogSource(fetch=lambda data:hits.append(data),permission=denied)
        jam=Discovery(client="testKey",fetch=lambda *a,**k: hits.append(a),permission=denied)
        with self.assertRaises(MediaBackendError):
            radio.search("jazz")
        with self.assertRaises(Refuse):
            jam.search("jazz")
        self.assertEqual(hits,[])

    def test_revocation_stops_exact_owned_radio_without_erasing_selection(self):
        grant=["one"]
        stopped=[]
        relay=RadioStreamRelay(permission=lambda:grant[0])
        backend=Backend()
        ctl=DeckRadioController(backend,Gain(50),relay,internet_permission=lambda:grant[0])
        token=relay.register("https://radio.example.net/test")
        ref={"source":"radio-browser","kind":"station","id":"a"}
        active={"ref":ref,"queueId":"7","cueUri":token,"backend":"mpd"}
        ctl.owned_active=active.copy()
        ctl.loaded=active.copy()
        ctl.owned_active_id="7"
        ctl.active_backend="mpd"
        ctl.selection=ref.copy()
        ctl.play_grant="one"
        backend.played="7"
        backend.queued=token
        def stop(op, seconds):
            stopped.append(op)
            backend.played=None
        backend.transport=stop
        try:
            grant[0]=None
            ctl.tick_internet()
            self.assertEqual(stopped,["stop"])
            self.assertEqual(ctl.selection,ref)
            self.assertEqual(ctl.loaded["ref"],ref)
            self.assertIsNone(ctl.owned_active)
            grant[0]="two"
            ctl.tick_internet()
            self.assertIsNone(backend.played)
            self.assertFalse(relay.may_deliver(token))
        finally:
            relay.close()

    def test_radio_revocation_interrupts_established_socket_and_old_token_never_returns(self):
        grant=["initial"]
        calls=[]
        writer,reader=socket.socketpair()
        class Response:
            def fileno(self): return reader.fileno()
            def read(self,n): return reader.recv(n)
        class Connection:
            def close(self): reader.close()
        def open_fake(uri):
            calls.append(uri)
            writer.sendall(b"test")
            return Connection(), Response()
        relay=RadioStreamRelay(open_fake,permission=lambda:grant[0])
        browser=None
        try:
            grant[0]=None
            with self.assertRaises(MediaBackendError):
                relay.register("https://radio.example.net/test")
            grant[0]="initial"
            token=relay.register("https://radio.example.net/test")
            url=urlparse(token)
            browser=http.client.HTTPConnection(url.hostname,url.port,timeout=2)
            browser.request("GET",url.path)
            response=browser.getresponse()
            self.assertEqual(response.read(4),b"test")
            grant[0]=None
            self.assertEqual(response.read(),b"")
            self.assertTrue(relay.owns(token)) # provenance survives
            grant[0]="second"
            self.assertFalse(relay.may_deliver(token))
            self.assertEqual(len(calls),1)
        finally:
            if browser: browser.close()
            relay.close()
            writer.close()
            reader.close()


if __name__=="__main__":
    unittest.main()
