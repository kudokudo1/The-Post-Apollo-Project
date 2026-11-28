"""Typed cgroup v2 limits on an already owned fresh leaf.

No arbitrary group adoption, device paths, process migration or CLI.
A local ceiling is not a promise of effective capacity or immediate reclaim.
I/O restore preserves the selected device's other limits; max is explicit.
"""
import os
from copy import deepcopy
from functools import wraps
import re
import uuid
from pathlib import Path

from group_quota_journal import context, group_key
from priority_journal import LocalJournalFiles, identity, require
from resource_capability_probe import group_fd_read

SCHEMA = "post-apollo-owned-group-limit-v1"
MAX = 2**63 - 1
MIB = 1024 * 1024
IO_FIELDS = ("rbps", "wbps", "riops", "wiops")
FILES = {"swap": "memory.swap.max", "tasks": "pids.max", "io": "io.max"}


def serialized(resolve):
    """Refuse overlapping requests on the same live creator lease."""
    def decorate(method):
        @wraps(method)
        def run(self,*args,**kwargs):
            lock=resolve(self).operation_lock
            require(lock.acquire(blocking=False),"group action already in progress")
            try:
                return method(self,*args,**kwargs)
            finally:
                lock.release()
        return run
    return decorate


def number(raw, low=0):
    require(type(raw) is str and raw.isascii() and raw.isdecimal()
            and len(raw) <= 19, "invalid controller number")
    n = int(raw)
    require(low <= n <= MAX, "controller number outside bounds")
    return n


def limit_token(raw, low=0):
    return "max" if raw == "max" else number(raw, low)


def device_id(value):
    require(type(value) is str and re.fullmatch(r"[0-9]{1,10}:[0-9]{1,10}", value),
            "invalid block device ID")
    major, minor = (int(n) for n in value.split(":"))
    require(0 < major < 2**20 and 0 <= minor < 2**20
            and value == f"{major}:{minor}", "invalid block device ID")
    return value


def control_key(kind, device=None):
    require(kind in FILES and ((kind == "io") == (device is not None)), "invalid control")
    return {"kind": kind, "device": device_id(device) if kind == "io" else None}


def value_for(key, value):
    kind = key["kind"]
    if kind == "io":
        require(type(value) is dict and set(value) == set(IO_FIELDS), "invalid I/O limits")
        for item in value.values():
            require(item == "max" or type(item) is int and 1 <= item <= MAX,
                    "invalid I/O limit")
        return dict(value)
    require(value == "max" or type(value) is int and 0 <= value <= MAX, "invalid limit")
    return value


def parse_io(raw):
    rows = {}
    for line in raw.splitlines():
        parts = line.split()
        require(len(parts) >= 2, "invalid io.max row")
        dev = device_id(parts[0])
        require(dev not in rows, "duplicate I/O device")
        values = {field: "max" for field in IO_FIELDS}
        seen = set()
        for pair in parts[1:]:
            field, sep, token = pair.partition("=")
            require(sep and field in IO_FIELDS and field not in seen, "invalid I/O field")
            seen.add(field)
            values[field] = limit_token(token, 1)
        rows[dev] = values
    return rows


def device_witness(device):
    """Resolve only a kernel-reported whole block device; reject partitions.

    Disk sequence guards device number reuse where supported. Older kernels
    without diskseq are deliberately not admitted for mutation.
    """
    device_id(device)
    path = Path("/sys/dev/block") / device
    real = path.resolve(strict=True)
    require(str(real).startswith("/sys/devices/") and not (real / "partition").exists(),
            "whole block device required")
    require((real / "dev").read_text().strip() == device, "device identity changed")
    sequence = number((real / "diskseq").read_text().strip(), 1)
    return {"path": str(real), "diskseq": str(sequence)}


def observe(fd, key):
    kind = key["kind"]
    if kind == "io":
        witness = device_witness(key["device"])
        values = parse_io(group_fd_read(fd, FILES[kind]))
        current = values.get(key["device"], {field: "max" for field in IO_FIELDS})
        require(device_witness(key["device"]) == witness, "device changed during observation")
        return {"value": current, "deviceWitness": witness}
    return {"value": limit_token(group_fd_read(fd, FILES[kind]).strip()),
            "deviceWitness": None}


