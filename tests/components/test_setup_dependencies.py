import importlib.util
import json
import pathlib
import subprocess
from types import SimpleNamespace
import unittest

ROOT=pathlib.Path(__file__).resolve().parents[2]
spec=importlib.util.spec_from_file_location("dependencies",ROOT/"scripts/setup/dependencies.py")
d=importlib.util.module_from_spec(spec);spec.loader.exec_module(d)

class Runner:
    def __init__(self,ready=False,staged=False,success=True):
        self.ready=ready;self.staged=staged;self.success=success;self.commands=[]
    def __call__(self,command,**kwargs):
        self.commands.append(command)
        if command==d.PROBE:return SimpleNamespace(returncode=0 if self.ready else 1)
        if command==["/usr/bin/rpm-ostree","status","--json"]:
            return SimpleNamespace(returncode=0,stdout=json.dumps({"deployments":[{"booted":True},{"booted":False,"staged":self.staged}]}))
        if command==["/usr/bin/pkcon","install","python3-sgp4"] or command[0]=="/usr/bin/pkexec":
            self.ready=self.success
        return SimpleNamespace(returncode=0 if self.success else 1)

def mutable():return {"id":"fedora","version":"44","atomic":False}
def atomic():return {"id":"fedora","version":"44","atomic":True}
def tools(name):return "/usr/bin/"+name if name in ("pkcon","pkexec","rpm-ostree","foot") else None

class DependencyPolicy(unittest.TestCase):
    def test_default_manifest_and_actual_interpreter_contract(self):
        self.assertEqual(d.record("soul-iss")["package"],"python3-sgp4")
        with self.assertRaises(ValueError):d.record("arbitrary")
        self.assertEqual(d.PROBE[:2],["/usr/bin/python3","-I"])
        r=Runner();self.assertEqual(d.check("soul-iss",r,atomic)["state"],"missing")
        self.assertEqual(r.commands,[d.PROBE])
        r.ready=True;self.assertEqual(d.plan("soul-iss",r,atomic,tools)["state"],"ready")
        self.assertEqual(r.commands[-1],d.PROBE)
    def test_unsupported_and_no_fallback(self):
        r=Runner();self.assertEqual(d.plan("soul-iss",r,lambda:{"id":"ubuntu","version":"24","atomic":False},tools)["state"],"unsupported")
        self.assertEqual(d.plan("soul-iss",r,atomic,lambda _:None)["state"],"blocked")
        r.staged=True;self.assertEqual(d.plan("soul-iss",r,atomic,tools)["state"],"blocked")
        self.assertFalse(any("install" in c for c in r.commands))
    def test_mutable_commands(self):
        r=Runner()
        self.assertEqual(d.plan("soul-iss",r,mutable,tools)["command"],["/usr/bin/pkcon","install","python3-sgp4"])
        p=d.plan("soul-iss",r,mutable,lambda n:tools(n) if n!="pkcon" else None,lambda:"/usr/bin/dnf5")
        self.assertEqual(p["command"],["/usr/bin/pkexec","/usr/bin/dnf5","--setopt=assumeyes=False","--setopt=defaultyes=False","install","python3-sgp4"])
        self.assertEqual(d.install("soul-iss",r,mutable,tools,tty=lambda:True,approve=lambda _: "INSTALL"),0)
        self.assertEqual(d.check("soul-iss",r,mutable)["state"],"ready")
    def test_atomic_consent_and_recheck(self):
        r=Runner()
        self.assertEqual(d.install("soul-iss",r,atomic,tools,tty=lambda:False),3)
        self.assertEqual(d.install("soul-iss",r,atomic,tools,tty=lambda:True,approve=lambda _: "NO"),1)
        def change(_):r.staged=True;return "INSTALL"
        self.assertEqual(d.install("soul-iss",r,atomic,tools,tty=lambda:True,approve=change),3)
        self.assertFalse(any("install" in x for x in r.commands))
        r.staged=False
        self.assertEqual(d.install("soul-iss",r,atomic,tools,tty=lambda:True,approve=lambda _: "INSTALL"),0)
        self.assertIn(["/usr/bin/rpm-ostree","install","python3-sgp4"],r.commands)
        self.assertFalse(r.ready)
        self.assertFalse(any("reboot" in x for x in r.commands))
    def test_explicit_launch_only_review(self):
        r=Runner();calls=[]
        def launch(command,**kwargs):calls.append(command)
        self.assertEqual(d.launch("soul-iss",r,mutable,tools,launcher=launch)["state"],"review-requested")
        self.assertEqual(calls[0][:5],["/usr/bin/foot","--app-id","post-apollo-dependency-review","-e","/usr/bin/python3"])
        self.assertEqual(calls[0][-3:],["--install","soul-iss","--terminal-review"])
        self.assertFalse(any("install" in x for x in r.commands))
        r.ready=True
        self.assertEqual(d.launch("soul-iss",r,mutable,tools,launcher=launch)["state"],"ready")
        self.assertEqual(len(calls),1)

if __name__=="__main__":unittest.main()
