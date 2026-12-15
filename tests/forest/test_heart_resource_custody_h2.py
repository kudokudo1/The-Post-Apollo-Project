from dataclasses import replace
from pathlib import Path
import sys
import threading
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts" / "forest"))
import heart_resource_custody_h2 as H
from test_heart_dispatch_reference_h1 import fixture
from resource_governor_p1 import ResourceAvailability


def reference(s):
    scope = s.binding.recommendation.original.scope
    return H.AttemptRef(scope.context, scope.turn_id, s.operation_id, s.attempt_id,
                        s.binding.binding, s.settings)


def claim(c, s=None):
    s = fixture() if s is None else s
    return c.claim_reference(s, replace(s, captured_ns=s.captured_ns+100),
                             now_ns=s.captured_ns+200)


def release(s, **changes):
    obs = H.ReleaseReference(reference(s), "clock", 500,
                             ResourceAvailability("available", 64, 0, 1), False)
    return replace(obs, **changes)


class CustodyTests(unittest.TestCase):
    def setUp(self):
        self.c = H.ResourceCustody()
        self.s = fixture()

    def terminal(self, outcome="COMMITTED"):
        return self.c.observe_terminal_reference(reference(self.s),
                                                 outcome=outcome, clock_domain="clock", observed_ns=400)

    def test_claim_and_separate_release(self):
        self.assertEqual(claim(self.c, self.s), "REFERENCE_HELD")
        self.assertEqual(self.c.account_release_reference(release(self.s), now_ns=600),
                         "TERMINAL_REQUIRED_HOLD")
        self.assertEqual(self.terminal(), "TERMINAL_REFERENCE_HELD")
        self.assertTrue(self.c.status()["fixture_slot_occupied"])
        self.assertEqual(self.c.account_release_reference(release(self.s), now_ns=600),
                         "REFERENCE_RELEASED")
        self.assertFalse(self.c.status()["fixture_slot_occupied"])
        self.assertEqual(self.c.status()["status"], "IDLE")

    def test_h1_is_recomputed(self):
        changed = replace(self.s, availability=replace(self.s.availability, memory_mib=1))
        self.assertEqual(claim(self.c, changed), "DISPATCH_REFERENCE_HOLD")
        self.assertFalse(self.c.status()["fixture_slot_occupied"])
        self.assertEqual(claim(self.c, self.s), "REFERENCE_HELD")

    def test_one_slot_under_concurrency(self):
        for _ in range(16):
            c = H.ResourceCustody()
            barrier = threading.Barrier(8)
            results = []
            def worker():
                barrier.wait(timeout=3)
                results.append(claim(c))
            workers = [threading.Thread(target=worker) for _ in range(8)]
            for t in workers:
                t.start()
            for t in workers:
                t.join(5)
                self.assertFalse(t.is_alive())
            self.assertEqual(results.count("REFERENCE_HELD"), 1)
            self.assertEqual(results.count("SLOT_OCCUPIED"), 7)

    def test_unknown_is_sticky(self):
        claim(self.c, self.s)
        self.assertEqual(self.terminal("UNKNOWN"), "UNKNOWN_HOLD")
        self.assertEqual(self.terminal("COMMITTED"), "UNKNOWN_HOLD")
        self.assertEqual(self.c.account_release_reference(release(self.s), now_ns=600),
                         "TERMINAL_REQUIRED_HOLD")
        self.assertEqual(claim(self.c), "SLOT_OCCUPIED")

    def test_duplicate_terminal_holds(self):
        claim(self.c, self.s)
        self.terminal()
        self.assertEqual(self.terminal("FAILED"), "UNKNOWN_HOLD")

    def test_exact_attempt_and_context_required(self):
        claim(self.c, self.s)
        a = reference(self.s)
        for other in (replace(a, operation_id="other"), replace(a, attempt_id="other"),
                      replace(a, turn_id="other"),
                      replace(a, context=replace(a.context, generation=2))):
            with self.assertRaisesRegex(H.CustodyRefusal, "ATTEMPT_MISMATCH"):
                self.c.observe_terminal_reference(other, outcome="FAILED", clock_domain="clock", observed_ns=400)
            with self.assertRaisesRegex(H.CustodyRefusal, "ATTEMPT_MISMATCH"):
                self.c.account_release_reference(release(self.s, attempt=other), now_ns=600)
        self.assertTrue(self.c.status()["fixture_slot_occupied"])

    def test_stop_and_transport_closure_are_not_terminal(self):
        claim(self.c, self.s)
        for outcome in ("STOP", "EOF", "COMMIT_ENTRY", "COMPLETE", True):
            with self.assertRaisesRegex(H.CustodyRefusal, "INVALID_TERMINAL_REFERENCE"):
                self.terminal(outcome)
        self.assertEqual(self.c.status()["status"], "REFERENCE_HELD")

    def test_release_time_refusals(self):
        claim(self.c, self.s)
        self.assertEqual(self.c.observe_terminal_reference(reference(self.s),
                         outcome="FAILED", clock_domain="clock", observed_ns=299), "TERMINAL_CLOCK_HOLD")
        self.assertEqual(self.c.observe_terminal_reference(reference(self.s),
                         outcome="FAILED", clock_domain="other", observed_ns=400),
                         "TERMINAL_CLOCK_HOLD")
        self.terminal()
        for obs, now in ((release(self.s, observed_ns=400), 600),
                         (release(self.s, observed_ns=601), 600),
                         (release(self.s, clock_domain="other"), 600),
                         (release(self.s), 6_000_000_000)):
            self.assertEqual(self.c.account_release_reference(obs, now_ns=now),
                             "RELEASE_CLOCK_HOLD")
        self.assertTrue(self.c.status()["fixture_slot_occupied"])

    def test_release_requires_current_accounting(self):
        claim(self.c, self.s)
        self.terminal("CANCELLED")
        for obs in (release(self.s, active_workload=True),
                    release(self.s, active_workload=None),
                    release(self.s, availability=ResourceAvailability("other", 1, 1, 1)),
                    release(self.s, availability=ResourceAvailability("available", 1, None, 1))):
            self.assertEqual(self.c.account_release_reference(obs, now_ns=600),
                             "RESOURCE_ACCOUNTING_HOLD")
        self.assertEqual(self.c.account_release_reference(release(self.s), now_ns=600),
                         "REFERENCE_RELEASED")

    def test_release_does_not_make_old_attempt_reusable(self):
        claim(self.c, self.s)
        self.terminal("NOT_DISPATCHED")
        self.c.account_release_reference(release(self.s), now_ns=600)
        for changes in ({}, {"attempt_id": "new-attempt"},
                        {"operation_id": "new-operation"},
                        {"operation_id": "new-operation", "attempt_id": "new-attempt"}):
            self.assertEqual(claim(self.c, replace(self.s, captured_ns=700, **changes)),
                             "REPLAY_HOLD")

    def test_bounded_tombstones_never_evict(self):
        with patch.object(H, "MAX_OPERATIONS", 1):
            claim(self.c, self.s)
            self.terminal()
            self.c.account_release_reference(release(self.s), now_ns=600)
            self.assertEqual(claim(self.c), "HISTORY_LIMIT_HOLD")

    def test_status_never_implies_permission(self):
        claim(self.c, self.s)
        status = self.c.status()
        for key in ("physical_resources_reserved", "physical_resources_released",
                    "source_authenticated", "terminal_verified", "durable_recovery",
                    "safe_to_start_inference", "permission_granted", "production_authority"):
            self.assertIs(status[key], False)
        self.assertEqual(status["safe_actions"], [])
        for value in ("example:latest", "owner", "operation", "attempt", "sha256:"):
            self.assertNotIn(value, str(status))


