#!/usr/bin/env python3
"""K8c: on-demand, read-only Linux resource capability observation.

This reports evidence, NOT authorization or successful actuation. It does not
open write handles, issue resource mutations, start persistent monitoring, or
infer per-process network attribution from a network namespace counter.
"""
import argparse
import errno
import json
import os
import resource
import sys

MAX_READ = 8192
CATEGORIES = ("cpu", "memory", "swap", "disk", "threads", "gpu", "network")
CGROUP_FILES = {
    "cpu": ("cpu.max", "cpu.weight", "cpuset.cpus.effective"),
    "memory": ("memory.max", "memory.high"),
    "swap": ("memory.swap.max",),
    "disk": ("io.max", "io.weight"),
    "threads": ("pids.max",),
}

def status(error):
    if isinstance(error, PermissionError):
        return "permission_denied"
    if isinstance(error, FileNotFoundError):
        return "missing"
    return "unavailable"

def bounded_read(path):
    try:
        with open(path, "rb") as handle:
            data = handle.read(MAX_READ + 1)
        if len(data) > MAX_READ:
            return "oversize", None
        return "observed", data.decode("utf-8", "replace")
    except OSError as error:
        return status(error), None

def birth_identity(pid):
    state, raw = bounded_read(f"/proc/{pid}/stat")
    if state != "observed" or raw is None:
        return state, None
    try:
        end = raw.rindex(")")
        name = raw[raw.index("(") + 1:end]
        fields = raw[end + 2:].split()
        born = int(fields[19])
        if born <= 0 or fields[0] == "Z":
            return "stale", None
        return "observed", (name, born)
    except (ValueError, IndexError):
        return "invalid", None

def source_observation(path):
    result, _ = bounded_read(path)
    return result

def cgroup_directory(pid):
    state, body = bounded_read(f"/proc/{pid}/cgroup")
    if state != "observed":
        return state, None
    try:
        membership = next(line[3:] for line in body.splitlines() if line.startswith("0::"))
    except StopIteration:
        return "not_cgroup_v2", None
    root = os.path.realpath("/sys/fs/cgroup")
    if source_observation(os.path.join(root, "cgroup.controllers")) != "observed":
        return "not_cgroup_v2", None
    if not membership.startswith("/") or "\x00" in membership:
        return "invalid", None
    destination = os.path.realpath(os.path.join(root, membership.lstrip("/")))
    if not (destination == root or destination.startswith(root + os.sep)):
        return "invalid", None
    return "observed", destination

def cpu_max_value(raw):
    """Exact local quota and period; max is distinct from any finite value."""
    words = raw.split()
    if len(words) != 2:
        raise ValueError("invalid cpu.max")
    quota, period = words
    if not period.isascii() or not period.isdecimal() or len(period) > 7:
        raise ValueError("invalid period")
    period = int(period)
    if not 1000 <= period <= 1000000:
        raise ValueError("period outside supported range")
    if quota == "max":
        return {"quota": "max", "periodUs": period}
    if not quota.isascii() or not quota.isdecimal() or len(quota) > 19:
        raise ValueError("invalid quota")
    quota = int(quota)
    if not 1000 <= quota <= 2**63 - 1:
        raise ValueError("quota outside supported range")
    return {"quota": quota, "periodUs": period}


def unified_membership(raw):
    paths = [line[3:] for line in raw.splitlines() if line.startswith("0::")]
    if len(paths) != 1:
        raise ValueError("unified membership unavailable")
    path = paths[0]
    parts = path.split("/")[1:]
    if not path.startswith("/") or "\x00" in path or "\\" in path or (
            path != "/" and any(p in ("", ".", "..") for p in parts)):
        raise ValueError("noncanonical cgroup path")
    return path


def group_mount(raw):
    """Only a full, canonical cgroup2 mount is resolved in this milestone."""
    matches = []
    for line in raw.splitlines():
        left, sep, right = line.partition(" - ")
        fields, fs = left.split(), right.split()
        if sep and len(fields) >= 6 and fields[4] == "/sys/fs/cgroup":
            if not fs or fs[0] != "cgroup2" or fields[3] != "/":
                raise ValueError("unsupported cgroup mount")
            matches.append(int(fields[0]))
    if len(matches) != 1 or matches[0] <= 0:
        raise ValueError("ambiguous cgroup mount")
    return matches[0]


