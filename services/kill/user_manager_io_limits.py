"""Exact manager-side I/O bandwidth updates for verified transient user units.

The caller has already reviewed a single device and complete member scope.
Never clear a property list, change IOPS, or write a cgroup file directly.
Every observable finite entry must agree with kernel io.max. The full finite
map is checked across the write, including unrelated devices and directions.
Only canonical, whole block nodes are admitted; filesystem/alias mappings
are deliberately refused. This cannot make the manager call atomic.
"""
import os
import re
import stat
from pathlib import Path

from priority_journal import require
from cgroup_limit_values import IO_FIELDS, MAX, device_id, device_witness, parse_io
from resource_capability_probe import group_fd_read
from owned_group_limits import validate_evidence
import user_manager_limits as manager

PROPERTIES = {"rbps":"IOReadBandwidthMax", "wbps":"IOWriteBandwidthMax",
              "riops":"IOReadIOPSMax", "wiops":"IOWriteIOPSMax"}
DEFAULT = {field:"max" for field in IO_FIELDS}


def canonical_node(dev):
    device_id(dev)
    witness=device_witness(dev)
    name=Path(witness["path"]).name
    require(re.fullmatch(r"[A-Za-z0-9_.+-]{1,128}",name),"unsupported block node name")
    path="/dev/"+name
    st=os.stat(path,follow_symlinks=False)
    require(stat.S_ISBLK(st.st_mode)
            and f"{os.major(st.st_rdev)}:{os.minor(st.st_rdev)}"==dev,
            "canonical block node unavailable or changed")
    require(device_witness(dev)==witness,"block device changed")
    return path,witness


def node_device(path):
    require(type(path) is str and re.fullmatch(r"/dev/[A-Za-z0-9_.+-]{1,128}",path),
            "noncanonical manager block node")
    st=os.stat(path,follow_symlinks=False)
    require(stat.S_ISBLK(st.st_mode),"manager path is not a whole block device")
    dev=f"{os.major(st.st_rdev)}:{os.minor(st.st_rdev)}"
    exact,witness=canonical_node(dev)
    require(path==exact,"manager block node alias refused")
    return dev,witness


def parse_property(reply):
    require(type(reply) is list and len(reply)>=2 and reply[0]=="a(st)"
            and reply[1].isascii() and reply[1].isdecimal() and len(reply[1])<=2,
            "invalid manager I/O list")
    count=int(reply[1])
    require(count<=32 and len(reply)==2+2*count,"manager I/O list exceeds bound")
    entries={}
    for i in range(count):
        path,raw=reply[2+i*2:4+i*2]
        require(raw.isascii() and raw.isdecimal() and len(raw)<=20,
                "invalid manager I/O limit")
        value=int(raw)
        require(1<=value<=manager.INFINITY,"manager I/O value outside bounds")
        dev,witness=node_device(path)
        require(dev not in entries,"duplicate manager device")
        # systemd getters omit default values. Reject unexpected explicit
        # defaults instead of making assumptions about its list representation.
        require(value<=MAX,"unsupported manager I/O default or value")
        entries[dev]=(value,witness)
    return entries


def finite_kernel(fd):
    rows=parse_io(group_fd_read(fd,"io.max"))
    require(len(rows)<=32,"kernel I/O row bound exceeded")
    return {dev:{k:v for k,v in row.items() if v!="max"}
            for dev,row in rows.items() if any(v!="max" for v in row.values())}


def snapshot(witness,fd):
    bus,obj=witness["bus"],witness["object"]
    interface=manager.interface_of(witness)
    limits={}
    devices={}
    before=finite_kernel(fd)
    for field,prop in PROPERTIES.items():
        for dev,(value,ident) in parse_property(manager.command(
                "get-property",bus,obj,interface,prop)).items():
            require(dev not in devices or devices[dev]==ident,"device identity drift")
            devices[dev]=ident
            limits.setdefault(dev,{})[field]=value
            require(len(limits)<=32,"manager I/O device bound exceeded")
    require(limits==before==finite_kernel(fd),"manager and kernel I/O limits differ")
    for dev,ident in devices.items():
        require(device_witness(dev)==ident,"manager device changed")
    return limits,devices


def verify(witness,control,value,fd):
    validate_evidence(control,value)
    require(control["kind"]=="io","not an I/O controller")
    dev=control["device"]
    _,ident=canonical_node(dev)
    require(ident==value["deviceWitness"],"selected disk identity changed")
    limits,devices=snapshot(witness,fd)
    require(dict(DEFAULT,**limits.get(dev,{}))==value["value"],
            "selected manager I/O limit differs")
    require(dev not in devices or devices[dev]==ident,"selected manager device drift")
    return limits,devices


def validate_change(control,current,requested):
    validate_evidence(control,current)
    validate_evidence(control,requested)
    require(current["deviceWitness"]==requested["deviceWitness"],"disk identity changed")
    require(all(current["value"][k]==requested["value"][k] for k in ("riops","wiops")),
            "manager IOPS changes unsupported")
    changed=[k for k in ("rbps","wbps") if current["value"][k]!=requested["value"][k]]
    require(bool(changed),"no manager bandwidth change")
    return changed


def write(witness,control,current,requested,fd):
    changed=validate_change(control,current,requested)
    limits,devices=verify(witness,control,current,fd)
    dev=control["device"]
    path,ident=canonical_node(dev)
    require(ident==current["deviceWitness"],"selected device changed before write")
    # Use one nonempty per-direction entry. systemd updates the matching
    # path; infinity restores the default without clearing unrelated rows.
    args=[]
    for k in changed:
        amount=requested["value"][k]
        args.extend((PROPERTIES[k],"a(st)","1",path,
                     str(manager.INFINITY if amount=="max" else amount)))
    expected={d:dict(row) for d,row in limits.items()}
    row=expected.setdefault(dev,{})
    for k in changed:
        if requested["value"][k]=="max":
            row.pop(k,None)
        else:
            row[k]=requested["value"][k]
    if not row:
        expected.pop(dev,None)
    # Never supply an empty array/reset or another device's property.
    reply=manager.command("call",witness["bus"],witness["object"],manager.UNIT,
                          "SetProperties","ba(sv)","true",str(len(changed)),*args)
    require(reply==[],"unexpected manager bandwidth receipt")
    after,after_devices=verify(witness,control,requested,fd)
    require(after==expected,"unrelated manager or kernel I/O limit changed")
    for d,old in devices.items():
        if d in after_devices:
            require(after_devices[d]==old,"unrelated block device identity changed")
