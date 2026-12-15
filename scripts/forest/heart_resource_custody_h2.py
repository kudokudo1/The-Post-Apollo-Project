"""H2: local, disposable single-slot resource custody accounting.

Not an Ollama admission gate, physical reservation, durable recovery,
trusted terminal verifier or permission mechanism. One instance per
disposable host, never recreate it to clear an ambiguous active attempt.
"""
from dataclasses import dataclass
import threading

from heart_dispatch_reference_h1 import (
    DispatchRefusal, TransportSettings, MAX_AGE_NS, compare_dispatch, _key, _time,
)
from shared_context_b6r1 import TaskContext
from model_binding_i2 import ModelBinding
from resource_governor_p1 import (
    DIMENSIONS, MAX_MEASUREMENT, ResourceAvailability, plan_shared_capacity,
    ResourcePolicyRefusal, plan_capacity_recovery,
)

MAX_OPERATIONS = 256
SCHEMA = "post-apollo.forest.heart-custody.h2"


class CustodyRefusal(ValueError):
    """Fixed reason; never include input identities."""


@dataclass(frozen=True, slots=True)
class AttemptRef:
    context: TaskContext
    turn_id: str
    operation_id: str
    attempt_id: str
    binding: ModelBinding
    settings: TransportSettings

    def __post_init__(self):
        if type(self.context) is not TaskContext:
            raise CustodyRefusal("INVALID_CONTEXT")
        if type(self.binding) is not ModelBinding or type(self.settings) is not TransportSettings:
            raise CustodyRefusal("INVALID_ATTEMPT_BINDING")
        if (self.settings.model != self.binding.identity.model_name
                or self.settings.num_ctx != self.binding.context_tokens
                or self.settings.max_predict != self.binding.output_tokens
                or self.settings.config_digest != self.binding.config_digest):
            raise CustodyRefusal("ATTEMPT_SETTINGS_MISMATCH")
        try:
            for value in (self.turn_id, self.operation_id, self.attempt_id):
                _key(value)
        except DispatchRefusal:
            raise CustodyRefusal("INVALID_ATTEMPT_REFERENCE") from None


@dataclass(frozen=True, slots=True)
class ReleaseReference:
    """Separate fixture observation, not proof of released physical memory.

    A resident idle model can still consume memory. availability must
    describe capacity *after* the retained residency and other charges.
    """
    attempt: AttemptRef
    clock_domain: str
    observed_ns: int
    availability: ResourceAvailability
    active_workload: bool | None

    def __post_init__(self):
        if (type(self.attempt) is not AttemptRef
                or type(self.availability) is not ResourceAvailability
                or (self.active_workload is not None
                    and type(self.active_workload) is not bool)):
            raise CustodyRefusal("INVALID_RELEASE_REFERENCE")
        try:
            _key(self.clock_domain)
            _time(self.observed_ns)
        except DispatchRefusal:
            raise CustodyRefusal("INVALID_RELEASE_REFERENCE") from None