class BindingCustodyTests(unittest.TestCase):
    def setUp(self):
        self.c = H.ResourceCustody()
        self.s = fixture()
        self.a = reference(self.s)
        self.assertEqual(claim(self.c, self.s), "REFERENCE_HELD")

    def terminal(self, attempt):
        return self.c.observe_terminal_reference(attempt, outcome="COMMITTED",
                                                 clock_domain="clock", observed_ns=400)

    def alternatives(self):
        for changes in ({"artifact_digest": "sha256:"+"d"*64},
                        {"runtime_instance": "replacement"},
                        {"runtime_version": "2.0"},
                        {"runtime_release_digest": "sha256:"+"e"*64},
                        {"adapter": "other"}):
            yield replace(self.a, binding=replace(self.a.binding,
                          identity=replace(self.a.binding.identity, **changes)))
        yield replace(self.a, binding=replace(self.a.binding, binding_id="other-binding"))
        yield replace(self.a, binding=replace(self.a.binding, form="big"))
        for settings in (replace(self.a.settings, num_ctx=4096),
                         replace(self.a.settings, max_predict=256),
                         replace(self.a.settings, model="other:latest")):
            yield replace(self.a, settings=settings,
                          binding=replace(self.a.binding,
                                          identity=replace(self.a.binding.identity, model_name=settings.model),
                                          context_tokens=settings.num_ctx, output_tokens=settings.max_predict,
                                          config_digest=settings.config_digest))

    def test_wrong_binding_terminal_does_not_settle_original(self):
        for other in self.alternatives():
            with self.subTest(other=other), self.assertRaisesRegex(H.CustodyRefusal, "ATTEMPT_MISMATCH"):
                self.terminal(other)
        self.assertEqual(self.c.status()["status"], "REFERENCE_HELD")
        self.assertEqual(self.terminal(self.a), "TERMINAL_REFERENCE_HELD")

    def test_wrong_binding_release_does_not_clear_original(self):
        self.terminal(self.a)
        for other in self.alternatives():
            with self.subTest(other=other), self.assertRaisesRegex(H.CustodyRefusal, "ATTEMPT_MISMATCH"):
                self.c.account_release_reference(release(self.s, attempt=other), now_ns=600)
            self.assertTrue(self.c.status()["fixture_slot_occupied"])
        self.assertEqual(self.c.account_release_reference(release(self.s), now_ns=600),
                         "REFERENCE_RELEASED")

    def test_inconsistent_binding_settings_refused(self):
        for settings in (replace(self.a.settings, num_ctx=4096),
                         replace(self.a.settings, max_predict=256),
                         replace(self.a.settings, model="other:latest")):
            with self.assertRaisesRegex(H.CustodyRefusal, "ATTEMPT_SETTINGS_MISMATCH"):
                replace(self.a, settings=settings)
        with self.assertRaisesRegex(H.CustodyRefusal, "ATTEMPT_SETTINGS_MISMATCH"):
            replace(self.a, binding=replace(self.a.binding, config_digest="sha256:"+"f"*64))

    def test_untyped_or_missing_binding_refused(self):
        for changes in ({"binding": None}, {"settings": None}, {"binding": {}}, {"settings": {}}):
            with self.assertRaisesRegex(H.CustodyRefusal, "INVALID_ATTEMPT_BINDING"):
                replace(self.a, **changes)

    def test_unknown_retains_exact_binding_and_cannot_rebind(self):
        self.assertEqual(self.c.observe_terminal_reference(self.a, outcome="UNKNOWN",
                         clock_domain="clock", observed_ns=400), "UNKNOWN_HOLD")
        for other in self.alternatives():
            with self.assertRaisesRegex(H.CustodyRefusal, "ATTEMPT_MISMATCH"):
                self.terminal(other)
        self.assertEqual(self.terminal(self.a), "UNKNOWN_HOLD")
        self.assertEqual(self.c.account_release_reference(release(self.s), now_ns=600),
                         "TERMINAL_REQUIRED_HOLD")

    def test_exact_value_reference_no_identity_disclosure(self):
        equivalent = replace(self.a, binding=replace(self.a.binding),
                             settings=replace(self.a.settings))
        self.assertEqual(self.terminal(equivalent), "TERMINAL_REFERENCE_HELD")
        self.assertEqual(self.c.account_release_reference(release(self.s, attempt=equivalent), now_ns=600),
                         "REFERENCE_RELEASED")
        self.assertFalse(self.c.status()["physical_resources_released"])
        self.assertFalse(self.c.status()["safe_to_start_inference"])
        self.assertNotIn(self.a.binding.identity.artifact_digest, str(self.c.status()))