def group_members(raw):
    values = raw.split()
    if len(values) > 1024 or any(not n.isascii() or not n.isdecimal()
                               or len(n) > 10 for n in values):
        raise ValueError("membership outside observation bounds")
    pids = [int(n) for n in values]
    if any(n <= 0 or n >= 2**31 for n in pids):
        raise ValueError("invalid group PID")
    # cgroup.procs can repeat a PID during migration; duplicates mean uncertain.
    if len(set(pids)) != len(pids):
        raise ValueError("unstable group membership")
    return sorted(pids)


def group_descendants(raw):
    values = [line.split() for line in raw.splitlines()]
    matches = [v[1] for v in values if len(v) == 2 and v[0] == "nr_descendants"]
    if len(matches) != 1 or not matches[0].isascii() or not matches[0].isdecimal() or len(matches[0]) > 10:
        raise ValueError("invalid cgroup descendant count")
    return int(matches[0])


def group_fd_read(fd, name):
    flags = os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK
    handle = os.open(name, flags, dir_fd=fd)
    with os.fdopen(handle, "rb") as source:
        data = source.read(MAX_READ + 1)
    if len(data) > MAX_READ:
        raise ValueError("group evidence exceeds observation bound")
    return data.decode("utf-8", "strict")


def mount_id(fd):
    state, body = bounded_read(f"/proc/self/fdinfo/{fd}")
    if state != "observed":
        raise ValueError("mount identity unavailable")
    entries = [line.split()[1:] for line in body.splitlines() if line.startswith("mnt_id:")]
    if len(entries) != 1 or len(entries[0]) != 1:
        raise ValueError("mount identity unavailable")
    return int(entries[0][0])


def open_group(path, expected_mount):
    flags = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW
    fd = os.open("/sys/fs/cgroup", flags)
    try:
        if mount_id(fd) != expected_mount:
            raise ValueError("cgroup mount changed")
        for part in path.split("/")[1:]:
            if not part:
                continue
            child = os.open(part, flags, dir_fd=fd)
            os.close(fd)
            fd = child
            if mount_id(fd) != expected_mount:
                raise ValueError("nested mount refused")
        return fd
    except BaseException:
        os.close(fd)
        raise


def sample_group_limits(fd, include_devices=False):
    """Read only local controller values; retain exact decimal text for QML.

    Missing controllers and unsupported rows are individually unavailable.
    An empty io.max is not proof of an available device or effective capacity.
    No device selection, writes, or ownership inference.
    """
    from cgroup_limit_values import limit_token, number, parse_io, discover_devices
    result = {}
    for kind, name in (("swap", "memory.swap.max"), ("tasks", "pids.max")):
        try:
            value = limit_token(group_fd_read(fd, name).strip())
            entry = {"state": "observed", "max": str(value)}
            if kind == "tasks":
                entry["current"] = str(number(group_fd_read(fd, "pids.current").strip()))
            result[kind] = entry
        except (OSError, ValueError):
            result[kind] = {"state": "unavailable"}
    try:
        rows = parse_io(group_fd_read(fd, "io.max"))
        if len(rows) > 32:
            raise ValueError("too many I/O rows")
        result["io"] = {"state": "observed", "rows": [
            {"device": dev, **{field: str(value) for field, value in values.items()}}
            for dev, values in sorted(rows.items())
        ]}
        if include_devices:
            try:
                result["io"]["devices"] = discover_devices(group_fd_read(fd, "io.stat"), rows)
            except (OSError, ValueError):
                result["io"]["devices"] = []
    except (OSError, ValueError):
        result["io"] = {"state": "unavailable"}
    return result


def stable_group_limits(first, second):
    return {key: first[key] if first[key] == second[key] else {"state": "unavailable"}
            for key in ("swap", "tasks", "io")}


