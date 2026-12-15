from dataclasses import replace, FrozenInstanceError
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts" / "forest"))
from shared_context_b6r1 import TaskContext
from model_form_routing_i1 import TurnScope, ReasoningReference, RoutingInput, recommend
from model_binding_i2 import ModelIdentity, ModelBinding, BindingRegistry, BindingEvidence, resolve_reference
from resource_calibration_i3 import (
    CalibrationProfile, MemoryObservation, TrialReference, CalibrationRefusal,
    summarize, match_turn, public_summary,
)

def digest(c):
    return "sha256:" + c * 64


class CalibrationTests(unittest.TestCase):
    def setUp(self):
        self.scope = TurnScope(TaskContext("owner", "bristlecone", None,
                              "task", "context", 1, "INTERACTIVE"), "turn")
        route = recommend(RoutingInput(self.scope, "big",
                                      ReasoningReference(self.scope, "deep", "explicit")))
        identity = ModelIdentity("fixture:big", digest("a"), "ollama",
                                 "runtime", "0.0.1", digest("b"))
        self.binding = ModelBinding("big-binding", "big", identity, digest("c"), 4096, 256)
        registry = BindingRegistry("owner", "bristlecone", 1, (self.binding,))
        evidence = BindingEvidence(self.scope, self.binding, "fixture", "obs",
                                   True, ("chat",), 8192)
        self.result = resolve_reference(route, registry, required_features=("chat",), evidence=evidence)
        self.profile = CalibrationProfile(self.binding, "machine", "boot", digest("d"),
                         "scope", "device-a", digest("e"), digest("f"), "deep",
                         "warm", 1024, 4)
        self.trial = TrialReference(self.profile, "trial-a", "observer", "complete",
                          True, MemoryObservation(100, 301), MemoryObservation(50, 250),
                          10, 20, 30, 32)

    def test_incremental_is_not_peak(self):
        s = summarize(self.profile, (self.trial,))
        self.assertEqual((s.host_peak_bytes, s.host_incremental_bytes), (301, 201))
        self.assertEqual((s.accelerator_peak_bytes, s.accelerator_incremental_bytes), (250, 200))

    def test_max_of_per_trial_deltas_not_difference_of_maxima(self):
        second = replace(self.trial, trial_id="trial-b", host=MemoryObservation(1000, 1100))
        s = summarize(self.profile, (self.trial, second))
        self.assertEqual((s.host_peak_bytes, s.host_incremental_bytes), (1100, 201))

    def test_unknown_propagates_per_dimension(self):
        second = replace(self.trial, trial_id="trial-b", host=MemoryObservation(None, 900))
        s = summarize(self.profile, (self.trial, second))
        self.assertEqual(s.host_peak_bytes, 900)
        self.assertIsNone(s.host_incremental_bytes)
        self.assertEqual(s.accelerator_incremental_bytes, 200)

    def test_missing_peak_not_partial_maximum(self):
        second = replace(self.trial, trial_id="trial-b", host=MemoryObservation(100, None))
        s = summarize(self.profile, (self.trial, second))
        self.assertIsNone(s.host_peak_bytes)
        self.assertIsNone(s.host_incremental_bytes)

    def test_zero_observed_delta_distinct_from_unknown(self):
        self.assertEqual(MemoryObservation(10, 10).incremental_bytes, 0)
        self.assertIsNone(MemoryObservation(10, None).incremental_bytes)

    def test_no_device_target_does_not_prove_zero_vram(self):
        p = replace(self.profile, accelerator_id=None)
        t = replace(self.trial, profile=p, accelerator=None)
        self.assertIsNone(summarize(p, (t,)).accelerator_incremental_bytes)

    def test_unbound_accelerator_refused(self):
        with self.assertRaises(CalibrationRefusal):
            replace(self.trial, profile=replace(self.profile, accelerator_id=None))

    def test_mixed_profiles_refused(self):
        for changes in ({"machine_id": "other"}, {"boot_id": "other"},
                        {"hardware_digest": digest("1")}, {"measurement_scope_id": "other"},
                        {"accelerator_id": "other"}, {"workload_digest": digest("1")},
                        {"baseline_state_digest": digest("1")}, {"reasoning_mode": "light"},
                        {"residency": "cold"}, {"prompt_tokens": 2048},
                        {"cpu_thread_limit": 8},
                        {"binding": replace(self.binding, config_digest=digest("1"))}):
            with self.subTest(changes=changes), self.assertRaisesRegex(CalibrationRefusal, "PROFILE_MISMATCH"):
                summarize(self.profile, (replace(self.trial, profile=replace(self.profile, **changes)),))

    def test_duplicate_trial_refused(self):
        with self.assertRaisesRegex(CalibrationRefusal, "DUPLICATE_TRIAL"):
            summarize(self.profile, (self.trial, self.trial))

    def test_cold_and_warm_counts(self):
        p = replace(self.profile, residency="cold")
        t = replace(self.trial, profile=p)
        self.assertEqual(summarize(p, (t,)).reason, "OBSERVED_REFERENCE_ONLY")
        with self.assertRaisesRegex(CalibrationRefusal, "COLD_TRIAL_COUNT"):
            summarize(p, (t, replace(t, trial_id="trial-b")))
        with self.assertRaisesRegex(CalibrationRefusal, "WARM_TRIAL_COUNT"):
            summarize(self.profile, tuple(replace(self.trial, trial_id="trial-"+str(i)) for i in range(4)))

    def test_incomplete_campaign_not_cherry_picked(self):
        second = replace(self.trial, trial_id="trial-b", outcome="incomplete",
                         completion_ns=None)
        s = summarize(self.profile, (self.trial, second))
        self.assertEqual(s.reason, "INCOMPLETE_CAMPAIGN")
        self.assertIsNone(s.host_peak_bytes)

    def test_incomplete_coverage_invalidates_summary(self):
        s = summarize(self.profile, (replace(self.trial, coverage_complete=False),))
        self.assertEqual(s.reason, "INCOMPLETE_CAMPAIGN")

    def test_invalid_measurements_refused(self):
        for baseline, peak in ((20, 10), (-1, 10), (True, 10), (0, 2**63), (1.5, 2)):
            with self.assertRaises(CalibrationRefusal):
                MemoryObservation(baseline, peak)

    def test_invalid_timing_and_output_refused(self):
        for changes in ({"first_content_ns": 31}, {"load_ns": 31},
                        {"completion_ns": -1}, {"generated_tokens": 257},
                        {"outcome": "refused"}, {"coverage_complete": 1}):
            with self.assertRaises(CalibrationRefusal):
                replace(self.trial, **changes)

    def test_context_bounds(self):
        with self.assertRaises(CalibrationRefusal):
            replace(self.profile, prompt_tokens=4000)
        with self.assertRaises(CalibrationRefusal):
            replace(self.profile, cpu_thread_limit=True)

    def test_exact_turn_match_and_reasoning(self):
        self.assertTrue(match_turn(self.result, self.profile))
        self.assertFalse(match_turn(self.result, replace(self.profile, reasoning_mode="normal")))
        self.assertFalse(match_turn(self.result, replace(self.profile,
                       binding=replace(self.binding, config_digest=digest("1")))))

    def test_unresolved_or_forged_binding_refused(self):
        missing = resolve_reference(self.result.recommendation, self.result.registry,
                                    required_features=("chat",))
        self.assertFalse(match_turn(missing, self.profile))
        with self.assertRaises(CalibrationRefusal):
            match_turn(replace(missing, binding=self.binding), self.profile)

    def test_public_summary_rounds_up_not_down(self):
        t = replace(self.trial, host=MemoryObservation(0, 1048577))
        p = public_summary(summarize(self.profile, (t,)))
        self.assertEqual(p["hostObservedPeakMiB"], 2)
        self.assertEqual(p["hostObservedIncrementalMiB"], 2)
        self.assertIsNone(p["hostRequirementMiB"])

    def test_no_authority_or_inferred_requirement(self):
        s = summarize(self.profile, (self.trial,))
        p = public_summary(s)
        self.assertEqual(p["status"], "UNKNOWN_HOLD")
        for field in ("requirementsEstablished", "availabilityEstablished", "resourceReserved",
                      "sourceAuthenticated", "permissionGranted", "productionAuthority",
                      "modelExecutionPermitted"):
            self.assertFalse(p[field])
        self.assertIsNone(p["cpuRequirementThreads"])
        self.assertIsNone(p["acceleratorRequirementMiB"])
        self.assertNotIn("machine", str(p))
        self.assertNotIn("fixture:big", str(p))
        self.assertEqual(p["safeActions"], [])

    def test_forged_summary_refused_and_immutable(self):
        s = summarize(self.profile, (self.trial,))
        with self.assertRaises(CalibrationRefusal):
            public_summary(replace(s, host_peak_bytes=1))
        with self.assertRaises(FrozenInstanceError):
            s.host_peak_bytes = 1