class SharedCustodyTests(unittest.TestCase):
    def setUp(self):
        self.c = H.SharedResourceCustody()

    def pair(self, suffix, *, start=100, priority="interactive", memory=600):
        s = fixture(suffix=suffix)
        req = replace(s.request, priority=priority)
        s = replace(s, captured_ns=start, request=req,
                    requirement=replace(s.requirement, request=req, memory_mib=memory))
        return s, replace(s, captured_ns=start+100)

    def test_priority_and_no_double_spend_across_batches(self):
        back = self.pair("-b", priority="background")
        front = self.pair("-f")
        result = self.c.claim_batch((back, front), now_ns=300)
        self.assertEqual(result, ((reference(front[0]), "REFERENCE_HELD"),
                                  (reference(back[0]), "CAPACITY_DEFER")))
        self.assertEqual(self.c.status()["held_demand"]["memory_mib"], 600)
        third = self.pair("-c", start=400)
        self.assertEqual(self.c.claim_batch((third,), now_ns=600)[0][1], "CAPACITY_DEFER")
        self.assertEqual(self.c.status()["active_reference_count"], 1)

    def test_terminal_keeps_demand_and_release_allows_fresh_claim(self):
        pair = self.pair("-a")
        self.c.claim_batch((pair,), now_ns=300)
        s = pair[0]
        self.assertEqual(self.c.observe_terminal_reference(reference(s), outcome="COMMITTED",
                         clock_domain="clock", observed_ns=400), "TERMINAL_REFERENCE_HELD")
        self.assertEqual(self.c.status()["held_demand"]["memory_mib"], 600)
        self.assertEqual(self.c.account_release_reference(release(s), now_ns=600),
                         "REFERENCE_RELEASED")
        self.assertEqual(self.c.status()["held_demand"]["memory_mib"], 0)
        fresh = self.pair("-b", start=700)
        self.assertEqual(self.c.claim_batch((fresh,), now_ns=900)[0][1], "REFERENCE_HELD")
        with self.assertRaisesRegex(H.CustodyRefusal, "REPLAY_HOLD"):
            self.c.claim_batch((self.pair("-a", start=1000),), now_ns=1200)

    def test_unknown_keeps_full_commitment(self):
        pair = self.pair("-a")
        self.c.claim_batch((pair,), now_ns=300)
        s = pair[0]
        self.c.observe_terminal_reference(reference(s), outcome="UNKNOWN",
                         clock_domain="clock", observed_ns=400)
        self.assertEqual(self.c.account_release_reference(release(s), now_ns=600),
                         "TERMINAL_REQUIRED_HOLD")
        self.assertEqual(self.c.status()["unknown_reference_count"], 1)
        self.assertEqual(self.c.status()["held_demand"]["memory_mib"], 600)
        self.assertFalse(self.c.status()["permission_granted"])

    def test_concurrent_batches_same_window_no_double_spend(self):
        barrier = threading.Barrier(2)
        results = []
        def worker(suffix):
            pair = self.pair(suffix)
            barrier.wait(timeout=3)
            try:
                results.append(self.c.claim_batch((pair,), now_ns=300)[0][1])
            except H.CustodyRefusal as exc:
                results.append(str(exc))
        workers = [threading.Thread(target=worker, args=(suffix,)) for suffix in ("-a", "-b")]
        for worker in workers:
            worker.start()
        for worker in workers:
            worker.join(5)
            self.assertFalse(worker.is_alive())
        self.assertCountEqual(results, ["REFERENCE_HELD", "CUSTODY_CLOCK_HOLD"])
        self.assertEqual(self.c.status()["held_demand"]["memory_mib"], 600)

    def test_mixed_snapshot_and_duplicate_batch_are_atomic(self):
        a = self.pair("-a")
        b = self.pair("-b", start=101)
        with self.assertRaisesRegex(H.CustodyRefusal, "CAPACITY_SNAPSHOT_MISMATCH"):
            self.c.claim_batch((a,b), now_ns=300)
        with self.assertRaisesRegex(H.CustodyRefusal, "REPLAY_HOLD"):
            self.c.claim_batch((a,a), now_ns=300)
        self.assertEqual(self.c.status()["active_reference_count"], 0)

    def test_two_distinct_originals_fit_and_retire_independently(self):
        a = self.pair("-a", memory=400)
        b = self.pair("-b", memory=400)
        results = self.c.claim_batch((a,b), now_ns=300)
        self.assertEqual([status for _, status in results], ["REFERENCE_HELD"]*2)
        self.assertEqual(self.c.status()["held_demand"]["memory_mib"], 800)
        self.c.observe_terminal_reference(reference(a[0]), outcome="CANCELLED",
                         clock_domain="clock", observed_ns=400)
        self.assertEqual(self.c.account_release_reference(release(a[0]), now_ns=600),
                         "REFERENCE_RELEASED")
        self.assertEqual(self.c.status()["held_demand"]["memory_mib"], 400)
        self.assertEqual(self.c.status()["active_reference_count"], 1)


