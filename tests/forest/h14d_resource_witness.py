"""H14-D Heart portion of the manual-only NO-MODEL witness, test tooling.

Runtime supplies independently pinned original host/cgroup identity and owns
launch/terminal; Security owns isolation. Reader/evaluators remain passive.
Explicit prepare_retained_trial provisions only a fresh delegated trial scope;
no launch, process migration, network, device probe or authority. No CLI.
Local profile is development-only until separately authorized exact integration.
"""
from contextlib import ExitStack, contextmanager
from dataclasses import dataclass
from fractions import Fraction
import os
import re
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/forest"))
import cgroup_observation_i5 as I5
import heart_memory_headroom_h3 as H3
import heart_cpu_constraints_h4 as H4
from performance_snapshot_p0 import _host_memory_available_mib

GIB = 1024 ** 3
CAP = 6 * GIB
MIN_HOST_MIB = 10 * 1024
HOST_MARGIN_MIB = 4 * 1024
TASK_CAP = 128
QUOTA = (200000, 100000)
MAX_NS = 60_000_000_000
MAX_SAMPLE_NS = 1_000_000_000
MAX_SAMPLES = 121
MAX_GAP_NS = 1_000_000_000
HOSTED_PROFILE = "HOSTED_FIXED_PUBLIC"
LOCAL_PROFILE = "LOCAL_CHERRY_CPU_QUALIFICATION"
DEVELOPMENT_PROFILE = "LOCAL_CHERRY_CPU_DEVELOPMENT"
LOCAL_PROFILES = (LOCAL_PROFILE, DEVELOPMENT_PROFILE)
# Hundredths of a percent, bounded residual history from operator evidence.
LOCAL_PSI_LIMITS = (0, 4, 10)
LOCAL_PARENT = re.compile(r"forest-local-first-light-[0-9a-f]{32}\.service\Z", re.ASCII)


def _profile(profile):
    require(type(profile) is str and profile in (HOSTED_PROFILE, *LOCAL_PROFILES),
            "RESOURCE_PROFILE_INVALID")
    return profile


EVENT_KEYS = (b"low", b"high", b"max", b"oom", b"oom_kill", b"oom_group_kill")


class Hold(ValueError):
    """Fixed reason; optional bounded resource evidence on refusal."""


@dataclass(frozen=True, slots=True)
class PressureChange:
    """Fixed categorical evidence, not workload attribution or raw counters."""
    comparison: str
    some: str
    full: str


def require(condition, reason):
    if not condition:
        raise Hold(reason)


@dataclass(frozen=True, slots=True)
class AncestorChange:
    """Fixed scope/field category, never raw identities or counters."""
    scope: str
    field: str


@dataclass(frozen=True, slots=True)
class Level:
    identity: tuple
    current: int
    hard: int | str
    high: int | str
    quota: tuple
    cpus: tuple
    tasks: int
    pids_max: int | str
    events: tuple


@dataclass(frozen=True, slots=True)
class Sample:
    start_ns: int
    end_ns: int
    levels: tuple
    host_available_mib: int
    host_pressure: tuple
    peak: int | None
    swap: int | None
    swap_max: int | str | None
    cpu_usec: int | None
    populated: int | None


def _read(fd, name, cap=4096):
    # Only callers below supply fixed counter filenames.
    counter = os.open(name, os.O_RDONLY | os.O_NOFOLLOW | os.O_CLOEXEC, dir_fd=fd)
    try:
        return I5._read_fd(counter, cap)
    finally:
        os.close(counter)


def _scalar(fd, name, limit=False):
    return I5._scalar(_read(fd, name, 64), limit=limit)


def _level(fd):
    events = H3._events(_read(fd, "memory.events"))
    require(all(k in events for k in EVENT_KEYS), "EVENT_COUNTER_MISSING")
    return Level(
        I5._identity(fd), _scalar(fd, "memory.current"),
        _scalar(fd, "memory.max", True), _scalar(fd, "memory.high", True),
        H4._quota(_read(fd, "cpu.max", 64)),
        H4._cpuset(_read(fd, "cpuset.cpus.effective", 32768)),
        _scalar(fd, "pids.current"), _scalar(fd, "pids.max", True),
        tuple(events[k] for k in EVENT_KEYS),
    )


def _host_pressure():
    fd = os.open("/proc/pressure/memory", os.O_RDONLY | os.O_CLOEXEC | os.O_NOFOLLOW)
    try:
        values = H3._pressure(I5._read_fd(fd, 4096))
        return values[b"some"], values[b"full"]
    finally:
        os.close(fd)


