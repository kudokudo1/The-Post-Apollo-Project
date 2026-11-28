"""K9b: exact leader-thread CPU affinity with durable original-mask custody.

Only narrowing within the saved original mask and explicit restoration are
admitted. No other threads, CPU quota, cgroup writes, privilege changes,
replay, or UI route. Linux may silently intersect a request with cpuset or
online CPUs; exact readback is required. pidfd checks cannot make the
numeric-PID affinity syscall atomic.
"""
import argparse
import json
import os
import select
import uuid

from priority_journal import ProcessJournalFiles, identity, scope, require
from resource_capability_probe import birth_identity, bounded_read
from resource_state_directory import private_state_directory

SCHEMA = "post-apollo-kill-affinity-v1"
JOURNAL_SCHEMA = "post-apollo-kill-affinity-journal-v1"
MAX_CPUS = 256


def mask(value):
    return (type(value) is list and 0 < len(value) <= MAX_CPUS
            and all(type(n) is int and 0 <= n <= 1048575 for n in value)
            and value == sorted(set(value)))


def evidence(value, uid):
    require(type(value) is dict and set(value) == {"cpus", "uid", "cgroup", "online"}
            and mask(value["cpus"]) and type(value["uid"]) is int and value["uid"] == uid
            and type(value["cgroup"]) is str and 0 < len(value["cgroup"]) <= 4096
            and type(value["online"]) is str and 0 < len(value["online"]) <= 4096,
            "invalid affinity evidence")
    return dict(value)


def allowed(original, before, requested, operation):
    return (mask(original) and mask(before) and mask(requested)
            and set(before) <= set(original) and set(requested) <= set(original)
            and requested != before and operation in ("apply", "restore")
            and (operation != "restore" or requested == original))


def validate(record, context, target):
    require(type(record) is dict and set(record) == {
        "schema", "scope", "target", "token", "phase", "operation",
        "original", "before", "requested", "after"}
        and record["schema"] == JOURNAL_SCHEMA and record["scope"] == context
        and record["target"] == target, "affinity journal identity mismatch")
    token = record["token"]
    require(type(token) is str and str(uuid.UUID(token)) == token, "invalid token")
    before = evidence(record["before"], context["uid"])
    original, requested = record["original"], record["requested"]
    require(allowed(original, before["cpus"], requested, record["operation"]),
            "invalid affinity intent")
    phase = record["phase"]
    if phase == "pending_unknown":
        require(record["after"] is None, "unexpected pending outcome")
    else:
        after = evidence(record["after"], context["uid"])
        require(after == dict(before, cpus=requested)
                and phase == ("restored" if requested == original else "managed"),
                "invalid affinity readback")
    return record


class AffinityJournal(ProcessJournalFiles):
    validate_record = staticmethod(validate)

    def mark(self, pid, birth, comm, *, operation, original, before, requested):
        context, target = scope(), identity(pid, birth, comm)
        before = evidence(before, context["uid"])
        with self._locked() as fd:
            prior = self._read(fd, context, target)
            if prior is None or prior["phase"] == "restored":
                require(operation == "apply" and original == before["cpus"],
                        "fresh original mask required")
            else:
                require(prior["phase"] == "managed" and prior["original"] == original
                        and prior["after"] == before, "unresolved or changed mask custody")
            record = dict(schema=JOURNAL_SCHEMA, scope=context, target=target,
                          token=str(uuid.uuid4()), phase="pending_unknown",
                          operation=operation, original=original, before=before,
                          requested=requested, after=None)
            self._write(fd, context, target, record)
            return record["token"]

    def finish(self, pid, birth, comm, *, token, after):
        context, target = scope(), identity(pid, birth, comm)
        after = evidence(after, context["uid"])
        with self._locked() as fd:
            prior = self._read(fd, context, target)
            require(prior is not None and prior["phase"] == "pending_unknown"
                    and prior["token"] == token, "unmatched affinity completion")
            require(after == dict(prior["before"], cpus=prior["requested"]),
                    "affinity readback mismatch")
            result = dict(prior, after=after, phase="restored"
                          if after["cpus"] == prior["original"] else "managed")
            self._write(fd, context, target, result)
            return result