class ResidencyBudgetTests(unittest.TestCase):
    def setUp(self):
        fixture = CalibrationTests()
        fixture.setUp()
        self.result, self.warm_profile = fixture.result, fixture.profile
        self.cold_profile = replace(self.warm_profile, residency="cold",
                                    baseline_state_digest=digest("1"))
        self.warm_trial = replace(fixture.trial, host=MemoryObservation(2048*1048576, 2304*1048576),
                                  accelerator=MemoryObservation(512*1048576, 640*1048576))
        self.cold_trial = replace(fixture.trial, profile=self.cold_profile, trial_id="cold-trial",
                                  host=MemoryObservation(0, 2304*1048576),
                                  accelerator=MemoryObservation(0, 640*1048576))
        self.cold = summarize(self.cold_profile, (self.cold_trial,))
        self.warm = summarize(self.warm_profile, (self.warm_trial,))

    def evaluate(self, profile=None, **changes):
        from resource_calibration_i3 import residency_budget_reference
        args = {"cold": self.cold, "warm": self.warm, **changes}
        return residency_budget_reference(self.result, profile or self.warm_profile, **args)

    def test_select_same_baseline_only_no_credit(self):
        for profile, host, gpu in ((self.warm_profile, 256, 128),
                                   (self.cold_profile, 2304, 640)):
            out = self.evaluate(profile)
            self.assertTrue(out["matchingCampaignReference"])
            self.assertEqual(out["selectedHostObservedIncrementalMiB"], host)
            self.assertEqual(out["selectedAcceleratorObservedIncrementalMiB"], gpu)
            self.assertEqual(out["coldHostObservedIncrementalMiB"], 2304)
            self.assertEqual(out["warmHostObservedIncrementalMiB"], 256)
            for key in ("hostRequirementMiB", "acceleratorRequirementMiB", "cpuRequirementThreads"):
                self.assertIsNone(out[key])
            for key in ("actualResidencyVerified", "freshnessVerified", "sourceAuthenticated",
                        "requirementsEstablished", "availabilityEstablished", "resourceReserved",
                        "safeToStartInference", "permissionGranted", "productionAuthority"):
                self.assertIs(out[key], False)
            self.assertEqual(out["safeActions"], [])
            self.assertEqual(out["status"], "UNKNOWN_HOLD")
            self.assertNotIn("fixture:big", str(out))

    def test_no_fallback_to_other_residency_or_old_baseline(self):
        for profile, overrides, reason in (
            (self.warm_profile, {"warm": None}, "MATCHING_CAMPAIGN_MISSING"),
            (self.cold_profile, {"cold": None}, "MATCHING_CAMPAIGN_MISSING"),
            (replace(self.warm_profile, baseline_state_digest=digest("2")), {},
             "BASELINE_REFERENCE_CHANGED"),
        ):
            out = self.evaluate(profile, **overrides)
            self.assertEqual(out["reason"], reason)
            self.assertFalse(out["matchingCampaignReference"])
            self.assertIsNone(out["selectedHostObservedIncrementalMiB"])

    def test_cold_only_allowed_without_fake_warm(self):
        out = self.evaluate(self.cold_profile, warm=None)
        self.assertEqual(out["selectedHostObservedIncrementalMiB"], 2304)
        self.assertIsNone(out["warmHostObservedIncrementalMiB"])

    def test_mixed_config_workload_and_hardware_refused(self):
        for change in ({"machine_id": "other"}, {"boot_id": "other"},
                       {"hardware_digest": digest("1")}, {"measurement_scope_id": "different"},
                       {"accelerator_id": "different"}, {"workload_digest": digest("1")},
                       {"prompt_tokens": 1025}, {"cpu_thread_limit": 5},
                       {"binding": replace(self.warm_profile.binding, config_digest=digest("1"))}):
            profile = replace(self.warm_profile, **change)
            bad = summarize(profile, (replace(self.warm_trial, profile=profile),))
            with self.assertRaisesRegex(CalibrationRefusal, "WORKLOAD_REFERENCE_MISMATCH"):
                self.evaluate(warm=bad)

    def test_forged_label_duplicate_and_baseline_refused(self):
        with self.assertRaisesRegex(CalibrationRefusal, "INVALID_SUMMARY"):
            self.evaluate(warm=replace(self.warm, host_incremental_bytes=1))
        with self.assertRaisesRegex(CalibrationRefusal, "RESIDENCY_LABEL_MISMATCH"):
            self.evaluate(warm=self.cold)
        duplicate = summarize(self.warm_profile, (replace(self.warm_trial,
                                                           trial_id=self.cold_trial.trial_id),))
        with self.assertRaisesRegex(CalibrationRefusal, "DUPLICATE_TRIAL"):
            self.evaluate(warm=duplicate)
        same = replace(self.cold_profile, baseline_state_digest=self.warm_profile.baseline_state_digest)
        with self.assertRaisesRegex(CalibrationRefusal, "BASELINE_REFERENCE_NOT_DISTINCT"):
            self.evaluate(cold=summarize(same, (replace(self.cold_trial, profile=same),)))

    def test_unknown_incomplete_zero_and_warm_higher(self):
        incomplete = summarize(self.warm_profile, (replace(self.warm_trial, coverage_complete=False),))
        out = self.evaluate(warm=incomplete)
        self.assertEqual(out["reason"], "INCOMPLETE_CAMPAIGN")
        self.assertIsNone(out["selectedHostObservedIncrementalMiB"])
        unknown = summarize(self.warm_profile, (replace(self.warm_trial, host=MemoryObservation(None, 42),
                                                         accelerator=MemoryObservation(10, 10)),))
        out = self.evaluate(warm=unknown)
        self.assertIsNone(out["selectedHostObservedIncrementalMiB"])
        self.assertEqual(out["selectedAcceleratorObservedIncrementalMiB"], 0)
        self.assertIsNone(out["acceleratorRequirementMiB"])
        higher = summarize(self.warm_profile, (replace(self.warm_trial,
                                                       host=MemoryObservation(0, 3000*1048576)),))
        self.assertEqual(self.evaluate(warm=higher)["selectedHostObservedIncrementalMiB"], 3000)

    def test_mismatched_current_binding_refused(self):
        with self.assertRaisesRegex(CalibrationRefusal, "CURRENT_BINDING_MISMATCH"):
            self.evaluate(replace(self.warm_profile, reasoning_mode="light"))


