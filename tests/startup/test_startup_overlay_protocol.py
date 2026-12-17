#!/usr/bin/python3
"""Private kernel-peer/readiness tests; NO display, application, or network."""
import importlib.util
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import time
import unittest

ROOT=Path(__file__).resolve().parents[2]
HELPER=ROOT/"scripts/startup_overlay.py"
spec=importlib.util.spec_from_file_location("overlay", HELPER)
overlay=importlib.util.module_from_spec(spec)
spec.loader.exec_module(overlay)


class StartupIdentity(unittest.TestCase):
    def test_only_original_child_and_token_unlock(self):
        with tempfile.TemporaryDirectory() as tmp, socket.socket(socket.AF_UNIX,socket.SOCK_SEQPACKET) as listener:
            endpoint=tmp+"/ready"
            listener.bind(endpoint)
            listener.listen(4)
            listener.setblocking(False)
            def env(token):
                return {overlay.TOKEN:token,overlay.ENDPOINT:endpoint,"PATH":"/usr/bin:/bin"}
            command=[sys.executable,str(HELPER),"--ready"]
            launcher="import subprocess,sys; sys.exit(subprocess.call(sys.argv[1:]))"

            def await_pending():
                import select
                self.assertTrue(select.select([listener],[],[],2)[0],"helper never connected")

            with subprocess.Popen([sys.executable,"-c","import time; time.sleep(.65)"]) as wrong_owner:
                with subprocess.Popen(command,env=env("launch-local")) as outsider:
                    await_pending()
                    self.assertFalse(overlay.verified_ready(listener,"launch-local",wrong_owner))
                    self.assertEqual(outsider.wait(timeout=2),1,"same UID isn't target custody")

            with subprocess.Popen([sys.executable,"-c",launcher,*command],env=env("other-token")) as wrong:
                await_pending()
                self.assertFalse(overlay.verified_ready(listener,"launch-local",wrong))
                self.assertEqual(wrong.wait(timeout=2),1)

            with subprocess.Popen([sys.executable,"-c",launcher,*command],env=env("launch-local")) as actual:
                await_pending()
                self.assertTrue(overlay.verified_ready(listener,"launch-local",actual))
                self.assertEqual(actual.wait(timeout=2),0)

    def test_ordinary_shell_does_not_load_witness(self):
        shell=(ROOT/"shell.qml").read_text()
        self.assertIn('active: !!Quickshell.env("POST_APOLLO_STARTUP_TOKEN")',shell)
        self.assertIn('source: active ? Qt.resolvedUrl("components/StartupReadinessWitness.qml") : ""',shell)
        qs_witness=(ROOT/"components/StartupReadinessWitness.qml").read_text()
        self.assertEqual(qs_witness.count("function onFrameSwapped()"),2)
        self.assertIn("topPainted && bottomPainted",qs_witness)

if __name__=="__main__":
    unittest.main()
