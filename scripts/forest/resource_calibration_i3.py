"""I3 workload-specific calibration reference; synthetic only.

Observed peaks are not guaranteed maxima or minimum requirements.
No probes, timers, provider requests, hardware allocation or live authority.
"""
from __future__ import annotations

from dataclasses import dataclass
import re

from model_binding_i2 import BindingResult, ModelBinding, preserve_binding, BindingRefusal

_MAX = 2**63 - 1
_MIB = 1024 * 1024
_ID = re.compile(r"[A-Za-z0-9][A-Za-z0-9._:/-]{0,127}\Z", re.ASCII)
_DIGEST = re.compile(r"sha256:[0-9a-f]{64}\Z", re.ASCII)


class CalibrationRefusal(ValueError):
    """Fixed refusal code."""


def _id(value):
    if type(value) is not str or not _ID.fullmatch(value):
        raise CalibrationRefusal("INVALID_IDENTIFIER")


def _digest(value):
    if type(value) is not str or not _DIGEST.fullmatch(value):
        raise CalibrationRefusal("INVALID_DIGEST")


def _quantity(value, maximum=_MAX, minimum=0):
    if type(value) is not int or not minimum <= value <= maximum:
        raise CalibrationRefusal("INVALID_QUANTITY")


def _optional_quantity(value, maximum=_MAX):
    if value is not None:
        _quantity(value, maximum)


def _choice(value, choices):
    if type(value) is not str or value not in choices:
        raise CalibrationRefusal("INVALID_CHOICE")


@dataclass(frozen=True, slots=True)
class CalibrationProfile:
    """Portable experimental identity, not an attestation.

    Exact model/runtime/config plus machine, boot, hardware/driver and
    measurement boundary references. One accelerator at most. Cold and warm
    profiles are distinct; warm baseline identity must include resident/cache
    state. No cross-profile interpolation or automatic reuse.
    """
    binding: ModelBinding
    machine_id: str
    boot_id: str
    hardware_digest: str
    measurement_scope_id: str
    accelerator_id: str | None
    workload_digest: str
    baseline_state_digest: str
    reasoning_mode: str
    residency: str
    prompt_tokens: int
    cpu_thread_limit: int

    def __post_init__(self):
        if type(self.binding) is not ModelBinding:
            raise CalibrationRefusal("INVALID_MODEL_BINDING")
        for v in (self.machine_id, self.boot_id, self.measurement_scope_id):
            _id(v)
        for v in (self.hardware_digest, self.workload_digest, self.baseline_state_digest):
            _digest(v)
        if self.accelerator_id is not None:
            _id(self.accelerator_id)
        _choice(self.reasoning_mode, ("light", "normal", "deep"))
        _choice(self.residency, ("cold", "warm"))
        _quantity(self.prompt_tokens, self.binding.context_tokens, 1)
        if self.prompt_tokens + self.binding.output_tokens > self.binding.context_tokens:
            raise CalibrationRefusal("TOKEN_BUDGET_EXCEEDS_CONTEXT")
        _quantity(self.cpu_thread_limit, 65536, 1)


@dataclass(frozen=True, slots=True)
class MemoryObservation:
    """Same measurement domain and units for baseline and observed peak.

    Missing observations remain None. A peak below baseline is inconsistent
    because the observation window must include the initial baseline.
    """
    baseline_bytes: int | None
    peak_bytes: int | None

    def __post_init__(self):
        _optional_quantity(self.baseline_bytes)
        _optional_quantity(self.peak_bytes)
        if (self.baseline_bytes is not None and self.peak_bytes is not None
                and self.peak_bytes < self.baseline_bytes):
            raise CalibrationRefusal("PEAK_BELOW_BASELINE")

    @property
    def incremental_bytes(self):
        if self.baseline_bytes is None or self.peak_bytes is None:
            return None
        return self.peak_bytes - self.baseline_bytes


