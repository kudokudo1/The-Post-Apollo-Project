#!/usr/bin/env python3
"""H6: offline dense-attention FP16 KV payload scenarios, not admission."""
import argparse
import json
import sys

from performance_snapshot_p0 import _unique_pairs

SCHEMA = "post-apollo.forest.heart-context-footprint.h6"
MAX_INPUT = 2 * 1024 * 1024
CONTEXTS = (512, 1024, 2048, 4096, 8192)
MAX_SCENARIOS = 16
MIB = 1024 * 1024
MAX_BYTES = 2**63 - 1
ARCHITECTURES = ("granite", "qwen3")


class FootprintRefusal(ValueError):
    pass


def _integer(value, minimum, maximum):
    if type(value) is not int or not minimum <= value <= maximum:
        raise FootprintRefusal("INVALID_MODEL_DIMENSION")
    return value


def estimate(raw, *, contexts=None, baseline_context=None, kv_budget_mib=None):
    if type(raw) is not bytes or not 1 <= len(raw) <= MAX_INPUT:
        raise FootprintRefusal("INPUT_LIMIT")
    try:
        payload = json.loads(raw.decode("utf-8"), object_pairs_hook=_unique_pairs,
                             parse_constant=lambda _: (_ for _ in ()).throw(ValueError()))
    except (ValueError, UnicodeError, RecursionError):
        raise FootprintRefusal("INVALID_METADATA_JSON") from None
    if type(payload) is not dict or type(payload.get("model_info")) is not dict:
        raise FootprintRefusal("MODEL_METADATA_UNAVAILABLE")
    info = payload["model_info"]
    arch = info.get("general.architecture")
    if type(arch) is not str or arch not in ARCHITECTURES:
        raise FootprintRefusal("UNSUPPORTED_ARCHITECTURE")
    prefix = arch + "."
    # Restrict to a scalar uniform attention scenario. Do not interpret
    # special layouts as ordinary dense KV, or silently use scalar defaults
    # for missing/nonuniform head counts.
    unsupported = (
        "attention.sliding_window", "attention.sliding_window_pattern",
        "attention.shared_kv_layers", "attention.kv_lora_rank",
        "attention.key_length_swa", "attention.value_length_swa",
        "attention.key_length_mla", "attention.value_length_mla",
        "full_attention_interval", "ssm.state_size", "nextn_predict_layers",
    )
    if any(prefix + key in info for key in unsupported):
        raise FootprintRefusal("SPECIAL_LAYOUT_UNSUPPORTED")

    def get(key, minimum, maximum):
        return _integer(info.get(prefix + key), minimum, maximum)

    layers = get("block_count", 1, 256)
    heads = get("attention.head_count", 1, 256)
    kv = get("attention.head_count_kv", 1, heads)
    if heads % kv:
        raise FootprintRefusal("INVALID_HEAD_GROUPS")
    embedding = get("embedding_length", 1, 65536)
    context = get("context_length", 1, 2**31 - 1)

    def head_width(key):
        if prefix + key in info:
            return get(key, 1, 4096), "EXPLICIT_METADATA"
        if embedding % heads:
            raise FootprintRefusal("HEAD_WIDTH_UNAVAILABLE")
        return _integer(embedding // heads, 1, 4096), "EMBEDDING_DIVIDED_BY_HEADS"

    key_width, key_source = head_width("attention.key_length")
    value_width, value_source = head_width("attention.value_length")
    # One sequence, two bytes per scalar, all layers, no padding or
    # allocation overhead. Actual cache type and placement are unknown.
    per_token = layers * kv * (key_width + value_width) * 2
    # Default behavior remains compatible; explicitly requested contexts
    # must all be supported by the reported maximum, not silently clipped.
    if contexts is None:
        selected = tuple(n for n in CONTEXTS if n <= context)
    else:
        if (type(contexts) is not tuple or not 1 <= len(contexts) <= MAX_SCENARIOS
                or any(type(n) is not int or not 1 <= n <= context for n in contexts)
                or len(set(contexts)) != len(contexts)):
            raise FootprintRefusal("INVALID_CONTEXT_SCENARIOS")
        selected = contexts
    if baseline_context is not None:
        _integer(baseline_context, 1, context)
    if kv_budget_mib is not None:
        _integer(kv_budget_mib, 1, MAX_BYTES // MIB)
    budget_bytes = None if kv_budget_mib is None else kv_budget_mib * MIB
    baseline_bytes = None if baseline_context is None else baseline_context * per_token
    if any(n * per_token > MAX_BYTES for n in selected) or (
            baseline_bytes is not None and baseline_bytes > MAX_BYTES):
        raise FootprintRefusal("PAYLOAD_SCENARIO_OVERFLOW")
    scenarios = []
    for n in selected:
        payload_bytes = n * per_token
        row = {"context_tokens": n, "kv_payload_bytes": payload_bytes}
        if baseline_bytes is not None:
            row["additional_kv_payload_bytes"] = max(0, payload_bytes - baseline_bytes)
            row["recovered_physical_memory_credit_bytes"] = 0
        if budget_bytes is not None:
            row["fits_hypothetical_kv_payload_budget"] = payload_bytes <= budget_bytes
        scenarios.append(row)
    result = {
        **base(),
        "status": "ESTIMATED_SCENARIO",
        "architecture_reported": arch,
        "key_width_source": key_source,
        "value_width_source": value_source,
        "bytes_per_token_fp16_scenario": per_token,
        "context_scenarios": scenarios,
    }
    if contexts is not None or baseline_context is not None or kv_budget_mib is not None:
        result["reported_model_max_context_tokens"] = context
        result["baseline_context_tokens"] = baseline_context
        result["kv_payload_budget_bytes"] = budget_bytes
        result["max_tokens_within_hypothetical_kv_budget"] = (
            None if budget_bytes is None else min(context, budget_bytes // per_token))
        result["runtime_context_changed"] = False
    return result


def base():
    return {
        "schema": SCHEMA,
        "measurement_scope": "UNAUTHENTICATED_METADATA_DENSE_FP16_KV_SCENARIO",
        "sequences_assumed": 1,
        "bytes_per_scalar_assumed": 2,
        "actual_cache_type_verified": False,
        "actual_cache_placement_verified": False,
        "model_identity_verified": False,
        "model_weights_included": False,
        "allocator_overhead_included": False,
        "runtime_requirement_established": False,
        "allocatable_capacity_established": False,
        "resource_reserved": False,
        "safe_to_start_inference": False,
        "permission_granted": False,
        "production_authority": False,
        "safe_actions": [],
    }


def main():
    parser = argparse.ArgumentParser(description="H6: estimate hypothetical KV payload from local metadata JSON on stdin")
    parser.add_argument("--contexts", nargs="+", type=int,
                        help="explicit reported-model context scenarios, at most 16")
    parser.add_argument("--baseline-context", type=int, help="compare incremental payload to this context")
    parser.add_argument("--kv-budget-mib", type=int, help="hypothetical KV payload only, not total RAM")
    args = parser.parse_args()
    try:
        data, code = estimate(sys.stdin.buffer.read(MAX_INPUT + 1),
                              contexts=None if args.contexts is None else tuple(args.contexts),
                              baseline_context=args.baseline_context,
                              kv_budget_mib=args.kv_budget_mib), 0
    except FootprintRefusal as exc:
        data, code = {**base(), "status": "UNAVAILABLE", "reason": str(exc)}, 2
    except (OSError, KeyboardInterrupt):
        data, code = {**base(), "status": "UNAVAILABLE", "reason": "INPUT_UNAVAILABLE"}, 2
    print(json.dumps(data, separators=(",", ":"), ensure_ascii=True))
    return code


if __name__ == "__main__":
    sys.exit(main())
