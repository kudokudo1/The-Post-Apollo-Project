"""K9c: guarded Linux I/O priority and exact persistent original.

Native Linux x86-64 LP64 only, using kernel syscall table 251/252.
https://man7.org/linux/man-pages/man2/ioprio_set.2.html
https://github.com/torvalds/linux/blob/master/arch/x86/entry/syscalls/syscall_64.tbl

One selected leader ID; shared CLONE_IO contexts may affect other tasks.
No realtime, hints, device scheduler changes, group writes or auto retry.
Raw NONE (0) is restored as NONE, not a guessed best-effort level.
Numeric-PID syscall race remains despite pidfd and identity checks.
"""
import argparse
import ctypes
import json
import os
import platform
import select
import uuid

from priority_journal import ProcessJournalFiles, identity, scope, require
from resource_capability_probe import birth_identity, bounded_read
from resource_state_directory import private_state_directory

SCHEMA = "post-apollo-kill-io-priority-v1"
JOURNAL_SCHEMA = "post-apollo-kill-io-priority-journal-v1"
BEST_EFFORT = 2 << 13
IDLE = 3 << 13


def valid_raw(value):
    return type(value) is int and (value == 0 or BEST_EFFORT <= value <= BEST_EFFORT + 7 or value == IDLE)


def allowed(original, current, requested, operation):
    return (all(valid_raw(v) for v in (original,current,requested))
            and requested != current and
            ((operation == "apply" and requested != 0)
             or (operation == "restore" and requested == original)))


def syscall_io(pid, value=None):
    require(platform.system() == "Linux" and platform.machine() == "x86_64"
            and ctypes.sizeof(ctypes.c_void_p) == 8 and ctypes.sizeof(ctypes.c_long) == 8,
            "unsupported I/O priority syscall ABI")
    require(type(pid) is int and 1 < pid < 2**31, "invalid I/O target")
    require(value is None or valid_raw(value), "unsupported I/O priority")
    call = ctypes.CDLL(None, use_errno=True).syscall
    call.restype = ctypes.c_long
    # IOPRIO_WHO_PROCESS = 1: never use caller, group or user selection.
    args = [ctypes.c_long(252 if value is None else 251), ctypes.c_int(1), ctypes.c_int(pid)]
    if value is not None:
        args.append(ctypes.c_int(value))
    result = call(*args)
    if result == -1:
        error = ctypes.get_errno()
        raise OSError(error, os.strerror(error))
    if value is None:
        require(valid_raw(result), "original class or hint outside reversible scope")
    else:
        require(result == 0, "unexpected I/O syscall result")
    return result


def evidence(value, uid):
    require(type(value) is dict and set(value) == {"raw","uid"}
            and valid_raw(value["raw"]) and type(value["uid"]) is int
            and value["uid"] == uid, "invalid I/O priority evidence")
    return dict(value)


def validate(record, context, target):
    require(type(record) is dict and set(record) == {
        "schema","scope","target","token","phase","operation","original","before","requested","after"}
        and record["schema"] == JOURNAL_SCHEMA and record["scope"] == context
        and record["target"] == target, "journal identity mismatch")
    token = record["token"]
    require(type(token) is str and str(uuid.UUID(token)) == token, "invalid journal token")
    before = evidence(record["before"],context["uid"])
    original, requested = record["original"], record["requested"]
    require(allowed(original,before["raw"],requested,record["operation"]), "invalid I/O intent")
    if record["phase"] == "pending_unknown":
        require(record["after"] is None, "unexpected outcome")
    else:
        after = evidence(record["after"],context["uid"])
        require(after == dict(before,raw=requested)
                and record["phase"] == ("restored" if requested == original else "managed"),
                "invalid I/O readback")
    return record


class IoPriorityJournal(ProcessJournalFiles):
    validate_record = staticmethod(validate)

    def mark(self,pid,birth,comm,*,operation,original,before,requested):
        context,target = scope(),identity(pid,birth,comm)
        before = evidence(before,context["uid"])
        with self._locked() as fd:
            prior = self._read(fd,context,target)
            if prior is None or prior["phase"] == "restored":
                require(operation == "apply" and original == before["raw"], "fresh original required")
            else:
                require(prior["phase"] == "managed" and prior["original"] == original
                        and prior["after"] == before, "unresolved or changed custody")
            record = dict(schema=JOURNAL_SCHEMA,scope=context,target=target,
                          token=str(uuid.uuid4()),phase="pending_unknown",operation=operation,
                          original=original,before=before,requested=requested,after=None)
            self._write(fd,context,target,record)
            return record["token"]

    def finish(self,pid,birth,comm,*,token,after):
        context,target = scope(),identity(pid,birth,comm)
        after = evidence(after,context["uid"])
        with self._locked() as fd:
            prior = self._read(fd,context,target)
            require(prior is not None and prior["phase"] == "pending_unknown"
                    and prior["token"] == token, "unmatched completion")
            require(after == dict(prior["before"],raw=prior["requested"]), "I/O readback mismatch")
            result = dict(prior,after=after,phase="restored"
                          if after["raw"] == prior["original"] else "managed")
            self._write(fd,context,target,result)
            return result


