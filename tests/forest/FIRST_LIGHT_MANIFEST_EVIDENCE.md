# First Light manifest-only evidence proposal (offline implementation)

Both Stage 1 manual staging intents remain spent. Nurse 2F is sole
operator-facing dispatch coordinator (#7224114032, #7224126906).
Second run 46039275672 failed at BLOB_DESCRIPTOR after pinned manifest
fetch and validation; the exact rejected field remains unknown.
Stage1b #3113 only improves fixed refusal categories, not acceptance.

## Proposed evidence route — NOT authorized or implemented

A separate reviewed public metadata-only operation, not the Stage 1
workflow or a third staging attempt. Exactly one HTTPS GET to the
existing registry manifest URL `https://registry.ollama.ai/v2/library/granite3.3/manifests/2b`.
Fixed request headers, no redirects, credentials, cookies, proxy, URL
input, retry, model blobs or release archive. Hosted-only, clean
environment/null stdin/closed nonstdio descriptors, fixed timeout and
bounded transfer; refuse unknown, non-200, compressed content, invalid
length or >65536 bytes. Hold the bounded body in memory; compare the
unchanged raw SHA256 07bd1f170855240f9e162bf54ea494a8bc1c73d8cbd1365d7fccbeb7d2504947
before parsing. No raw body, paths, digests, arbitrary fields or URLs
in output. No file persistence, artifact publishing, provider startup
or model invocation. No adapter, manual workflow, dispatch permission
or actual retrieval is added in this patch. Nurse/Spirit/Heart review
the specific method and future execution separately.

## Offline evidence module

`first_light_manifest_evidence.classify(raw)` accepts bytes only, checks
the existing pin and cap, rejects duplicate JSON keys, nonstandard
constants and exponent overflow to nonfinite floats before invoking
the unchanged strict Stage 1 parser to report
its fixed first refusal category. Its independent observation of a
bounded config and up to 16 layers reports only fixed role labels,
required-key presence, counts of unknown keys, from/name value-type
classes (not content), digest-format boolean, fixed size class,
duplicate-valid-digest flag, and bounded size aggregate and cap flags.
Unknown media values never appear. No source or descriptor values
authorize requests. These roles are predetermined diagnostic labels,
not an acceptance allowlist or manifest qualification. Aggregate is
null if any size is invalid. No individual size/digest or metadata
string is emitted. This is classification, not a policy relaxation.

Tests exercise synthetic bytes with patched fixture SHA only, pin-first
refusal before JSON, optional/unknown fields including urls, unknown
media, strict parser refusal, invalid sizes/digests, aggregate cap,
duplicate keys, explicit nonfinite literals and exponent overflow (including
nested metadata), finite noninteger refusal, shape/size limits and no
file/network I/O. The offline
workflow executes only these synthetic tests. Actual pinned bytes are
not available; no evidence of exact rejected field or manifest role
structure yet. Future actual evidence adapter must be separately
reviewed; no need to rerun original Stage 1 to learn the predicate.


## December 13 // Historical predicate and upstream schema reconciliation

Nurse #2161 comment 7670163621 permits public metadata/documentation
and existing evidence reconciliation only. This supplement records that
inspection, not a new retrieval grant or change to the strict parser.

### Exact recovered historical evidence

- Run 46039275672, job 140642552500, raw log: actual checked-out
  revision a1b697191e939a3483028ac8c0ebdce9773b69e7, then
  STAGE1_HOLD BLOB_DESCRIPTOR. The source at that revision,
  tests/forest/first_light_stage1.py blob
  56fc81d565f1df3d913d61d7270cf203609c39a5, combines five
  predicates under that single refusal: object type, exact three-key
  set, media-type string, digest string/format, and positive integer
  size within MODEL_LIMIT. The raw manifest hash and top-level shape
  checks precede that failure. Duplicate digest and aggregate/config
  size have distinct subsequent refusal codes. The observed label
  cannot identify a specific descriptor, field or failing value.
- GitHub run artifact metadata for both spent runs 46027506290 and
  46039275672 currently reports total_count=0. No preserved raw
  manifest is available through those artifact lists. This does not
  prove that no copy exists anywhere else.
- Ollama's public model catalog continues to advertise granite3.3:2b
  with short digest 07bd1f170855, approximately 1.5 GB, Q4_K_M,
  and Granite model metadata:
  https://ollama.com/library/granite3.3/tags
  https://registry.ollama.com/library/granite3.3%3A2b
  The displayed prefix and rounded size cannot reconstruct raw
  manifest bytes or establish the full digest, descriptor layout,
  executable identity, loaded model or memory demand.
- Exact upstream release source v0.32.14, manifest/layer.go blob
  9088a31876f22e00f8855557a3ab844875fa71ef, defines two additional
  optional string members serialized as from and name when nonempty.
  NewLayerFromLayer preserves the supplied from value. Status is
  excluded from JSON. manifest/manifest.go blob
  c0277e9a572cf6cbca414e4e94b6a07afd1d03bd uses the Layer type
  for both config and layers, and serializes its Manifest as JSON.
  https://github.com/ollama/ollama/blob/v0.32.14/manifest/layer.go
  https://github.com/ollama/ollama/blob/v0.32.14/manifest/manifest.go

### Result

The historic strict key-set check and upstream optional-field schema
are demonstrably different. A descriptor with either optional key
would fail the old exact-key predicate even if the other required
fields were valid. This is a concrete compatibility hypothesis,
not a demonstrated cause of the historical granite3.3:2b failure.
The current offline classifier already separates optional metadata
kinds from unknown keys without changing acceptance. Do not change
the parser to accept from/name on this hypothesis alone; do not use
either field as a path, URL, artifact locator or authority.

### Smallest remaining diagnostic, proposed only

Reuse the existing offline classifier with an already-held exact
pinned public manifest if a separately authorized custodian can
provide one. If no such copy exists, the previously documented
single metadata-only GET proposal is the minimum additional evidence
operation, subject to separate exact review; it must not fetch blobs,
the archive or any redirect, persist artifacts, or launch a provider.
Do not infer permission for this operation from the present
documentation/reconciliation scope. A hash mismatch remains HOLD,
not a reason to update the pin. A matching report identifies the
original failed predicate for a narrow subsequent policy review.
Even a clean report does not qualify the runner, effective device
controls, actual resource demand, native dispatch or settlement.

No eligible native route established, no staging retry, no artifact
acquisition, no host probe, no executable change. The existing
Stage1b parser and metadata-only classifier remain unchanged.


## R10a // Separate hosted metadata diagnostic proposal (not authorized)

Nurse #7671762727 selects independent per-turn provider scope for
initial qualification and explicitly preserves the manifest retrieval
HOLD. The one diagnostic under #7670758646 failed in the assistant
environment before body bytes (DIRECT_TLS_OR_NETWORK_UNAVAILABLE,
#7670784254). Do not retry it. The historical GitHub-hosted Stage 1
run 46039275672, job 140642552500, did reach the pinned manifest and
reported BLOB_DESCRIPTOR. Neither run preserved a raw manifest
artifact. A hosted metadata-only diagnostic is a materially different
execution environment with historical reachability evidence, not
proof of current reachability and not a provider-qualified runner.

### Request for separate exact approval

Prefer an independently held exact public manifest, if one becomes
available without acquisition; no workstation scan or user command
is requested. Otherwise propose a new source-only diagnostic adapter
and a separately reviewed manual-only workflow on a fresh standard
GitHub-hosted ubuntu-24.04 x64 runner. No pull-request/push/schedule
network step, no use of the spent Stage1 workflow or grants. Before
any dispatch, Nurse must approve the exact integrated SHA and
one original run identity; operator approval remains separate.
GitHub workflow inputs and run_attempt==1 are not a durable one-use
authority or prevention of a second manual dispatch. Operator/Nurse
must retain the original authorization and spent state independently;
no automatic dispatch, retry, rerun or fallback.

- Fixed exact URL and GET, existing MANIFEST_SHA and MANIFEST_LIMIT.
  Reuse the existing strict target check with kind="manifest" and
  the offline classifier. Existing Stage1 fetch writes a file and
  accepts a generic archive/blob path; do not call it or run Stage1.
  A narrow in-memory adapter is required, no URL/input/path option.
- Direct TLS verification with hostname, no proxy, cookies,
  credentials, compression, redirects or retry. Fixed Accept
  application/vnd.docker.distribution.manifest.v2+json and
  Accept-Encoding identity. Accept HTTP 200 only. Reject duplicate
  or ambiguous framing headers, transfer-encoding/content-length
  conflicts, nondecimal/zero/oversize declared lengths, compressed
  encoding, incomplete transfer or trailing unexpected bytes.
  At most 65536 body bytes plus one refusal-detection byte; no
  archive, layer, token endpoint or alternate registry request.
- Existing fixed clean environment/null stdin/closed-nonstdio-FD
  launcher pattern, nonroot hosted Ubuntu 24.04 x64 identity checks,
  no checkout credentials retained. No model/disk staging, zstd,
  cgroup mutation, provider process, host probe or privilege change.
  Source checkout and diagnostic stdout are the only expected
  retained run data. No raw manifest file, artifact, cache or upload.
- Outer GNU timeout 30s plus at most 5s forced retirement; connect
  at most 8s and absolute monotonic body/overall deadline 25s,
  with remaining-time checks, finite socket reads, no unbounded
  DNS fallback or second GET. Outer process timeout is an additional
  bound, not independent provider containment. Reject unknown
  deadline/EOF/framing and return a fixed reason without exceptions,
  URLs, headers, raw body, digest or arbitrary metadata values.
- Hash exact bytes before JSON; unchanged offline classifier
  returns only its bounded category/count report. A fixed
  HOLD code on failure. No parser or allowlist modification.
  Matching raw pin plus category report resolves the historical
  predicate only, not model/runtime qualification.
- Offline CI must test the actual bounded adapter with injected
  response objects and forbidden-network guards, redirect/status/
  framing/length/deadline/hash refusal, exactly one request,
  close/cleanup and output redaction. Actual network path only
  under the separately approved manual workflow. No executable
  adapter or workflow is added by this proposal.

If the Nurse does not approve this separate route, do not retrieve.
If a later authorized run fails, the diagnostic is spent; return
the exact category and stop. A matching report permits narrow
review of the existing descriptor rule, not automatic staging.
Further artifact acquisition, verified installation, original
provider containment, dispatch and terminal settlement each need
their own review. No actual network or host action in R10a.


## R10b actual evidence and R10c narrow correction

The preceding proposals are historical. Original manual diagnostic
run 49108197517 was skipped; its authorization is spent. The separately
approved original run 49110340630, job 151068401324, on integrated
20f9639c5760006bc15802b3d6294569e1e36c76 succeeded (Hospital
#7672314227). The unchanged pin-first classifier observed 829 bytes,
BLOB_DESCRIPTOR_KEYS, four CONFIG/MODEL/TEMPLATE/LICENSE descriptors,
all required keys present, all digest formats and size classes valid,
zero unknown keys, no duplicate digest, config and aggregate caps
passing, aggregate 1545321637 bytes. Only MODEL had a BOUNDED_STRING
from; name was absent everywhere. No raw manifest persisted.
No model bytes acquired. Both diagnostic authorizations are spent.

Operator coordination relay #7672418479 approves source-only R10c:
after the unchanged exact pin, accept the existing three keys or
those same keys plus from only on a MODEL layer (not config), where
from is a nonempty string of at most 512 characters. Ignore its value:
the verifier returns only the digest-to-size map and existing fixed
registry blob URL construction is unchanged. All existing digest,
size, duplicate, cap, redirect and source checks remain. No name,
urls or unrelated optional fields admitted. This is not generic
manifest compatibility, an updated pin, or a native trust grant.
The classifier's original_refusal field continues to reflect the
parser at the revision being tested; historical R10b output remains
immutable evidence. Synthetic fixtures patch only their own pin;
actual raw bytes were not retained and no new live retrieval is
authorized. Independent review and a separate acquisition decision
are required. Stage1 dispatch, native admission and workstation
effects remain HOLD.
