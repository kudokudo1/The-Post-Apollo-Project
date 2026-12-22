import dataclasses
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts" / "media"))
from virtual_usb_storage import Mount, SelectedFile, STORE, write_selected


class VirtualUSBStorageTest(unittest.TestCase):
    def setUp(self):
        area = tempfile.TemporaryDirectory()
        self.addCleanup(area.cleanup)
        base = Path(area.name)
        self.folder = base / "selection"
        self.state = base / "state"
        self.folder.mkdir()
        self.state.mkdir(mode=0o700)
        self.source = self.folder / "made-up demo.txt"
        self.source.write_bytes(b"synthetic files only")
        source, folder = self.source.stat(), self.folder.stat()
        self.selected = SelectedFile(self.folder, folder.st_dev, folder.st_ino,
                                     self.source.name, source.st_dev, source.st_ino,
                                     source.st_size, source.st_mtime_ns)
        self.mount = Mount("b" * 32, "shelf:storage-usbc", 1)
        self.current = self.mount
        self.drive = self.state / STORE / self.mount.drive

    def copy(self, selected=None, mount=None, validate=None):
        return write_selected(self.state, self.folder, selected or self.selected,
                              mount or self.mount, validate or (lambda _: self.current))

    def test_copy_and_persist_by_gear_id_no_overwrite(self):
        original = self.source.read_bytes()
        self.assertEqual(self.copy(), {"name": self.source.name, "bytes": len(original)})
        self.assertEqual(self.source.read_bytes(), original)
        self.assertEqual((self.drive / self.source.name).read_bytes(), original)
        self.assertEqual((self.drive / self.source.name).stat().st_mode & 0o777, 0o600)
        self.current = dataclasses.replace(self.mount, generation=2)
        with self.assertRaises(ValueError):
            self.copy()
        with self.assertRaises(FileExistsError):
            self.copy(mount=self.current)
        self.assertEqual(tuple(p.name for p in self.drive.iterdir()), (self.source.name,))

    def test_revoke_before_publish_stays_empty(self):
        iterations = 0

        def unplug(_):
            nonlocal iterations
            iterations += 1
            return self.mount if iterations < 3 else None

        with self.assertRaisesRegex(ValueError, "MOUNT NO LONGER CURRENT"):
            self.copy(validate=unplug)
        self.assertEqual(list(self.drive.iterdir()), [])

    def test_wrong_folder_witness_and_traversal(self):
        with self.assertRaisesRegex(ValueError, "FOLDER CHANGED"):
            self.copy(dataclasses.replace(self.selected, folder_inode=0))
        with self.assertRaises(ValueError):
            self.copy(dataclasses.replace(self.selected, name="../elsewhere"))
        self.assertFalse(self.drive.exists())

    def test_source_replacement_same_bytes_is_rejected(self):
        old = self.folder / "previous"
        self.source.rename(old)
        self.source.write_bytes(old.read_bytes())
        with self.assertRaisesRegex(ValueError, "SELECTED FILE CHANGED"):
            self.copy()
        self.assertFalse(self.drive.exists())

    def test_symlink_source_and_storage_dont_follow(self):
        old = self.folder / "previous"
        self.source.rename(old)
        self.source.symlink_to(old)
        with self.assertRaises(OSError):
            self.copy()
        self.source.unlink()
        old.rename(self.source)
        wrong = self.folder / "other"
        wrong.mkdir()
        (self.state / STORE).symlink_to(wrong, target_is_directory=True)
        with self.assertRaises(OSError):
            self.copy()
        self.assertEqual(list(wrong.iterdir()), [])

    def test_source_mutation_before_publication(self):
        iterations = 0

        def change(_):
            nonlocal iterations
            iterations += 1
            if iterations == 2:
                self.source.write_bytes(b"changed in transit")
            return self.mount

        with self.assertRaisesRegex(ValueError, "SELECTED FILE CHANGED"):
            self.copy(validate=change)
        self.assertEqual(list(self.drive.iterdir()), [])

    def test_unplugged_and_fabricated_mount(self):
        self.current = None
        with self.assertRaisesRegex(ValueError, "MOUNT NO LONGER CURRENT"):
            self.copy()
        with self.assertRaisesRegex(ValueError, "EXACT STORAGE MOUNT REQUIRED"):
            self.copy(mount=dataclasses.replace(self.mount, drive="../../wrong"))
        self.assertFalse(self.drive.exists())


if __name__ == "__main__":
    unittest.main()