class SelectedAcceleratorCustodyTests(unittest.TestCase):
    def setUp(self):
        from heart_drm_client_h4b import DeviceSnapshot
        self.device = DeviceSnapshot(b"boot", (1, 2), 128, 10, 20,
                                     1024*1048576, 100*1048576)
        self.c = H.SharedResourceCustody(selected_device=self.device)
        self.s = fixture()
        self.attempt = reference(self.s)

    def hold(self, outcome="COMMITTED"):
        self.assertEqual(self.c.claim_batch(
            ((self.s, replace(self.s, captured_ns=200)),), now_ns=300)[0][1],
            "REFERENCE_HELD")
        self.c.observe_terminal_reference(self.attempt, outcome=outcome,
                                          clock_domain="clock", observed_ns=400)

    def evidence(self, **changes):
        evidence = {
            "status": "ORIGINAL_PROCESS_RETIREMENT_OBSERVED",
            "attempt": self.attempt,
            "selected_device_identity": (b"boot", (1, 2), 226, 128),
            "original_scope_identity": ((b"12", b"0:1"), ((1, 3),),
                                        ((1, 3), (1, 4)), 123, 310),
            "original_child_exit": 0,
            "observed_start_ns": 410,
            "observed_end_ns": 450,
            "device_total_vram_bytes": 1024*1048576,
            "device_used_vram_sampled_max_bytes": 512*1048576,
            "physical_vram_release_verified": False,
            "accelerator_commitment_release_permitted": False,
            "permission_granted": False,
        }
        evidence.update(changes)
        return evidence

    def test_selected_commitment_requires_retirement_and_independent_capacity(self):
        self.hold()
        self.assertEqual(self.c.account_release_reference(release(self.s), now_ns=600),
                         "ACCELERATOR_RETIREMENT_HOLD")
        self.assertEqual(self.c.status()["held_demand"]["accelerator_memory_mib"], 256)
        self.assertEqual(self.c.status()["accelerator_retirement_required_count"], 1)
        too_much = release(self.s, availability=ResourceAvailability("available", 64, 513, 1))
        self.assertEqual(self.c.account_release_reference(
            too_much, now_ns=600, accelerator_retirement=self.evidence()),
            "ACCELERATOR_RETIREMENT_HOLD")
        # Zero available VRAM is a valid new observation, not a refund.
        self.assertEqual(self.c.account_release_reference(
            release(self.s), now_ns=600, accelerator_retirement=self.evidence()),
            "REFERENCE_RELEASED")
        status = self.c.status()
        self.assertEqual(status["held_demand"]["accelerator_memory_mib"], 0)
        self.assertFalse(status["physical_resources_released"])
        self.assertFalse(status["source_authenticated"])

    def test_retirement_scope_device_clock_and_authority_mismatch_hold(self):
        self.hold()
        for changes in (
            dict(attempt=reference(fixture(suffix="-other"))),
            dict(selected_device_identity=(b"boot", (1, 2), 226, 129)),
            dict(original_scope_identity=(None, None, None, 123, 299)),
            dict(observed_end_ns=500),
            dict(observed_start_ns=451),
            dict(device_total_vram_bytes=1025*1048576),
            dict(device_used_vram_sampled_max_bytes=-1),
            dict(original_child_exit=True),
            dict(status="UNKNOWN_HOLD"),
            dict(physical_vram_release_verified=True),
            dict(accelerator_commitment_release_permitted=True),
            dict(permission_granted=True),
        ):
            with self.subTest(changes=changes):
                self.assertEqual(self.c.account_release_reference(
                    release(self.s), now_ns=600,
                    accelerator_retirement=self.evidence(**changes)),
                    "ACCELERATOR_RETIREMENT_HOLD")
                self.assertEqual(self.c.status()["active_reference_count"], 1)

    def test_unknown_terminal_cannot_be_cleared_by_retirement(self):
        self.hold("UNKNOWN")
        self.assertEqual(self.c.account_release_reference(
            release(self.s), now_ns=600, accelerator_retirement=self.evidence()),
            "TERMINAL_REQUIRED_HOLD")
        self.assertEqual(self.c.status()["held_demand"]["accelerator_memory_mib"], 256)

    def test_selected_pool_refuses_impossible_capacity_and_future_identity(self):
        for device, snapshot in (
            (replace(self.device, total_bytes=256*1048576), self.s),
            (replace(self.device, started_ns=101, ended_ns=110), self.s),
        ):
            c = H.SharedResourceCustody(selected_device=device)
            with self.assertRaisesRegex(H.CustodyRefusal, "SELECTED_DEVICE_CAPACITY_HOLD"):
                c.claim_batch(((snapshot, replace(snapshot, captured_ns=200)),), now_ns=300)
            self.assertEqual(c.status()["active_reference_count"], 0)
        with self.assertRaisesRegex(H.CustodyRefusal, "INVALID_SELECTED_DEVICE"):
            H.SharedResourceCustody(selected_device=object())


