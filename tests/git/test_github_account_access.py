import importlib.util
import json
import os
from pathlib import Path
import subprocess
import unittest
from unittest.mock import patch

path=Path(__file__).resolve().parents[2]/"services/github/GitHubAccountAccess.py"
spec=importlib.util.spec_from_file_location("access",path)
access=importlib.util.module_from_spec(spec);spec.loader.exec_module(access)


def response(headers="X-OAuth-Scopes: repo, gist", login="fixture"):
    return subprocess.CompletedProcess([],0,("HTTP/2 200 OK\r\n"+headers+"\r\n\r\n"+json.dumps({"id":42,"login":login,"name":"Fixture","email":"public@example.invalid","bio":"actual bio","html_url":"https://unsafe.invalid","secret":"never include"})).encode())


class AccessTest(unittest.TestCase):
    def test_handoff_fixed_no_secrets(self):
        commands=[]
        def fake_find(s):return "/fixture/"+s if s in {"gh","kitty"} else None
        def fake_spawn(args,**kwargs):commands.append((args,kwargs))
        with patch.dict(os.environ,{},clear=True):
            self.assertIn("OPEN REQUESTED",access.launch("signin",fake_find,fake_spawn)["status"])
            self.assertIn("OPEN REQUESTED",access.launch("switch",fake_find,fake_spawn)["status"])
            self.assertEqual(access.launch("https://unsafe.invalid",fake_find,fake_spawn)["status"],"REFUSED")
        self.assertEqual(commands[0][0],["/fixture/kitty","--hold","/fixture/gh","auth","login","--hostname","github.com","--web"])
        self.assertEqual(commands[1][0],["/fixture/kitty","--hold","/fixture/gh","auth","switch","--hostname","github.com"])
        self.assertNotIn("--insecure-storage",str(commands))
        with patch.dict(os.environ,{"GH_TOKEN":"synthetic"},clear=True):
            self.assertIn("ENVIRONMENT_AUTH",access.launch("signin",fake_find,fake_spawn)["status"])
        self.assertEqual(len(commands),2)
    def test_verified_minimized_read(self):
        replies=iter([response(),subprocess.CompletedProcess([],0,b"primary@example.invalid\n"),subprocess.CompletedProcess([],0,b"42")])
        calls=[]
        def run(args):calls.append(args);return next(replies)
        r=access.profile_read(run)
        self.assertEqual(r["status"],"VERIFIED")
        self.assertEqual(r["profile"]["html_url"],"https://github.com/fixture")
        self.assertEqual(r["profile"]["primaryEmail"],"primary@example.invalid")
        self.assertIn("SCOPE REPORTED",r["profile"]["notificationScope"])
        self.assertNotIn("never include",str(r))
        self.assertEqual(calls,[["--include","user"],["user/emails","--jq","map(select(.primary == true))[0].email // empty"],["user","--jq",".id"]])
    def test_no_permission_and_account_switch(self):
        replies=iter([response(headers="X-OAuth-Scopes: gist"),subprocess.CompletedProcess([],1,b"secret"),subprocess.CompletedProcess([],0,b"42")])
        r=access.profile_read(lambda args:next(replies));self.assertEqual(r["status"],"VERIFIED")
        self.assertFalse(r["profile"]["primaryEmailAvailable"]);self.assertEqual(r["profile"]["primaryEmail"],"")
        self.assertIn("SCOPE NOT REPORTED",r["profile"]["notificationScope"])
        replies=iter([response(),subprocess.CompletedProcess([],0,b"primary@example.invalid"),subprocess.CompletedProcess([],0,b"99")])
        self.assertEqual(access.profile_read(lambda args:next(replies)),{"status":"ACCOUNT CHANGED // REFRESH"})
    def test_missing_invalid_auth(self):
        self.assertEqual(access.profile_read(lambda args:subprocess.CompletedProcess([],1,b"secret"))["status"],"NOT VERIFIED // SIGN IN OR REFRESH")
        self.assertEqual(access.profile_read(lambda args:response(login="unsafe/path"))["status"],"NOT VERIFIED // SIGN IN OR REFRESH")

if __name__=="__main__":unittest.main()