class ResourceCustody:
    """One serialized fixture slot; no automatic expiry or reuse.

    H1 must be recomputed inside the claim lock. Local accounting does
    not protect against another process, a second instance, or actual
    changing native resources. Unknown outcome is sticky for this instance.
    """
    def __init__(self):
        self._lock = threading.Lock()
        self._active = None
        self._clock_domain = None
        self._last_ns = None
        self._terminal_ns = None
        self._claimed_ns = None
        self._availability_source = None
        self._operations = set()
        self._attempts = set()
        self._turns = set()
        self._state = "IDLE"

    def claim_reference(self, original, current, *, now_ns):
        with self._lock:
            if self._active is not None:
                return "SLOT_OCCUPIED"
            if len(self._operations) >= MAX_OPERATIONS:
                return "HISTORY_LIMIT_HOLD"
            decision = compare_dispatch(original, current, now_ns=now_ns)
            if not decision["dispatch_reference_matched"]:
                return "DISPATCH_REFERENCE_HOLD"
            scope = current.binding.recommendation.original.scope
            attempt = AttemptRef(scope.context, scope.turn_id,
                                 current.operation_id, current.attempt_id,
                                 current.binding.binding, current.settings)
            turn = (attempt.context, attempt.turn_id)
            if (attempt.operation_id in self._operations
                    or attempt.attempt_id in self._attempts
                    or turn in self._turns):
                return "REPLAY_HOLD"
            if self._clock_domain is not None and (
                    current.clock_domain != self._clock_domain
                    or original.captured_ns <= self._last_ns):
                return "CUSTODY_CLOCK_HOLD"
            self._operations.add(attempt.operation_id)
            self._attempts.add(attempt.attempt_id)
            self._turns.add(turn)
            self._active = attempt
            self._clock_domain = current.clock_domain
            self._last_ns = now_ns
            self._claimed_ns = now_ns
            self._availability_source = current.availability.source
            self._state = "REFERENCE_HELD"
            return "REFERENCE_HELD"

    def _match(self, attempt):
        if type(attempt) is not AttemptRef or attempt != self._active:
            raise CustodyRefusal("ATTEMPT_MISMATCH")

    def observe_terminal_reference(self, attempt, *, outcome, clock_domain, observed_ns):
        """Fixture terminal report; STOP/EOF/COMMIT entry are not outcomes."""
        if type(outcome) is not str or outcome not in (
                "NOT_DISPATCHED", "COMMITTED", "CANCELLED", "FAILED", "UNKNOWN"):
            raise CustodyRefusal("INVALID_TERMINAL_REFERENCE")
        try:
            _key(clock_domain)
            _time(observed_ns)
        except DispatchRefusal:
            raise CustodyRefusal("INVALID_CLOCK_REFERENCE") from None
        with self._lock:
            self._match(attempt)
            if self._state == "UNKNOWN_HOLD":
                return "UNKNOWN_HOLD"
            if clock_domain != self._clock_domain or observed_ns < self._last_ns:
                return "TERMINAL_CLOCK_HOLD"
            if self._state != "REFERENCE_HELD":
                # Contradictory or repeated terminal evidence cannot clear custody.
                self._state = "UNKNOWN_HOLD"
                return "UNKNOWN_HOLD"
            self._last_ns = observed_ns
            self._terminal_ns = observed_ns
            self._state = ("UNKNOWN_HOLD" if outcome == "UNKNOWN"
                           else "TERMINAL_REFERENCE_HELD")
            return self._state

    def account_release_reference(self, observation, *, now_ns):
        if type(observation) is not ReleaseReference:
            raise CustodyRefusal("INVALID_RELEASE_REFERENCE")
        try:
            _time(now_ns)
        except DispatchRefusal:
            raise CustodyRefusal("INVALID_CLOCK_REFERENCE") from None
        with self._lock:
            self._match(observation.attempt)
            if self._state != "TERMINAL_REFERENCE_HELD":
                return "TERMINAL_REQUIRED_HOLD"
            if (observation.clock_domain != self._clock_domain
                    or not self._terminal_ns < observation.observed_ns <= now_ns
                    or now_ns - observation.observed_ns > MAX_AGE_NS):
                return "RELEASE_CLOCK_HOLD"
            a = observation.availability
            if (observation.active_workload is not False
                    or a.source != self._availability_source
                    or any(v is None for v in
                           (a.memory_mib, a.accelerator_memory_mib, a.cpu_threads))):
                return "RESOURCE_ACCOUNTING_HOLD"
            self._active = None
            self._last_ns = now_ns
            self._terminal_ns = None
            self._claimed_ns = None
            self._availability_source = None
            self._state = "IDLE"
            return "REFERENCE_RELEASED"

    def status(self):
        with self._lock:
            return {
                "schema": SCHEMA, "status": self._state,
                "fixture_slot_occupied": self._active is not None,
                "physical_resources_reserved": False,
                "physical_resources_released": False,
                "source_authenticated": False,
                "terminal_verified": False,
                "durable_recovery": False,
                "safe_to_start_inference": False,
                "permission_granted": False,
                "production_authority": False,
                "safe_actions": [],
            }


