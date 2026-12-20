"""No Jamendo credentials/network or live audio in these contract checks."""
import io
import json
import sys
import tempfile
import unittest
from email.message import Message
from pathlib import Path
from urllib.parse import urlsplit

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts" / "media"))
from hifi_jamendo_discovery import Discovery, Refuse, download_url

GOOD = "https://prod-1.storage.jamendo.com/download/track/42/mp32/"
ROW = {"id":"42", "name":"Title", "artist_name":"Artist", "audiodownload":GOOD, "audiodownload_allowed":True}
AUDIO = b"ID3" + b"\0" * 64

class Reply(io.BytesIO):
    def __init__(self, body, media="audio/mpeg", declared=None):
        super().__init__(body)
        self.headers = Message()
        self.headers["Content-Type"] = media
        self.headers["Content-Length"] = str(len(body) if declared is None else declared)

class TestDiscovery(unittest.TestCase):
    def test_private_setup(self):
        d = Discovery("", fetch=lambda *_a, **_k: self.fail("network used"))
        with self.assertRaisesRegex(Refuse, "Configure"):
            d.search("jazz")

    def test_attribution_and_permission(self):
        def fetch(request, *, timeout):
            self.assertIn("search=Title", request.full_url)
            data = {"headers":{"status":"success"},"results":[ROW,
                dict(ROW,id="43",audiodownload_allowed="true"),
                dict(ROW,id="44",audiodownload="https://evil.invalid/track"),
                dict(ROW,id="45",audiodownload_allowed=False)]}
            return Reply(json.dumps(data).encode(),"application/json")
        rows = Discovery("private-test", fetch=fetch).search("Title")["items"]
        self.assertEqual(rows[0],{"id":"42","title":"Title","artist":"Artist","provider":"Jamendo",
                                  "page":"https://www.jamendo.com/track/42","download":True})
        self.assertEqual([row["download"] for row in rows], [True, False, False, False])
        for url in (GOOD.replace("https:", "http:"), GOOD.replace("42", "44"), GOOD+"?redirect=1",
                    GOOD.replace(".com/", ".com.attacker.invalid/"), GOOD.replace(".com/", ".com@foo.invalid/")):
            self.assertIsNone(download_url(url, "42"))

    def test_exact_download_and_atomic_no_replace(self):
        calls = []
        permitted = True
        def fetch(request, *, timeout):
            calls.append(request.full_url)
            if urlsplit(request.full_url).hostname == "api.jamendo.com":
                self.assertIn("id=42", request.full_url)
                return Reply(json.dumps({"headers":{"status":"success"},"results":[dict(ROW,
                    audiodownload_allowed=permitted)]}).encode(),"application/json")
            self.assertEqual(request.full_url, GOOD)
            return Reply(AUDIO)
        with tempfile.TemporaryDirectory() as temp:
            folder = Path(temp)
            d = Discovery("private-test", fetch=fetch, downloads=folder)
            permitted = False
            with self.assertRaisesRegex(Refuse, "unavailable"):
                d.save("42")
            self.assertEqual(len(calls),1)
            permitted = True
            first = d.save("42")
            target = folder / first["file"]
            self.assertEqual(target.read_bytes(), AUDIO)
            with self.assertRaisesRegex(Refuse,"already exists"):
                d.save("42")
            self.assertEqual(list(folder.iterdir()),[target])

    def test_partial_cleanup(self):
        def fetch(request, *, timeout):
            if request.full_url == GOOD:
                return Reply(AUDIO, declared=99999)
            return Reply(json.dumps({"headers":{"status":"success"},"results":[ROW]}).encode())
        with tempfile.TemporaryDirectory() as temp:
            d = Discovery("private-test", fetch=fetch, downloads=Path(temp))
            with self.assertRaisesRegex(Refuse,"incomplete"):
                d.save("42")
            self.assertEqual(list(Path(temp).iterdir()),[])

if __name__ == "__main__":
    unittest.main()
