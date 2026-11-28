"""K10a2: lifetime-bound CPU quota for a freshly created, delegated leaf.

No CLI, existing-group adoption, process migration, service startup or UI
admission. The future trusted launch owner supplies an already delegated
parent descriptor and starts its own workload in the newly created leaf.
The hosted witness does that setup for a disposable child only. This object
does not grant delegation. Durable evidence survives restart, but cannot
recreate the creator's live descriptor authority.
"""
import os
import uuid
from threading import Lock
from group_quota_journal import journal_for_owner
from owned_group_limits import OwnedGroupLimits, serialized

from resource_capability_probe import (
    birth_identity, cpu_max_value, group_fd_read, group_members,
    group_mount, mount_id, observe_cpu_group,
)


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def quota_request(quota, period):
    require(type(period) is int and 1000 <= period <= 1000000, "invalid period")
    require(quota == "max" or (type(quota) is int and 1000 <= quota <= period * 256),
            "unsupported requested quota")
    return {"quota": quota, "periodUs": period}


def write_cpu_max(fd, value):
    data = f'{value["quota"]} {value["periodUs"]}'.encode("ascii")
    handle = os.open("cpu.max", os.O_WRONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=fd)
    try:
        require(os.write(handle, data) == len(data), "partial controller write")
    finally:
        os.close(handle)


class OwnedCpuQuotaLeaf:
    """Only owns a leaf this instance created. Never opens one by a request path."""

    def __init__(self, parent_fd):
        uid = os.geteuid()
        require(uid != 0 and uid == os.getuid(), "unprivileged owner required")
        with open("/proc/self/mountinfo", "rb") as f:
            data = f.read(131073)
        require(len(data) <= 131072, "mount evidence too large")
        self.mount = group_mount(data.decode("utf-8", "strict"))
        require(mount_id(parent_fd) == self.mount, "parent is not canonical cgroup2 mount")
        require(os.fstat(parent_fd).st_uid == uid, "parent not delegated to owner")
        require(group_fd_read(parent_fd, "cgroup.type").strip() == "domain"
                and not group_members(group_fd_read(parent_fd, "cgroup.procs"))
                and "cpu" in group_fd_read(parent_fd, "cgroup.subtree_control").split(),
                "parent must be delegated, empty and CPU-enabled")
        self.parent = os.dup(parent_fd)
        self.fd = None
        self.name = "post-apollo-quota-" + uuid.uuid4().hex
        created = False
        try:
            os.mkdir(self.name, dir_fd=self.parent)
            created = True
            self.fd = os.open(self.name, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW,
                              dir_fd=self.parent)
            require(mount_id(self.fd) == self.mount, "leaf mount changed")
            st = os.fstat(self.fd)
            self.identity = (str(st.st_dev), str(st.st_ino))
            require(st.st_uid == uid, "leaf ownership changed")
            require(not group_members(group_fd_read(self.fd, "cgroup.procs")),
                    "new leaf not empty")
            self.group = dict(name=self.name, mountId=self.mount, device=self.identity[0], inode=self.identity[1])
            self.journal = journal_for_owner()
            self.operation_lock = Lock()
            self.limits = OwnedGroupLimits(self)
            self.target = None
            self.original = None
            self.current = None
            self.phase = "unbound"
        except BaseException:
            if self.fd is not None:
                os.close(self.fd)
            try:
                if created:
                    os.rmdir(self.name, dir_fd=self.parent)
            finally:
                os.close(self.parent)
            raise

    def snapshot(self, target):
        require(self.fd is not None, "lease closed")
        pid, birth, comm = target
        state, observed = birth_identity(pid)
        require(state == "observed" and observed == (comm, birth), "target identity changed")
        group = observe_cpu_group(pid)
        require(group["state"] == "observed" and group["classification"] == "single_member_snapshot"
                and group["memberCount"] == 1 and group["descendantCount"] == 0
                and group["mountId"] == self.mount
                and (group["device"], group["inode"]) == self.identity,
                "target no longer exclusively observed in owned leaf")
        require(group_members(group_fd_read(self.fd, "cgroup.procs")) == [pid],
                "group membership changed")
        # The caller owns the launch and is responsible for controlling membership;
        # an observed single member alone is not an ownership credential.
        require(cpu_max_value(group_fd_read(self.fd, "cpu.max")) == group["localCpuMax"],
                "quota evidence changed")
        state, observed = birth_identity(pid)
        require(state == "observed" and observed == (comm, birth), "target identity changed")
        return group["localCpuMax"]

    @serialized(lambda self:self)
    def bind(self, pid, birth, comm):
        require(self.phase == "unbound", "already bound")
        target = (pid, birth, comm)
        current = self.snapshot(target)
        self.journal.bind(self.group, target, current)
        self.target = target
        self.original = dict(current)
        self.current = dict(current)
        self.phase = "observed"
        return dict(current)

    @serialized(lambda self:self)
    def change(self, operation, expected, quota=None):
        require(self.phase in ("observed", "managed"), "unresolved or absent custody")
        require(operation in ("apply", "restore"), "invalid operation")
        require(expected == self.current, "stale review")
        if operation == "restore":
            require(self.phase == "managed" and quota is None, "no managed original")
            requested = dict(self.original)
        else:
            requested = quota_request(quota, self.original["periodUs"])
        require(requested != self.current, "no change")
        try:
            require(self.snapshot(self.target) == self.current, "quota ownership drift")
        except (OSError, ValueError):
            self.phase = "unknown"
            raise
        # Once intent recording begins, any failure is conservatively uncertain.
        self.phase = "pending_unknown"
        token = self.journal.mark(self.group, self.target, self.original, self.current, requested)
        require(self.snapshot(self.target) == self.current, "quota drift after durable mark")
        write_cpu_max(self.fd, requested)
        after = self.snapshot(self.target)
        require(after == requested, "controller readback mismatch")
        self.journal.finish(self.group, token, after)
        self.current = dict(after)
        self.phase = "observed" if after == self.original else "managed"
        return dict(after)

    @serialized(lambda self:self)
    def close_empty(self):
        """Explicit cleanup only. No killing, moving, restoring or recursive delete."""
        require(self.fd is not None, "lease closed")
        require(not group_members(group_fd_read(self.fd, "cgroup.procs")), "leaf still populated")
        # Only remove the exact directory this lease created.
        st = os.stat(self.name, dir_fd=self.parent, follow_symlinks=False)
        require((str(st.st_dev), str(st.st_ino)) == self.identity, "leaf identity changed")
        os.rmdir(self.name, dir_fd=self.parent)
        os.close(self.fd)
        os.close(self.parent)
        self.fd = None
        self.phase = "closed"
        if self.target is not None:
            self.journal.close(self.group)
            self.limits._close_records()
