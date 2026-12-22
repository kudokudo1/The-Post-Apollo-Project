import importlib.machinery
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

script = Path(__file__).resolve().parents[2] / "scripts/shelf/shelf-open"
loader = importlib.machinery.SourceFileLoader("shelf_open", str(script))
spec = importlib.util.spec_from_loader(loader.name, loader)
module = importlib.util.module_from_spec(spec)
loader.exec_module(module)

class ShelfOpen(unittest.TestCase):
    def test_desktop_launch(self):
        with tempfile.TemporaryDirectory() as fixture:
            folder = Path(fixture) / 'A $(printf not-a-command) # café'
            folder.mkdir()
            self.assertEqual(module.directory(folder.as_uri()), str(folder))
            self.assertEqual(module.directory(folder.as_uri().replace("file://", "file://localhost")), str(folder))
            with patch.object(module.subprocess, "run") as run:
                run.return_value.returncode = 0
                self.assertEqual(module.main([folder.as_uri()]), 0)
                run.assert_called_once_with(["qs", "ipc", "call", "shelf", "openDirectory", str(folder)], check=False)
            with patch.object(module.subprocess, "run") as run:
                run.return_value.returncode = 0
                self.assertEqual(module.main([]), 0)
                run.assert_called_once_with(["qs", "ipc", "call", "shelf", "openFiles"], check=False)
            alias = Path(fixture) / "link"
            alias.symlink_to(folder)
            with self.assertRaises(ValueError):
                module.directory(str(alias))
            for target in ["smb://host/docs", "file://host/tmp", "file:///%00", "file:///%ZZ", "file:///tmp?thing=2",
                           "file:///tmp/../", "//localhost/tmp", "-exec"]:
                with self.subTest(target=target), self.assertRaises(ValueError):
                    module.directory(target)

if __name__ == "__main__":
    unittest.main()