class TreeAccountingTests(unittest.TestCase):
    def setUp(self):
        self.c = H.SharedResourceCustody()
        self.a = fixture(suffix="-a")
        self.b = fixture(suffix="-b")
        self.context = reference(self.a).context

    def test_tree_snapshot_tracks_original_terminal_and_settlement(self):
        self.c.claim_batch(((self.a, replace(self.a, captured_ns=200)),
                            (self.b, replace(self.b, captured_ns=200))), now_ns=300)
        snapshot = self.c.read_tree_accounting(self.context)
        self.assertEqual(snapshot["held_demand"],
                         {"memory_mib": 512, "accelerator_memory_mib": 256,
                          "cpu_threads": 2})
        self.assertEqual(snapshot["active_reference_count"], 1)
        self.assertEqual(snapshot["running_or_unsettled_reference_count"], 1)
        self.assertEqual(self.c.status()["held_demand"]["memory_mib"], 1024)
        self.c.observe_terminal_reference(reference(self.a), outcome="COMMITTED",
                                          clock_domain="clock", observed_ns=400)
        terminal = self.c.read_tree_accounting(self.context)
        self.assertEqual(terminal["terminal_awaiting_release_count"], 1)
        self.assertEqual(terminal["held_demand"], snapshot["held_demand"])
        self.c.account_release_reference(release(self.a), now_ns=600)
        settled = self.c.read_tree_accounting(self.context)
        self.assertEqual(settled["active_reference_count"], 0)
        self.assertEqual(settled["held_demand"]["memory_mib"], 0)
        self.assertEqual(self.c.read_tree_accounting(reference(self.b).context)
                         ["held_demand"]["memory_mib"], 512)

    def test_tree_snapshot_unknown_holds_and_distinguishes_unobserved_usage(self):
        self.c.claim_batch(((self.a, replace(self.a, captured_ns=200)),), now_ns=300)
        self.c.observe_terminal_reference(reference(self.a), outcome="UNKNOWN",
                                          clock_domain="clock", observed_ns=400)
        report = self.c.read_tree_accounting(self.context)
        self.assertEqual(report["unknown_reference_count"], 1)
        self.assertEqual(report["held_demand"]["memory_mib"], 512)
        self.assertEqual(report["running_or_unsettled_reference_count"], 0)
        self.assertIsNone(report["actual_usage"])
        self.assertIsNone(report["net_available_capacity"])
        for key in ("tree_existence_verified", "source_authenticated",
                    "physical_resources_reserved", "physical_resources_released",
                    "permission_granted", "safe_to_start_inference", "production_authority"):
            self.assertIs(report[key], False)
        self.assertEqual(report["safe_actions"], [])
        # Match serialized quoted values, not a substring of the fixed
        # schema name ("heart-tree-accounting" contains "tree-a").
        import json
        encoded = json.dumps(report, sort_keys=True)
        for private in (self.context.tree_key, self.context.principal_key,
                        self.context.task_id, self.context.execution_context_id,
                        self.a.operation_id, self.a.attempt_id,
                        self.a.settings.model):
            self.assertNotIn(json.dumps(private), encoded)
        self.assertEqual(report["schema"], "post-apollo.forest.heart-tree-accounting.h2")

    def test_tree_selector_is_exact_principal_and_tree_not_task_or_generation(self):
        self.c.claim_batch(((self.a, replace(self.a, captured_ns=200)),), now_ns=300)
        sibling_context = replace(self.context, task_id="another-task",
                                  execution_context_id="another-execution", generation=2,
                                  clone_key="another-clone")
        self.assertEqual(self.c.read_tree_accounting(sibling_context)["active_reference_count"], 1)
        for other in (replace(self.context, principal_key="other-owner"),
                      replace(self.context, tree_key="other-tree")):
            report = self.c.read_tree_accounting(other)
            self.assertEqual(report["active_reference_count"], 0)
            self.assertEqual(report["held_demand"]["memory_mib"], 0)
            self.assertIsNone(report["actual_usage"])
            self.assertFalse(report["tree_existence_verified"])
        with self.assertRaisesRegex(H.CustodyRefusal, "INVALID_CONTEXT"):
            self.c.read_tree_accounting({"tree_key": "tree-a"})

    def test_snapshot_copy_does_not_mutate_commitment(self):
        self.c.claim_batch(((self.a, replace(self.a, captured_ns=200)),), now_ns=300)
        report = self.c.read_tree_accounting(self.context)
        report["held_demand"]["memory_mib"] = 0
        report["unknown_reference_count"] = 99
        self.assertEqual(self.c.read_tree_accounting(self.context)["held_demand"]["memory_mib"], 512)
        self.assertEqual(self.c.status()["held_demand"]["memory_mib"], 512)