def snapshot(pid,birth,comm,poll):
    def alive():
        state,observed = birth_identity(pid)
        require(not poll.poll(0) and state == "observed" and observed == (comm,birth)
                and not poll.poll(0), "original identity changed")

    alive()
    uid = os.geteuid()
    require(uid != 0 and uid == os.getuid(), "unprivileged same-user caller required")
    state,body = bounded_read(f"/proc/{pid}/status")
    require(state == "observed", "credentials unavailable")
    fields = {line.split(":",1)[0]:line.split(":",1)[1].split()
              for line in body.splitlines() if ":" in line}
    require(fields.get("Uid") == [str(uid)]*4 and fields.get("Tgid") == [str(pid)],
            "same-user leader required")
    for ns in ("user","pid"):
        require(os.readlink(f"/proc/self/ns/{ns}") == os.readlink(f"/proc/{pid}/ns/{ns}"),
                "same user and PID namespace required")
    raw = syscall_io(pid)
    alive()
    return evidence(dict(raw=raw,uid=uid),uid)


def journal_for_user():
    return IoPriorityJournal(private_state_directory("post-apollo-kill-io-priority"))


def execute(req):
    reply = dict(schema=SCHEMA,state="refused",attempted=False)
    fd = None
    custody = False
    try:
        require(type(req) is dict,"invalid request")
        serial,pid,birth,comm,operation = (req.get(k) for k in
            ("serial","pid","startTicks","comm","operation"))
        identity(pid,birth,comm)
        require(type(serial) is int and 0 < serial < 2**53
                and operation in ("capture","apply","restore"),"invalid operation")
        reply.update(serial=serial,pid=pid,startTicks=birth,comm=comm,operation=operation)
        fd = os.pidfd_open(pid,0)
        poll = select.poll()
        poll.register(fd,select.POLLIN)
        before = snapshot(pid,birth,comm,poll)
        reply["before"] = before
        if operation == "capture":
            custody = True
            retained = journal_for_user().read(pid,birth,comm)
            if retained is None or retained["phase"] == "restored":
                reply.update(state="observed",journalState="fresh",original=before["raw"])
            elif retained["phase"] == "managed" and retained["after"] == before:
                reply.update(state="observed",journalState="managed",original=retained["original"])
            else:
                reply.update(state="unknown",journalState="unknown",original=retained["original"])
            return reply
        original,requested = req.get("original"),req.get("target")
        require(req.get("expectedSnapshot") == before
                and allowed(original,before["raw"],requested,operation),"invalid or changed I/O priority")
        require(snapshot(pid,birth,comm,poll) == before,"evidence changed before journal")
        custody = True
        journal = journal_for_user()
        token = journal.mark(pid,birth,comm,operation=operation,original=original,
                             before=before,requested=requested)
        require(snapshot(pid,birth,comm,poll) == before,"evidence changed before mutation")
        reply["attempted"] = True
        syscall_io(pid,requested)
        after = snapshot(pid,birth,comm,poll)
        require(after == dict(before,raw=requested),"kernel I/O priority differs")
        retained = journal.finish(pid,birth,comm,token=token,after=after)
        reply.update(state="restored" if operation == "restore" else "applied",
                     original=original,after=after,journalState=retained["phase"])
    except (OSError,ValueError,TypeError,KeyError,AttributeError,OverflowError) as exc:
        reply.update(state="unknown" if custody or reply["attempted"] else "refused",error=str(exc))
        if custody:
            reply["journalState"] = "unknown"
    finally:
        if fd is not None:
            os.close(fd)
    return reply


def main():
    parser = argparse.ArgumentParser(description="Guarded leader-ID I/O priority")
    parser.add_argument("--request",required=True)
    args = parser.parse_args()
    try:
        req = json.loads(args.request)
    except ValueError:
        req = None
    print(json.dumps(execute(req),separators=(",",":")))


if __name__ == "__main__":
    main()
