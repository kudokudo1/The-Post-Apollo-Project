"""Explicit existing-group review and mutation for user-delegated cgroup v2 leaves.

Caller must present the complete review and receive explicit
confirmation of every affected member. No root, systemd-manager bypass,
process migration, group creation, automatic retry or UI admission.
Membership and controller observations are not atomic.
"""
import contextlib
import hashlib
import json
import os
import stat
import uuid
import user_manager_limits as user_manager
import user_manager_io_limits as manager_io

from priority_journal import LocalJournalFiles, identity, require
from group_quota_journal import context, quota_value
from resource_state_directory import private_state_directory
from resource_capability_probe import (
    birth_identity, bounded_read, unified_membership, group_mount, open_group,
    group_fd_read, group_members, group_descendants, cpu_max_value,
)
from owned_cpu_quota import quota_request, write_cpu_max
from owned_group_limits import (
    FILES, control_key, observe, validate_evidence, requested_value, write_limit, number,
)

SCHEMA = "post-apollo-existing-group-v1"
PROTECTED = {
    "quickshell", "sway", "systemd", "dbus-broker", "pipewire", "pipewire-pulse",
    "wireplumber", "xdg-document-portal", "xdg-permission-store", "gpg-agent", "ssh-agent",
}
MAX_MEMBERS = 16


def fields(pid):
    state, body = bounded_read(f"/proc/{pid}/status")
    require(state=="observed", "process credentials unavailable")
    return {line.split(":",1)[0]:line.split(":",1)[1].split()
            for line in body.splitlines() if ":" in line}


def ancestry():
    result = set()
    pid = os.getpid()
    while pid > 0:
        require(pid not in result and len(result)<128,"caller ancestry unavailable")
        result.add(pid)
        parent=fields(pid).get("PPid",[])
        require(len(parent)==1 and parent[0].isdecimal(),"caller ancestry unavailable")
        pid=int(parent[0])
    return result


def member(pid, path, uid, namespaces, excluded):
    require(pid not in excluded and pid>1,"caller or ancestor in target group")
    state, observed=birth_identity(pid)
    require(state=="observed","group member identity unavailable")
    comm,birth=observed
    name=comm.strip().lower()
    require(name not in PROTECTED and not name.startswith(("xdg-desktop-por","at-spi")),
            "protected group member")
    info=fields(pid)
    require(info.get("Uid")==[str(uid)]*4 and info.get("Tgid")==[str(pid)],
            "non-owner or non-leader member")
    for ns,value in namespaces.items():
        require(os.readlink(f"/proc/{pid}/ns/{ns}")==value,"member namespace differs")
    state, raw=bounded_read(f"/proc/{pid}/cgroup")
    require(state=="observed" and unified_membership(raw)==path,"member moved")
    require(birth_identity(pid)==("observed",(comm,birth)),"member identity changed")
    return identity(pid,birth,comm)


def key_of(scope):
    return {k:scope[k] for k in ("mountId","device","inode")}


def fingerprint(value):
    return hashlib.sha256(json.dumps(value,sort_keys=True,separators=(",",":"),
                                    ensure_ascii=True).encode()).hexdigest()