def observe_cpu_group(pid, include_limits=False):
    """Read-only group scope evidence, NEVER an ownership or write grant.

    One apparent member is not proof of exclusive delegation. The result is
    a bounded snapshot of the local cgroup, not effective ancestor capacity.
    Do not move tasks or open controller files for writing.
    """
    result = {"state": "unavailable", "scope": "cgroup", "writePermission": "not_verified",
              "ownership": "not_established", "mutationAdmitted": False}
    fd = None
    try:
        for ns in ("cgroup", "mnt", "pid"):
            if os.readlink(f"/proc/self/ns/{ns}") != os.readlink(f"/proc/{pid}/ns/{ns}"):
                raise ValueError("namespace mismatch")
        state, raw = bounded_read(f"/proc/{pid}/cgroup")
        if state != "observed":
            raise ValueError("membership unavailable")
        path = unified_membership(raw)
        # mountinfo can be larger than a normal proc sample; still bound it.
        with open("/proc/self/mountinfo", "rb") as source:
            mount_data = source.read(131073)
        if len(mount_data) > 131072:
            raise ValueError("mount evidence exceeds observation bound")
        expected_mount = group_mount(mount_data.decode("utf-8", "strict"))
        fd = open_group(path, expected_mount)
        st = os.fstat(fd)

        def sample():
            kind = group_fd_read(fd, "cgroup.type").strip()
            if kind != "domain":
                raise ValueError("non-domain group")
            return (group_members(group_fd_read(fd, "cgroup.procs")),
                    group_descendants(group_fd_read(fd, "cgroup.stat")),
                    cpu_max_value(group_fd_read(fd, "cpu.max")))

        first = sample()
        limits_first = sample_group_limits(fd, include_devices=True) if include_limits else None
        limits_second = sample_group_limits(fd) if include_limits else None
        second = sample()
        if first != second or pid not in second[0]:
            raise ValueError("group evidence changed")
        state, raw = bounded_read(f"/proc/{pid}/cgroup")
        if state != "observed" or unified_membership(raw) != path:
            raise ValueError("target membership changed")
        for ns in ("cgroup", "mnt", "pid"):
            if os.readlink(f"/proc/self/ns/{ns}") != os.readlink(f"/proc/{pid}/ns/{ns}"):
                raise ValueError("namespace changed")
        check = open_group(path, expected_mount)
        try:
            current = os.fstat(check)
            if (current.st_dev, current.st_ino) != (st.st_dev, st.st_ino):
                raise ValueError("group identity changed")
        finally:
            os.close(check)
        members, descendants, quota = second
        result.update(state="observed", path=path, mountId=expected_mount,
                      device=str(st.st_dev), inode=str(st.st_ino),
                      memberCount=len(members), descendantCount=descendants,
                      localCpuMax=quota,
                      classification="root" if path=="/" else
                          "shared_or_nested" if len(members)!=1 or descendants else "single_member_snapshot")
        if include_limits:
            result["localLimits"] = stable_group_limits(limits_first, limits_second)
    except (OSError, ValueError, UnicodeError, OverflowError):
        # No partial scope is authoritative. No fallback to guessed paths.
        pass
    finally:
        if fd is not None:
            os.close(fd)
    return result


def drm_fdinfo(pid):
    directory = f"/proc/{pid}/fdinfo"
    try:
        names = os.listdir(directory)
    except OSError as error:
        return status(error)
    # Bounded scan: "not observed" is NOT evidence the process never uses GPU.
    for name in names[:64]:
        if not name.isdecimal():
            continue
        state, body = bounded_read(os.path.join(directory, name))
        if state == "observed" and any(line.startswith("drm-") for line in body.splitlines()):
            return "observed"
        if state == "permission_denied":
            return state
    return "not_observed"

def priority_evidence(pid):
    """Read-only leader-thread evidence, not a write permission grant."""
    evidence = {"scope":"leader_thread", "nice":None, "scheduler":None,
                "rlimit_nice_soft":None, "mutation_permission":"not_verified",
                "restoration_permission":"not_verified"}
    try:
        evidence["nice"] = os.getpriority(os.PRIO_PROCESS, pid)
    except (OSError, AttributeError) as error:
        evidence["read_state"] = status(error) if isinstance(error, OSError) else "unavailable"
        return evidence
    try:
        evidence["scheduler"] = os.sched_getscheduler(pid)
    except (OSError, AttributeError):
        pass
    try:
        soft, _ = resource.prlimit(pid, resource.RLIMIT_NICE)
        evidence["rlimit_nice_soft"] = soft
    except (OSError, AttributeError):
        pass
    return evidence

