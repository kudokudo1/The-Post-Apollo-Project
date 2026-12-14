"""Spirit S4: candidate resource-envelope readback, not authorization.

Only the existing fixed Heart/Runtime profile is supported. No dynamic
configuration changes, new allocator, device access, or physical VRAM quota.
"""
from dataclasses import dataclass
import time

import heart_drm_client_h4b as H4
from heart_resource_custody_h2 import AttemptRef
from resource_governor_p1 import ResourceBudget
import h14d_resource_witness as H
import h14d_gated_isolation as isolation
import spirit_selected_render_s1 as render

MIB = 1024**2


@dataclass(frozen=True, slots=True)
class Envelope:
    attempt: AttemptRef
    budget: ResourceBudget
    selected_cpus: tuple
    cpu_quota: tuple
    swap_max_bytes: int
    tasks_max: int
    host_reserve_mib: int
    selected_device: H4.DeviceSnapshot | None
    vram_reserve_bytes: int
    require_hard_vram: bool

    def __post_init__(self):
        H.require(type(self.attempt) is AttemptRef and
                  type(self.budget) is ResourceBudget and
                  type(self.require_hard_vram) is bool,
                  "SPIRIT_ENVELOPE_REFERENCE")
        H.require(not self.require_hard_vram, "SPIRIT_VRAM_HARD_LIMIT_UNSUPPORTED")
        H.require(type(self.selected_cpus) is tuple and len(self.selected_cpus) == 2
                  and all(H._number(v) for v in self.selected_cpus)
                  and self.selected_cpus[0] < self.selected_cpus[1] <= H.H4.MAX_CPU_INDEX
                  and type(self.cpu_quota) is tuple
                  and all(type(v) is int for v in self.cpu_quota)
                  and self.cpu_quota == H.QUOTA
                  and self.budget.memory_mib == H.CAP // MIB
                  and self.budget.cpu_threads == 2
                  and type(self.swap_max_bytes) is int and self.swap_max_bytes == 0
                  and type(self.tasks_max) is int and self.tasks_max == H.TASK_CAP
                  and type(self.host_reserve_mib) is int
                  and self.host_reserve_mib == H.HOST_MARGIN_MIB,
                  "SPIRIT_ENVELOPE_PROFILE_UNSUPPORTED")
        H.require(H._number(self.vram_reserve_bytes)
                  and H._number(self.budget.accelerator_memory_mib),
                  "SPIRIT_ENVELOPE_VRAM_UNKNOWN")
        if self.selected_device is None:
            H.require(self.budget.accelerator_memory_mib == 0
                      and self.vram_reserve_bytes == 0, "SPIRIT_ENVELOPE_DEVICE_REQUIRED")
        else:
            H4._validate_device_snapshot(self.selected_device)
            H.require(self.budget.accelerator_memory_mib > 0
                      and self.vram_reserve_bytes > 0
                      and self.budget.accelerator_memory_mib*MIB + self.vram_reserve_bytes
                      <= self.selected_device.total_bytes,
                      "SPIRIT_ENVELOPE_VRAM_REFERENCE")


def _leaf_readback(envelope, sample, expected, profile):
    H._validate(sample, leaf=True, profile=profile)
    H.require(tuple(l.identity for l in sample.levels) == expected,
              "SPIRIT_ENVELOPE_SCOPE_CHANGED")
    leaf = sample.levels[-1]
    cpus = envelope.selected_cpus
    intervals = ((cpus[0], cpus[1]),) if cpus[1] == cpus[0]+1 else tuple((c,c) for c in cpus)
    H.require((leaf.hard, leaf.quota, leaf.cpus, leaf.pids_max, sample.swap_max) ==
              (envelope.budget.memory_mib*MIB, envelope.cpu_quota, intervals,
               envelope.tasks_max, envelope.swap_max_bytes)
              and (leaf.high == "unlimited" or leaf.high >= leaf.hard)
              and leaf.current <= sample.peak <= leaf.hard
              and leaf.tasks <= leaf.pids_max and sample.swap == 0
              and leaf.events == (0,)*len(H.EVENT_KEYS),
              "SPIRIT_ENVELOPE_LIMIT_MISMATCH")
    return leaf