@contextlib.contextmanager
def group_for(target, control):
    uid=os.geteuid()
    require(uid!=0 and uid==os.getuid(),"unprivileged owner required")
    require(identity(target["pid"],target["startTicks"],target["comm"])==target,"invalid selection")
    state, raw=bounded_read(f'/proc/{target["pid"]}/cgroup')
    require(state=="observed","target membership unavailable")
    path=unified_membership(raw)
    parts=path.split("/")[1:]
    require(len(parts)>=2 and all(not p.startswith("post-apollo-quota-") for p in parts),
            "root, top-level or separately managed group refused")
    with open("/proc/self/mountinfo","rb") as f:
        data=f.read(131073)
    require(len(data)<=131072,"mount evidence too large")
    mid=group_mount(data.decode("utf-8","strict"))
    parent=open_group(path.rsplit("/",1)[0],mid)
    fd=None
    try:
        manager_path=user_manager.user_app_path(path,uid)
        fd=open_group(path,mid)
        st=os.fstat(fd)
        name="cpu.max" if control["kind"]=="cpu" else FILES[control["kind"]]
        if manager_path:
            require(control["kind"] in user_manager.PROPERTIES or control["kind"]=="io",
                    "manager controller unsupported")
            # Never fall back to direct cgroup writes in the manager's app subtree.
        else:
            require(os.fstat(parent).st_uid==uid
                    and group_fd_read(parent,"cgroup.type").strip()=="domain"
                    and not group_members(group_fd_read(parent,"cgroup.procs")),
                    "parent not an empty user-delegated domain")
            require(st.st_uid==uid,"group not user-owned")
            info=os.stat(name,dir_fd=fd,follow_symlinks=False)
            require(stat.S_ISREG(info.st_mode) and info.st_uid==uid and info.st_mode&stat.S_IWUSR,
                    "controller not user-delegated; manager authorization required")
        namespaces={ns:os.readlink(f"/proc/self/ns/{ns}") for ns in ("user","pid","mnt","cgroup")}
        excluded=ancestry()

        def sample():
            require(group_fd_read(fd,"cgroup.type").strip()=="domain"
                    and group_descendants(group_fd_read(fd,"cgroup.stat"))==0,
                    "only leaf groups with no descendants admitted")
            pids=group_members(group_fd_read(fd,"cgroup.procs"))
            require(0<len(pids)<=MAX_MEMBERS,"group membership outside review bounds")
            members=[member(pid,path,uid,namespaces,excluded) for pid in pids]
            require(target in members,"selected process no longer in group")
            require(group_members(group_fd_read(fd,"cgroup.procs"))==pids,"membership changed")
            check=open_group(path,mid)
            try:
                now=os.fstat(check)
                require((now.st_dev,now.st_ino)==(st.st_dev,st.st_ino),"group replaced")
            finally:
                os.close(check)
            result=dict(path=path,mountId=mid,device=str(st.st_dev),inode=str(st.st_ino),
                        members=members)
            if manager_path:
                witness=user_manager.resolve(target["pid"],path)
                value=read_value(fd,control)
                if control["kind"]=="io":
                    manager_io.verify(witness,control,value,fd)
                else:
                    user_manager.verify_value(witness,control,value)
                require(group_members(group_fd_read(fd,"cgroup.procs"))==pids
                        and [member(pid,path,uid,namespaces,excluded) for pid in pids]==members,
                        "membership changed during manager observation")
                result["manager"]=witness
            return result

        yield fd,sample
    finally:
        if fd is not None:
            os.close(fd)
        os.close(parent)


def normalize_control(kind,device=None):
    if kind=="cpu":
        require(device is None,"CPU has no block device")
        return {"kind":"cpu","device":None}
    return control_key(kind,device)


def read_value(fd, control):
    if control["kind"]=="cpu":
        return cpu_max_value(group_fd_read(fd,"cpu.max"))
    return observe(fd,control)


def evidence(control,value):
    return quota_value(value) if control["kind"]=="cpu" else validate_evidence(control,value)


def proposal(control,current,amount,direction):
    if control["kind"]=="cpu":
        require(direction is None,"invalid CPU direction")
        return quota_request(amount,current["periodUs"])
    return dict(current,value=requested_value(control,current["value"],amount,direction))


def slot(control):
    return control["kind"]+(":"+control["device"] if control["device"] else "")


def validate(record,ctx,key):
    require(type(record) is dict and set(record)=={"schema","scope","group","reviewHash","entries","pending"}
            and record["schema"]==SCHEMA and record["scope"]==ctx and record["group"]==key
            and type(record["reviewHash"]) is str and len(record["reviewHash"])==64
            and type(record["entries"]) is dict and len(record["entries"])<=4,
            "invalid existing group custody")
    for name,entry in record["entries"].items():
        require(type(entry) is dict and set(entry)=={"control","original","current"},
                "invalid controller entry")
        control=entry["control"]
        require(normalize_control(control["kind"],control["device"])==control and slot(control)==name,
                "invalid controller identity")
        evidence(control,entry["original"])
        evidence(control,entry["current"])
    pending=record["pending"]
    if pending is not None:
        require(type(pending) is dict and set(pending)=={"slot","token","requested"}
                and pending["slot"] in record["entries"]
                and str(uuid.UUID(pending["token"]))==pending["token"],"invalid pending attempt")
        entry=record["entries"][pending["slot"]]
        require(evidence(entry["control"],pending["requested"])!=entry["current"],
                "invalid requested value")
    return record


