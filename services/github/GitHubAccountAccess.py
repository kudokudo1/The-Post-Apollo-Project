#!/usr/bin/env python3
"""Explicit GitHub CLI account handoff and minimal profile readback.

No token/password access, logging, storage, auth refresh or automatic sign-in.
gh and the user's interactive browser/terminal remain the credential owner.
"""
import json
import os
import re
import shutil
import subprocess
import sys
from typing import Callable

TERMINALS = (("kitty", ("--hold",)), ("foot", ("-e",)),
             ("alacritty", ("-e",)), ("konsole", ("-e",)))
LOGIN = re.compile(r"[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})\Z")


def clean_env(interactive=False):
    env = dict(os.environ)
    env.pop("GH_DEBUG", None)
    env.pop("DEBUG", None)
    env["NO_COLOR"] = "1"
    if interactive:
        env.pop("GH_PROMPT_DISABLED", None)
    else:
        env["GH_PROMPT_DISABLED"] = "1"
        env["GH_PAGER"] = "cat"
    return env


def launch(action, find=shutil.which, spawn=subprocess.Popen):
    # Don't even read the contents of an environment credential; gh will not
    # switch its effective environment-authenticated account in such a session.
    if any(k in os.environ for k in ("GH_TOKEN", "GITHUB_TOKEN")):
        return {"status":"ENVIRONMENT_AUTH // USE EXISTING GH SESSION"}
    args = {"signin": ["auth", "login", "--hostname", "github.com", "--web"],
            "switch": ["auth", "switch", "--hostname", "github.com"]}.get(action)
    if args is None:
        return {"status":"REFUSED"}
    gh = find("gh")
    if not gh or not os.path.isabs(gh):
        return {"status":"GH UNAVAILABLE"}
    for terminal, flags in TERMINALS:
        path = find(terminal)
        if not path or not os.path.isabs(path):
            continue
        try:
            spawn([path, *flags, gh, *args], stdin=subprocess.DEVNULL,
                  stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                  env=clean_env(True), start_new_session=True, close_fds=True)
            # Process spawn is not an authentication receipt.
            return {"status":"OPEN REQUESTED // COMPLETE IN GH, THEN REFRESH"}
        except OSError:
            continue
    return {"status":"TERMINAL UNAVAILABLE"}


def call(args):
    return subprocess.run(["gh","api","--hostname","github.com","--method","GET",*args],
                          stdin=subprocess.DEVNULL,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,
                          timeout=12,check=False,env=clean_env())


def parse_profile(stdout):
    if len(stdout)>256000:
        raise ValueError("oversize")
    header,sep,payload=stdout.replace(b"\r\n", b"\n").partition(b"\n\n")
    if not sep or not re.match(rb"HTTP/[0-9.]+ 200(?: |\n|$)",header):
        raise ValueError("not successful")
    headers={}
    for line in header.splitlines()[1:]:
        key,_,value=line.partition(b":")
        headers[key.decode("ascii",errors="ignore").lower()]=value.decode("ascii",errors="ignore").strip()
    raw=json.loads(payload)
    login,account=raw.get("login"),raw.get("id")
    if not isinstance(login,str) or not LOGIN.fullmatch(login) or type(account) is not int or not 0<account<=9007199254740991:
        raise ValueError("account")
    profile={"id":str(account),"login":login}
    for key,limit in (("name",256),("bio",1024),("email",320)):
        v=raw.get(key)
        profile[key]=v if isinstance(v,str) and len(v)<=limit else ""
    profile["html_url"]="https://github.com/"+login
    # This is reported scope metadata, not a guarantee that the notification
    # endpoint admits this credential family. Never print header/token data.
    scopes={p.strip() for p in headers.get("x-oauth-scopes","").split(",")}
    profile["notificationScope"]=("SCOPE REPORTED // FEED CHECK REQUIRED" if scopes.intersection({"notifications","repo"})
                                  else "SCOPE NOT REPORTED // FEED NOT VERIFIED")
    return profile


def profile_read(run: Callable=call):
    try:
        response=run(["--include","user"])
        if response.returncode!=0:
            return {"status":"NOT VERIFIED // SIGN IN OR REFRESH"}
        profile=parse_profile(response.stdout)
        email=run(["user/emails","--jq","map(select(.primary == true))[0].email // empty"])
        val=email.stdout.decode("utf8",errors="strict").strip() if len(email.stdout)<=322 else ""
        profile["primaryEmail"]=val if email.returncode==0 else ""
        profile["primaryEmailAvailable"]=email.returncode==0 and bool(val)
        profile["primaryEmailMessage"]="PRIMARY EMAIL // READY" if profile["primaryEmailAvailable"] else "PRIMARY EMAIL // OPTIONAL user:email SCOPE"
        after=run(["user","--jq",".id"])
        if after.returncode!=0 or after.stdout.decode("ascii",errors="ignore").strip()!=profile["id"]:
            return {"status":"ACCOUNT CHANGED // REFRESH"}
        return {"status":"VERIFIED","profile":profile}
    except FileNotFoundError:
        return {"status":"GH UNAVAILABLE"}
    except (OSError,ValueError,subprocess.SubprocessError,UnicodeError,AttributeError):
        return {"status":"NOT VERIFIED // SIGN IN OR REFRESH"}


if __name__=="__main__":
    arg=sys.argv[1] if len(sys.argv)==2 else ""
    result=profile_read() if arg=="read" else launch(arg)
    print(json.dumps(result,ensure_ascii=True,separators=(",",":")))