class Reader:
    """Pin a non-root hierarchy across observations; caller owns lifetime.

    expected is the complete independently resolved ordered tuple of
    (st_dev, st_ino) for the selected group and its non-root ancestors.
    No identity is inferred from a path alone. Scope removal before the
    final sample is HOLD; no attempt to re-open replacement as original.
    """
    def __init__(self, path, expected, *, leaf, profile=HOSTED_PROFILE):
        require(type(leaf) is bool, "INVALID_SCOPE")
        self.parts = I5._parts(path)
        self.profile = _profile(profile)
        if self.profile in LOCAL_PROFILES:
            require(len(self.parts) >= 2 and self.parts[0] == "system.slice"
                    and LOCAL_PARENT.fullmatch(self.parts[1]) is not None,
                    "DEDICATED_PARENT_REQUIRED")
        self._last_pressure = None
        require(type(expected) is tuple and len(expected) == len(self.parts)
                and all(type(x) is tuple and len(x) == 2
                        and all(type(v) is int and v > 0 for v in x)
                        for x in expected), "INVALID_SCOPE")
        self.expected = expected
        self.leaf = leaf
        self.stack = ExitStack()
        self.fds = ()
        self.used = False
        self.failed = False
        self._observer_samples = 0
        self._observer_cpu_ns = 0
        self._observer_max_cpu_ns = 0
        self._observer_cost_unknown = False

    def observer_cost_reference(self):
        """Calling-thread CPU spent in sample bodies, not total monitor cost."""
        known = self._observer_samples > 0 and not self._observer_cost_unknown
        return {
            "scope": "READER_SAMPLE_CALLING_THREAD_CPU",
            "sample_attempts": self._observer_samples,
            "thread_cpu_ns_sum": self._observer_cpu_ns if known else None,
            "thread_cpu_ns_max": self._observer_max_cpu_ns if known else None,
            "original_audit_failed": self.failed,
            "total_monitor_overhead_established": False,
            "model_cpu_requirement_established": False,
            "permission_granted": False,
        }

    def _observer_clock(self):
        try:
            value = time.thread_time_ns()
            return value if _number(value) else None
        except (OSError, RuntimeError, AttributeError):
            return None

    def __enter__(self):
        require(not self.used, "SCOPE_ALREADY_USED")
        self.used = True
        try:
            self.mount = I5._mount()
            self.fds = tuple(self._open(i) for i in range(1, len(self.parts) + 1))
            self._check()
            return self
        except BaseException:
            self.stack.close()
            self.fds = ()
            raise

    def _open(self, i):
        fd = I5._open_group(self.parts[:i])
        self.stack.callback(os.close, fd)
        return fd

    def _check(self):
        require(self.fds and I5._mount() == self.mount
                and tuple(I5._identity(fd) for fd in self.fds) == self.expected,
                "SCOPE_CHANGED")
        for i, identity in enumerate(self.expected, 1):
            fd = I5._open_group(self.parts[:i])
            try:
                require(I5._identity(fd) == identity, "SCOPE_CHANGED")
            finally:
                os.close(fd)

    def sample(self):
        # Any interrupted/failed observation invalidates this original
        # Reader lifetime. A later apparently healthy sample cannot erase
        # the missing interval or justify a retry of the original witness.
        require(not self.failed, "OBSERVATION_LOST")
        require(bool(self.fds), "SCOPE_NOT_ACTIVE")
        start_cpu = self._observer_clock()
        try:
            return self._sample()
        except BaseException:
            self.failed = True
            raise
        finally:
            end_cpu = self._observer_clock()
            self._observer_samples += 1
            if (start_cpu is None or end_cpu is None or end_cpu < start_cpu
                    or not _number(self._observer_cpu_ns + end_cpu - start_cpu)):
                self._observer_cost_unknown = True
            elif not self._observer_cost_unknown:
                delta = end_cpu - start_cpu
                self._observer_cpu_ns += delta
                self._observer_max_cpu_ns = max(self._observer_max_cpu_ns, delta)

    def retirement_empty(self):
        """Read original occupancy only; never repair a failed resource audit.

        Runtime calls after original direct-child reap and retains custody
        until independent containment/terminal evidence is established.
        Both reads must see no descendants/tasks on the same pinned scope.
        A false result means empty not established, not a terminal receipt.
        Exceptions leave retirement unknown. No permission or audit sample.
        """
        require(self.leaf and bool(self.fds), "RETIREMENT_SCOPE_NOT_ACTIVE")
        self._check()
        fd = self.fds[-1]

        def occupancy():
            populated, = I5._table(_read(fd, "cgroup.events"), (b"populated",))
            tasks = _scalar(fd, "pids.current")
            require(type(populated) is int and populated in (0, 1)
                    and _number(tasks), "RETIREMENT_COUNTER_UNKNOWN")
            return populated, tasks

        first = occupancy()
        second = occupancy()
        self._check()
        return first == second == (0, 0)

    def _sample(self):
        self._check()
        start = time.monotonic_ns()
        host_a = _host_memory_available_mib()
        psi_a = _host_pressure()
        levels = tuple(_level(fd) for fd in self.fds)
        peak = swap = swap_max = cpu = populated = None
        if self.leaf:
            fd = self.fds[-1]
            peak = _scalar(fd, "memory.peak")
            swap = _scalar(fd, "memory.swap.current")
            swap_max = _scalar(fd, "memory.swap.max", True)
            cpu, = I5._table(_read(fd, "cpu.stat"), (b"usage_usec",))
            populated, = I5._table(_read(fd, "cgroup.events"), (b"populated",))
        host_b = _host_memory_available_mib()
        psi_b = _host_pressure()
        self._check()
        end = time.monotonic_ns()
        require(type(host_a) is int and type(host_b) is int, "HOST_MEMORY_UNKNOWN")
        _require_pressure_match(psi_a, psi_b, self.profile, comparison="WITHIN_READ")
        if self.profile in LOCAL_PROFILES:
            if self._last_pressure is not None:
                _require_pressure_match(self._last_pressure, psi_a, self.profile,
                                        comparison="BETWEEN_READS")
            self._last_pressure = psi_b
        return Sample(start, end, levels, min(host_a, host_b), psi_b,
                      peak, swap, swap_max, cpu, populated)

    def __exit__(self, *args):
        self.stack.close()
        self.fds = ()