class CalibratedCandidateTests(unittest.TestCase):
    def setUp(self):
        from resource_governor_p1 import ResourceRequest, ResourceRequirement, ResourceBudget, ResourceAvailability
        from resource_calibration_i3 import evaluate_calibrated_candidate
        fixture = CalibrationTests()
        fixture.setUp()
        self.result, self.profile = fixture.result, fixture.profile
        self.trial = replace(fixture.trial, host=MemoryObservation(0, 1024*1048576+1),
                             accelerator=MemoryObservation(0, 512*1048576+1))
        self.campaign = summarize(self.profile, (self.trial,))
        self.request = ResourceRequest("task", "context", "big", "deep", "interactive", "heart")
        self.requirement = ResourceRequirement(self.request, "independent-reference", 1281, 641, 2)
        self.budget = ResourceBudget("explicit", 2048, 1024, 4)
        self.available = ResourceAvailability("net-capacity", 1500, 800, 4)
        self.evaluate_fn = evaluate_calibrated_candidate

    def evaluate(self, **changes):
        args = dict(campaign=self.campaign, request=self.request,
                    requirement=self.requirement, budget=self.budget,
                    availability=self.available, host_margin_mib=256,
                    accelerator_margin_mib=128)
        args.update(changes)
        return self.evaluate_fn(self.result, self.profile, **args)

    def test_exact_profile_rounded_observed_margin_and_p1_fit(self):
        r = self.evaluate()
        self.assertEqual(r["modeled_outcome"], "approve")
        self.assertEqual(r["host_observed_margin_floor_mib"], 1281)
        self.assertEqual(r["accelerator_observed_margin_floor_mib"], 641)
        self.assertEqual(r["safe_actions"], [])
        for key in ("requirements_established", "source_authenticated", "availability_established",
                    "resource_reserved", "safe_to_start_inference", "permission_granted", "production_authority"):
            self.assertIs(r[key], False)

    def test_unknown_or_understated_independent_demand_refused(self):
        for changes in (dict(memory_mib=1280), dict(accelerator_memory_mib=640),
                        dict(memory_mib=None), dict(accelerator_memory_mib=None)):
            with self.assertRaisesRegex(CalibrationRefusal, "CANDIDATE_BELOW_OBSERVED_MARGIN"):
                self.evaluate(requirement=replace(self.requirement, **changes))
        with self.assertRaises(CalibrationRefusal):
            self.evaluate(host_margin_mib=0)
        with self.assertRaisesRegex(CalibrationRefusal, "CPU_CANDIDATE_UNESTABLISHED"):
            self.evaluate(requirement=replace(self.requirement, cpu_threads=5))

    def test_p1_preserves_explicit_budget_and_capacity(self):
        self.assertEqual(self.evaluate(availability=replace(self.available, accelerator_memory_mib=640))
                         ["modeled_outcome"], "defer")
        self.assertEqual(self.evaluate(budget=replace(self.budget, memory_mib=1280))
                         ["modeled_outcome"], "deny")
        with self.assertRaisesRegex(CalibrationRefusal, "EXPLICIT_CANDIDATE_BUDGET_REQUIRED"):
            self.evaluate(budget=replace(self.budget, accelerator_memory_mib=None))

    def test_no_reuse_of_changed_baseline_or_incomplete_calibration(self):
        profile = replace(self.profile, baseline_state_digest=digest("1"))
        changed = summarize(profile, (replace(self.trial, profile=profile),))
        with self.assertRaisesRegex(CalibrationRefusal, "PROFILE_MISMATCH"):
            self.evaluate(campaign=changed)
        incomplete = summarize(self.profile, (replace(self.trial, accelerator=None),))
        with self.assertRaisesRegex(CalibrationRefusal, "INCOMPLETE_MEMORY_CALIBRATION"):
            self.evaluate(campaign=incomplete)
        with self.assertRaisesRegex(CalibrationRefusal, "INVALID_CALIBRATED_CANDIDATE"):
            self.evaluate(campaign=replace(self.campaign, host_incremental_bytes=1))

    def test_frozen_request_scope_and_reasoning_preserved(self):
        req = replace(self.request, reasoning_mode="light")
        with self.assertRaisesRegex(CalibrationRefusal, "CANDIDATE_SCOPE_MISMATCH"):
            self.evaluate(request=req, requirement=replace(self.requirement, request=req))


    def context_inputs(self, budget=84):
        import json
        info = {"general.architecture": "gemma4"}
        info.update({"gemma4."+k: v for k, v in {
            "block_count": 42, "attention.head_count": 8,
            "attention.head_count_kv": 2,
            "attention.key_length": 512, "attention.value_length": 512,
            "attention.key_length_swa": 256, "attention.value_length_swa": 256,
            "attention.sliding_window": 512,
            "attention.sliding_window_pattern": ([True]*5+[False])*7,
            "attention.shared_kv_layers": 18, "context_length": 131072,
        }.items()})
        return dict(model_metadata=json.dumps({"model_info": info,
                    "template": "PRIVATE_MARKER"}).encode(),
                    artifact_digest=self.profile.binding.identity.artifact_digest,
                    kv_payload_budget_mib=budget)

    def test_context_review_uses_frozen_context_without_double_counting(self):
        r = self.evaluate(**self.context_inputs(224))
        c = r["context_budget_reference"]
        self.assertEqual(r["modeled_outcome"], "approve")
        self.assertEqual(r["p1_modeled_outcome"], "approve")
        self.assertEqual(r["context_budget_outcome"], "FITS_SCENARIO")
        self.assertEqual((c["context_tokens"], c["output_tokens"], c["prompt_tokens"]),
                         (4096, 256, 1024))
        self.assertEqual(c["kv_payload_bytes"], 84*1048576)
        self.assertEqual(c["full_context_retention_fp16_payload_bytes"], 224*1048576)
        self.assertEqual(c["max_tokens_within_hypothetical_kv_budget"], 13056)
        self.assertEqual(c["max_tokens_within_full_retention_fp16_budget"], 4096)
        self.assertTrue(c["fits_full_retention_fp16_payload_budget"])
        self.assertFalse(r["retention_assumption_hold"])
        self.assertEqual(r["host_observed_margin_floor_mib"], 1281)
        self.assertEqual(r["accelerator_observed_margin_floor_mib"], 641)
        self.assertEqual(c["physical_memory_credit_bytes"], 0)
        self.assertNotIn("PRIVATE_MARKER", str(r))
        self.assertNotIn(self.profile.binding.identity.artifact_digest, str(r))
        for key in ("model_identity_verified", "actual_cache_allocation_verified",
                    "runtime_context_changed", "safe_to_start_inference", "permission_granted"):
            self.assertIs(c[key], False)
        self.assertFalse(r["resource_reserved"])

    def test_logical_fit_alone_cannot_promote_unverified_retention(self):
        for budget in (84, 223):
            r = self.evaluate(**self.context_inputs(budget))
            self.assertEqual(r["p1_modeled_outcome"], "approve")
            self.assertEqual(r["modeled_outcome"], "defer")
            self.assertEqual(r["context_budget_outcome"], "FITS_SCENARIO")
            self.assertEqual(r["full_retention_budget_outcome"], "EXCEEDS_SCENARIO")
            self.assertTrue(r["retention_assumption_hold"])
            self.assertFalse(r["context_budget_reference"]["actual_sliding_retention_verified"])
        r = self.evaluate(**self.context_inputs(224))
        self.assertEqual(r["modeled_outcome"], "approve")
        self.assertFalse(r["retention_assumption_hold"])

    def test_context_budget_can_only_defer_never_promote_p1(self):
        r = self.evaluate(**self.context_inputs(83))
        self.assertEqual(r["modeled_outcome"], "defer")
        self.assertEqual(r["p1_modeled_outcome"], "approve")
        self.assertEqual(r["context_budget_outcome"], "EXCEEDS_SCENARIO")
        self.assertEqual(r["context_budget_reference"]["context_tokens"], 4096)
        for budget in (83, 84):
            for expected, changes in (
                ("deny", dict(budget=replace(self.budget, memory_mib=1280))),
                ("defer", dict(availability=replace(self.available, memory_mib=1280))),
            ):
                self.assertEqual(self.evaluate(**self.context_inputs(budget), **changes)
                                 ["modeled_outcome"], expected)
        self.assertNotIn("context_budget_reference", self.evaluate())

    def test_context_review_refuses_partial_wrong_or_unsupported_inputs(self):
        import json
        for key in ("model_metadata", "artifact_digest", "kv_payload_budget_mib"):
            args = self.context_inputs()
            del args[key]
            with self.subTest(missing=key), self.assertRaisesRegex(
                    CalibrationRefusal, "INCOMPLETE_CONTEXT_BUDGET_REFERENCE"):
                self.evaluate(**args)
        args = self.context_inputs()
        with self.assertRaisesRegex(CalibrationRefusal, "CONTEXT_ARTIFACT_REFERENCE_MISMATCH"):
            self.evaluate(**dict(args, artifact_digest=digest("2")))
        data = json.loads(args["model_metadata"])
        data["model_info"]["gemma4.context_length"] = 2048
        for metadata in (b"{}", json.dumps(data).encode(), b'{"model_info":NaN}'):
            with self.assertRaisesRegex(CalibrationRefusal, "CONTEXT_METADATA_UNAVAILABLE"):
                self.evaluate(**dict(args, model_metadata=metadata))
        for budget in (True, 0, -1):
            with self.assertRaises(CalibrationRefusal):
                self.evaluate(**dict(args, kv_payload_budget_mib=budget))

    def test_context_fit_cannot_replace_exact_calibration_or_independent_demand(self):
        args = self.context_inputs()
        with self.assertRaisesRegex(CalibrationRefusal, "CANDIDATE_BELOW_OBSERVED_MARGIN"):
            self.evaluate(**args, requirement=replace(self.requirement, memory_mib=1280))
        changed = replace(self.profile, binding=replace(self.profile.binding, context_tokens=8192))
        campaign = summarize(changed, (replace(self.trial, profile=changed),))
        with self.assertRaisesRegex(CalibrationRefusal, "PROFILE_MISMATCH"):
            self.evaluate(**args, campaign=campaign)
        incomplete = summarize(self.profile, (replace(self.trial, accelerator=None),))
        with self.assertRaisesRegex(CalibrationRefusal, "INCOMPLETE_MEMORY_CALIBRATION"):
            self.evaluate(**args, campaign=incomplete)



