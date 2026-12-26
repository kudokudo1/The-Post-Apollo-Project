import importlib.util
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('volume', Path(__file__).parents[2] / 'services/media/Px5CardVolume.py')
volume = importlib.util.module_from_spec(spec)
spec.loader.exec_module(volume)

class CardVolumeTest(unittest.TestCase):
    def test_moves_source_of_truth_and_restart(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d)
            files={name: (name+'\n').encode() for name in volume.FILES}
            for name,data in files.items(): (root/name).write_bytes(data)
            inode=(root/volume.FILES[0]).stat().st_ino
            (root/'px7-take-labels-v1.json').write_text('untouched')
            with self.assertRaises(ValueError): volume.migrate(root)
            card_id=volume.migrate(root,confirmed=True)
            card=root/volume.CARD_DIR/card_id
            for name,data in files.items():
                self.assertFalse((root/name).exists()); self.assertEqual((card/name).read_bytes(),data)
            self.assertEqual((card/volume.FILES[0]).stat().st_ino,inode)
            self.assertEqual((root/'px7-take-labels-v1.json').read_text(),'untouched')
            self.assertEqual(volume.migrate(root,confirmed=True),card_id)
            (root/volume.FILES[0]).write_text('must not overwrite')
            with self.assertRaises(ValueError): volume.migrate(root,confirmed=True)
    def test_interrupted_move_resumes(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d)
            for name in volume.FILES: (root/name).write_text(name)
            original=volume.os.rename; calls=[]
            def fail_second(a,b):
                calls.append(a)
                if len(calls)==2: raise OSError('simulated interruption')
                original(a,b)
            with patch.object(volume.os,'rename',fail_second),self.assertRaises(OSError):
                volume.migrate(root,confirmed=True)
            self.assertTrue((root/volume.JOURNAL).exists()); self.assertFalse((root/volume.MANIFEST).exists())
            card_id=volume.migrate(root,confirmed=True)
            for name in volume.FILES: self.assertEqual((root/volume.CARD_DIR/card_id/name).read_text(),name)
            self.assertFalse((root/volume.JOURNAL).exists())
    def test_symlink_refused(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d); (root/'unrelated').write_text('private')
            (root/volume.FILES[0]).symlink_to(root/'unrelated')
            with self.assertRaises(ValueError): volume.migrate(root,confirmed=True)
            self.assertEqual((root/'unrelated').read_text(),'private')
            self.assertFalse((root/volume.MANIFEST).exists())

if __name__=='__main__': unittest.main()