# First Light: the existing retained-outer Reader now has an explicit
# preventive setup path. Runtime owns the dedicated delegated parent,
# process placement, deadline, kill/reap and disposal. No existing group
# adoption, root/subtree modification outside our fresh child, or retry.
_TRIAL_PARENT = re.compile(r"forest-first-light-[0-9a-f]{32}\.service\Z", re.ASCII)
_TRIAL_CONTROLLERS = {b"cpu", b"cpuset", b"memory", b"pids"}


@dataclass(frozen=True, slots=True)
class PreparedTrial:
    outer: Reader
    inner: Reader
    kill_fd: int


def _write_control(fd, name, value):
    # Fixed callsites only, no path, shell, or caller-defined control.
    handle = os.open(name, os.O_WRONLY | os.O_NOFOLLOW | os.O_CLOEXEC,
                     dir_fd=fd)
    try:
        require(os.write(handle, value) == len(value), "CONTROL_WRITE_SHORT")
    finally:
        os.close(handle)


def _empty_domain(fd):
    require(_read(fd, "cgroup.type", 64).strip() == b"domain"
            and _read(fd, "cgroup.procs") == b""
            and I5._table(_read(fd, "cgroup.events"), (b"populated",)) == (0,)
            and _scalar(fd, "pids.current") == 0, "FRESH_SCOPE_NOT_EMPTY")


def _check_empty_limits(fd, selected):
    _empty_domain(fd)
    level = _level(fd)
    cpus = ((selected[0], selected[1]),) if selected[1] == selected[0] + 1 else (
        (selected[0], selected[0]), (selected[1], selected[1]))
    require(level.hard == CAP and level.quota == QUOTA and level.cpus == cpus
            and level.pids_max == TASK_CAP and level.tasks == 0
            and (level.high == "unlimited" or level.high >= CAP)
            and level.events == (0,) * len(EVENT_KEYS)
            and _scalar(fd, "memory.swap.max", True) == 0
            and _scalar(fd, "memory.swap.current") == 0
            and _scalar(fd, "memory.oom.group") == 1
            and bool(_read(fd, "cpuset.mems.effective").strip()),
            "PREVENTIVE_LIMIT_READBACK")


def _configure_empty(fd, selected):
    _empty_domain(fd)
    for name, value in (
        ("memory.max", str(CAP).encode("ascii")),
        ("memory.swap.max", b"0"),
        ("cpu.max", b"200000 100000"),
        ("cpuset.cpus", ("%d,%d" % selected).encode("ascii")),
        ("pids.max", str(TASK_CAP).encode("ascii")),
        ("memory.oom.group", b"1"),
    ):
        _write_control(fd, name, value)
    _check_empty_limits(fd, selected)


def _fresh_child(parent_fd, name, stack):
    # mkdir must succeed. An existing child is never opened or adopted.
    os.mkdir(name, mode=0o755, dir_fd=parent_fd)
    fd = os.open(name, I5._DIR_FLAGS, dir_fd=parent_fd)
    stack.callback(os.close, fd)
    require(I5._identity(fd)[0] == I5._identity(parent_fd)[0],
            "FRESH_SCOPE_DEVICE_CHANGED")
    return fd


