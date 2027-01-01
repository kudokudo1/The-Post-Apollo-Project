#!/usr/bin/env python3
"""Guarded, explicit mouse profile installation. Never reloads the compositor."""
from __future__ import annotations
import fcntl
import glob
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import stat
import sys
import tempfile

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/"services/input"))
sys.path.insert(0,str(ROOT/"scripts"))
from MouseButtonInventory import join,KEYS,BUTTONS,ID
from HardwareInventory import inventory
from SwayScrollControl import run_sway
from ensure_post_apollo_widget_hotkeys import logical_lines,expand_vars,correct_live_config,config_path
from enable_koinoikos_focus import checked_config,resolve_validator

ACTIONS={"todo","social","finance","notifications","apolloHub","clock","weatherStation","media","git","hospital"}
MODS={"shift","lock","ctrl","control","alt","super","logo","mod1","mod2","mod3","mod4","mod5"}
MOUSE_NAMES={**{v.lower():k for k,v in BUTTONS.items()},"button8":275,"button9":276,
    "button1":272,"button2":274,"button3":273,"button4":4,"button5":5,"button6":6,"button7":7,
    "btn_left":272,"btn_right":273,"btn_middle":274}
BIND=re.compile(r"\b(?:bindsym|bindcode|unbindsym|unbindcode)\b",re.I)
MARK=re.compile(r"^# Post-Apollo mouse profile ([0-9a-f]{64}) BEGIN\ninclude \"([^\n\"]+)\"\n# Post-Apollo mouse profile \1 END\n",re.M)
MAX_FILE=2_000_000
class Refused(ValueError):pass

def digest(text):return hashlib.sha256(text.encode()).hexdigest()
def require(ok,why):
    if not ok:raise Refused(why)
def validate_rows(key,rows,groups):
    require(isinstance(key,str) and 0<len(key)<=1024 and isinstance(rows,list) and len(rows)<=15,"INVALID_PROFILE")
    g=[x for x in groups if x["key"]==key and x["unique"]]
    require(len(g)==1,"PHYSICAL_PROFILE_UNAVAILABLE")
    seen,slots=set(),set();out=[]
    for r in rows:
        require(isinstance(r,dict) and set(r) in ({"slot","identifier","kind","code","action"},{"slot","identifier","kind","code","action","source"}),"INVALID_ROW")
        require(type(r["slot"]) is int and 0<=r["slot"]<15 and r["slot"] not in slots,"DUPLICATE_SLOT")
        ident,kind,code,action=r["identifier"],r["kind"],r["code"],r["action"]
        require(isinstance(ident,str) and ID.fullmatch(ident) and kind in ("pointer","keyboard") and type(code) is int and code in (KEYS if kind=="keyboard" else BUTTONS),"UNSUPPORTED_CONTROL")
        require(isinstance(action,str) and action in ACTIONS|{"none"} and r.get("source","qt-focused") in ("qt-focused","swaypx"),"INVALID_ACTION")
        require((ident,kind,code) not in seen,"DUPLICATE_CONTROL")
        endpoint=[e for e in g[0]["endpoints"] if e["unique"] and e["identifier"]==ident and e["kind"]==kind and code in e["codes"]]
        require(len(endpoint)==1,"ENDPOINT_CHANGED")
        seen.add((ident,kind,code));slots.add(r["slot"])
        if action!="none":out.append(r)
    return sorted(out,key=lambda r:r["slot"])
def fragment(rows):
    return "# Post-Apollo managed mouse profile // immutable review fragment\n"+"".join(
        ("bindcode --no-repeat " if r["kind"]=="keyboard" else "bindsym --whole-window ")+
        "--input-device="+r["identifier"]+" "+(str(r["code"]+8) if r["kind"]=="keyboard" else BUTTONS[r["code"]])+
        " exec qs ipc call controlMenus "+r["action"]+"\n" for r in rows)
def quoted(path):
    value=str(path);require(not any(c in value for c in ('\n','\r','"','\\','$','`')),"UNSAFE_FRAGMENT_PATH")
    return '"'+value+'"'
def regular(path):
    st=path.lstat();require(stat.S_ISREG(st.st_mode) and st.st_uid==os.getuid() and st.st_size<=MAX_FILE,"UNSAFE_USER_FILE")
    return path.read_bytes().decode("utf-8")