def verify_prefix(envelope, *, original_attempt, original, trial,
                  parent_sample, baseline, outer_sample, inner_sample, pin=None):
    """Trusted supervisor supplies original attempt, scope and Reader samples.

    No payload inputs, new resource polling, launch, configuration writes
    or progression grant. Caller retains original handles and deadline.
    """
    H.require(type(envelope) is Envelope and type(original_attempt) is AttemptRef
              and envelope.attempt == original_attempt
              and type(original) is isolation.GatedOriginal
              and type(trial) is H.PreparedTrial
              and original.inner is trial.inner
              and trial.inner.expected[:-1] == trial.outer.expected,
              "SPIRIT_ENVELOPE_ORIGINAL")
    isolation._live(original)
    trial.outer._check()
    trial.inner._check()
    profile = trial.outer.profile
    H.require(trial.inner.profile == profile, "SPIRIT_ENVELOPE_PROFILE_CHANGED")
    H.validate_prefix(parent_sample, outer_sample, selected=envelope.selected_cpus,
                      launch_ns=original.launch_ns, expected_leaf=trial.outer.expected[-1],
                      scope="RETAINED_OUTER", baseline=baseline, profile=profile)
    outer = _leaf_readback(envelope, outer_sample, trial.outer.expected, profile)
    inner = _leaf_readback(envelope, inner_sample, trial.inner.expected, profile)
    H.require(original.launch_ns <= inner_sample.start_ns < inner_sample.end_ns
              <= time.monotonic_ns() < original.prefix_ns
              and inner_sample.populated == 1 and inner.tasks > 0
              and H._pressure_matches(outer_sample.host_pressure, inner_sample.host_pressure, profile),
              "SPIRIT_ENVELOPE_INNER_PREFIX")
    for a,b in zip(outer_sample.levels, inner_sample.levels[:-1]):
        H.require((a.identity,a.hard,a.high,a.quota,a.cpus,a.pids_max,a.events) ==
                  (b.identity,b.hard,b.high,b.quota,b.cpus,b.pids_max,b.events),
                  "SPIRIT_ENVELOPE_ANCESTOR_CHANGED")
    if envelope.selected_device is None:
        H.require(pin is None, "SPIRIT_ENVELOPE_UNEXPECTED_DEVICE")
        policy = isolation.observe_effective_device_policy(original)
        device_status = "CPU_ONLY_POLICY_OBSERVED"
    else:
        H.require(type(pin) is render.RenderNodePin and
                  pin.original == envelope.selected_device,
                  "SPIRIT_ENVELOPE_DEVICE_CHANGED")
        policy = render.observe_effective_selected_render_policy(original, pin)
        device_status = "SELECTED_RENDER_POLICY_OBSERVED"
    trial.outer._check()
    trial.inner._check()
    isolation._live(original)
    return {"status": "ENVELOPE_PREFIX_OBSERVED", "attempt": original_attempt,
            "memory_max_bytes": outer.hard, "cpu_quota": outer.quota,
            "cpuset": outer.cpus, "swap_max_bytes": outer_sample.swap_max,
            "tasks_max": outer.pids_max, "device_status": device_status,
            "device_policy_reference": policy, "vram_hard_limit_enforced": False,
            "continuous_isolation_verified": False, "permission_granted": False,
            "safe_to_start_inference": False, "production_authority": False}


def observe_retirement(envelope, *, original_attempt, original, trial, witness):
    """Attach original S3 retirement evidence to attempt; never release custody."""
    H.require(type(envelope) is Envelope and type(original_attempt) is AttemptRef
              and envelope.attempt == original_attempt
              and envelope.selected_device is not None
              and type(witness) is render.AcceleratorRetirement
              and witness._original is original and witness._trial is trial
              and witness._pin.original == envelope.selected_device,
              "SPIRIT_ENVELOPE_RETIREMENT_ORIGINAL")
    evidence = witness.observe_terminal()
    return {**evidence, "attempt": original_attempt,
            "accelerator_commitment_release_permitted": False}
