"""Durable record of a live owner-created group. Never authorizes reopening.

The creator's retained descriptors are the authority for live writes. The
journal is evidence for recovery/diagnosis, not a transferable lease. A
pending attempt is never replayed. Keys use group identity, not PID/name.
"""
import os
import re
import uuid

from priority_journal import LocalJournalFiles, scope, identity, require
from resource_state_directory import private_state_directory

SCHEMA = "post-apollo-owned-quota-v1"


def context():
    return dict(scope(), mountNamespace=os.readlink("/proc/self/ns/mnt"),
                cgroupNamespace=os.readlink("/proc/self/ns/cgroup"))


def group_key(value):
    require(type(value) is dict and set(value)=={"name","mountId","device","inode"}
            and type(value["name"]) is str
            and re.fullmatch(r"post-apollo-quota-[0-9a-f]{32}",value["name"])
            and type(value["mountId"]) is int and 0<value["mountId"]<2**53
            and all(type(value[k]) is str and re.fullmatch(r"[0-9]{1,20}",value[k])
                    for k in ("device","inode")), "invalid group identity")
    return dict(value)


def quota_value(value):
    require(type(value) is dict and set(value)=={"quota","periodUs"}
            and type(value["periodUs"]) is int and 1000<=value["periodUs"]<=1000000
            and (value["quota"]=="max" or type(value["quota"]) is int
                 and 1000<=value["quota"]<=2**63-1), "invalid quota evidence")
    return dict(value)


def validate(record, ctx, key):
    require(type(record) is dict and set(record)=={
        "schema","scope","group","target","phase","token","original","current","requested"}
        and record["schema"]==SCHEMA and record["scope"]==ctx
        and group_key(record["group"])==key, "journal identity mismatch")
    target=record["target"]
    require(identity(target["pid"],target["startTicks"],target["comm"])==target,
            "invalid saved process")
    original,current=quota_value(record["original"]),quota_value(record["current"])
    require(current["periodUs"]==original["periodUs"],"quota period changed")
    phase=record["phase"]
    if phase=="pending_unknown":
        requested=quota_value(record["requested"])
        require(requested!=current and requested["periodUs"]==original["periodUs"]
                and type(record["token"]) is str and str(uuid.UUID(record["token"]))==record["token"],
                "invalid pending attempt")
    else:
        require(phase in ("observed","managed","closed")
                and record["token"] is None and record["requested"] is None
                and (phase=="closed" or (phase=="observed")== (current==original)),
                "invalid completed record")
    return record


class QuotaJournal(LocalJournalFiles):
    validate_record=staticmethod(validate)

    def inspect(self, group):
        ctx,key=context(),group_key(group)
        with self._locked() as fd:
            return self._read(fd,ctx,key)

    def bind(self, group, target, original):
        ctx,key=context(),group_key(group)
        target=identity(*target)
        original=quota_value(original)
        with self._locked() as fd:
            require(self._read(fd,ctx,key) is None,"existing group record cannot be adopted")
            self._write(fd,ctx,key,dict(schema=SCHEMA,scope=ctx,group=key,target=target,
                phase="observed",token=None,original=original,current=original,requested=None))

    def mark(self, group, target, original, current, requested):
        ctx,key=context(),group_key(group)
        with self._locked() as fd:
            prior=self._read(fd,ctx,key)
            require(prior is not None and prior["phase"] in ("observed","managed")
                    and prior["target"]==identity(*target) and prior["original"]==original
                    and prior["current"]==current,"group custody changed")
            token=str(uuid.uuid4())
            self._write(fd,ctx,key,dict(prior,phase="pending_unknown",token=token,requested=requested))
            return token

    def finish(self, group, token, after):
        ctx,key=context(),group_key(group)
        with self._locked() as fd:
            prior=self._read(fd,ctx,key)
            require(prior is not None and prior["phase"]=="pending_unknown"
                    and prior["token"]==token and prior["requested"]==after,
                    "unmatched quota completion")
            result=dict(prior,current=after,phase="observed" if after==prior["original"] else "managed",
                        token=None,requested=None)
            self._write(fd,ctx,key,result)
            return result

    def close(self, group):
        ctx,key=context(),group_key(group)
        with self._locked() as fd:
            prior=self._read(fd,ctx,key)
            if prior is not None and prior["phase"] in ("observed","managed"):
                self._write(fd,ctx,key,dict(prior,phase="closed"))
            # Retain pending attempts forever until explicit reconciliation.


def journal_for_owner():
    return QuotaJournal(private_state_directory("post-apollo-kill-group-quota"))