class RetainedObservationTests(unittest.TestCase):
    def setUp(self):
        fixture = CalibrationTests()
        fixture.setUp()
        self.result, self.profile = fixture.result, fixture.profile
        self.observation = dict(
            measurement_scope="RETAINED_OUTER_CGROUP_CHARGES",
            baseline_charge_bytes=100, sampled_peak_charge_bytes=301,
            sampled_incremental_charge_bytes=201, kernel_lifetime_peak_bytes=400,
            kernel_peak_advanced=True, kernel_peak_minus_baseline_charge_bytes=300,
            cpu_usage_usec_delta=190, cpu_counter_interval_min_ns=350,
            cpu_counter_interval_max_ns=490,
            average_cpu_millicores_lower=190000000//490,
            average_cpu_millicores_upper=(190000000+349)//350,
            max_active_sample_gap_ns=100, max_sample_duration_ns=100,
            first_active_start_after_baseline_ns=150,
            model_only_measurement=False, measurement_coverage_complete=False,
            requirements_established=False, source_authenticated=False,
            permission_granted=False)

    def evaluate(self, **changes):
        from resource_calibration_i3 import retained_observation_reference
        return retained_observation_reference(
            self.result, self.profile, dict(self.observation, **changes))

    def test_retained_observation_is_not_campaign(self):
        r = self.evaluate()
        self.assertEqual(r["host_observation"], MemoryObservation(100, 301))
        self.assertEqual(r["host_observation"].incremental_bytes, 201)
        self.assertEqual(r["kernel_peak_increment_bytes"], 300)
        self.assertEqual(r["cpu_millicores_lower"], 190000000//490)
        self.assertEqual(r["status"], "UNKNOWN_HOLD")
        self.assertIsNone(r["accelerator_observation"])
        for k in ("terminal_verified", "profile_provenance_verified",
                  "measurement_coverage_complete", "requirements_established",
                  "permission_granted", "production_authority"):
            self.assertIs(r[k], False)
        self.assertEqual(r["safe_actions"], [])
        with self.assertRaises(CalibrationRefusal):
            summarize(self.profile, (r,))

    def test_inherited_peak_and_unbounded_upper(self):
        r = self.evaluate(kernel_peak_advanced=False,
                          kernel_peak_minus_baseline_charge_bytes=None,
                          cpu_counter_interval_min_ns=0,
                          average_cpu_millicores_upper=None)
        self.assertIsNone(r["kernel_peak_increment_bytes"])
        self.assertIsNone(r["cpu_millicores_upper"])
        self.assertEqual(r["host_observation"].incremental_bytes, 201)

    def test_refuses_malformed_or_promoted_observations(self):
        for changes in (
            dict(measurement_scope="DIRECT"), dict(permission_granted=True),
            dict(measurement_coverage_complete=True), dict(extra=1),
            dict(sampled_incremental_charge_bytes=200),
            dict(kernel_lifetime_peak_bytes=300),
            dict(kernel_peak_advanced=False),
            dict(cpu_counter_interval_max_ns=0),
            dict(cpu_counter_interval_min_ns=491),
            dict(average_cpu_millicores_upper=1),
            dict(max_sample_duration_ns=491),
            dict(cpu_usage_usec_delta=True),
        ):
            with self.subTest(changes=changes), self.assertRaises(CalibrationRefusal):
                self.evaluate(**changes)

    def test_binding_mismatch_and_missing_field(self):
        from resource_calibration_i3 import retained_observation_reference
        with self.assertRaisesRegex(CalibrationRefusal, "CURRENT_BINDING_MISMATCH"):
            retained_observation_reference(self.result,
                replace(self.profile, reasoning_mode="light"), self.observation)
        observation = dict(self.observation)
        del observation["cpu_usage_usec_delta"]
        with self.assertRaises(CalibrationRefusal):
            retained_observation_reference(self.result, self.profile, observation)



    def audit(self, resource_profile=None):
        audit = dict(status="RESOURCE_ENVELOPE_OBSERVED",
            accounting_scope="RETAINED_OUTER", samples=2,
            outer_baseline_observed=True, outer_baseline_current_bytes=100,
            outer_baseline_peak_bytes=200, host_available_mib_sampled_min=4096,
            charged_memory_sampled_max_bytes=301, kernel_peak_reported_bytes=400,
            cpu_usage_usec_observed_delta=190, calibration_observation=dict(self.observation),
            terminal_verified=False, device_isolation_verified=False,
            measurement_coverage_complete=False, resource_requirements_established=False,
            resource_reserved=False, safe_to_start_inference=False, permission_granted=False,
            production_authority=False, safe_actions=[])
        if resource_profile is not None:
            audit["resource_profile"] = resource_profile
        if resource_profile == "LOCAL_CHERRY_CPU_DEVELOPMENT":
            audit["heart_pressure_qualified"] = False
        return audit

    def import_audit(self, audit):
        from resource_calibration_i3 import retained_audit_reference
        return retained_audit_reference(self.result, self.profile, audit)

    def test_development_disposition_preserved_without_qualification(self):
        r = self.import_audit(self.audit("LOCAL_CHERRY_CPU_DEVELOPMENT"))
        self.assertEqual(r["pressure_disposition_reference"], "OBSERVATIONAL_DEVELOPMENT")
        self.assertEqual(r["resource_profile"], "LOCAL_CHERRY_CPU_DEVELOPMENT")
        self.assertEqual(r["host_observation"].incremental_bytes, 201)
        self.assertEqual(r["kernel_baseline_peak_bytes"], 200)
        self.assertEqual(r["kernel_lifetime_peak_bytes"], 400)
        self.assertEqual(r["cpu_usage_usec_delta"], 190)
        self.assertEqual(r["observed_samples"], 2)
        self.assertEqual(r["status"], "UNKNOWN_HOLD")
        for k in ("heart_pressure_qualified", "original_audit_authenticated",
                  "terminal_verified", "requirements_established", "permission_granted"):
            self.assertIs(r[k], False)

    def test_strict_profile_labels_are_only_references(self):
        for label, expected in ((None, "HOSTED_FIXED_PUBLIC"),
                                ("LOCAL_CHERRY_CPU_QUALIFICATION", "LOCAL_CHERRY_CPU_QUALIFICATION")):
            r = self.import_audit(self.audit(label))
            self.assertEqual(r["resource_profile"], expected)
            self.assertEqual(r["pressure_disposition_reference"], "STRICT_PROFILE_REFERENCE_ONLY")
            self.assertFalse(r["heart_pressure_qualified"])

    def test_outer_crosschecks_and_profile_flags_refuse(self):
        for changes in (
            dict(heart_pressure_qualified=True), dict(resource_profile="LOCAL_CHERRY_CPU_QUALIFICATION"),
            dict(terminal_verified=True), dict(samples=1), dict(accounting_scope="DIRECT"),
            dict(outer_baseline_peak_bytes=99), dict(outer_baseline_peak_bytes=400),
            dict(charged_memory_sampled_max_bytes=302), dict(kernel_peak_reported_bytes=401),
            dict(cpu_usage_usec_observed_delta=191), dict(safe_actions=["SEND"]),
        ):
            with self.subTest(changes=changes), self.assertRaises(CalibrationRefusal):
                self.import_audit(dict(self.audit("LOCAL_CHERRY_CPU_DEVELOPMENT"), **changes))
        audit = self.audit("LOCAL_CHERRY_CPU_DEVELOPMENT")
        del audit["heart_pressure_qualified"]
        with self.assertRaises(CalibrationRefusal):
            self.import_audit(audit)


    def test_actual_h14d_producer_contract_all_retained_profiles(self):
        # Exercise the existing producer rather than a hand-built audit.
        from test_h14d_resource_witness import ResourceWitnessTests
        import h14d_resource_witness as witness
        source = ResourceWitnessTests()
        source.setUp()
        for label in (witness.HOSTED_PROFILE, witness.LOCAL_PROFILE,
                      witness.DEVELOPMENT_PROFILE):
            baseline = source.outer_baseline()
            parent, active, final = source.parent, source.active, source.final
            if label == witness.DEVELOPMENT_PROFILE:
                parent = replace(parent, host_pressure=((1,50,100,100),(1,20,30,50)))
                baseline = replace(baseline, host_pressure=((2,60,110,110),(2,30,40,60)))
                active = replace(active, host_pressure=((5,70,120,200),(3,40,50,100)))
                final = replace(final, host_pressure=((6,80,130,300),(4,50,60,200)))
            with self.subTest(profile=label):
                audit = witness.evaluate(parent, (active, final),
                    selected=(0,1), launch_ns=200, expected_leaf=(1,11),
                    scope="RETAINED_OUTER", baseline=baseline, profile=label)
                r = self.import_audit(audit)
                self.assertEqual(r["resource_profile"], label)
                self.assertEqual(r["host_observation"].incremental_bytes, 12*1048576)
                self.assertEqual(r["kernel_peak_increment_bytes"], 28*1048576)
                self.assertEqual(r["cpu_usage_usec_delta"], 190)
                self.assertEqual(r["observed_samples"], 2)
                self.assertFalse(r["heart_pressure_qualified"])
                self.assertFalse(r["original_audit_authenticated"])
                self.assertFalse(r["requirements_established"])


if __name__ == "__main__":
    unittest.main()
