"""Synthetic album receipts for explicit CD/DVD selections and Opus vinyl art."""
import base64
from pathlib import Path
import struct
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/media"))
from hifi_catalog_cover import inspection
from hifi_choose_video import exact

FF = "/usr/bin/ffmpeg"


@unittest.skipUnless(Path(FF).exists(), "ffmpeg missing")
class SelectedCover(unittest.TestCase):
    def setUp(self):
        scratch = TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.root = Path(scratch.name)
        self.pic = self.root/"preview.png"
        self.ff("-f", "lavfi", "-i", "color=c=red:s=210x320:d=0.1", "-frames:v", "1",
                "-threads", "1", self.pic)

    def ff(self, *args):
        subprocess.run([FF, "-nostdin", "-v", "error", "-filter_threads", "1", *map(str, args)], check=True)

    def assertCover(self, payload):
        data = base64.b64decode(payload, validate=True)
        self.assertLess(len(data),160000)
        self.assertEqual(data[16:24],struct.pack(">II",192,192))

    def test_selected_standard_cd_and_symlink_refusal(self):
        audio, m = self.root/"track.mp3", self.root/"album.mp3"
        self.ff("-f", "lavfi", "-i", "sine=d=0.3", "-c:a", "libmp3lame", audio)
        self.ff("-i",audio,"-i",self.pic,"-map","0:a","-map","1:v","-c","copy",
                "-disposition:v","attached_pic",m)
        self.assertCover(inspection(str(self.root), m.name))
        self.assertEqual(inspection(str(self.root), audio.name), "")
        bad = self.root/"alias.mp3"
        bad.symlink_to(m)
        self.assertEqual(inspection(str(self.root), bad.name), "")
        self.assertEqual(inspection(str(self.root), "../album.mp3"), "")

    def test_tagged_opus_vinyl_source_receipt(self):
        audio = self.root/"track.opus"
        image = self.pic.read_bytes()
        mime = b"image/png"
        block = struct.pack(">II",3,len(mime)) + mime + struct.pack(">IIIIII",0,210,320,24,0,len(image)) + image
        tag = base64.b64encode(block).decode()
        self.ff("-f","lavfi","-i","sine=d=0.3","-c:a","libopus","-metadata",
                "METADATA_BLOCK_PICTURE="+tag,audio)
        self.assertCover(inspection(str(self.root),audio.name))

    def test_dvd_entire_frame_is_not_art_only_attached_picture(self):
        movie, disc = self.root/"movie.mp4", self.root/"disc.mp4"
        self.ff("-f","lavfi","-i","color=c=blue:s=100x100:d=0.3","-c:v","mpeg4",movie)
        self.assertEqual(exact(str(movie),decorate=True)["coverPng"],"")
        self.ff("-i",movie,"-i",self.pic,"-map","0:v","-map","1:v","-c","copy",
                "-disposition:v:1","attached_pic", disc)
        self.assertCover(exact(str(disc),decorate=True)["coverPng"])
        self.assertEqual(exact(str(disc))["coverPng"],"")
        with self.assertRaises(ValueError):
            exact(str(disc),decorate=True,expected_shelf=(1,0))


if __name__ == "__main__":
    unittest.main()