class ExistingGroupJournal(LocalJournalFiles):
    validate_record=staticmethod(validate)


def journal_for_user():
    return ExistingGroupJournal(private_state_directory("post-apollo-kill-existing-group"))


def review(target, kind, operation, amount=None, direction=None, device=None, journal=None):
    """Return the complete affected scope and exact change; never write a controller."""
    require(operation in ("apply","restore"),"invalid operation")
    control=normalize_control(kind,device)
    journal=journal or journal_for_user()
    ctx=context()
    with group_for(target,control) as (fd,sample), journal._locked() as lock:
        scope=sample()
        current=read_value(fd,control)
        require(sample()==scope,"scope changed")
        key=key_of(scope)
        record=journal._read(lock,ctx,key)
        if record is not None:
            require(record["pending"] is None and record["reviewHash"]==fingerprint(scope),
                    "unresolved group custody or changed membership")
        entry=record["entries"].get(slot(control)) if record else None
        if entry:
            require(entry["current"]==current,"controller custody drift")
        original=entry["original"] if entry else current
        if operation=="restore":
            require(entry is not None and original!=current and amount is None and direction is None,
                    "no managed original")
            requested=original
        else:
            requested=proposal(control,current,amount,direction)
        require(requested!=current,"no change")
        if "manager" in scope:
            if control["kind"]=="io":
                manager_io.validate_change(control,current,requested)
            else:
                user_manager.manager_value(control,requested)
        return dict(target=target,scope=scope,control=control,operation=operation,
                    original=original,current=current,requested=requested)


def confirm(approved, journal=None):
    """Execute exactly one explicitly reviewed change. Caller owns consent UI.

    Recompute scope, verify durable originals and preserve a pending marker
    before opening a write handle. No replay. All controller actions share the
    journal directory lock across processes.
    """
    require(type(approved) is dict and set(approved)=={
        "target","scope","control","operation","original","current","requested"},"invalid review")
    control=approved["control"]
    require(normalize_control(control["kind"],control["device"])==control,"invalid control")
    require(approved["operation"] in ("apply","restore"),"invalid operation")
    current=evidence(control,approved["current"])
    original=evidence(control,approved["original"])
    requested=evidence(control,approved["requested"])
    require(current!=requested,"no change")
    # Reconstruct supported apply intent: never accept arbitrary raw values.
    if approved["operation"]=="restore":
        require(requested==original,"restore must use saved original")
    elif control["kind"]=="cpu":
        require(quota_request(requested["quota"],current["periodUs"])==requested,"invalid quota")
    else:
        kind=control["kind"]
        require(requested["deviceWitness"]==current["deviceWitness"],"device changed")
        if kind=="io":
            changed=[k for k in current["value"] if current["value"][k]!=requested["value"][k]]
            require(len(changed)==1 and changed[0] in ("rbps","wbps"),"one bandwidth direction required")
            direction="read" if changed[0]=="rbps" else "write"
            value=requested["value"][changed[0]]
        else:
            direction=None
            value=requested["value"]
        divisor=1 if kind=="tasks" else 1048576
        require(value=="max" or value%divisor==0,"unsupported unit")
        amount=value if value=="max" else value//divisor
        require(proposal(control,current,amount,direction)==requested,"unsupported change")
    journal=journal or journal_for_user()
    ctx=context()
    with group_for(approved["target"],control) as (fd,sample), journal._locked() as lock:
        scope=sample()
        require(scope==approved["scope"] and read_value(fd,control)==current,"review is stale")
        key=key_of(scope)
        record=journal._read(lock,ctx,key)
        if record is None:
            record=dict(schema=SCHEMA,scope=ctx,group=key,reviewHash=fingerprint(scope),
                        entries={},pending=None)
        require(record["pending"] is None and record["reviewHash"]==fingerprint(scope),
                "unresolved or changed group custody")
        if "manager" in scope:
            if control["kind"]=="io":
                manager_io.validate_change(control,current,requested)
            else:
                user_manager.manager_value(control,requested)
        name=slot(control)
        entry=record["entries"].get(name)
        if entry is None:
            require(approved["operation"]=="apply" and original==current
                    and len(record["entries"])<4,"fresh baseline required")
            entry=dict(control=control,original=original,current=current)
        else:
            require(entry["original"]==original and entry["current"]==current,
                    "stored baseline changed")
        if approved["operation"]=="restore":
            require(original!=current,"no managed original")
        if control["kind"]=="tasks" and requested["value"]!="max":
            require(number(group_fd_read(fd,"pids.current").strip())<=requested["value"],
                    "cap below current task count")
        record["entries"][name]=entry
        record["pending"]={"slot":name,"token":str(uuid.uuid4()),"requested":requested}
        journal._write(lock,ctx,key,record)
        require(sample()==scope and read_value(fd,control)==current,"scope or value drift after mark")
        if control["kind"]=="tasks" and requested["value"]!="max":
            require(number(group_fd_read(fd,"pids.current").strip())<=requested["value"],
                    "task count changed")
        if "manager" in scope:
            if control["kind"]=="io":
                manager_io.write(scope["manager"],control,current,requested,fd)
            else:
                user_manager.write(scope["manager"],control,requested)
        elif control["kind"]=="cpu":
            write_cpu_max(fd,requested)
        else:
            write_limit(fd,control,current["value"],requested["value"])
        require(read_value(fd,control)==requested and sample()==scope,"kernel readback or scope changed")
        entry["current"]=requested
        record["pending"]=None
        journal._write(lock,ctx,key,record)
        return dict(state="restored" if requested==original else "applied",current=requested,
                    original=original,scope=scope)