def validate_evidence(key, evidence):
    require(type(evidence) is dict and set(evidence) == {"value","deviceWitness"}, "invalid evidence")
    value_for(key, evidence["value"])
    witness = evidence["deviceWitness"]
    if key["kind"] == "io":
        require(type(witness) is dict and set(witness) == {"path","diskseq"}
                and type(witness["path"]) is str and witness["path"].startswith("/sys/devices/")
                and len(witness["path"]) <= 4096
                and type(witness["diskseq"]) is str and number(witness["diskseq"],1)>0,
                "invalid block device witness")
    else:
        require(witness is None, "unexpected device witness")
    return evidence


def journal_key(group, key):
    require(control_key(key["kind"],key["device"]) == key, "invalid control key")
    return {"group":group_key(group),"control":key}


def validate(record, ctx, key):
    require(type(record) is dict and set(record)=={
        "schema","scope","key","target","phase","token","original","current","requested"}
        and record["schema"]==SCHEMA and record["scope"]==ctx and record["key"]==key,
        "invalid group limit journal")
    target=record["target"]
    require(identity(target["pid"],target["startTicks"],target["comm"])==target,"invalid target")
    control=key["control"]
    original=validate_evidence(control,record["original"])
    current=validate_evidence(control,record["current"])
    require(current["deviceWitness"]==original["deviceWitness"],"device custody changed")
    phase=record["phase"]
    if phase=="pending_unknown":
        requested=validate_evidence(control,record["requested"])
        require(requested!=current and requested["deviceWitness"]==original["deviceWitness"]
                and type(record["token"]) is str and str(uuid.UUID(record["token"]))==record["token"],
                "invalid pending intent")
    else:
        require(phase in ("observed","managed","closed") and record["token"] is None
                and record["requested"] is None
                and (phase=="closed" or (phase=="observed")==(current==original)),
                "invalid completed record")
    return record


class GroupLimitJournal(LocalJournalFiles):
    validate_record=staticmethod(validate)

    def inspect(self, group, control):
        ctx,key=context(),journal_key(group,control)
        with self._locked() as fd:
            return self._read(fd,ctx,key)

    def bind(self, group, control, target, original):
        ctx,key=context(),journal_key(group,control)
        with self._locked() as fd:
            require(self._read(fd,ctx,key) is None,"existing record cannot be adopted")
            self._write(fd,ctx,key,dict(schema=SCHEMA,scope=ctx,key=key,target=identity(*target),
                phase="observed",token=None,original=original,current=original,requested=None))

    def mark(self, group, control, target, original, current, requested):
        ctx,key=context(),journal_key(group,control)
        with self._locked() as fd:
            prior=self._read(fd,ctx,key)
            require(prior is not None and prior["phase"] in ("observed","managed")
                    and prior["target"]==identity(*target) and prior["original"]==original
                    and prior["current"]==current,"limit custody changed")
            token=str(uuid.uuid4())
            self._write(fd,ctx,key,dict(prior,phase="pending_unknown",token=token,requested=requested))
            return token

    def finish(self, group, control, token, after):
        ctx,key=context(),journal_key(group,control)
        with self._locked() as fd:
            prior=self._read(fd,ctx,key)
            require(prior is not None and prior["phase"]=="pending_unknown"
                    and prior["token"]==token and prior["requested"]==after,"unmatched completion")
            result=dict(prior,current=after,phase="observed" if after==prior["original"] else "managed",
                        token=None,requested=None)
            self._write(fd,ctx,key,result)
            return result

    def close(self, group, control):
        ctx,key=context(),journal_key(group,control)
        with self._locked() as fd:
            prior=self._read(fd,ctx,key)
            if prior is not None and prior["phase"] in ("observed","managed"):
                self._write(fd,ctx,key,dict(prior,phase="closed"))


def requested_value(key, current, amount, direction=None):
    kind=key["kind"]
    require(amount=="max" or type(amount) is int,"invalid amount")
    if kind=="swap":
        require(direction is None and (amount=="max" or 0<=amount<=8192),
                "swap MiB outside supported range")
        return "max" if amount=="max" else amount*MIB
    if kind=="tasks":
        require(direction is None and (amount=="max" or 1<=amount<=512),
                "task ceiling outside supported range")
        return amount
    require(direction in ("read","write") and (amount=="max" or 1<=amount<=512),
            "bandwidth MiB/s outside supported range")
    return dict(current, **{"rbps" if direction=="read" else "wbps":
                "max" if amount=="max" else amount*MIB})