def observe(pid, birth, comm):
    if not isinstance(pid, int) or isinstance(pid, bool) or pid <= 1 or not isinstance(birth, int) or isinstance(birth, bool) or birth <= 0 or not isinstance(comm, str) or not comm:
        return {"schema":"post-apollo-kill-capability-k8c-v1","state":"invalid_target","resources":{}}
    first, identity = birth_identity(pid)
    if first != "observed" or identity != (comm, birth):
        return {"schema":"post-apollo-kill-capability-k8c-v1","state":"stale_or_unobservable","resources":{}}
    sources = {
        "cpu": {"process_stat":source_observation(f"/proc/{pid}/stat")},
        "memory": {"process_status":source_observation(f"/proc/{pid}/status")},
        "swap": {"process_status":source_observation(f"/proc/{pid}/status")},
        "disk": {"process_io":source_observation(f"/proc/{pid}/io")},
        "threads": {"process_status":source_observation(f"/proc/{pid}/status")},
        "gpu": {"drm_fdinfo":drm_fdinfo(pid)},
        "network": {"network_namespace":source_observation(f"/proc/{pid}/net/dev")},
    }
    priority = priority_evidence(pid)
    sources["cpu"]["priority_read"] = priority.pop("read_state", "observed" if priority["nice"] is not None else "unavailable")
    try:
        os.sched_getaffinity(pid)
        sources["cpu"]["affinity_read"] = "observed"
    except (OSError, AttributeError) as error:
        sources["cpu"]["affinity_read"] = status(error) if isinstance(error, OSError) else "unavailable"
    try:
        resource.prlimit(pid, resource.RLIMIT_AS)
        sources["memory"]["rlimit_as_read"] = "observed"
    except (OSError, AttributeError) as error:
        sources["memory"]["rlimit_as_read"] = status(error) if isinstance(error, OSError) else "unavailable"
    cstate, directory = cgroup_directory(pid)
    for group, names in CGROUP_FILES.items():
        sources[group]["cgroup_v2"] = cstate
        for name in names:
            sources[group][name] = source_observation(os.path.join(directory,name)) if directory else "unavailable"
    group_scope = observe_cpu_group(pid, include_limits=True) if directory else {"state":"unavailable", "scope":"cgroup",
        "writePermission":"not_verified", "ownership":"not_established", "mutationAdmitted":False}
    sources["gpu"]["per_process_gpu_control"] = "not_verified"
    sources["network"]["per_process_bandwidth_control"] = "not_verified"
    # A namespace-wide /proc/PID/net/dev counter is not per-process traffic.
    sources["network"]["per_process_attribution"] = "not_verified"
    last, identity_after = birth_identity(pid)
    if last != "observed" or identity_after != (comm, birth):
        return {"schema":"post-apollo-kill-capability-k8c-v1","state":"stale_during_observation","resources":{}}
    return {
        "schema":"post-apollo-kill-capability-k8c-v1",
        "state":"observed",
        "target":{"pid":pid,"startTicks":birth,"comm":comm},
        "resources":{
            category:{
                "observation":sources[category],
                "actuation":"not_verified",
                "permission_to_change":"not_verified",
                **({"priority_evidence":priority, "group_scope":group_scope} if category=="cpu" else {})
            } for category in CATEGORIES
        },
        "limits":{
            "no_syscall_mutations":True,
            "identity_is_not_atomic":True,
            "host_observation_is_not_authorization":True,
            "no_background_polling":True
        }
    }

def main():
    parser=argparse.ArgumentParser(description="On-demand read-only resource capability evidence")
    parser.add_argument("--pid",type=int,required=True)
    parser.add_argument("--start-ticks",type=int,required=True)
    parser.add_argument("--comm",required=True)
    args=parser.parse_args()
    result=observe(args.pid,args.start_ticks,args.comm)
    print(json.dumps(result,sort_keys=True,separators=(",",":")))
    return 0 if result["state"]=="observed" else 2

if __name__ == "__main__":
    sys.exit(main())