# One request per existing shared resource subprocess. No daemon or replay.
TRANSPORT_SCHEMA = "post-apollo-existing-group-transport-v1"


def json_safe(value):
    if type(value) is int:
        return abs(value) <= 2**53 - 1
    if type(value) is dict:
        return all(json_safe(v) for v in value.values())
    if type(value) is list:
        return all(json_safe(v) for v in value)
    return value is None or type(value) in (str, bool)


def transport(request):
    reply = {"schema": TRANSPORT_SCHEMA, "state": "refused"}
    phase = None
    try:
        require(type(request) is dict and json_safe(request), "invalid transport request")
        serial, pid, birth, comm, phase = (request.get(k) for k in
            ("serial", "pid", "startTicks", "comm", "operation"))
        target = identity(pid, birth, comm)
        require(type(serial) is int and 0 < serial < 2**53
                and request.get("resource") == "groupLimit"
                and phase in ("review", "confirm"), "invalid transport operation")
        reply.update(serial=serial, pid=pid, startTicks=birth, comm=comm, operation=phase)
        if phase == "review":
            require(set(request) == {"serial","pid","startTicks","comm","operation",
                "resource","kind","change","amount","direction","device"}, "invalid review envelope")
            plan = review(target, request["kind"], request["change"], request["amount"],
                          request["direction"], request["device"])
            require(json_safe(plan), "exact values outside UI representation")
            reply.update(state="reviewed", plan=plan)
        else:
            require(set(request) == {"serial","pid","startTicks","comm","operation",
                "resource","plan"}, "invalid confirm envelope")
            plan = request["plan"]
            require(type(plan) is dict and plan.get("target") == target, "review target mismatch")
            result = confirm(plan)
            require(json_safe(result), "exact receipt outside UI representation")
            reply.update(state=result["state"], result=result)
    except (OSError, ValueError, TypeError, KeyError, AttributeError, OverflowError) as exc:
        # Once confirmation is attempted, never infer whether a write occurred.
        reply.update(state="unknown" if phase == "confirm" else "refused",
                     error=str(exc)[:512])
    return reply


def main():
    import argparse
    parser = argparse.ArgumentParser(description="Explicit existing-group review and confirmation")
    parser.add_argument("--request", required=True)
    args = parser.parse_args()
    try:
        request = json.loads(args.request) if len(args.request) <= 32768 else None
    except ValueError:
        request = None
    print(json.dumps(transport(request), separators=(",", ":"), ensure_ascii=True))


if __name__ == "__main__":
    main()