@contextmanager
def prepare_retained_trial(parent, *, selected, profile=HOSTED_PROFILE):
    """Provision exact preventive limits, before any payload is placed.

    Explicit profile-bound integration seam. Runtime must have already
    created an exclusive delegated system service, placed its trusted
    supervisor in a sibling management group, and enabled all four
    controllers on the parent. Its independent custody is a precondition,
    not established by a unit-name match. No payload may access controller
    writes. Runtime owns cleanup even on setup failure (no automatic retry).
    Neither context exit nor an open kill FD is evidence of termination.
    """
    _profile(profile)
    pattern = _TRIAL_PARENT if profile == HOSTED_PROFILE else LOCAL_PARENT
    require(type(parent) is Reader and not parent.leaf and len(parent.parts) == 2
            and parent.parts[0] == "system.slice"
            and pattern.fullmatch(parent.parts[1]) is not None,
            "DEDICATED_PARENT_REQUIRED")
    require(parent.profile == profile, "RESOURCE_PROFILE_INVALID")
    parent._check()
    preflight(parent.sample(), selected=selected, now_ns=time.monotonic_ns(), profile=profile)
    parent_fd = parent.fds[-1]
    require(_read(parent_fd, "cgroup.type", 64).strip() == b"domain"
            and _read(parent_fd, "cgroup.procs") == b""
            and _TRIAL_CONTROLLERS <= set(_read(parent_fd, "cgroup.subtree_control").split()),
            "DELEGATED_CONTROLLERS_REQUIRED")
    # Partial preparation is spent. Runtime retains the dedicated parent
    # and can inspect/remove it only after confirming no payload started.
    with ExitStack() as stack:
        outer_fd = _fresh_child(parent_fd, "trial", stack)
        parent._check()
        _configure_empty(outer_fd, selected)
        _write_control(outer_fd, "cgroup.subtree_control", b"+cpu +cpuset +memory +pids")
        require(_TRIAL_CONTROLLERS <= set(_read(outer_fd, "cgroup.subtree_control").split()),
                "INNER_CONTROLLERS_REQUIRED")
        inner_fd = _fresh_child(outer_fd, "payload", stack)
        _configure_empty(inner_fd, selected)
        outer_path = "/" + "/".join((*parent.parts, "trial"))
        outer_expected = (*parent.expected, I5._identity(outer_fd))
        inner_expected = (*outer_expected, I5._identity(inner_fd))
        outer = stack.enter_context(Reader(outer_path, outer_expected, leaf=True, profile=profile))
        inner = stack.enter_context(Reader(outer_path + "/payload", inner_expected, leaf=True, profile=profile))
        # Pin the original whole-subtree cancellation endpoint before
        # Runtime may place a payload; Runtime owns the actual kill write.
        kill_fd = os.open("cgroup.kill", os.O_WRONLY | os.O_NOFOLLOW | os.O_CLOEXEC,
                          dir_fd=outer_fd)
        stack.callback(os.close, kill_fd)
        parent._check()
        outer._check()
        inner._check()
        _check_empty_limits(outer_fd, selected)
        _check_empty_limits(inner_fd, selected)
        # Fresh samples are still required immediately before actual launch.
        p, baseline = parent.sample(), outer.sample()
        preflight_outer(p, baseline, selected=selected, now_ns=time.monotonic_ns(),
                        expected_leaf=outer_expected[-1], profile=profile)
        yield PreparedTrial(outer, inner, kill_fd)


def _number(v):
    return type(v) is int and 0 <= v <= I5.MAX_NUMBER


def _limit(v):
    return v == "unlimited" if type(v) is str else _number(v)


def _cpus(intervals):
    require(type(intervals) is tuple and 1 <= len(intervals) <= H4.MAX_CPUS,
            "CPUSET_INVALID")
    last = -2
    count = 0
    for pair in intervals:
        require(type(pair) is tuple and len(pair) == 2
                and all(_number(v) for v in pair), "CPUSET_INVALID")
        a, b = pair
        require(last + 1 < a <= b <= H4.MAX_CPU_INDEX, "CPUSET_INVALID")
        count += b - a + 1
        require(count <= H4.MAX_CPUS, "CPUSET_INVALID")
        last = b
    return count


def _covers(level, selected):
    return all(any(a <= c <= b for a, b in level.cpus) for c in selected)


def _validate_pressure(pressure, profile):
    _profile(profile)
    require(type(pressure) is tuple and len(pressure) == 2
            and all(type(p) is tuple and len(p) == 4 and all(_number(v) for v in p)
                    and all(v <= 10000 for v in p[:3]) for p in pressure),
            "PRESSURE_UNKNOWN")
    # Development observes host pressure; all other preventive limits stay
    # enforced. This is not full Heart qualification.
    if profile == DEVELOPMENT_PROFILE:
        return
    limits = LOCAL_PSI_LIMITS if profile == LOCAL_PROFILE else (0, 0, 0)
    require(all(all(v <= limit for v, limit in zip(p[:3], limits))
                for p in pressure), "HOST_PRESSURE")