def snapshot(pid, birth, comm, poll):
    def alive():
        state, observed = birth_identity(pid)
        require(not poll.poll(0) and state == "observed"
                and observed == (comm, birth) and not poll.poll(0),
                "original process identity changed")

    alive()
    uid = os.geteuid()
    require(uid != 0 and uid == os.getuid(), "unprivileged same-user caller required")
    state, body = bounded_read(f"/proc/{pid}/status")
    require(state == "observed", "target credentials unavailable")
    uids = next((line.split()[1:] for line in body.splitlines() if line.startswith("Uid:")), [])
    require(uids == [str(uid)] * 4, "same-user target required")
    for ns in ("user", "pid"):
        require(os.readlink(f"/proc/self/ns/{ns}") == os.readlink(f"/proc/{pid}/ns/{ns}"),
                "same user and PID namespace required")
    state, group = bounded_read(f"/proc/{pid}/cgroup")
    require(state == "observed", "cgroup membership unavailable")
    state, online = bounded_read("/sys/devices/system/cpu/online")
    require(state == "observed", "online CPU evidence unavailable")
    cpus = sorted(os.sched_getaffinity(pid))
    alive()
    return evidence(dict(cpus=cpus, uid=uid, cgroup=group, online=online), uid)


def journal_for_user():
    return AffinityJournal(private_state_directory("post-apollo-kill-affinity"))


def execute(req):
    reply = dict(schema=SCHEMA, state="refused", attempted=False)
    fd = None
    custody = False
    try:
        require(type(req) is dict, "invalid request")
        serial, pid, birth, comm, operation = (req.get(k) for k in
            ("serial", "pid", "startTicks", "comm", "operation"))
        identity(pid, birth, comm)
        require(type(serial) is int and 0 < serial < 2**53
                and operation in ("capture", "apply", "restore"), "invalid operation")
        reply.update(serial=serial, pid=pid, startTicks=birth, comm=comm, operation=operation)
        fd = os.pidfd_open(pid, 0)
        poll = select.poll()
        poll.register(fd, select.POLLIN)
        before = snapshot(pid, birth, comm, poll)
        reply["before"] = before
        if operation == "capture":
            custody = True
            retained = journal_for_user().read(pid, birth, comm)
            if retained is None or retained["phase"] == "restored":
                reply.update(state="observed", journalState="fresh", original=before["cpus"])
            elif retained["phase"] == "managed" and retained["after"] == before:
                reply.update(state="observed", journalState="managed", original=retained["original"])
            else:
                reply.update(state="unknown", journalState="unknown", original=retained["original"])
            return reply

        original, requested = req.get("original"), req.get("target")
        require(req.get("expectedSnapshot") == before
                and allowed(original, before["cpus"], requested, operation),
                "invalid, changed or non-original affinity request")
        require(snapshot(pid, birth, comm, poll) == before, "affinity evidence changed before journal")
        custody = True
        journal = journal_for_user()
        token = journal.mark(pid, birth, comm, operation=operation, original=original,
                             before=before, requested=requested)
        require(snapshot(pid, birth, comm, poll) == before, "affinity evidence changed before mutation")
        reply["attempted"] = True
        os.sched_setaffinity(pid, set(requested))
        after = snapshot(pid, birth, comm, poll)
        require(after == dict(before, cpus=requested), "kernel affinity readback differs")
        retained = journal.finish(pid, birth, comm, token=token, after=after)
        reply.update(state="restored" if operation == "restore" else "applied",
                     original=original, after=after, journalState=retained["phase"])
    except (OSError, ValueError, TypeError, KeyError, AttributeError, OverflowError) as exc:
        reply.update(state="unknown" if custody or reply["attempted"] else "refused", error=str(exc))
        if custody:
            reply["journalState"] = "unknown"
    finally:
        if fd is not None:
            os.close(fd)
    return reply


def main():
    parser = argparse.ArgumentParser(description="Guarded leader-thread CPU affinity")
    parser.add_argument("--request", required=True)
    args = parser.parse_args()
    try:
        req = json.loads(args.request)
    except ValueError:
        req = None
    print(json.dumps(execute(req), separators=(",", ":")))


if __name__ == "__main__":
    main()