@dataclass(frozen=True, slots=True)
class TrialReference:
    """Synthetic completed/incomplete trial metadata, no raw content.

    coverage_complete is a supplied fixture label, not proof of adequate
    sampling, exclusivity, currentness or authentic hardware counters.
    """
    profile: CalibrationProfile
    trial_id: str
    producer_id: str
    outcome: str
    coverage_complete: bool
    host: MemoryObservation
    accelerator: MemoryObservation | None
    load_ns: int | None
    first_content_ns: int | None
    completion_ns: int | None
    generated_tokens: int | None

    def __post_init__(self):
        if type(self.profile) is not CalibrationProfile:
            raise CalibrationRefusal("INVALID_PROFILE")
        _id(self.trial_id)
        _id(self.producer_id)
        _choice(self.outcome, ("complete", "incomplete", "refused"))
        if type(self.coverage_complete) is not bool:
            raise CalibrationRefusal("INVALID_COVERAGE")
        if type(self.host) is not MemoryObservation:
            raise CalibrationRefusal("INVALID_HOST_OBSERVATION")
        if self.accelerator is not None and type(self.accelerator) is not MemoryObservation:
            raise CalibrationRefusal("INVALID_ACCELERATOR_OBSERVATION")
        if self.profile.accelerator_id is None and self.accelerator is not None:
            raise CalibrationRefusal("UNBOUND_ACCELERATOR_OBSERVATION")
        for v in (self.load_ns, self.first_content_ns, self.completion_ns):
            _optional_quantity(v)
        _optional_quantity(self.generated_tokens, self.profile.binding.output_tokens)
        if self.completion_ns is not None:
            if any(v is not None and v > self.completion_ns
                   for v in (self.load_ns, self.first_content_ns)):
                raise CalibrationRefusal("INVALID_TIMING_ORDER")
        if self.outcome != "complete" and self.completion_ns is not None:
            raise CalibrationRefusal("INCOMPLETE_TERMINAL_TIME")


@dataclass(frozen=True, slots=True)
class CalibrationSummary:
    profile: CalibrationProfile
    trials: tuple[TrialReference, ...]
    host_peak_bytes: int | None
    host_incremental_bytes: int | None
    accelerator_peak_bytes: int | None
    accelerator_incremental_bytes: int | None
    reason: str

    @property
    def production_authority(self):
        return False

    @property
    def requirements_established(self):
        return False

    @property
    def resource_reserved(self):
        return False


def summarize(profile, trials):
    """Summarize exact-profile observed maxima, never mix profiles.

    Refuse duplicate IDs; incomplete coverage/outcomes invalidate the
    campaign summary instead of dropping failed trials. Unknown observations
    propagate per dimension rather than becoming zero or a partial maximum.
    """
    if type(profile) is not CalibrationProfile:
        raise CalibrationRefusal("INVALID_PROFILE")
    if (type(trials) is not tuple or not 1 <= len(trials) <= 4
            or any(type(t) is not TrialReference for t in trials)):
        raise CalibrationRefusal("INVALID_TRIALS")
    if profile.residency == "cold" and len(trials) != 1:
        raise CalibrationRefusal("COLD_TRIAL_COUNT")
    if profile.residency == "warm" and len(trials) > 3:
        raise CalibrationRefusal("WARM_TRIAL_COUNT")
    if len({t.trial_id for t in trials}) != len(trials):
        raise CalibrationRefusal("DUPLICATE_TRIAL")
    if any(t.profile != profile for t in trials):
        raise CalibrationRefusal("PROFILE_MISMATCH")
    if any(t.outcome != "complete" or not t.coverage_complete for t in trials):
        return CalibrationSummary(profile, trials, None, None, None, None,
                                  "INCOMPLETE_CAMPAIGN")

    def maximum(values):
        return None if any(v is None for v in values) else max(values)

    host_peak = maximum(tuple(t.host.peak_bytes for t in trials))
    host_incremental = maximum(tuple(t.host.incremental_bytes for t in trials))
    # No accelerator target is NOT evidence of zero GPU demand.
    accelerator_peak = maximum(tuple(t.accelerator.peak_bytes if t.accelerator
                                     is not None else None for t in trials))
    accelerator_incremental = maximum(tuple(t.accelerator.incremental_bytes if
                                            t.accelerator is not None else None
                                            for t in trials))
    return CalibrationSummary(profile, trials, host_peak, host_incremental,
                              accelerator_peak, accelerator_incremental,
                              "OBSERVED_REFERENCE_ONLY")


def match_turn(binding_result, profile):
    """Verify exact I2 reference match, not real installed identity."""
    if type(binding_result) is not BindingResult or type(profile) is not CalibrationProfile:
        raise CalibrationRefusal("INVALID_BINDING_REFERENCE")
    try:
        preserve_binding(binding_result, binding_result.recommendation,
                         binding_result.registry, required_features=binding_result.required_features,
                         evidence=binding_result.evidence)
    except BindingRefusal:
        raise CalibrationRefusal("INVALID_BINDING_REFERENCE") from None
    if binding_result.binding is None:
        return False
    return (binding_result.binding == profile.binding
            and binding_result.recommendation.original.reasoning.mode == profile.reasoning_mode)


