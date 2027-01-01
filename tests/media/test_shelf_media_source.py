from pathlib import Path
import os
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/media"))
from credenza_media_source import inspect_mp3, inspect_tape


class ShelfMedia(unittest.TestCase):
    def test_exact_mp3_and_replacement_or_wrong_type(self):
        with tempfile.TemporaryDirectory() as target:
            root=Path(target)
            path=root/"Track.mp3"
            subprocess.run(["/usr/bin/ffmpeg","-v","error","-f","lavfi","-i","sine=d=0.3",
                            "-c:a","libmp3lame",path],check=True)
            st=path.stat()
            row=(st.st_dev,st.st_ino,st.st_size,st.st_mtime_ns)
            proof=inspect_mp3(str(path),str(root),row)
            self.assertEqual(proof["identity"],inspect_mp3(str(path),str(root),proof["identity"])["identity"])
            path.rename(root/"old.mp3")
            path.write_bytes(b"not mp3"*50)
            with self.assertRaises(ValueError):
                inspect_mp3(str(path),str(root),proof["identity"])
            info=path.stat()
            with self.assertRaises(subprocess.CalledProcessError):
                inspect_mp3(str(path),str(root),(info.st_dev,info.st_ino,info.st_size,info.st_mtime_ns))
            alias=root/"aliased.mp3"
            alias.symlink_to(root/"old.mp3")
            with self.assertRaises(OSError):
                inspect_mp3(str(alias),str(root),row)

    def test_cassette_path_is_original_folder_not_an_alias(self):
        with tempfile.TemporaryDirectory() as target:
            root=Path(target); folder=root/"recordings"; folder.mkdir()
            before=folder.stat()
            readback=inspect_tape(str(folder))
            self.assertEqual(readback,{"folder":str(folder),"identity":f"{before.st_dev}:{before.st_ino}"})
            issued=inspect_tape(str(folder),readback["identity"],str(root),desktop_proof=True)
            self.assertEqual(issued["desktopIdentity"],f"{before.st_dev}:{before.st_ino}:{before.st_ctime_ns}")
            alias=root/"alias"; alias.symlink_to(folder,target_is_directory=True)
            with self.assertRaises(OSError):
                inspect_tape(str(alias))
            folder.rmdir()
            with self.assertRaises(OSError):
                inspect_tape(str(folder))

    def test_selected_cassette_only_uses_original_direct_directory(self):
        with tempfile.TemporaryDirectory() as target:
            root=Path(target)
            folder=root/"selected"; folder.mkdir()
            source=folder/"keep.txt"; source.write_text("original", encoding="utf-8")
            st=folder.stat()
            exact=f"{st.st_dev}:{st.st_ino}"
            self.assertEqual(inspect_tape(str(folder),exact,str(root))["identity"],exact)
            with self.assertRaises(ValueError):
                inspect_tape(str(folder),exact,str(root/"elsewhere"))
            folder.rename(root/"retained")
            folder.mkdir()
            with self.assertRaises(ValueError):
                inspect_tape(str(folder),exact,str(root))
            folder.rmdir()
            folder.symlink_to(root/"retained",target_is_directory=True)
            with self.assertRaises(OSError):
                inspect_tape(str(folder),exact,str(root))
            self.assertEqual((root/"retained"/"keep.txt").read_text(encoding="utf-8"),"original")


if __name__=="__main__":
    unittest.main()