class SharedCapacityReviewTests(unittest.TestCase):
    def setUp(self):
        self.c = H.SharedResourceCustody()
        self.a, self.b = fixture(suffix="-a"), fixture(suffix="-b")
        self.c.claim_batch(tuple((s, replace(s, captured_ns=200))
                                 for s in (self.a, self.b)), now_ns=300)

    def review(self, availability=None, **changes):
        args = dict(clock_domain="clock", observed_ns=350, now_ns=360)
        args.update(changes)
        return self.c.review_shared_capacity(
            self.a.availability if availability is None else availability, **args)

    def test_fresh_pool_uses_full_held_demand_and_preserves_unknown(self):
        before = self.c.status()
        r = self.review(ResourceAvailability("available", 900, None, 6))
        dims = r["dimensions"]
        self.assertEqual(dims["memory_mib"], dict(
            supplied_net_capacity=900, held_demand=1024,
            remaining_reference_capacity=0, reference_shortfall=124))
        self.assertEqual(dims["accelerator_memory_mib"], dict(
            supplied_net_capacity=None, held_demand=512,
            remaining_reference_capacity=None, reference_shortfall=None))
        self.assertEqual(dims["cpu_threads"]["remaining_reference_capacity"], 2)
        self.assertEqual(r["active_reference_count"], 2)
        self.assertIsNone(r["actual_usage"])
        for key in ("source_authenticated", "physical_resources_reserved",
                    "physical_resources_released", "commitments_changed",
                    "permission_granted", "safe_to_start_inference",
                    "production_authority"):
            self.assertIs(r[key], False)
        r["dimensions"]["memory_mib"]["held_demand"] = 0
        self.assertEqual(self.c.status(), before)

    def test_stale_future_foreign_and_expired_pool_refuse(self):
        for changes in (dict(observed_ns=300), dict(observed_ns=361),
                        dict(now_ns=350+H.MAX_AGE_NS+1),
                        dict(clock_domain="other")):
            with self.subTest(changes=changes):
                with self.assertRaisesRegex(H.CustodyRefusal, "CUSTODY_CLOCK_HOLD"):
                    self.review(**changes)
        with self.assertRaisesRegex(H.CustodyRefusal, "CUSTODY_CLOCK_HOLD"):
            self.review(ResourceAvailability("other", 1024, 512, 4))
        with self.assertRaisesRegex(H.CustodyRefusal, "INVALID_CLOCK_REFERENCE"):
            self.review(now_ns=True)
        with self.assertRaisesRegex(H.CustodyRefusal, "CUSTODY_CLOCK_HOLD"):
            H.SharedResourceCustody().review_shared_capacity(
                self.a.availability, clock_domain="clock", observed_ns=350, now_ns=360)

    def test_terminal_and_unknown_remain_held_until_separate_release(self):
        self.c.observe_terminal_reference(reference(self.a), outcome="COMMITTED",
                         clock_domain="clock", observed_ns=400)
        self.c.observe_terminal_reference(reference(self.b), outcome="UNKNOWN",
                         clock_domain="clock", observed_ns=410)
        self.assertEqual(self.review(observed_ns=450, now_ns=460)
                         ["dimensions"]["memory_mib"]["held_demand"], 1024)
        self.assertEqual(self.c.account_release_reference(release(self.a), now_ns=600),
                         "REFERENCE_RELEASED")
        with self.assertRaisesRegex(H.CustodyRefusal, "CUSTODY_CLOCK_HOLD"):
            self.review(observed_ns=450, now_ns=610)
        r = self.review(ResourceAvailability("available", 400, 512, 4),
                        observed_ns=650, now_ns=660)
        self.assertEqual(r["dimensions"]["memory_mib"]["held_demand"], 512)
        self.assertEqual(r["dimensions"]["memory_mib"]["reference_shortfall"], 112)

    def test_review_does_not_consume_freshness_window(self):
        self.review(observed_ns=450, now_ns=460)
        self.c.observe_terminal_reference(reference(self.a), outcome="COMMITTED",
                         clock_domain="clock", observed_ns=400)
        self.assertEqual(self.c.account_release_reference(release(self.a), now_ns=600),
                         "REFERENCE_RELEASED")
        self.assertEqual(self.c.status()["active_reference_count"], 1)