class SharedResourceCustody:
    """Serialized batch reference accounting around existing H2 slots.

    One complete owner-supplied pool per batch, no physical reservation.
    Conservatively retain the FULL approved demand until exact terminal
    and later release accounting, even if some is already resident.
    This may underutilize capacity; never infer reclaim from residency.
    H1's existing explicit-form/interactive limits remain unchanged.
    """
    def __init__(self, *, selected_device=None):
        # Optional selected-device pool for the mixed-placement reference.
        # Old unbound fixture callers are not native accelerator custody.
        if selected_device is not None:
            from heart_drm_client_h4b import _validate_device_snapshot
            from cgroup_observation_i5 import CgroupRefusal
            try:
                _validate_device_snapshot(selected_device)
            except CgroupRefusal:
                raise CustodyRefusal("INVALID_SELECTED_DEVICE") from None
        self._selected_device = selected_device
        self._lock = threading.Lock()
        self._active = {}
        self._operations = set()
        self._attempts = set()
        self._turns = set()
        self._clock_domain = None
        self._source = None
        self._last_ns = None

    def _committed(self):
        amounts = {d: sum(getattr(need, d) for _, _, need in self._active.values())
                   for d in DIMENSIONS}
        if any(v > MAX_MEASUREMENT for v in amounts.values()):
            raise CustodyRefusal("CAPACITY_SUM_HOLD")
        return ResourceAvailability("held-reference-demand", **amounts)

    def claim_batch(self, pairs, *, now_ns):
        """Return (original AttemptRef, fixed status) in priority order.

        All pairs must carry identical pool, clock and capture window.
        Reject invalid/replayed batches before committing any new slot.
        Caller must supply the complete same-scope pool net of desktop
        reserve, actual charges and non-Heart obligations. Full held
        demand is then subtracted conservatively by the existing P1.
        """
        if type(pairs) is not tuple or not 1 <= len(pairs) <= MAX_OPERATIONS:
            raise CustodyRefusal("INVALID_CAPACITY_BATCH")
        try:
            _time(now_ns)
        except DispatchRefusal:
            raise CustodyRefusal("INVALID_CLOCK_REFERENCE") from None
        with self._lock:
            seen_ops, seen_attempts, seen_turns = set(), set(), set()
            contexts = {a.context for a, _, _ in self._active.values()}
            records = {}
            pool = clock = window = None
            for pair in pairs:
                if type(pair) is not tuple or len(pair) != 2:
                    raise CustodyRefusal("INVALID_CAPACITY_BATCH")
                original, current = pair
                if not compare_dispatch(original, current, now_ns=now_ns)["dispatch_reference_matched"]:
                    raise CustodyRefusal("DISPATCH_REFERENCE_HOLD")
                capture = (original.captured_ns, current.captured_ns)
                if pool is None:
                    pool, clock, window = current.availability, current.clock_domain, capture
                if (current.availability != pool or current.clock_domain != clock
                        or capture != window):
                    raise CustodyRefusal("CAPACITY_SNAPSHOT_MISMATCH")
                scope = current.binding.recommendation.original.scope
                a = AttemptRef(scope.context, scope.turn_id, current.operation_id,
                               current.attempt_id, current.binding.binding, current.settings)
                turn = (a.context, a.turn_id)
                if (a.operation_id in self._operations or a.operation_id in seen_ops
                        or a.attempt_id in self._attempts or a.attempt_id in seen_attempts
                        or turn in self._turns or turn in seen_turns):
                    raise CustodyRefusal("REPLAY_HOLD")
                if a.context in contexts:
                    raise CustodyRefusal("CONTEXT_OCCUPIED")
                contexts.add(a.context)
                seen_ops.add(a.operation_id)
                seen_attempts.add(a.attempt_id)
                seen_turns.add(turn)
                if id(current.request) in records:
                    raise CustodyRefusal("DUPLICATE_CAPACITY_REQUEST")
                records[id(current.request)] = (a, original, current)
            if len(self._operations) + len(pairs) > MAX_OPERATIONS:
                raise CustodyRefusal("HISTORY_LIMIT_HOLD")
            if self._clock_domain is not None and (
                    clock != self._clock_domain or pool.source != self._source
                    or window[0] <= self._last_ns):
                raise CustodyRefusal("CUSTODY_CLOCK_HOLD")
            if self._selected_device is not None:
                device = self._selected_device
                # Capacity is caller-supplied and may be smaller after
                # reserves; it cannot exceed total selected VRAM.
                if (pool.accelerator_memory_mib is None
                        or pool.accelerator_memory_mib * 1048576 > device.total_bytes
                        or device.ended_ns > window[0]):
                    raise CustodyRefusal("SELECTED_DEVICE_CAPACITY_HOLD")
            try:
                decisions, _ = plan_shared_capacity(
                    tuple((c.request, c.requirement, c.budget) for _, _, c in records.values()),
                    pool, self._committed())
            except ResourcePolicyRefusal:
                raise CustodyRefusal("CAPACITY_REFERENCE_HOLD") from None
            pending, results = [], []
            for decision in decisions:
                a, original, current = records[id(decision.request)]
                if decision.outcome != "approve":
                    results.append((a, "CAPACITY_" + decision.outcome.upper()))
                    continue
                slot = ResourceCustody()
                if slot.claim_reference(original, current, now_ns=now_ns) != "REFERENCE_HELD":
                    raise CustodyRefusal("DISPATCH_REFERENCE_HOLD")
                pending.append((a, slot, current.requirement))
                results.append((a, "REFERENCE_HELD"))
            # Publish only after all eligible original references validated.
            for a, slot, need in pending:
                self._active[a.operation_id] = (a, slot, need)
                self._operations.add(a.operation_id)
                self._attempts.add(a.attempt_id)
                self._turns.add((a.context, a.turn_id))
            self._clock_domain, self._source, self._last_ns = clock, pool.source, now_ns
            return tuple(results)

    def _slot(self, attempt):
        if type(attempt) is not AttemptRef:
            raise CustodyRefusal("ATTEMPT_MISMATCH")
        record = self._active.get(attempt.operation_id)
        if record is None or record[0] != attempt:
            raise CustodyRefusal("ATTEMPT_MISMATCH")
        return record[1]

    def observe_terminal_reference(self, attempt, *, outcome, clock_domain, observed_ns):
        with self._lock:
            slot = self._slot(attempt)
            try:
                _time(observed_ns)
            except DispatchRefusal:
                raise CustodyRefusal("INVALID_CLOCK_REFERENCE") from None
            if clock_domain != self._clock_domain or observed_ns < self._last_ns:
                return "TERMINAL_CLOCK_HOLD"
            result = slot.observe_terminal_reference(
                attempt, outcome=outcome, clock_domain=clock_domain, observed_ns=observed_ns)
            if result in ("TERMINAL_REFERENCE_HELD", "UNKNOWN_HOLD"):
                self._last_ns = observed_ns
            return result

    def _check_accelerator_retirement(self, observation, evidence, claimed_ns):
        # Consume S4's original-attempt-bound S3 observation as a
        # reference, never authenticate a supervisor by dictionary shape.
        # No import from qualification/test modules into Heart runtime.
        device = self._selected_device
        if type(evidence) is not dict:
            return False
        identity = (device.boot, device.device, 226, device.render_minor)
        if (evidence.get("status") != "ORIGINAL_PROCESS_RETIREMENT_OBSERVED"
                or type(evidence.get("attempt")) is not AttemptRef
                or evidence["attempt"] != observation.attempt
                or evidence.get("selected_device_identity") != identity
                or type(evidence.get("original_child_exit")) is not int
                or evidence.get("physical_vram_release_verified") is not False
                or evidence.get("accelerator_commitment_release_permitted") is not False
                or evidence.get("permission_granted") is not False):
            return False
        start = evidence.get("observed_start_ns")
        end = evidence.get("observed_end_ns")
        total = evidence.get("device_total_vram_bytes")
        used = evidence.get("device_used_vram_sampled_max_bytes")
        scope = evidence.get("original_scope_identity")
        if (type(scope) is not tuple or len(scope) != 5
                or type(scope[4]) is not int
                or any(type(v) is not int for v in (start, end, total, used))
                or not device.ended_ns <= claimed_ns <= scope[4] <= start < end < observation.observed_ns
                or end - start > 1_000_000_000
                or observation.observed_ns - end > MAX_AGE_NS
                or total != device.total_bytes or not 0 <= used <= total):
            return False
        available = observation.availability.accelerator_memory_mib
        # Fresh capacity remains independent; a terminal observation
        # does not make the original VRAM budget available again.
        return type(available) is int and available * 1048576 <= total - used

    def account_release_reference(self, observation, *, now_ns, accelerator_retirement=None):
        if type(observation) is not ReleaseReference:
            raise CustodyRefusal("INVALID_RELEASE_REFERENCE")
        try:
            _time(now_ns)
        except DispatchRefusal:
            raise CustodyRefusal("INVALID_CLOCK_REFERENCE") from None
        with self._lock:
            slot = self._slot(observation.attempt)
            if observation.observed_ns <= self._last_ns:
                return "RELEASE_CLOCK_HOLD"
            need = self._active[observation.attempt.operation_id][2]
            if self._selected_device is not None and need.accelerator_memory_mib > 0:
                if not self._check_accelerator_retirement(observation, accelerator_retirement,
                                                          slot._claimed_ns):
                    return "ACCELERATOR_RETIREMENT_HOLD"
            elif accelerator_retirement is not None:
                return "UNBOUND_ACCELERATOR_RETIREMENT_HOLD"
            result = slot.account_release_reference(observation, now_ns=now_ns)
            if result == "REFERENCE_RELEASED":
                del self._active[observation.attempt.operation_id]
                self._last_ns = now_ns
            return result

    def _check_capacity_review(self, availability, clock_domain, observed_ns, now_ns):
        if type(availability) is not ResourceAvailability:
            raise CustodyRefusal("INVALID_CAPACITY_REFERENCE")
        try:
            _key(clock_domain)
            _time(observed_ns)
            _time(now_ns)
        except DispatchRefusal:
            raise CustodyRefusal("INVALID_CLOCK_REFERENCE") from None
        if (self._clock_domain is None or clock_domain != self._clock_domain
                or availability.source != self._source
                or not self._last_ns < observed_ns <= now_ns
                or now_ns - observed_ns > MAX_AGE_NS):
            raise CustodyRefusal("CUSTODY_CLOCK_HOLD")
        if self._selected_device is not None:
            device = self._selected_device
            gpu = availability.accelerator_memory_mib
            if (gpu is None or gpu * 1048576 > device.total_bytes
                    or device.ended_ns > observed_ns):
                raise CustodyRefusal("SELECTED_DEVICE_CAPACITY_HOLD")

    def plan_recovery_reference(self, availability, desired_headroom, eligible_attempts,
                                *, clock_domain, observed_ns, now_ns):
        """Owner-only hypothetical recovery of exact original held attempts.

        Never infer retirement eligibility from priority or count a
        selected attempt as released. Unknown terminal remains held.
        """
        if (type(eligible_attempts) is not tuple
                or len(eligible_attempts) > MAX_OPERATIONS):
            raise CustodyRefusal("INVALID_RECOVERY_ATTEMPTS")
        with self._lock:
            self._check_capacity_review(availability, clock_domain, observed_ns, now_ns)
            needs = []
            seen = set()
            for attempt in eligible_attempts:
                slot = self._slot(attempt)
                if attempt.operation_id in seen:
                    raise CustodyRefusal("DUPLICATE_RECOVERY_ATTEMPT")
                seen.add(attempt.operation_id)
                if slot.status()["status"] not in ("REFERENCE_HELD", "TERMINAL_REFERENCE_HELD"):
                    raise CustodyRefusal("RECOVERY_ATTEMPT_STATE_HOLD")
                needs.append(self._active[attempt.operation_id][2])
            try:
                result = plan_capacity_recovery(availability, self._committed(),
                                                desired_headroom, tuple(needs))
            except ResourcePolicyRefusal:
                raise CustodyRefusal("CAPACITY_RECOVERY_HOLD") from None
            selected = result.pop("selected_obligations")
            result["selected_attempts"] = eligible_attempts[:len(selected)]
            result["original_retirement_verified"] = False
            result["source_authenticated"] = False
            return result

    def review_shared_capacity(self, availability, *, clock_domain, observed_ns, now_ns):
        """Owner-side fresh pool review without claiming or releasing resources.

        A shortfall is conservative reference-accounting pressure, not
        physical exhaustion. Unknown capacity stays unknown. This reads
        the same held obligations and uses the existing P1 subtraction.
        """
        with self._lock:
            self._check_capacity_review(availability, clock_domain, observed_ns, now_ns)
            held = self._committed()
            _, remaining = plan_shared_capacity((), availability, held)
            dimensions = {}
            for d in DIMENSIONS:
                available = getattr(availability, d)
                committed = getattr(held, d)
                dimensions[d] = {
                    "supplied_net_capacity": available,
                    "held_demand": committed,
                    "remaining_reference_capacity": getattr(remaining, d),
                    "reference_shortfall": (
                        None if available is None else max(0, committed - available)),
                }
            return {
                "schema": "post-apollo.forest.heart-capacity-review.h2",
                "measurement_scope": "SHARED_REFERENCE_POOL",
                "active_reference_count": len(self._active),
                "dimensions": dimensions,
                "actual_usage": None,
                "source_authenticated": False,
                "physical_resources_reserved": False,
                "physical_resources_released": False,
                "commitments_changed": False,
                "permission_granted": False,
                "safe_to_start_inference": False,
                "production_authority": False,
                "safe_actions": [],
            }

    def read_tree_accounting(self, context):
        """Manual, owner-side projection of held references for one Tree.

        TaskContext is a selector, not authentication. Include all active
        contexts and clones of exactly the same principal and Tree. Do
        not expose operation/attempt/model identifiers, or other Trees.
        Uses the existing batch lock; no new storage, probes or polling.
        """
        if type(context) is not TaskContext:
            raise CustodyRefusal("INVALID_CONTEXT")
        with self._lock:
            states = {"REFERENCE_HELD": 0, "TERMINAL_REFERENCE_HELD": 0,
                      "UNKNOWN_HOLD": 0}
            held = dict.fromkeys(DIMENSIONS, 0)
            pending_accelerator = 0
            for attempt, slot, need in self._active.values():
                if (attempt.context.principal_key != context.principal_key
                        or attempt.context.tree_key != context.tree_key):
                    continue
                state = slot.status()["status"]
                if state not in states:
                    raise CustodyRefusal("CUSTODY_STATE_HOLD")
                states[state] += 1
                for dimension in DIMENSIONS:
                    held[dimension] += getattr(need, dimension)
                if self._selected_device is not None and need.accelerator_memory_mib > 0:
                    pending_accelerator += 1
            if any(v > MAX_MEASUREMENT for v in held.values()):
                raise CustodyRefusal("CAPACITY_SUM_HOLD")
            return {
                "schema": "post-apollo.forest.heart-tree-accounting.h2",
                "measurement_scope": "SELECTED_TREE_HELD_REFERENCE_DEMAND",
                "active_reference_count": sum(states.values()),
                "running_or_unsettled_reference_count": states["REFERENCE_HELD"],
                "terminal_awaiting_release_count": states["TERMINAL_REFERENCE_HELD"],
                "unknown_reference_count": states["UNKNOWN_HOLD"],
                "accelerator_retirement_required_count": pending_accelerator,
                "held_demand": held,
                "actual_usage": None,
                "net_available_capacity": None,
                "tree_existence_verified": False,
                "source_authenticated": False,
                "physical_resources_reserved": False,
                "physical_resources_released": False,
                "permission_granted": False,
                "safe_to_start_inference": False,
                "production_authority": False,
                "safe_actions": [],
            }

    def status(self):
        with self._lock:
            held = self._committed()
            return {
                "schema": "post-apollo.forest.heart-shared-custody.h2",
                "active_reference_count": len(self._active),
                "selected_device_pool_reference": self._selected_device is not None,
                "accelerator_retirement_required_count": sum(
                    self._selected_device is not None and need.accelerator_memory_mib > 0
                    for _, _, need in self._active.values()),
                "unknown_reference_count": sum(
                    slot.status()["status"] == "UNKNOWN_HOLD"
                    for _, slot, _ in self._active.values()),
                "held_demand": {d: getattr(held, d) for d in DIMENSIONS},
                "physical_resources_reserved": False,
                "physical_resources_released": False,
                "source_authenticated": False,
                "terminal_verified": False,
                "durable_recovery": False,
                "safe_to_start_inference": False,
                "permission_granted": False,
                "production_authority": False,
                "safe_actions": [],
            }
