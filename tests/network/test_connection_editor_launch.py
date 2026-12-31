"""Fixed NetworkManager editor handoff contract; no real desktop invocation."""
import importlib.util
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import Mock, patch
ROOT=Path(__file__).resolve().parents[2]
spec=importlib.util.spec_from_file_location("editor",ROOT/"scripts/network/connection_editor_launch.py")
editor=importlib.util.module_from_spec(spec);spec.loader.exec_module(editor)

class ConnectionEditorTest(unittest.TestCase):
    def test_fixed_executable_and_detached_command(self):
        child=Mock();child.wait.side_effect=subprocess.TimeoutExpired(str(editor.EDITOR),.45)
        spawn=Mock(return_value=child)
        with patch.object(Path,"is_file",return_value=True),patch.object(editor.os,"access",return_value=True):
            self.assertEqual(editor.launch(spawn=spawn),{"ok":True,"state":"started"})
        spawn.assert_called_once_with(["/usr/bin/nm-connection-editor"],stdin=subprocess.DEVNULL,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,start_new_session=True,close_fds=True)
    def test_missing_does_not_launch(self):
        spawn=Mock()
        with tempfile.TemporaryDirectory() as d:
            self.assertEqual(editor.launch(Path(d)/"absent",spawn),{"ok":False,"state":"missing"})
        spawn.assert_not_called()
    def test_actual_private_exit_success_and_failure(self):
        with tempfile.TemporaryDirectory() as d:
            fixture=Path(d)/"fixture"
            for code,expect in [(0,{"ok":True,"state":"handed-off"}),(7,{"ok":False,"state":"failed","exitCode":7})]:
                fixture.write_text(f"#!/bin/sh\n[ \"$#\" -eq 0 ] || exit 99\nexit {code}\n")
                fixture.chmod(0o700)
                self.assertEqual(editor.launch(fixture),expect)
    def test_os_launch_refusal(self):
        with patch.object(Path,"is_file",return_value=True),patch.object(editor.os,"access",return_value=True):
            self.assertEqual(editor.launch(spawn=Mock(side_effect=OSError("fixture"))),{"ok":False,"state":"start-failed"})

if __name__=="__main__":
    unittest.main()
