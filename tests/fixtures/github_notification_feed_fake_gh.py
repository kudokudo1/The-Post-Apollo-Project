#!/usr/bin/env python3
"""Synthetic gh CLI, only fixture host/GET routes, no network."""
import json
import os
import sys
from pathlib import Path
args=sys.argv[1:]
assert args[:5]==["api","--hostname","github.com","--method","GET"]
with Path(os.environ["PA_FEED_CALLS"]).open("a") as log:
    log.write("GET user\n" if args[5:]==["user","--jq",".id"] else "GET notifications\n")
if args[5:]==["user","--jq",".id"]:
    print("42")
elif args[5:]==["--include","-H","Accept: application/vnd.github+json","notifications?all=false&per_page=50"]:
    print("HTTP/2 200\r\nLast-Modified: Thu, 25 Oct 2012 15:16:27 GMT\r\nX-Poll-Interval: 120\r\n\r\n",end="")
    print(json.dumps([{"id":"123","unread":True,"updated_at":"2027-01-01T12:00:00Z","repository":{"full_name":"fixture/repo"},"subject":{"title":"Actual fixture issue","type":"Issue","url":"https://api.github.com/repos/fixture/repo/issues/8"},"reason":"mention"}]))
else:
    sys.exit(2)