def _pressure_matches(first, second, profile):
    _profile(profile)
    if profile == HOSTED_PROFILE:
        return first == second
    # Strict local endpoints must fit; development validates shape and continuity.
    _validate_pressure(first, profile)
    _validate_pressure(second, profile)
    if profile == DEVELOPMENT_PROFILE:
        # Counter rollback still invalidates the original observation.
        return all(a[3] <= b[3] for a, b in zip(first, second))
    return tuple(p[3] for p in first) == tuple(p[3] for p in second)


def _pressure_delta_category(first, second):
    delta = second - first
    if delta < 0:
        return "ROLLBACK"
    if delta == 0:
        return "UNCHANGED"
    if delta < 1000:
        return "INCREASE_LT_1MS"
    if delta < 100000:
        return "INCREASE_1_TO_LT_100MS"
    return "INCREASE_GE_100MS"


def _require_pressure_match(first, second, profile, *, comparison):
    # Preserve the existing exact predicate, original fixed reason and
    # fail-closed Reader lifetime. Only valid local endpoint pairs that
    # fail total continuity receive categorical evidence.
    require(comparison in ("WITHIN_READ", "BETWEEN_READS", "PARENT_TO_SAMPLE"),
            "PRESSURE_UNKNOWN")
    if _pressure_matches(first, second, profile):
        return
    reason = ("HOST_PRESSURE_CHANGED_DURING_READ" if comparison == "WITHIN_READ"
              else "HOST_PRESSURE_CHANGED")
    error = Hold(reason)
    if profile in LOCAL_PROFILES:
        error.pressure_change = PressureChange(
            comparison, _pressure_delta_category(first[0][3], second[0][3]),
            _pressure_delta_category(first[1][3], second[1][3]))
    raise error


def _validate(sample, *, leaf, profile=HOSTED_PROFILE):
    require(type(sample) is Sample and _number(sample.start_ns)
            and _number(sample.end_ns)
            and 0 < sample.end_ns - sample.start_ns <= MAX_SAMPLE_NS,
            "SAMPLE_WINDOW")
    require(type(sample.levels) is tuple and 1 <= len(sample.levels) <= 16
            and _number(sample.host_available_mib), "SAMPLE_INVALID")
    _validate_pressure(sample.host_pressure, profile)
    for level in sample.levels:
        require(type(level) is Level and type(level.identity) is tuple
                and len(level.identity) == 2
                and all(_number(v) and v > 0 for v in level.identity)
                and _number(level.current) and _number(level.tasks)
                and all(_limit(v) for v in (level.hard, level.high, level.pids_max))
                and type(level.events) is tuple and len(level.events) == len(EVENT_KEYS)
                and all(_number(v) for v in level.events), "LEVEL_INVALID")
        require(type(level.quota) is tuple and len(level.quota) == 2
                and _number(level.quota[1]) and 1 <= level.quota[1] <= 1_000_000
                and (level.quota[0] is None or
                     (_number(level.quota[0]) and level.quota[0] > 0)),
                "QUOTA_INVALID")
        _cpus(level.cpus)
    require(len({l.identity for l in sample.levels}) == len(sample.levels),
            "DUPLICATE_LEVEL")
    extras = (sample.peak, sample.swap, sample.swap_max, sample.cpu_usec, sample.populated)
    if leaf:
        require(all(_number(v) for v in extras) and sample.populated in (0, 1),
                "LEAF_COUNTER_MISSING")
    else:
        require(extras == (None,) * 5, "PARENT_SCOPE_INVALID")


def _limits(level, selected, memory_needed, tasks_needed):
    require(_covers(level, selected), "ANCESTOR_CPUSET")
    q, period = level.quota
    require(q is None or Fraction(q, period) >= 2, "ANCESTOR_CPU_QUOTA")
    require(all(v == "unlimited" or v - level.current >= memory_needed
                for v in (level.hard, level.high)), "ANCESTOR_MEMORY_HEADROOM")
    require(level.pids_max == "unlimited"
            or level.pids_max - level.tasks >= tasks_needed, "ANCESTOR_TASK_HEADROOM")


def preflight(sample, *, selected, now_ns, profile=HOSTED_PROFILE):
    """Check observed parent resource evidence only; never launch authority."""
    _profile(profile)
    _validate(sample, leaf=False, profile=profile)
    require(type(selected) is tuple and len(selected) == 2
            and all(_number(v) for v in selected) and selected[0] < selected[1],
            "CPU_SELECTION")
    require(_number(now_ns) and 0 <= now_ns - sample.end_ns <= MAX_SAMPLE_NS,
            "PREFLIGHT_STALE")
    require(sample.host_available_mib >= MIN_HOST_MIB, "HOST_HEADROOM")
    require(_cpus(sample.levels[-1].cpus) >= 4, "HOST_CPUSET")
    for level in sample.levels:
        _limits(level, selected, CAP + 4 * GIB, TASK_CAP)
    return "RESOURCE_PREFLIGHT_REFERENCE"


