"""Private fake owner verifies only exact installed helper and receipt."""
import os
import importlib.util
from unittest.mock import patch
from pathlib import Path
import socket
import subprocess
import tempfile
import unittest
ROOT=Path(__file__).resolve().parents[2]
SCRIPT=ROOT/"scripts/power/kitty_pre_exit.py"
OWNER="post-apollo-pretty-kitty-checkpoint"

class PreExit(unittest.TestCase):
    def test_unmanaged_managed_invalid_and_verified(self):
        with tempfile.TemporaryDirectory() as t:
            base=Path(t);runtime=base/"runtime";runtime.mkdir(mode=0o700)
            home=base/"home";home.mkdir()
            env=dict(os.environ,HOME=str(home),XDG_RUNTIME_DIR=str(runtime))
            def run():
                p=subprocess.run(["python3","-B",str(SCRIPT)],env=env,capture_output=True)
                self.assertEqual(p.stdout,b"");self.assertEqual(p.stderr,b"")
                return p.returncode
            self.assertEqual(run(),10)
            managed=runtime/OWNER;managed.mkdir(mode=0o700)
            self.assertEqual(run(),1) # stale runtime cannot be silently bypassed
            try:
                sock=socket.socket(socket.AF_UNIX)
            except PermissionError:
                # Restricted cloud executor may forbid AF_UNIX. Run the
                # real helper subprocess and exact bridge checks with only
                # that socket predicate injected; hosted Linux uses a real
                # socket below rather than silently dropping the test.
                print("AF_UNIX unavailable: bridge process/receipt witness uses one synthetic socket predicate")
                spec=importlib.util.spec_from_file_location("preexit",SCRIPT)
                module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
                actual=module.private
                def run():
                    with patch.dict(os.environ,env),patch.object(module,"private",side_effect=lambda p,k: True if p==managed/"kitty.sock" else actual(p,k)):
                        return module.checkpoint()
                sock=None
            else:
                sock.bind(str(managed/"kitty.sock"));os.chmod(managed/"kitty.sock",0o600)
            try:
                self.assertEqual(run(),1)
                helper=home/".local/bin/pretty-kitty-checkpoint";helper.parent.mkdir(parents=True)
                helper.write_text("#!/bin/sh\n[ \"$1\" = save ] || exit 1\nprintf 'KITTY CHECKPOINT SAVED // 2 WINDOWS\\n'\n")
                helper.chmod(0o700)
                self.assertEqual(run(),0)
                helper.write_text("#!/bin/sh\nprintf 'fake success\\n'\n")
                self.assertEqual(run(),1)
                helper.write_text("#!/bin/sh\nprintf 'KITTY CHECKPOINT SAVED // 2 WINDOWS\\n'\nexit 7\n")
                self.assertEqual(run(),1)
                helper.chmod(0o722)
                self.assertEqual(run(),1)
            finally:
                if sock is not None:sock.close()

if __name__=="__main__":unittest.main()
