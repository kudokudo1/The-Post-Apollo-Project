#!/usr/bin/env python3
"""Initial Post Apollo dependency inventory/check and explicit Fedora review.

No background package transaction, sudo, pip, app-local shadow install or reboot.
The exact system interpreter used by Soul must import the actual package.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import platform
import subprocess
import sys

# Reuse the existing approved system executable discovery + Atomic staged
# deployment guard instead of developing a second privileged command policy.
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"services/phone"))
from PhoneInstallCommandDiscovery import trusted_program, trusted_dnf5
from PhoneOfonoInstallSession import _ostree_idle, _review_then_exit

MANIFEST=Path(__file__).with_name("dependencies.json")
# Resolve only the fixed reviewable commands for admitted capabilities.
CAPABILITY="soul-iss"
PROBE=["/usr/bin/python3","-I","-c","from sgp4.api import Satrec, jday; assert callable(Satrec.twoline2rv) and callable(jday)"]

def record(capability):
    doc=json.loads(MANIFEST.read_text(encoding="utf-8"))
    entry=doc.get("capabilities",{}).get(capability)
    if capability!=CAPABILITY or doc.get("version")!=1 or not isinstance(entry,dict) or entry.get("package")!="python3-sgp4" or entry.get("interpreter")!=PROBE[0] or entry.get("module")!="sgp4.api" or entry.get("distribution")!="fedora" or entry.get("versions")!=[44]:
        raise ValueError("UNKNOWN OR INVALID DEPENDENCY CAPABILITY")
    return entry

def host():
    info=platform.freedesktop_os_release()
    return {"id":info.get("ID",""),"version":info.get("VERSION_ID",""),"atomic":os.path.exists("/run/ostree-booted")}

def import_ready(runner=subprocess.run):
    try:return runner(PROBE,timeout=8,capture_output=True,check=False).returncode==0
    except (OSError,subprocess.SubprocessError):return False

def check(capability,runner=subprocess.run,read_host=host):
    entry=record(capability)
    ready=import_ready(runner)
    try:info=read_host()
    except (OSError,ValueError):info={}
    supported=info.get("id")==entry["distribution"] and str(info.get("version")) in [str(v) for v in entry["versions"]] and type(info.get("atomic")) is bool
    return {"capability":capability,"package":entry["package"],"interpreter":entry["interpreter"],
            "state":"ready" if ready else "missing" if supported else "unsupported", "supported":supported,
            "host":("atomic" if info.get("atomic") else "mutable") if supported else "unsupported"}

def plan(capability,runner=subprocess.run,read_host=host,find=trusted_program,find_dnf=trusted_dnf5):
    status=check(capability,runner,read_host)
    if status["state"]!="missing":return {**status,"command":[]}
    package=status["package"]
    if status["host"]=="atomic":
        manager=find("rpm-ostree")
        if not manager or not _ostree_idle(manager,runner):
            return {**status,"state":"blocked","reason":"ATOMIC DEPLOYMENT NOT VERIFIED IDLE","command":[]}
        return {**status,"command":[manager,"install",package],"activation":"next-boot"}
    manager=find("pkcon")
    if manager:return {**status,"command":[manager,"install",package],"activation":"recheck"}
    pkexec=find("pkexec");dnf=find_dnf()
    if pkexec and dnf:
        return {**status,"command":[pkexec,dnf,"--setopt=assumeyes=False","--setopt=defaultyes=False","install",package],"activation":"recheck"}
    return {**status,"state":"blocked","reason":"TRUSTED FEDORA PACKAGE TOOLS UNAVAILABLE","command":[]}

def install(capability,runner=subprocess.run,read_host=host,find=trusted_program,find_dnf=trusted_dnf5,tty=sys.stdin.isatty,approve=input):
    if not tty():
        print("Interactive terminal required. No package transaction.");return 3
    initial=plan(capability,runner,read_host,find,find_dnf)
    print(json.dumps(initial,indent=2))
    if not initial["command"]:return 0 if initial["state"]=="ready" else 3
    print("Review the system package transaction. No automatic reboot. Atomic changes activate only after a separately approved reboot.")
    try:consent=approve("Type INSTALL to request this package: ")
    except (KeyboardInterrupt,EOFError):consent=""
    if consent!="INSTALL":print("Canceled. No package transaction.");return 1
    confirmed=plan(capability,runner,read_host,find,find_dnf)
    if confirmed!=initial:
        print("Dependency or deployment changed. No package transaction; review again.");return 3
    try:result=runner(confirmed["command"],check=False)
    except (OSError,subprocess.SubprocessError):
        print("Package transaction failed.");return 2
    if result.returncode!=0:print("Package transaction not confirmed.");return 2
    if confirmed["activation"]=="next-boot":
        print("Package transaction reported success. The current deployment is unchanged. Recheck after a separately approved reboot.");return 0
    if check(capability,runner,read_host)["state"]!="ready":
        print("Package transaction reported success, but runtime import is still unavailable.");return 2
    print("READY: exact Soul interpreter imports SGP4.");return 0

def launch(capability,runner=subprocess.run,read_host=host,find=trusted_program,find_dnf=trusted_dnf5,launcher=subprocess.Popen):
    status=plan(capability,runner,read_host,find,find_dnf)
    if not status["command"]:return {"state":status["state"],"reason":status.get("reason","")}
    terminal=find("foot")
    if not terminal:return {"state":"blocked","reason":"TRUSTED REVIEW TERMINAL UNAVAILABLE"}
    try:
        launcher([terminal,"--app-id","post-apollo-dependency-review","-e",PROBE[0],"-I",str(Path(__file__).resolve()),"--install",capability,"--terminal-review"],
                 stdin=subprocess.DEVNULL,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,start_new_session=True,close_fds=True)
        return {"state":"review-requested","reason":"APPROVE IN TERMINAL"}
    except OSError:return {"state":"blocked","reason":"REVIEW TERMINAL UNAVAILABLE"}

def main():
    parser=argparse.ArgumentParser()
    modes=parser.add_mutually_exclusive_group(required=True)
    for mode in ("check","plan","install","launch"):modes.add_argument("--"+mode,action="store_true")
    parser.add_argument("capability",choices=[CAPABILITY],nargs="?")
    parser.add_argument("--terminal-review",action="store_true",help=argparse.SUPPRESS)
    args=parser.parse_args()
    if args.terminal_review and not args.install:parser.error("terminal review requires explicit install")
    if args.install:
        result=install(args.capability or CAPABILITY)
        if args.terminal_review:_review_then_exit()
        return result
    if args.launch:
        status=launch(args.capability or CAPABILITY)
        print(json.dumps(status,separators=(",",":")))
        return 0 if status["state"] in ("ready","review-requested") else 3
    if args.capability is None:
        # Default setup/update check enumerates every admitted manifest entry.
        statuses=[(plan if args.plan else check)(name) for name in json.loads(MANIFEST.read_text())["capabilities"]]
        print(json.dumps({"dependencies":statuses},separators=(",",":")))
        return 0 if all(s["state"]=="ready" or args.plan and s["command"] for s in statuses) else 3
    status=(plan if args.plan else check)(args.capability)
    print(json.dumps(status,separators=(",",":")))
    return 0 if status["state"]=="ready" or args.plan and status["command"] else 3

if __name__=="__main__":raise SystemExit(main())