class RecoveryIntegrationTests(unittest.TestCase):
    def setUp(self):
        self.c = H.SharedResourceCustody()
        self.a, self.b = fixture(suffix="-a"), fixture(suffix="-b")
        self.c.claim_batch(tuple((s, replace(s, captured_ns=200))
                                 for s in (self.a, self.b)), now_ns=300)
        self.attempts = (reference(self.a), reference(self.b))

    def plan(self, attempts=None, **changes):
        args = dict(clock_domain="clock", observed_ns=350, now_ns=360)
        args.update(changes)
        return self.c.plan_recovery_reference(
            self.a.availability, ResourceAvailability("desired", 500, 0, 0),
            self.attempts if attempts is None else attempts, **args)

    def test_owner_order_binds_exact_held_originals_without_release(self):
        before = self.c.status()
        for ordered in (self.attempts, self.attempts[::-1]):
            result = self.plan(ordered)
            self.assertEqual(result["status"], "HYPOTHETICAL_RECOVERY_FITS")
            self.assertEqual(result["selected_attempts"], ordered[:1])
            self.assertEqual(result["initial_reference_shortfall"]["memory_mib"], 500)
            self.assertFalse(result["original_retirement_verified"])
            self.assertFalse(result["permission_granted"])
            self.assertEqual(result["physical_capacity_credit"], dict.fromkeys(H.DIMENSIONS, 0))
        self.assertEqual(self.c.status(), before)

    def test_duplicate_foreign_and_changed_attempts_refuse(self):
        a,b = self.attempts
        for attempts, reason in (((a,a), "DUPLICATE_RECOVERY_ATTEMPT"),
                ((reference(fixture(suffix="-c")),), "ATTEMPT_MISMATCH"),
                ((replace(a, attempt_id="other"),), "ATTEMPT_MISMATCH")):
            with self.subTest(reason=reason), self.assertRaisesRegex(H.CustodyRefusal, reason):
                self.plan(attempts)
        self.assertEqual(self.c.status()["active_reference_count"], 2)

    def test_unknown_is_excluded_but_still_held_and_terminal_is_not_release(self):
        a,b = self.attempts
        self.c.observe_terminal_reference(a, outcome="UNKNOWN",
            clock_domain="clock", observed_ns=400)
        self.c.observe_terminal_reference(b, outcome="COMMITTED",
            clock_domain="clock", observed_ns=410)
        with self.assertRaisesRegex(H.CustodyRefusal, "RECOVERY_ATTEMPT_STATE_HOLD"):
            self.plan(observed_ns=450, now_ns=460)
        result = self.plan((b,), observed_ns=450, now_ns=460)
        self.assertEqual(result["selected_attempts"], (b,))
        self.assertFalse(result["physical_resources_released"])
        self.assertEqual(self.c.status()["held_demand"]["memory_mib"], 1024)
        with self.assertRaisesRegex(H.CustodyRefusal, "CUSTODY_CLOCK_HOLD"):
            self.plan((b,))

    def test_no_eligible_prefix_does_not_change_custody(self):
        result = self.plan(())
        self.assertEqual(result["status"], "INSUFFICIENT_ELIGIBLE_COMMITMENTS")
        self.assertEqual(result["selected_attempts"], ())
        self.assertEqual(self.c.status()["held_demand"]["memory_mib"], 1024)
