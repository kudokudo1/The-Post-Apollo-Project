"""Current-user systemd transient application resource control.

Only bounded local user-bus calls. No system manager, privilege prompt,
shell, arbitrary unit argument, restart, launch, or process relocation.
The existing group controller owns membership review and durable custody.
"""
import os
import re
import shlex
import stat
import subprocess

from priority_journal import require

BUS = "org.freedesktop.systemd1"
MANAGER = BUS + ".Manager"
UNIT = BUS + ".Unit"
INFINITY = 2**64 - 1
PROPERTIES = {"cpu":"CPUQuotaPerSecUSec","swap":"MemorySwapMax","tasks":"TasksMax"}


def user_app_path(path, uid):
    prefix=f"/user.slice/user-{uid}.slice/user@{uid}.service/app.slice/"
    return path.startswith(prefix)


def unit_name(name):
    return (type(name) is str and len(name)<=255
            and re.fullmatch(r"app-[A-Za-z0-9_.@-]+\.(scope|service)",name) is not None)


def command(*args):
    uid=os.geteuid()
    require(uid!=0 and uid==os.getuid(),"unprivileged user manager required")
    runtime=f"/run/user/{uid}"
    info=os.stat(runtime,follow_symlinks=False)
    require(stat.S_ISDIR(info.st_mode) and info.st_uid==uid
            and stat.S_IMODE(info.st_mode)==0o700,"invalid user runtime directory")
    address=runtime+"/bus"
    info=os.stat(address,follow_symlinks=False)
    require(stat.S_ISSOCK(info.st_mode) and info.st_uid==uid,"invalid local user bus")
    try:
        result=subprocess.run(["/usr/bin/busctl","--address=unix:path="+address,
        "--timeout=1s","--allow-interactive-authorization=no","--auto-start=no","--no-pager",*args],
        stdin=subprocess.DEVNULL,stdout=subprocess.PIPE,stderr=subprocess.PIPE,
        text=True,timeout=2,check=False,env=dict(os.environ,LC_ALL="C"))
    except subprocess.SubprocessError as exc:
        raise ValueError("user manager request timed out or failed") from exc
    # Preserve the failure class for diagnosis, not an opaque refusal. No
    # command arguments, environment, or unbounded manager output are logged.
    if result.returncode!=0 or result.stderr.strip():
        detail=" ".join(result.stderr.split())[:300]
        require(False,"user manager request refused: "+(detail or f"exit {result.returncode}"))
    require(len(result.stdout)<=8192,"user manager reply exceeds observation bound")
    return shlex.split(result.stdout)


def typed(reply, signature):
    require(type(reply) is list and len(reply)==2 and reply[0]==signature,
            "unexpected user manager reply")
    value=reply[1]
    if signature=="t":
        require(value.isascii() and value.isdecimal() and len(value)<=20
                and int(value)<=INFINITY,"invalid manager integer")
        return int(value)
    if signature=="b":
        require(value in ("true","false"),"invalid manager boolean")
        return value=="true"
    return value


def owner():
    value=typed(command("call","org.freedesktop.DBus","/org/freedesktop/DBus",
        "org.freedesktop.DBus","GetNameOwner","s",BUS),"s")
    require(re.fullmatch(r":[0-9]+\.[0-9]+",value),"invalid manager bus owner")
    return value


def property_of(bus,path,interface,name,signature):
    return typed(command("get-property",bus,path,interface,name),signature)


def resolve(pid, group_path):
    """Prove the unit from PID and exact kernel path; never trust a UI unit name."""
    require(type(pid) is int and 1<pid<2**31 and user_app_path(group_path,os.geteuid()),
            "not a current-user application subtree")
    bus=owner()
    path=typed(command("call",bus,"/org/freedesktop/systemd1",MANAGER,
                       "GetUnitByPID","u",str(pid)),"o")
    require(re.fullmatch(r"/org/freedesktop/systemd1/unit/[A-Za-z0-9_]+",path),
            "invalid manager object")
    get=lambda prop,sig:property_of(bus,path,UNIT,prop,sig)
    name=get("Id","s")
    require(unit_name(name) and group_path.rsplit("/",1)[-1]==name
            and get("Transient","b") and get("ActiveState","s")=="active",
            "only active transient application units admitted")
    interface=BUS+(".Scope" if name.endswith(".scope") else ".Service")
    require(property_of(bus,path,interface,"ControlGroup","s")==group_path
            and not property_of(bus,path,interface,"Delegate","b"),
            "unit group or delegation changed")
    if interface.endswith(".Service"):
        require(property_of(bus,path,interface,"Restart","s")=="no",
                "automatically restarting service refused")
    invocation=command("get-property",bus,path,UNIT,"InvocationID")
    require(len(invocation)==18 and invocation[:2]==["ay","16"]
            and all(v.isascii() and v.isdecimal() and 0<=int(v)<=255 for v in invocation[2:]),
            "invalid invocation identity")
    invocation_id="".join(f"{int(v):02x}" for v in invocation[2:])
    require(invocation_id!="0"*32,"missing invocation identity")
    return {"route":"user-systemd","bus":bus,"object":path,"unit":name,
            "invocation":invocation_id}


def interface_of(witness):
    return BUS+(".Scope" if witness["unit"].endswith(".scope") else ".Service")


def manager_value(control,value):
    kind=control["kind"]
    require(kind in PROPERTIES and control["device"] is None,"manager controller unsupported")
    if kind=="cpu":
        if value["quota"]=="max":
            return INFINITY
        scaled=value["quota"]*1000000
        require(scaled%value["periodUs"]==0,"quota cannot be represented exactly by manager")
        result=scaled//value["periodUs"]
    else:
        result=INFINITY if value["value"]=="max" else value["value"]
    require(type(result) is int and 0<=result<=INFINITY,"invalid manager value")
    return result


def verify_value(witness,control,value):
    expected=manager_value(control,value)
    bus,path=witness["bus"],witness["object"]
    iface=interface_of(witness)
    actual=property_of(bus,path,iface,PROPERTIES[control["kind"]],"t")
    require(actual==expected,"manager and kernel resource values differ")
    if control["kind"]=="cpu":
        period=property_of(bus,path,iface,"CPUQuotaPeriodUSec","t")
        require(period==value["periodUs"] or period==INFINITY and value["periodUs"]==100000,
                "manager quota period differs")
    return expected


def write(witness,control,value):
    # Unit.SetProperties, runtime=true. Pin unique bus owner and object; caller
    # has just revalidated invocation and membership, and journaled intent.
    # The manager has no compare-and-swap on InvocationID; a residual race
    # remains, so the caller requires full post-write scope/readback.
    amount=manager_value(control,value)
    reply=command("call",witness["bus"],witness["object"],UNIT,"SetProperties",
                  "ba(sv)","true","1",PROPERTIES[control["kind"]],"t",str(amount))
    require(reply==[],"unexpected manager write receipt")