def public_summary(summary):
    """Bounded diagnostics, no machine, model, workload or producer IDs."""
    if type(summary) is not CalibrationSummary or summary != summarize(summary.profile, summary.trials):
        raise CalibrationRefusal("INVALID_SUMMARY")
    def mib(value):
        return None if value is None else (value + _MIB - 1) // _MIB
    return {
        "schema": "post-apollo.forest.calibration-reference.i3",
        "status": "UNKNOWN_HOLD",
        "reason": summary.reason,
        "residency": summary.profile.residency,
        "trialCount": len(summary.trials),
        "hostObservedPeakMiB": mib(summary.host_peak_bytes),
        "hostObservedIncrementalMiB": mib(summary.host_incremental_bytes),
        "acceleratorObservedPeakMiB": mib(summary.accelerator_peak_bytes),
        "acceleratorObservedIncrementalMiB": mib(summary.accelerator_incremental_bytes),
        "configuredCpuThreadLimit": summary.profile.cpu_thread_limit,
        "cpuRequirementThreads": None,
        "hostRequirementMiB": None,
        "acceleratorRequirementMiB": None,
        "availabilityEstablished": False,
        "requirementsEstablished": False,
        "resourceReserved": False,
        "sourceAuthenticated": False,
        "permissionGranted": False,
        "productionAuthority": False,
        "modelExecutionPermitted": False,
        "safeActions": [],
    }


def residency_budget_reference(binding_result, current_profile, *, cold=None, warm=None):
    """H8: select matching measured incremental references, never a budget.

    Recover historical residency-aware accounting without subtracting a
    provider's aggregate resident bytes. Both profiles must describe the
    same workload/config/hardware, differing only in residency and baseline
    state. The caller's current profile is a reference, NOT an observation
    of actual currentness or proof that the model is still resident.
    """
    if type(current_profile) is not CalibrationProfile:
        raise CalibrationRefusal("INVALID_PROFILE")
    if not match_turn(binding_result, current_profile):
        raise CalibrationRefusal("CURRENT_BINDING_MISMATCH")

    # Compare all fields except the two intentionally distinct baseline
    # fields. Never compare memory across configurations or measurements.
    def workload_key(profile):
        return (profile.binding, profile.machine_id, profile.boot_id,
                profile.hardware_digest, profile.measurement_scope_id,
                profile.accelerator_id, profile.workload_digest,
                profile.reasoning_mode, profile.prompt_tokens,
                profile.cpu_thread_limit)

    for label, candidate in (("cold", cold), ("warm", warm)):
        if candidate is None:
            continue
        if (type(candidate) is not CalibrationSummary
                or candidate != summarize(candidate.profile, candidate.trials)):
            raise CalibrationRefusal("INVALID_SUMMARY")
        if candidate.profile.residency != label:
            raise CalibrationRefusal("RESIDENCY_LABEL_MISMATCH")
        if workload_key(candidate.profile) != workload_key(current_profile):
            raise CalibrationRefusal("WORKLOAD_REFERENCE_MISMATCH")
    if cold is not None and warm is not None:
        if cold.profile.baseline_state_digest == warm.profile.baseline_state_digest:
            raise CalibrationRefusal("BASELINE_REFERENCE_NOT_DISTINCT")
        if {t.trial_id for t in cold.trials} & {t.trial_id for t in warm.trials}:
            raise CalibrationRefusal("DUPLICATE_TRIAL")
    selected = cold if current_profile.residency == "cold" else warm
    reason = "MATCHING_CAMPAIGN_MISSING"
    if selected is not None:
        if selected.profile != current_profile:
            reason = "BASELINE_REFERENCE_CHANGED"
            selected = None
        elif selected.reason != "OBSERVED_REFERENCE_ONLY":
            reason = "INCOMPLETE_CAMPAIGN"
            selected = None
        else:
            reason = "OBSERVED_REFERENCE_ONLY"

    def incremental(summary, field):
        if summary is None or summary.reason != "OBSERVED_REFERENCE_ONLY":
            return None
        value = getattr(summary, field)
        return None if value is None else (value + _MIB - 1) // _MIB

    return {
        "schema": "post-apollo.forest.residency-budget-reference.h8",
        "status": "UNKNOWN_HOLD",
        "reason": reason,
        "requestedResidencyReference": current_profile.residency,
        "matchingCampaignReference": selected is not None,
        "coldHostObservedIncrementalMiB": incremental(cold, "host_incremental_bytes"),
        "warmHostObservedIncrementalMiB": incremental(warm, "host_incremental_bytes"),
        "coldAcceleratorObservedIncrementalMiB": incremental(cold, "accelerator_incremental_bytes"),
        "warmAcceleratorObservedIncrementalMiB": incremental(warm, "accelerator_incremental_bytes"),
        "selectedHostObservedIncrementalMiB": incremental(selected, "host_incremental_bytes"),
        "selectedAcceleratorObservedIncrementalMiB": incremental(selected, "accelerator_incremental_bytes"),
        "hostRequirementMiB": None,
        "acceleratorRequirementMiB": None,
        "cpuRequirementThreads": None,
        "actualResidencyVerified": False,
        "freshnessVerified": False,
        "sourceAuthenticated": False,
        "requirementsEstablished": False,
        "availabilityEstablished": False,
        "resourceReserved": False,
        "safeToStartInference": False,
        "permissionGranted": False,
        "productionAuthority": False,
        "safeActions": [],
    }