def write_limit(fd, key, previous, requested):
    kind=key["kind"]
    if kind=="io":
        changes=[f"{k}={requested[k]}" for k in IO_FIELDS if requested[k]!=previous[k]]
        require(bool(changes),"no I/O change")
        data=(key["device"]+" "+" ".join(changes)).encode("ascii")
    else:
        data=str(requested).encode("ascii")
    handle=os.open(FILES[kind],os.O_WRONLY|os.O_NOFOLLOW|os.O_NONBLOCK,dir_fd=fd)
    try:
        require(os.write(handle,data)==len(data),"partial controller write")
    finally:
        os.close(handle)


class OwnedGroupLimits:
    """Attached to the existing live creator lease; no independent ownership."""

    def __init__(self, leaf):
        self.leaf=leaf
        self.journal=GroupLimitJournal(leaf.journal.directory)
        self.records={}

    def scope(self):
        require(self.leaf.phase in ("observed","managed"),"group custody unresolved")
        try:
            require(self.leaf.snapshot(self.leaf.target)==self.leaf.current,"CPU quota or group drift")
        except (OSError,ValueError):
            self.leaf.phase="unknown"
            raise

    @serialized(lambda self:self.leaf)
    def capture(self, kind, device=None):
        key=control_key(kind,device)
        self.scope()
        slot=(kind,device)
        if slot in self.records:
            record=self.records[slot]
            try:
                require(observe(self.leaf.fd,key)==record["current"],"controller drift")
                self.scope()
            except (OSError,ValueError):
                self.leaf.phase="unknown"
                raise
            return deepcopy(record)
        current=observe(self.leaf.fd,key)
        self.scope()
        try:
            self.journal.bind(self.leaf.group,key,self.leaf.target,current)
            record=self.journal.inspect(self.leaf.group,key)
            require(record is not None,"missing bound controller record")
        except (OSError,ValueError):
            self.leaf.phase="unknown"
            raise
        self.records[slot]=record
        return deepcopy(record)

    @serialized(lambda self:self.leaf)
    def change(self, kind, operation, expected, amount=None, direction=None, device=None):
        key=control_key(kind,device)
        self.scope()
        slot=(kind,device)
        record=self.records.get(slot)
        require(record is not None and record["phase"] in ("observed","managed")
                and record["current"]==expected,"absent or stale review")
        require(operation in ("apply","restore"),"invalid operation")
        if operation=="restore":
            require(record["phase"]=="managed" and amount is None and direction is None,
                    "no managed original")
            requested=record["original"]
        else:
            requested=dict(expected,value=requested_value(key,expected["value"],amount,direction))
        require(requested!=expected,"no change")
        try:
            require(observe(self.leaf.fd,key)==expected,"controller evidence changed")
            if kind=="tasks" and requested["value"]!="max":
                require(number(group_fd_read(self.leaf.fd,"pids.current").strip())<=requested["value"],
                        "task cap below current task count")
        except (OSError,ValueError):
            self.leaf.phase="unknown"
            raise
        phase=self.leaf.phase
        self.leaf.phase="pending_unknown"
        token=self.journal.mark(self.leaf.group,key,self.leaf.target,record["original"],expected,requested)
        require(self.leaf.snapshot(self.leaf.target)==self.leaf.current,"group drift after mark")
        require(observe(self.leaf.fd,key)==expected,"controller drift after mark")
        if kind=="tasks" and requested["value"]!="max":
            require(number(group_fd_read(self.leaf.fd,"pids.current").strip())<=requested["value"],
                    "task count changed")
        write_limit(self.leaf.fd,key,expected["value"],requested["value"])
        after=observe(self.leaf.fd,key)
        require(after==requested and self.leaf.snapshot(self.leaf.target)==self.leaf.current,
                "controller or group readback mismatch")
        result=self.journal.finish(self.leaf.group,key,token,after)
        self.records[slot]=result
        self.leaf.phase=phase
        return deepcopy(result)

    def _close_records(self):
        for kind,device in self.records:
            self.journal.close(self.leaf.group,control_key(kind,device))