def strip_owned(raw,key,managed):
    matches=[m for m in MARK.finditer(raw) if m.group(1)==key]
    require(len(matches)<=1,"DUPLICATE_MANAGED_INCLUDE")
    marker=f"# Post-Apollo mouse profile {key}"
    if not matches:
        require(marker not in raw,"UNRECOGNIZED_MANAGED_INCLUDE");return raw,None
    m=matches[0];path=Path(m.group(2));require(raw.count(marker)==2,"UNRECOGNIZED_MANAGED_INCLUDE")
    require(path.parent==managed and re.fullmatch(r"[0-9a-f]{64}\.conf",path.name) and path.resolve()==path,"UNSAFE_OLD_FRAGMENT")
    content=regular(path);require(digest(content)==path.stem,"OLD_FRAGMENT_MODIFIED")
    return raw[:m.start()]+raw[m.end():],path
def conflicts(words,rows,variables):
    args=words[1:];flags=set();device="*"
    while args and args[0].startswith("--"):
        opt=expand_vars(args.pop(0),variables)
        if opt.startswith("--input-device="):
            require(device=="*","DUPLICATE_DEVICE_FLAG");device=opt.split("=",1)[1]
            require(device=="*" or bool(ID.fullmatch(device)),"UNINSPECTABLE_DEVICE_BINDING")
        else:
            require(opt in {"--release","--locked","--inhibited","--whole-window","--border","--to-code","--exclude-titlebar","--no-warn","--no-repeat"},"UNINSPECTABLE_BINDING_FLAG")
            flags.add(opt)
    require(bool(args),"UNINSPECTABLE_BINDING")
    chord=expand_vars(args[0],variables).split("+")
    require(all(chord),"UNINSPECTABLE_CHORD")
    if any(c.casefold() in MODS for c in chord):return False
    names=[c.casefold() for c in chord if not re.fullmatch(r"group[1-4]",c,re.I)]
    # Sway's mouse flags and BTN_/button aliases select mouse binding type.
    mouse=bool(flags&{"--whole-window","--border","--exclude-titlebar"}) or any(c.startswith("btn_") or re.fullmatch(r"button\d+",c) for c in names)
    numeric=words[0].lower() in ("bindcode","unbindcode")
    for r in rows:
        if device not in ("*",r["identifier"]):continue
        if mouse:
            if r["kind"]!="pointer":continue
            for n in names:
                code=int(n) if numeric and n.isdecimal() else MOUSE_NAMES.get(n)
                if code is None:raise Refused("UNINSPECTABLE_MOUSE_BINDING")
                if code==r["code"]:return True
        elif r["kind"]=="keyboard":
            if numeric:
                require(all(n.isdecimal() for n in names),"UNINSPECTABLE_KEYCODE")
                if str(r["code"]+8) in names:return True
            else:
                # Without an exact current XKB map a keysym could map to
                # this physical code. Prefer refusal over changing precedence.
                raise Refused("EXISTING_UNMODIFIED_KEYSYM_REVIEW_REQUIRED")
    return False