def _expected_identity(parent, expected_leaf):
    require(type(expected_leaf) is tuple and len(expected_leaf) == 2
            and all(_number(v) and v > 0 for v in expected_leaf)
            and expected_leaf not in tuple(l.identity for l in parent.levels),
            "LEAF_IDENTITY_INVALID")


def _ancestor_refusal(scope, field):
    error = Hold("ANCESTOR_CHANGED")
    error.ancestor_change = AncestorChange(scope, field)
    raise error


def _ancestor_scope(index, count, profile):
    # Local retained Readers are bound to /system.slice/<original>.service.
    # Only that exact two-level parent shape can use the development exception.
    if profile in LOCAL_PROFILES and count == 2:
        return "SHARED_SLICE" if index == 0 else "DEDICATED_UNIT"
    return "OTHER"


def _compare_ancestors(parent_levels, current_levels, profile):
    require(len(parent_levels) == len(current_levels), "ANCESTRY_MISMATCH")
    for index, (original, current) in enumerate(zip(parent_levels, current_levels)):
        scope = _ancestor_scope(index, len(parent_levels), profile)
        for attr, label in (("identity", "IDENTITY"), ("hard", "MEMORY_MAX"),
                            ("high", "MEMORY_HIGH"), ("quota", "CPU_QUOTA"),
                            ("cpus", "CPUSET"), ("pids_max", "PIDS_MAX")):
            if getattr(original, attr) != getattr(current, attr):
                _ancestor_refusal(scope, label)
        for event, before, after in zip(EVENT_KEYS, original.events, current.events):
            if before == after:
                continue
            if after < before:
                _ancestor_refusal(scope, "EVENT_ROLLBACK")
            # Hierarchical low/high counters of the shared slice may include
            # other services. No relaxation of max/OOM or any original event.
            if (profile == DEVELOPMENT_PROFILE and scope == "SHARED_SLICE"
                    and event in (b"low", b"high")):
                continue
            _ancestor_refusal(scope, "EVENT_" + event.decode("ascii").upper())


def _scope_sample(parent, sample, selected, expected_leaf, *, profile=HOSTED_PROFILE, baseline_phase=False):
    _validate(sample, leaf=True, profile=profile)
    require(len(sample.levels) == len(parent.levels) + 1, "ANCESTRY_MISMATCH")
    _compare_ancestors(parent.levels, sample.levels[:-1], profile)
    child = sample.levels[-1]
    require(child.identity == expected_leaf, "LEAF_CHANGED")
    expected_cpus = tuple((c, c) for c in selected)
    if selected[1] == selected[0] + 1:
        expected_cpus = ((selected[0], selected[1]),)
    require(child.hard == CAP and child.quota == QUOTA
            and child.cpus == expected_cpus and child.pids_max == TASK_CAP
            and sample.swap_max == 0, "LEAF_LIMIT_MISMATCH")
    require(child.high == "unlimited" or child.high >= CAP,
            "LEAF_HIGH_THRESHOLD")
    require(child.current <= CAP and child.current <= sample.peak <= CAP
            and sample.swap == 0 and child.tasks <= TASK_CAP
            and child.events == (0,) * len(EVENT_KEYS), "LEAF_RESOURCE_EVENT")
    _require_pressure_match(parent.host_pressure, sample.host_pressure, profile,
                            comparison="PARENT_TO_SAMPLE")
    # MemAvailable includes estimated reclaimable pages, which can already
    # be charged to the child. Do not subtract those charges from the host
    # floor. Ancestor charge-domain headroom is a separate calculation.
    _profile(profile)
    # Local pre-launch retains full cap plus reserve. During execution
    # require an absolute reserve; never add charged/reclaimable pages.
    floor = MIN_HOST_MIB if profile == HOSTED_PROFILE or baseline_phase else HOST_MARGIN_MIB
    require(sample.host_available_mib >= floor, "HOST_MARGIN")
    remaining = CAP - child.current
    for level in sample.levels[:-1]:
        _limits(level, selected, remaining + 4 * GIB, TASK_CAP - child.tasks)
    return child


def preflight_outer(parent, baseline, *, selected, now_ns, expected_leaf, profile=HOSTED_PROFILE):
    """Check original empty retained group before launch, not permission.

    Runtime must establish fresh exclusive creation and independently
    pin mount/ancestry/identity. Nonzero observed peak/current is allowed;
    neither this function nor Reader resets any kernel counter.
    """
    preflight(parent, selected=selected, now_ns=now_ns, profile=profile)
    _expected_identity(parent, expected_leaf)
    outer = _scope_sample(parent, baseline, selected, expected_leaf, profile=profile, baseline_phase=True)
    require(0 <= now_ns - baseline.end_ns <= MAX_SAMPLE_NS, "BASELINE_STALE")
    require(baseline.populated == 0 and outer.tasks == 0, "BASELINE_NOT_EMPTY")
    return "OUTER_RESOURCE_PREFLIGHT_REFERENCE"


