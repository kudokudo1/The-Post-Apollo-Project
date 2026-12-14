# Spirit mixed accelerator integration candidate

Development only. Not a replacement for R41f or an admission/settlement issuer.
No native launch or workstation change is authorized by this document.

## Ownership and actual sequence

1. Heart supplies an independently approved original AttemptRef and envelope
   (S4 currently accepts only existing fixed CPU/RAM/swap/task limits, plus
   advisory selected-device capacity). Runtime retains original scope,
   deadline, immutable artifact inputs and selected-device reference.
2. Runtime prepares a separately approved mixed original. The device policy
   must be the reviewed headless rules plus exactly the selected render
   node r/w. The private root must expose just that render node. The staging
   layout is a candidate, not proof of a working driver: runtime/vulkan
   contains the exact loader, canonical absolute RADV ICD, driver and
   reviewed dependency files. Verify dependency closure, no unapproved
   library/layer search, driver/probe artifact identity, DAC and continuous
   attachment custody before use. No KFD or broad device group grant.
3. Supervisor calls spirit_mixed_integration.verify_mixed_prefix while the
   original payload is still gated. It composes original credentials,
   network/descriptor, immutable input, root and effective device policy
   checks with S4 exact resource readback. Return is observation only.
4. After separately authorized progression, dedicated nonroot payload calls
   verify_mixed_payload_inputs with the original manifest, exact clean
   provider environment and original render node identity. Runtime runs
   the exact compiled spirit_vulkan_discovery_s2 binary under a bounded
   original deadline in this same isolated root. Output must be exactly
   SPIRIT_VULKAN_SELECTED_DEVICE_OBSERVED and exit status zero; any failure
   terminates the original, never retries with CPU or another GPU. This
   probe can open driver resources but does not create a logical device.
5. Runtime owns actual Ollama launch and backend request, actual loaded
   library/provenance, nonzero layer offload and independent complete
   post-launch confinement (including runner socket/file/descriptor/root
   inventory, which is NOT yet generalized by this candidate). Spirit
   pin_original_accelerator_members and retain_accelerator_retirement bind
   the exact original provider/runner and selected device. Maintain
   continuous device policy/containment custody and original watchdog.
6. After original terminal/reap, S4 observe_retirement consumes retained
   S3 witness and attaches exact attempt. Heart independently accounts
   fresh availability; neither observed exit nor device-wide VRAM reading
   implies physical release or grants redistribution.

## Remaining integration blockers

- Runtime-approved staged driver dependency inventory, loader and actual
  installed Ollama backend; empty sysfs may prevent RADV discovery.
- Exact dedicated UID access without global group/ACL relaxation.
- Actual selected-device policy setup and private mount setup in Runtime.
- Complete post-launch confinement of runner and backend-specific network
  and mapped library checks. No GPU offload proof yet.
- Separate approved native no-inference discovery and mixed inference,
  actual retirement and resource calibration. Strict VRAM caps unsupported.

Do not merge into main during the R41f pinned qualification window.
Consolidation preserves exact reviewed component blobs; no Heart or Runtime
owner file changes. Runtime and Nurse review this candidate before enabling
any new callsite.