def scan(config,root_raw,rows):
    seen=set();snapshot={};variables={"HOME":str(Path.home()),"XDG_CONFIG_HOME":str(config.parent.parent),"XDG_DATA_HOME":str(Path(os.environ.get("XDG_DATA_HOME") or Path.home()/".local/share"))}
    def visit(path,depth):
        require(depth<=20 and len(snapshot)<128,"INCLUDE_BOUNDS")
        visible=path.absolute();real=visible.resolve(strict=True)
        require(real.is_file() and real.stat().st_size<=MAX_FILE,"UNINSPECTABLE_INCLUDE")
        if visible in seen:return
        require(not (real in snapshot and real.parent!=visible.parent),"INCLUDE_SYMLINK_CONTEXT")
        seen.add(visible);raw=root_raw if depth==0 else real.read_bytes().decode("utf-8")
        snapshot[str(real)]=digest(raw)
        for line in logical_lines(raw):
            try:words=shlex.split(line,comments=True,posix=True)
            except ValueError:raise Refused("UNINSPECTABLE_CONFIG_LINE")
            if not words:continue
            first=words[0].lower()
            if first=="set" and len(words)>=3 and words[1].startswith("$"):
                variables[words[1][1:]]=expand_vars(" ".join(words[2:]),variables)
            elif first=="include":
                require(len(words)>1,"EMPTY_INCLUDE")
                for word in words[1:]:
                    value=os.path.expanduser(expand_vars(word,variables))
                    require(not any(c in value for c in ("`","$","\n","\r")),"DYNAMIC_INCLUDE")
                    item=Path(value)
                    if not item.is_absolute():item=visible.parent/item
                    children=sorted(glob.glob(str(item)))
                    require(children or any(c in str(item) for c in "*?["),"MISSING_INCLUDE")
                    for child in children:visit(Path(child),depth+1)
            elif first in ("bindsym","bindcode","unbindsym","unbindcode"):
                require(not BIND.search(" ".join(words[1:])),"DYNAMIC_BINDING")
                if conflicts(words,rows,variables):raise Refused("EXISTING_BINDING_CONFLICT")
            elif BIND.search(" ".join(words)):
                raise Refused("INLINE_OR_DYNAMIC_BINDING")
    visit(config,0);return snapshot
def prepare(config,managed,key,rows,groups,validator,check=checked_config):
    active=validate_rows(key,rows,groups);target=config.resolve(strict=True)
    require(target.is_relative_to(Path.home().resolve()),"CONFIG_OUTSIDE_HOME")
    raw=regular(target);keyhash=digest(key)
    clean,old=strip_owned(raw,keyhash,managed);snapshot=scan(config,clean,active)
    if old:
        require(str(old) not in snapshot,"MANAGED_FRAGMENT_ALSO_INCLUDED_ELSEWHERE")
        snapshot[str(old)]=digest(regular(old))
    content=fragment(active);final=managed/(digest(content)+".conf")
    require(managed.is_relative_to(Path.home().resolve()) and managed.resolve()==managed,"UNSAFE_MANAGED_DIRECTORY")
    if final.exists():require(regular(final)==content,"FRAGMENT_COLLISION")
    # Stage outside config include graph. Native syntax validator runs with
    # candidate config beside live config, never reloads or executes its commands.
    def candidate(path):
        if not active:return clean
        return clean+("" if not clean or clean.endswith("\n") else "\n")+"# Post-Apollo mouse profile "+keyhash+" BEGIN\ninclude "+quoted(path)+"\n# Post-Apollo mouse profile "+keyhash+" END\n"
    with tempfile.TemporaryDirectory(prefix="pa-mouse-review-") as d:
        temp=Path(d)/"profile.conf";temp.write_text(content)
        okay,_=check(config,candidate(temp),validator)
        require(okay,"COMPOSITOR_VALIDATION_REFUSED")
    result=candidate(final)
    current_group=next(g for g in groups if g["key"]==key and g["unique"])
    current_group={**current_group,"endpoints":sorted(current_group["endpoints"],key=lambda e:(e["identifier"],e["kind"]))}
    token=digest(json.dumps({"inventory":current_group,"snapshot":snapshot,"target":str(target),"config":digest(raw),"candidate":digest(result),"fragment":digest(content),"validator":validator},sort_keys=True,separators=(",",":")))
    return {"token":token,"raw":raw,"target":target,"snapshot":snapshot,"old":old,"content":content,"final":final,"candidate":result,"active":active,"keyhash":keyhash}
def current_unchanged(config,managed,plan):
    target=config.resolve(strict=True);require(target==plan["target"] and regular(target)==plan["raw"],"CONFIG_CHANGED")
    clean,old=strip_owned(plan["raw"],plan["keyhash"],managed);now=scan(config,clean,plan["active"])
    if old:
        require(str(old) not in now,"MANAGED_FRAGMENT_ALSO_INCLUDED_ELSEWHERE")
        now[str(old)]=digest(regular(old))
    require(now==plan["snapshot"],"INCLUDE_GRAPH_CHANGED")