def _continuity(previous, sample):
    if previous is not None:
        require(sample.peak >= previous.peak and sample.cpu_usec >= previous.cpu_usec
                and sample.levels[-1].high == previous.levels[-1].high,
                "COUNTER_REGRESSION")


def validate_prefix(parent, first, *, selected, launch_ns, expected_leaf,
                    scope="DIRECT", baseline=None, profile=HOSTED_PROFILE):
    """Shared preventive *reference* check; no permission to progress.

    Runtime must independently pin original identity, bind the exact same
    immutable samples and verify inner limits/isolation before progression.
    This function observes no OS state and cannot establish that provenance.
    """
    require(type(scope) is str and scope in ("DIRECT", "RETAINED_OUTER"),
            "ACCOUNTING_SCOPE_INVALID")
    _profile(profile)
    require(profile not in LOCAL_PROFILES or scope == "RETAINED_OUTER", "LOCAL_RETAINED_SCOPE_REQUIRED")
    if scope == "DIRECT":
        require(baseline is None, "UNEXPECTED_OUTER_BASELINE")
        preflight(parent, selected=selected, now_ns=launch_ns, profile=profile)
        _expected_identity(parent, expected_leaf)
    else:
        preflight_outer(parent, baseline, selected=selected, now_ns=launch_ns,
                        expected_leaf=expected_leaf, profile=profile)
    child = _scope_sample(parent, first, selected, expected_leaf, profile=profile)
    require(launch_ns <= first.start_ns < first.end_ns <= launch_ns + MAX_NS,
            "WITNESS_WINDOW")
    require(0 <= first.start_ns - launch_ns <= MAX_GAP_NS, "SAMPLE_GAP")
    require(first.end_ns - launch_ns <= MAX_SAMPLE_NS, "FIRST_OBSERVATION_LATE")
    _continuity(baseline, first)
    if profile == DEVELOPMENT_PROFILE:
        _compare_ancestors(baseline.levels[:-1], first.levels[:-1], profile)
        _require_pressure_match(baseline.host_pressure, first.host_pressure, profile,
                                comparison="BETWEEN_READS")
    require(first.populated == 1 and child.tasks > 0, "FIRST_NOT_ACTIVE")
    return {
        "status": "RESOURCE_PREFIX_REFERENCE",
        "accounting_scope": scope,
        "progression_authorized": False,
        "terminal_verified": False,
        "device_isolation_verified": False,
        "measurement_coverage_complete": False,
        "resource_requirements_established": False,
        "resource_reserved": False,
        "safe_to_start_inference": False,
        "permission_granted": False,
        "production_authority": False,
        "safe_actions": [],
    }


def validate_next_sample(parent, previous, sample, *, selected, launch_ns,
                         expected_leaf, profile=HOSTED_PROFILE):
    """Check a new original sample immediately, using final audit predicates.

    Runtime must hold the same Reader and immutable prefix/previous sample,
    call after validate_prefix, and stop the original scope on any refusal.
    An empty observation is not process terminal proof. No permission is
    returned; final evaluate and independent retirement remain necessary.
    """
    _validate(previous, leaf=True, profile=profile)
    require(previous.populated == 1 and previous.levels[-1].tasks > 0,
            "PREVIOUS_NOT_ACTIVE")
    child = _scope_sample(parent, sample, selected, expected_leaf, profile=profile)
    require(launch_ns <= previous.start_ns < previous.end_ns
            <= sample.start_ns < sample.end_ns <= launch_ns + MAX_NS,
            "WITNESS_WINDOW")
    require(sample.start_ns - previous.end_ns <= MAX_GAP_NS, "SAMPLE_GAP")
    _continuity(previous, sample)
    if profile == DEVELOPMENT_PROFILE:
        _compare_ancestors(previous.levels[:-1], sample.levels[:-1], profile)
        _require_pressure_match(previous.host_pressure, sample.host_pressure, profile,
                                comparison="BETWEEN_READS")
    require((sample.populated == 1 and child.tasks > 0)
            or (sample.populated == 0 and child.tasks == 0),
            "QUIESCENCE_NOT_OBSERVED")
    return child


