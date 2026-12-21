import base64
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest
import xml.etree.ElementTree as ET

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/media"))
from dataplay_face import make_face, ASSETS, XLINK
from hifi_minidisc_source import verify

FF = "/usr/bin/ffmpeg"


class DataPlayFace(unittest.TestCase):
    def decode(self, uri):
        self.assertTrue(uri.startswith("data:image/svg+xml;base64,"))
        root = ET.fromstring(base64.b64decode(uri.split(",", 1)[1]))
        return root, {item.get("id"): item for item in root.iter() if "id" in item.attrib}

    def test_approved_fallback_and_real_metadata(self):
        for color in ("orange", "cyan", "magenta"):
            asset = ET.parse(ASSETS / f"aac-apollo-dataplay-{color}.svg")
            self.assertEqual(asset.getroot().attrib["viewBox"], "0 0 42.2 33.5")
            _, nodes = self.decode(make_face("Album & X", 231_000, None, color))
            self.assertNotIn("embedded-album-cover", nodes)
            self.assertIn("lower-clear-cover", nodes)
            self.assertEqual(nodes["track-title"].text, "Album & X")
            self.assertEqual(nodes["file-size"].text, "231.0 KB")
            self.assertIsNone(asset.find(".//*[@id='track-title']").text)

    @unittest.skipUnless(Path(FF).exists(), "ffmpeg missing")
    def test_real_indexed_cover_is_not_playable_video(self):
        with TemporaryDirectory() as dirname:
            tmp = Path(dirname)
            audio, picture = tmp/"own.m4a", tmp/"front.png"
            decorated, movie = tmp/"decorated.m4a", tmp/"video.m4a"
            def ff(*args):
                subprocess.run([FF, "-nostdin", "-hide_banner", "-loglevel", "error",
                               "-filter_threads", "1", *map(str, args)], check=True)
            ff("-f", "lavfi", "-i", "sine=d=0.4", "-c:a", "aac", audio)
            ff("-f", "lavfi", "-i", "color=c=red:s=290x200:d=0.1",
               "-frames:v", "1", "-threads", "1", picture)
            ff("-i", audio, "-i", picture, "-map", "0:a", "-map", "1:v",
               "-c", "copy", "-disposition:v", "attached_pic", "-metadata", "title=OWN & ART", decorated)
            token = verify(str(decorated), decorate=True)
            self.assertEqual(token["kind"], "dataplay-aac")
            root, nodes = self.decode(token["face"])
            image = nodes["embedded-album-cover"]
            self.assertEqual(image.attrib["clip-path"], "url(#discClip)")
            self.assertEqual(list(nodes["disc"])[2], image)
            self.assertLess(list(root).index(nodes["disc"]), list(root).index(nodes["lower-clear-cover"]))
            data = base64.b64decode(image.get(f"{{{XLINK}}}href").split(",", 1)[1])
            self.assertEqual(data[16:24], b"\0\0\0\xc0\0\0\0\xc0")
            self.assertEqual(nodes["track-title"].text, "OWN & ART")
            self.assertNotIn("face", verify(str(decorated), token["identity"]))
            _, plain = self.decode(verify(str(audio), decorate=True)["face"])
            self.assertNotIn("embedded-album-cover", plain)
            ff("-i", audio, "-f", "lavfi", "-i", "color=c=red:s=240x200:d=0.4",
               "-map", "0:a", "-map", "1:v", "-c:a", "copy", "-c:v", "mpeg4", "-f", "mp4", movie)
            with self.assertRaises(ValueError):
                verify(str(movie), decorate=True)


if __name__ == "__main__":
    unittest.main()