def ensure_managed_dir(managed):
    home=Path.home().resolve();require(managed.is_relative_to(home),"UNSAFE_MANAGED_DIRECTORY")
    fd=os.open(home,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW)
    try:
        for part in managed.relative_to(home).parts:
            try:os.mkdir(part,mode=0o700,dir_fd=fd)
            except FileExistsError:pass
            next_fd=os.open(part,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW,dir_fd=fd)
            os.close(fd);fd=next_fd
            require(os.fstat(fd).st_uid==os.getuid(),"UNSAFE_MANAGED_DIRECTORY")
        return fd
    except BaseException:
        os.close(fd);raise
def install(config,managed,plan,validator,check=checked_config):
    current_unchanged(config,managed,plan)
    if plan["candidate"]==plan["raw"]:return None
    directory=ensure_managed_dir(managed)
    final=plan["final"]
    try:
        if plan["active"]:
            try:
                fd=os.open(final.name,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW,0o600,dir_fd=directory)
                with os.fdopen(fd,"w") as stream:stream.write(plan["content"]);stream.flush();os.fsync(stream.fileno())
                os.fsync(directory)
            except FileExistsError:require(regular(final)==plan["content"],"FRAGMENT_COLLISION")
    finally:os.close(directory)
    okay,_=check(config,plan["candidate"],validator);require(okay,"FINAL_VALIDATION_REFUSED")
    target=plan["target"];current_unchanged(config,managed,plan)
    # Immutable backup and atomic config replacement. Never replace the
    # symlink itself or overwrite any earlier backup.
    fd,bak=tempfile.mkstemp(prefix=target.name+".before-mouse-",suffix=".bak",dir=target.parent)
    with os.fdopen(fd,"w") as stream:stream.write(plan["raw"]);stream.flush();os.fsync(stream.fileno())
    os.chmod(bak,stat.S_IMODE(target.stat().st_mode))
    fd,tmp=tempfile.mkstemp(prefix=".pa-mouse-new-",dir=target.parent)
    try:
        with os.fdopen(fd,"w") as stream:stream.write(plan["candidate"]);stream.flush();os.fsync(stream.fileno())
        os.chmod(tmp,stat.S_IMODE(target.stat().st_mode))
        current_unchanged(config,managed,plan)
        os.replace(tmp,target)
    finally:Path(tmp).unlink(missing_ok=True)
    return bak
def main():
    try:
        raw=sys.stdin.buffer.readline(65537);require(len(raw)<=65536,"REQUEST_BOUNDS")
        request=json.loads(raw);require(isinstance(request,dict) and request.get("op") in ("prepare","apply"),"INVALID_OPERATION")
        op=request["op"];require(set(request)==({"op","key","rows","token"} if op=="apply" else {"op","key","rows"}),"INVALID_REQUEST")
        config=config_path().absolute()
        require(correct_live_config(config),"CURRENT_CONFIG_UNVERIFIED")
        validator,_=resolve_validator(None);require(validator,"CURRENT_COMPOSITOR_UNVERIFIED")
        managed=Path(os.environ.get("XDG_DATA_HOME") or Path.home()/".local/share").resolve()/"post-apollo"/"mouse-bindings"
        lock=config.parent/".post-apollo-hotkeys.lock"
        fd=os.open(lock,os.O_CREAT|os.O_RDWR|os.O_NOFOLLOW,0o600)
        with os.fdopen(fd,"a+") as stream:
            require(os.fstat(stream.fileno()).st_uid==os.getuid(),"UNSAFE_LOCK")
            fcntl.flock(stream.fileno(),fcntl.LOCK_EX|fcntl.LOCK_NB)
            groups=join(inventory(),json.loads(run_sway(["-t","get_inputs","-r"])))
            plan=prepare(config,managed,request["key"],request["rows"],groups,validator)
            if op=="prepare":reply={"status":"review","token":plan["token"],"count":len(plan["active"]),"fragment":plan["content"],"changes":plan["candidate"]!=plan["raw"]}
            else:
                require(request["token"]==plan["token"],"REVIEW_STALE")
                backup=install(config,managed,plan,validator)
                reply={"status":"installed" if backup else "unchanged","backup":str(backup or ""),"count":len(plan["active"])}
    except Refused as exc:reply={"status":"refused","reason":str(exc)}
    except Exception:reply={"status":"refused","reason":"CONFIG_OR_INVENTORY_NOT_VERIFIED"}
    print(json.dumps(reply,separators=(",",":")))
if __name__=="__main__":main()
