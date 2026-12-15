# Heart H6 // Context footprint scenario
DEVELOPMENT ACTIVE / PRODUCTION HOLD.

## IMPLEMENTATION
Offline bounded stdin JSON parser; no network, model load, writes, telemetry
or runtime authority. Accept Ollama show model_info for Granite or Qwen3
scalar uniform attention, or the explicit Gemma4 layout below. A hypothetical single-sequence dense FP16
key/value payload is layers × KV heads × (key width + value width) × 2
bytes × context tokens. GGUF explicit head widths take precedence; if absent,
use divisible embedding/head count as a labeled assumption. Missing KV
head count is not guessed. Unsupported special layout indicators refuse. Metadata
does not prove that all attention layers are dense or actual cache format.

## HOW TO USE
After independent review and normal merge, from repository root, supply
the existing local Ollama metadata endpoint response through stdin:
    curl --fail --silent --show-error --max-time 10 --noproxy '*' \
      -H 'Content-Type: application/json' \
      --data '{"model":"granite3.3:2b","verbose":false}' \
      http://127.0.0.1:11434/api/show | \
      python3 -B scripts/forest/heart_context_footprint_h6.py

/api/show is a metadata request, not /api/chat or /api/generate. The
estimator itself makes no request. Use shell pipefail when scripting.
Repeat explicitly for qwen3:1.7b. No raw template or unrelated fields
in output. Source provenance is not authenticated. 2 MiB input cap;
if model metadata exceeds it, refuse, do not truncate.

## VERIFY
    python3 -B -m unittest discover -s tests/forest -p 'test_heart_context_footprint_h6.py' -v

## WATCH OUT FOR
Payload excludes model weights, scratch/compute buffers, allocator padding,
runtime state and multiple sequences. FP16 is a scenario, not a measured
cache format. Quantized weights do not prove quantized KV cache. Actual
placement across RAM/VRAM, context allocation, concurrency, cache padding,
attention layout and runtime implementation remain unknown. Do not
add these scenarios to model file size and call the result a safe budget.
No direct P1/H1 admission or inferred resource requirement.

GGUF dimension definitions: https://github.com/ggml-org/ggml/blob/master/docs/gguf.md
Ollama head-width defaults: https://github.com/ollama/ollama/blob/main/fs/ggml/ggml.go

## NEXT / DECISIONS
Compare 512/1024/2048/4096/8192 context scenarios within model's reported
maximum. Granite/Qwen3 dense scope; Gemma4 explicit hybrid scope below. No automatic downgrade or
silent context truncation. Actual model demand remains pending approved
native trial and CPU++ memory headroom. Nurse2F review requested.


## Explicit larger-context comparisons

The same H6 metadata reader accepts `--contexts 4096 64000 131072`
(up to 16 distinct explicit contexts within the reported model maximum),
`--baseline-context 4096` for hypothetical additional KV payload,
and `--kv-budget-mib 3072` to compare each scenario against a manually
specified payload-only budget. Reports exact byte arithmetic and maximum
tokens within that hypothetical budget, limited by the model's reported
maximum. Shrink never credits physical memory; no context is changed.
Default 512–8192 comparison unchanged. Explicit unsupported contexts,
invalid budget or special layouts refuse rather than downgrade. This
is a planning diagnostic for supported attention layouts,
not a total RAM/VRAM budget or authenticated runtime calibration.
Gemma4 explicit hybrid metadata is supported as described below; no
assumption of installed Cherry identity, cache type, placement or runtime allocation.
No inference or modification of the fixed First Light profile.


## Gemma4 logical retention scenarios

The Gemma4 case requires the complete boolean per-layer sliding-window
pattern, explicit shared suffix count, global and sliding key/value
widths, window size, and scalar or full per-layer query/KV head counts.
Unsupported dimensions or incomplete metadata refuse. Shared suffix
support is restricted to the last owned sliding/global donor pair in
that order, with matching KV head counts for each shared layer.
No fallback to a dense formula for incomplete hybrid metadata.

For one hypothetical FP16 sequence, sum each cache-owning global layer's
per-token key/value payload over the entire context; sum each cache-owning
sliding layer over min(context, reported window). Shared suffix layers
do not add independent payload in this logical scenario. The separate
full-context-retention payload keeps every token for all cache-owning
layers, so the effect of the assumed sliding retention is visible.
Neither number bounds actual allocated memory: provider padding, batching,
cache implementation, sharing, placement and cache type are unverified.
Budget comparison and maximum-token calculation use the logical sliding
scenario only, not an admission ceiling. Shrink credits no physical memory.
No fixed First Light profile change or new runtime authority.

Upstream format semantics:
https://github.com/ggml-org/llama.cpp/blob/master/src/models/gemma4.cpp
https://github.com/ggml-org/llama.cpp/blob/master/conversion/gemma.py
Example public E4B shape (not the installed model's identity):
https://huggingface.co/ggml-org/gemma-4-E4B-GGUF/blob/main/convert.log

After merge, the same existing metadata-only workflow may be used with
an explicit installed Gemma4 model name; no generation request is needed.
The local artifact's exact metadata and measured allocation remain pending.

## Separate full-retention budget

The existing logical KV scenario and token ceiling remain available.
An explicit KV payload budget now also returns
`fits_full_retention_fp16_payload_budget` per scenario and
`max_tokens_within_full_retention_fp16_budget` for the model.
Dense layouts produce identical limits. Hybrid layouts may produce
different limits; neither is actual installed-model memory demand.
The full-retention scenario still assumes the explicitly described
shared-layer layout, one sequence, FP16 payload only and no allocator
overhead. Neither scenario establishes actual cache placement or
physical memory recovery.