def evaluate(parent, samples, *, selected, launch_ns, expected_leaf,
             scope="DIRECT", baseline=None, profile=HOSTED_PROFILE):
    """Evaluate explicit accounting scope, not model demand or terminal proof.

    DIRECT preserves original child behavior. RETAINED_OUTER is selected
    before launch and requires original empty baseline from same pinned
    Reader. Runtime must bind scope/timing to original launch; no fallback.
    Inner effective limits, original terminal and confinement are separate.
    """
    require(type(samples) is tuple and 2 <= len(samples) <= MAX_SAMPLES,
            "SAMPLE_COUNT")
    first = samples[0]
    validate_prefix(parent, first, selected=selected, launch_ns=launch_ns,
                    expected_leaf=expected_leaf, scope=scope, baseline=baseline, profile=profile)
    previous = first
    max_charge = first.levels[-1].current
    minimum_host = min(parent.host_available_mib, first.host_available_mib)
    if baseline is not None:
        max_charge = max(max_charge, baseline.levels[-1].current)
        minimum_host = min(minimum_host, baseline.host_available_mib)
    for sample in samples[1:]:
        child = validate_next_sample(parent, previous, sample, selected=selected,
                                     launch_ns=launch_ns, expected_leaf=expected_leaf, profile=profile)
        max_charge = max(max_charge, child.current)
        minimum_host = min(minimum_host, sample.host_available_mib)
        previous = sample
    require(all(s.populated == 1 and s.levels[-1].tasks > 0 for s in samples[:-1])
            and samples[-1].populated == 0 and samples[-1].levels[-1].tasks == 0,
            "QUIESCENCE_NOT_OBSERVED")
    return {
        "status": "RESOURCE_ENVELOPE_OBSERVED",
        "accounting_scope": scope,
        **({"resource_profile": profile} if profile in LOCAL_PROFILES else {}),
        **({"heart_pressure_qualified": False} if profile == DEVELOPMENT_PROFILE else {}),
        "samples": len(samples),
        "outer_baseline_observed": baseline is not None,
        "outer_baseline_current_bytes": baseline.levels[-1].current if baseline is not None else None,
        "outer_baseline_peak_bytes": baseline.peak if baseline is not None else None,
        "host_available_mib_sampled_min": minimum_host,
        "charged_memory_sampled_max_bytes": max_charge,
        "kernel_peak_reported_bytes": samples[-1].peak,
        "cpu_usage_usec_observed_delta": samples[-1].cpu_usec - (baseline.cpu_usec if baseline is not None else samples[0].cpu_usec),
        **({"calibration_observation": _retained_calibration_observation(baseline, samples)}
           if baseline is not None else {}),
        "terminal_verified": False,
        "device_isolation_verified": False,
        "measurement_coverage_complete": False,
        "resource_requirements_established": False,
        "resource_reserved": False,
        "safe_to_start_inference": False,
        "permission_granted": False,
        "production_authority": False,
        "safe_actions": [],
    }


def _retained_calibration_observation(baseline, samples):
    """Project already validated same-scope observations; no additional reads.

    Kernel peak is a lifetime high-water mark, possibly inherited from
    the baseline. Sampled increment is a lower bound on the observed
    positive change, not a model-only requirement. Counter read times
    within each sample are unknown, so CPU rates use interval bounds.
    """
    first, last = samples[0], samples[-1]
    base_charge = baseline.levels[-1].current
    sampled_peak = max(s.levels[-1].current for s in (baseline, *samples))
    cpu_delta = last.cpu_usec - baseline.cpu_usec
    elapsed_min = last.start_ns - baseline.end_ns
    elapsed_max = last.end_ns - baseline.start_ns
    # Integer thousandths of one CPU core, rounded outwards. This is
    # aggregate charged CPU time, not a per-thread requirement.
    numerator = cpu_delta * 1_000_000
    return {
        "measurement_scope": "RETAINED_OUTER_CGROUP_CHARGES",
        "baseline_charge_bytes": base_charge,
        "sampled_peak_charge_bytes": sampled_peak,
        "sampled_incremental_charge_bytes": sampled_peak - base_charge,
        "kernel_lifetime_peak_bytes": last.peak,
        "kernel_peak_advanced": last.peak > baseline.peak,
        "kernel_peak_minus_baseline_charge_bytes": (
            last.peak - base_charge if last.peak > baseline.peak else None),
        "cpu_usage_usec_delta": cpu_delta,
        "cpu_counter_interval_min_ns": elapsed_min,
        "cpu_counter_interval_max_ns": elapsed_max,
        "average_cpu_millicores_lower": numerator // elapsed_max,
        "average_cpu_millicores_upper": (
            (numerator + elapsed_min - 1) // elapsed_min if elapsed_min > 0 else None),
        "max_active_sample_gap_ns": max(
            b.start_ns - a.end_ns for a, b in zip(samples, samples[1:])),
        "max_sample_duration_ns": max(s.end_ns - s.start_ns for s in (baseline, *samples)),
        "first_active_start_after_baseline_ns": first.start_ns - baseline.end_ns,
        "model_only_measurement": False,
        "measurement_coverage_complete": False,
        "requirements_established": False,
        "source_authenticated": False,
        "permission_granted": False,
    }
