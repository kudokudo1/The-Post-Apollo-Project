"""Startup probe qualification in the existing disposable root CI container."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"services/projects"))
from TaskProductionStartupProbe import select

class StartupProbe(unittest.TestCase):
    def test_routes(self):
        self.assertEqual(os.geteuid(),0)
        self.assertEqual(os.environ.get("POST_APOLLO_R3P5B_ISOLATED_CONTAINER"),"1")
        self.assertEqual(os.environ.get("GITHUB_ACTIONS"),"true")
        with tempfile.TemporaryDirectory(dir="/root",prefix="tasks-route-admin-") as a, tempfile.TemporaryDirectory(prefix="tasks-route-user-") as d:
            admin=Path(a)/"post-apollo";data=Path(d)/"data"
            route=lambda:select(data,65534,admin)
            self.assertEqual(route(),"LEGACY")
            admin.mkdir(mode=0o755);data.mkdir()
            self.assertEqual(route(),"LEGACY")
            # Installed release alone is not user activation.
            (admin/"tasks-release.json").write_text("{}")
            self.assertEqual(route(),"LEGACY")
            layout=data/"tasks-sqlite-v1";activation=admin/"tasks-activation-65534.json"
            layout.mkdir()
            self.assertEqual(route(),"BLOCKED")
            activation.write_text("{}");activation.chmod(0o644)
            self.assertEqual(route(),"SQLITE") # actual host must validate contents
            alias=Path(d)/"home-alias";alias.symlink_to(data,target_is_directory=True)
            self.assertEqual(select(alias,65534,admin),"SQLITE")
            activation.chmod(0o666)
            self.assertEqual(route(),"BLOCKED")
            activation.chmod(0o644);activation.unlink()
            activation.symlink_to(admin/"missing")
            self.assertEqual(route(),"BLOCKED")
            activation.unlink();activation.write_text("{}")
            layout.rmdir()
            self.assertEqual(route(),"BLOCKED")
            layout.symlink_to(data/"missing")
            self.assertEqual(route(),"BLOCKED")
            activation.unlink()
            self.assertEqual(route(),"BLOCKED")
            layout.unlink();layout.write_text("partial")
            self.assertEqual(route(),"BLOCKED")
            layout.unlink()
            self.assertEqual(route(),"LEGACY")
            admin.chmod(0o777)
            with self.assertRaises(ValueError):route()
            admin.chmod(0o755)
            self.assertEqual(select(data,0,admin),"LEGACY")
            layout.mkdir()
            self.assertEqual(select(data,0,admin),"BLOCKED")
            layout.rmdir()
            root_activation=admin/"tasks-activation-0.json"
            root_activation.write_text("{}")
            self.assertEqual(select(data,0,admin),"BLOCKED")
            root_activation.unlink()
            with self.assertRaises(ValueError):select(data,-1,admin)
            with self.assertRaises(ValueError):select(Path("relative"),65534,admin)
        # Exercise real command on a new data directory with no activation.
        # No system files are created or changed.
        self.assertFalse(Path("/etc/post-apollo").exists())
        with tempfile.TemporaryDirectory(prefix="tasks-route-cli-") as d:
            data=Path(d)
            os.chown(data,65534,65534)
            script=ROOT/"services/projects/TaskProductionStartupProbe.py"
            def run(*args):
                return subprocess.run([sys.executable,"-B","-I",str(script),*args],
                    user=65534,group=65534,extra_groups=[],capture_output=True,text=True,timeout=5)
            p=run(str(data))
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(p.stdout.strip(),'{"format":1,"route":"LEGACY"}')
            (data/"tasks-sqlite-v1").mkdir()
            p=run(str(data))
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(p.stdout.strip(),'{"format":1,"route":"BLOCKED"}')
            p=run("relative")
            self.assertNotEqual(p.returncode,0);self.assertEqual(p.stdout,"")
        print("R3P6C_STARTUP_PROBE_PASS: no legacy fallback after partial layout or activation")

if __name__=="__main__":unittest.main(verbosity=2)
