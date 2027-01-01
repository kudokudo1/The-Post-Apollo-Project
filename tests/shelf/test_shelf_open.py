import importlib.machinery
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

script = Path(__file__).resolve().parents[2] / "scripts/credenza/credenza-open"
loader = importlib.machinery.SourceFileLoader("shelf_open", str(script))
spec = importlib.util.spec_from_loader(loader.name, loader)
module = importlib.util.module_from_spec(spec)
loader.exec_module(module)

class CredenzaOpen(unittest.TestCase):
    def test_brand_and_stable_routes(self):
        root = Path(__file__).resolve().parents[2]
        desktop = (root / "config/desktop/post-apollo-shelf.desktop").read_text()
        self.assertIn("Name=Post Apollo Credenza", desktop)
        self.assertIn("Exec=credenza-open %u", desktop)
        self.assertIn("MimeType=inode/directory;", desktop)
        qml = (root / "widgets/CredenzaW.qml").read_text()
        self.assertEqual(qml.count('target: "credenza"'), 1)
        self.assertEqual(qml.count('target: "shelf"'), 1)
        self.assertIn('widgetId:"shelf"', qml)
        self.assertIn('widgetHeading: widgetName + " // " + root.activeDirectory', qml)
        self.assertIn('activeDirectory: ordinaryFiles.currentDir', qml)
        self.assertEqual(qml.count("FileService {"),1)
        self.assertEqual(qml.count("CredenzaExplorerLayout {"),1)
        self.assertIn("shelfUnifiedBrowse:true",qml)
        self.assertIn('exec credenza-open "$@"', (root / "scripts/shelf/shelf-open").read_text())


    def test_desktop_launch(self):
        with tempfile.TemporaryDirectory() as fixture:
            folder = Path(fixture) / 'A $(printf not-a-command) # café'
            folder.mkdir()
            self.assertEqual(module.directory(folder.as_uri()), str(folder))
            self.assertEqual(module.directory(folder.as_uri().replace("file://", "file://localhost")), str(folder))
            with patch.object(module.subprocess, "run") as run:
                run.return_value.returncode = 0
                self.assertEqual(module.main([folder.as_uri()]), 0)
                run.assert_called_once_with(["qs", "ipc", "call", "credenza", "openDirectory", str(folder)], check=False)
            with patch.object(module.subprocess, "run") as run:
                run.return_value.returncode = 0
                self.assertEqual(module.main([]), 0)
                run.assert_called_once_with(["qs", "ipc", "call", "credenza", "openFiles"], check=False)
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
