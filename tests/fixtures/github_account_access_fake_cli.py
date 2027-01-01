#!/usr/bin/env python3
"""Synthetic terminal/GH, never invokes external commands or network."""
import json
import os
from pathlib import Path
import sys
args=sys.argv[1:]
prog=Path(sys.argv[0]).name
with Path(os.environ["PA_ACCOUNT_CALLS"]).open("a") as log:
    if prog=="kitty":
        assert args[0]=="--hold" and Path(args[1]).name=="gh"
        assert args[2:] in (["auth","login","--hostname","github.com","--web"],["auth","switch","--hostname","github.com"])
        log.write("HANDOFF "+args[3]+"\n")
        sys.exit(0)
    assert args[:3]==["api","--hostname","github.com"]
    log.write("GH "+("PATCH" if "--method" in args and "PATCH" in args else "GET")+"\n")
profile={"id":42,"login":"fixture","name":"Fixture","email":"public@example.invalid","bio":"actual bio"}
if args[3:]==["--method","GET","--include","user"]:
    print("HTTP/2 200 OK\r\nX-OAuth-Scopes: repo, gist\r\n\r\n",end="")
    print(json.dumps(profile))
elif args[3:]==["--method","GET","user/emails","--jq","map(select(.primary == true))[0].email // empty"]:
    print("primary@example.invalid")
elif args[3:] in (["--method","GET","user","--jq",".id"],["user","--jq",".id"]):
    print("42")
elif args[3:]==["--method","PATCH","user","-f","name=Revised fixture","-f","bio=actual bio","-f","email=public@example.invalid","--jq","{id,login,name,bio,email,html_url}"]:
    profile["name"]="Revised fixture"
    print(json.dumps(profile))
else:
    sys.exit(2)