def context_budget_reference(binding_result, current_profile, *,
                             model_metadata, artifact_digest, kv_payload_budget_mib):
    """H6 planning review for the exact frozen I2/I3 context.

    The artifact label and metadata are caller-supplied, not authenticated.
    This is a separate hypothetical KV-only budget, not a host/device
    requirement or measured increment. Never add it to I3 observations.
    """
    from heart_context_footprint_h6 import estimate, FootprintRefusal
    if not match_turn(binding_result, current_profile):
        raise CalibrationRefusal("CURRENT_BINDING_MISMATCH")
    _digest(artifact_digest)
    if artifact_digest != current_profile.binding.identity.artifact_digest:
        raise CalibrationRefusal("CONTEXT_ARTIFACT_REFERENCE_MISMATCH")
    _quantity(kv_payload_budget_mib, _MAX // _MIB, 1)
    binding = current_profile.binding
    try:
        review = estimate(model_metadata, contexts=(binding.context_tokens,),
                          kv_budget_mib=kv_payload_budget_mib)
    except FootprintRefusal:
        raise CalibrationRefusal("CONTEXT_METADATA_UNAVAILABLE") from None
    row = review["context_scenarios"][0]
    return {
        "context_tokens": binding.context_tokens,
        "output_tokens": binding.output_tokens,
        "prompt_tokens": current_profile.prompt_tokens,
        "kv_payload_bytes": row["kv_payload_bytes"],
        "full_context_retention_fp16_payload_bytes": row.get(
            "full_context_retention_fp16_payload_bytes", row["kv_payload_bytes"]),
        "kv_payload_budget_bytes": review["kv_payload_budget_bytes"],
        "max_tokens_within_hypothetical_kv_budget":
            review["max_tokens_within_hypothetical_kv_budget"],
        "fits_hypothetical_kv_payload_budget": row["fits_hypothetical_kv_payload_budget"],
        "fits_full_retention_fp16_payload_budget": row["fits_full_retention_fp16_payload_budget"],
        "max_tokens_within_full_retention_fp16_budget":
            review["max_tokens_within_full_retention_fp16_budget"],
        "actual_sliding_retention_verified": False,
        "measurement_scope": review["measurement_scope"],
        "model_identity_verified": False,
        "actual_cache_allocation_verified": False,
        "physical_memory_credit_bytes": 0,
        "runtime_context_changed": False,
        "safe_to_start_inference": False,
        "permission_granted": False,
    }


def evaluate_calibrated_candidate(binding_result, current_profile, *, campaign,
                                  request, requirement, budget, availability,
                                  host_margin_mib, accelerator_margin_mib,
                                  model_metadata=None, artifact_digest=None,
                                  kv_payload_budget_mib=None):
    """Cross-check independently supplied mixed-placement demand against I3.

    The owner supplies exact current profile, independent requirements
    and already-net-of-reserve capacity. Historical observed increments
    plus explicit margins are lower bounds on a candidate, not guaranteed
    requirements or a substitute for model/device admission. No automatic
    selection, CPU-only assumption, fallback or budget reduction.
    Optional H6 review is all-or-none; an explicitly requested KV-only
    budget may defer an otherwise approved modeled candidate, never
    promote it. Do not depend on unverified sliding-window savings:
    both logical and full-retention FP16 scenarios must fit. Existing callers without H6 inputs are unchanged.
    """
    from resource_governor_p1 import (
        ResourceRequest, ResourceRequirement, ResourceBudget,
        ResourceAvailability, evaluate_resource_request,
    )
    if (type(current_profile) is not CalibrationProfile
            or current_profile.accelerator_id is None
            or type(campaign) is not CalibrationSummary
            or campaign != summarize(campaign.profile, campaign.trials)
            or type(request) is not ResourceRequest
            or type(requirement) is not ResourceRequirement
            or requirement.request is not request
            or type(budget) is not ResourceBudget
            or type(availability) is not ResourceAvailability):
        raise CalibrationRefusal("INVALID_CALIBRATED_CANDIDATE")
    if not match_turn(binding_result, current_profile):
        raise CalibrationRefusal("CURRENT_BINDING_MISMATCH")
    scope = binding_result.recommendation.original.scope
    if (request.task_id != scope.context.task_id
            or request.execution_context_id != scope.context.execution_context_id
            or request.model_form != current_profile.binding.form
            or request.reasoning_mode != current_profile.reasoning_mode):
        raise CalibrationRefusal("CANDIDATE_SCOPE_MISMATCH")
    for margin in (host_margin_mib, accelerator_margin_mib):
        _quantity(margin, _MAX // _MIB, 1)
    if campaign.profile != current_profile:
        raise CalibrationRefusal("PROFILE_MISMATCH")
    if (campaign.reason != "OBSERVED_REFERENCE_ONLY"
            or campaign.host_incremental_bytes is None
            or campaign.accelerator_incremental_bytes is None):
        raise CalibrationRefusal("INCOMPLETE_MEMORY_CALIBRATION")
    host_floor = (campaign.host_incremental_bytes + _MIB - 1) // _MIB + host_margin_mib
    gpu_floor = (campaign.accelerator_incremental_bytes + _MIB - 1) // _MIB + accelerator_margin_mib
    if (requirement.memory_mib is None or requirement.memory_mib < host_floor
            or requirement.accelerator_memory_mib is None
            or requirement.accelerator_memory_mib < gpu_floor):
        raise CalibrationRefusal("CANDIDATE_BELOW_OBSERVED_MARGIN")
    if (requirement.cpu_threads is None or requirement.cpu_threads <= 0
            or requirement.cpu_threads > current_profile.cpu_thread_limit):
        raise CalibrationRefusal("CPU_CANDIDATE_UNESTABLISHED")
    # A candidate must remain independently bounded. Unset budgets are
    # permissible in P1 generally but not at this mixed-device review seam.
    if any(v is None for v in (budget.memory_mib, budget.accelerator_memory_mib,
                               budget.cpu_threads)):
        raise CalibrationRefusal("EXPLICIT_CANDIDATE_BUDGET_REQUIRED")
    context_inputs = (model_metadata, artifact_digest, kv_payload_budget_mib)
    context_review = None
    if any(v is not None for v in context_inputs):
        if any(v is None for v in context_inputs):
            raise CalibrationRefusal("INCOMPLETE_CONTEXT_BUDGET_REFERENCE")
        context_review = context_budget_reference(
            binding_result, current_profile, model_metadata=model_metadata,
            artifact_digest=artifact_digest, kv_payload_budget_mib=kv_payload_budget_mib)
    decision = evaluate_resource_request(request, requirement, budget, availability)
    result = {
        "status": "CALIBRATED_CANDIDATE_REFERENCE",
        "modeled_outcome": decision.outcome,
        "host_observed_margin_floor_mib": host_floor,
        "accelerator_observed_margin_floor_mib": gpu_floor,
        "candidate_host_demand_mib": requirement.memory_mib,
        "candidate_accelerator_demand_mib": requirement.accelerator_memory_mib,
        "candidate_cpu_threads": requirement.cpu_threads,
        "requirements_established": False,
        "source_authenticated": False,
        "availability_established": False,
        "resource_reserved": False,
        "safe_to_start_inference": False,
        "permission_granted": False,
        "production_authority": False,
        "safe_actions": [],
    }
    if context_review is not None:
        result["p1_modeled_outcome"] = decision.outcome
        result["context_budget_reference"] = context_review
        fits = context_review["fits_hypothetical_kv_payload_budget"]
        result["context_budget_outcome"] = "FITS_SCENARIO" if fits else "EXCEEDS_SCENARIO"
        full_fits = context_review["fits_full_retention_fp16_payload_budget"]
        result["full_retention_budget_outcome"] = "FITS_SCENARIO" if full_fits else "EXCEEDS_SCENARIO"
        result["retention_assumption_hold"] = fits and not full_fits
        if (not fits or not full_fits) and decision.outcome == "approve":
            result["modeled_outcome"] = "defer"
    return result


def retained_observation_reference(binding_result, profile, observation):
    """Import H14-D's bounded projection as diagnostic evidence only.

    Caller labels do not establish original custody, terminal success or
    coverage. Never construct a completed TrialReference from this input.
    """
    if not match_turn(binding_result, profile):
        raise CalibrationRefusal("CURRENT_BINDING_MISMATCH")
    quantities = (
        "baseline_charge_bytes", "sampled_peak_charge_bytes",
        "sampled_incremental_charge_bytes", "kernel_lifetime_peak_bytes",
        "cpu_usage_usec_delta", "cpu_counter_interval_min_ns",
        "cpu_counter_interval_max_ns", "average_cpu_millicores_lower",
        "max_active_sample_gap_ns", "max_sample_duration_ns",
        "first_active_start_after_baseline_ns",
    )
    optional = ("kernel_peak_minus_baseline_charge_bytes",
                "average_cpu_millicores_upper")
    flags = ("model_only_measurement", "measurement_coverage_complete",
             "requirements_established", "source_authenticated",
             "permission_granted")
    expected = set(quantities + optional + flags +
                   ("measurement_scope", "kernel_peak_advanced"))
    if (type(observation) is not dict or set(observation) != expected
            or observation["measurement_scope"] != "RETAINED_OUTER_CGROUP_CHARGES"
            or any(observation[k] is not False for k in flags)
            or type(observation["kernel_peak_advanced"]) is not bool):
        raise CalibrationRefusal("INVALID_RETAINED_OBSERVATION")
    for key in quantities:
        _quantity(observation[key])
    for key in optional:
        _optional_quantity(observation[key])
    o = observation
    memory = MemoryObservation(o["baseline_charge_bytes"],
                               o["sampled_peak_charge_bytes"])
    if (memory.incremental_bytes != o["sampled_incremental_charge_bytes"]
            or o["kernel_lifetime_peak_bytes"] < memory.peak_bytes
            or o["kernel_peak_minus_baseline_charge_bytes"] != (
                o["kernel_lifetime_peak_bytes"] - memory.baseline_bytes
                if o["kernel_peak_advanced"] else None)):
        raise CalibrationRefusal("INCONSISTENT_RETAINED_MEMORY")
    lo, hi = o["cpu_counter_interval_min_ns"], o["cpu_counter_interval_max_ns"]
    numerator = o["cpu_usage_usec_delta"] * 1000000
    if (not 0 <= lo <= hi or hi == 0
            or o["average_cpu_millicores_lower"] != numerator // hi
            or o["average_cpu_millicores_upper"] != (
                (numerator + lo - 1) // lo if lo else None)
            or any(o[k] > hi for k in ("max_active_sample_gap_ns",
                "max_sample_duration_ns", "first_active_start_after_baseline_ns"))):
        raise CalibrationRefusal("INCONSISTENT_RETAINED_TIMING")
    return {
        "status": "UNKNOWN_HOLD",
        "reason": "RETAINED_OBSERVATION_ONLY",
        "host_observation": memory,
        "cpu_millicores_lower": o["average_cpu_millicores_lower"],
        "cpu_millicores_upper": o["average_cpu_millicores_upper"],
        "kernel_peak_advanced": o["kernel_peak_advanced"],
        "kernel_peak_increment_bytes": o["kernel_peak_minus_baseline_charge_bytes"],
        "max_active_sample_gap_ns": o["max_active_sample_gap_ns"],
        "max_sample_duration_ns": o["max_sample_duration_ns"],
        "accelerator_observation": None,
        "terminal_verified": False,
        "profile_provenance_verified": False,
        "measurement_coverage_complete": False,
        "requirements_established": False,
        "permission_granted": False,
        "production_authority": False,
        "safe_actions": [],
    }


def retained_audit_reference(binding_result, profile, audit):
    """Preserve H14-D's outer audit and explicit pressure disposition.

    This is a diagnostic import, not verification of original custody.
    Development pressure observation is never strict qualification.
    The legacy nested observation alone has no pressure provenance.
    """
    common = {
        "status", "accounting_scope", "samples", "outer_baseline_observed",
        "outer_baseline_current_bytes", "outer_baseline_peak_bytes",
        "host_available_mib_sampled_min", "charged_memory_sampled_max_bytes",
        "kernel_peak_reported_bytes", "cpu_usage_usec_observed_delta",
        "calibration_observation", "terminal_verified", "device_isolation_verified",
        "measurement_coverage_complete", "resource_requirements_established",
        "resource_reserved", "safe_to_start_inference", "permission_granted",
        "production_authority", "safe_actions",
    }
    if type(audit) is not dict:
        raise CalibrationRefusal("INVALID_RETAINED_AUDIT")
    resource_profile = audit.get("resource_profile", "HOSTED_FIXED_PUBLIC")
    _choice(resource_profile, ("HOSTED_FIXED_PUBLIC", "LOCAL_CHERRY_CPU_QUALIFICATION",
                               "LOCAL_CHERRY_CPU_DEVELOPMENT"))
    development = resource_profile == "LOCAL_CHERRY_CPU_DEVELOPMENT"
    expected = common | ({"resource_profile"} if resource_profile != "HOSTED_FIXED_PUBLIC" else set())
    if development:
        expected |= {"heart_pressure_qualified"}
    flags = ("terminal_verified", "device_isolation_verified", "measurement_coverage_complete",
             "resource_requirements_established", "resource_reserved", "safe_to_start_inference",
             "permission_granted", "production_authority")
    if (set(audit) != expected
            or audit["status"] != "RESOURCE_ENVELOPE_OBSERVED"
            or audit["accounting_scope"] != "RETAINED_OUTER"
            or audit["outer_baseline_observed"] is not True
            or any(audit[k] is not False for k in flags)
            or type(audit["safe_actions"]) is not list or audit["safe_actions"]
            or (development and audit["heart_pressure_qualified"] is not False)):
        raise CalibrationRefusal("INVALID_RETAINED_AUDIT")
    _quantity(audit["samples"], 121, 2)
    for k in ("outer_baseline_current_bytes", "outer_baseline_peak_bytes",
              "host_available_mib_sampled_min", "charged_memory_sampled_max_bytes",
              "kernel_peak_reported_bytes", "cpu_usage_usec_observed_delta"):
        _quantity(audit[k])
    result = retained_observation_reference(binding_result, profile, audit["calibration_observation"])
    o = audit["calibration_observation"]
    if (audit["outer_baseline_current_bytes"] != o["baseline_charge_bytes"]
            or audit["charged_memory_sampled_max_bytes"] != o["sampled_peak_charge_bytes"]
            or audit["kernel_peak_reported_bytes"] != o["kernel_lifetime_peak_bytes"]
            or audit["cpu_usage_usec_observed_delta"] != o["cpu_usage_usec_delta"]
            or not o["baseline_charge_bytes"] <= audit["outer_baseline_peak_bytes"]
                   <= o["kernel_lifetime_peak_bytes"]
            or o["kernel_peak_advanced"] != (
                o["kernel_lifetime_peak_bytes"] > audit["outer_baseline_peak_bytes"])):
        raise CalibrationRefusal("INCONSISTENT_RETAINED_AUDIT")
    result.update(resource_profile=resource_profile,
                  pressure_disposition_reference=("OBSERVATIONAL_DEVELOPMENT" if development
                                                  else "STRICT_PROFILE_REFERENCE_ONLY"),
                  heart_pressure_qualified=False,
                  original_audit_authenticated=False,
                  observed_samples=audit["samples"],
                  host_available_mib_sampled_min=audit["host_available_mib_sampled_min"],
                  kernel_lifetime_peak_bytes=o["kernel_lifetime_peak_bytes"],
                  kernel_baseline_peak_bytes=audit["outer_baseline_peak_bytes"],
                  cpu_usage_usec_delta=o["cpu_usage_usec_delta"],
                  cpu_counter_interval_min_ns=o["cpu_counter_interval_min_ns"],
                  cpu_counter_interval_max_ns=o["cpu_counter_interval_max_ns"],
                  first_active_start_after_baseline_ns=o["first_active_start_after_baseline_ns"])
    return result
