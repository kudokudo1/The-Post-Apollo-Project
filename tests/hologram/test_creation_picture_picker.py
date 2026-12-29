"""Exact selected picture bytes to bounded source receipt and thumbnail."""
import base64
import io
from pathlib import Path
import sys
import tempfile
import unittest
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/hologram"))
import creation_picture_picker as picker
import picture_palette_candidate as owner


class PictureChoice(unittest.TestCase):
    def test_selected_bytes_and_thumbnail(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "selected α.png"
            picture = Image.new("RGB", (200, 100), "#E04020")
            picture.paste("#1248E0", (100, 0, 200, 100))
            picture.save(path)
            raw = path.read_bytes()
            result = picker.candidate(str(path))
            self.assertEqual(result["preview"], owner.preview_image(raw))
            self.assertEqual(path.read_bytes(), raw)
            self.assertNotIn(str(path), repr(result))
            with Image.open(io.BytesIO(base64.b64decode(result["thumbnail"]))) as thumb:
                self.assertEqual(thumb.size, (112, 56))
                self.assertEqual(thumb.getpixel((10, 10)), (224, 64, 32, 255))
            path.write_bytes(b"not a picture")
            with self.assertRaises(owner.Rejected):
                picker.candidate(str(path))


if __name__ == "__main__":
    unittest.main()
