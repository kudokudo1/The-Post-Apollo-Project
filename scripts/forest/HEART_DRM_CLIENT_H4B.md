# Heart H4b // AMD DRM client observation

DOC 1F · DEVELOPMENT ACTIVE · PRODUCTION HOLD.

## IMPLEMENTATION
Explicit existing cgroup, same-effective-UID PID and numeric DRM fd only.
Reuse I6 process identity/membership and I5 bounded reads. Check selected
fd character device major 226; read kernel fdinfo driver, PCI address,
client ID and resident VRAM. Accept standard drm-resident-vram and the
legacy AMD drm-memory-vram alias, refuse disagreement or missing metrics.
Cross-check device identity via sysfs character-device link and PCI path.
Hold process/group/device descriptors, sample client and device counters
twice, compare observable identities, boot and mount. No device open,
ioctl, enumeration of arbitrary processes or fd discovery, privilege
escalation, environment, command line, model load or inference.

Report one client's sampled resident VRAM separately from total device
VRAM and sampled device headroom. Do not add client bytes to used device
bytes or sum shared memory across clients. No public PCI/PID/fd/client IDs.
Reject missing or malformed data; no unknown-to-zero conversion.

Kernel reference:
- https://docs.kernel.org/gpu/drm-usage-stats.html
- https://docs.kernel.org/gpu/amdgpu/driver-misc.html

## HOW TO USE
After review and merge, developer-only diagnostic for an explicitly
established same-owner process/group and existing DRM fd. Use the
observe command with --cgroup, --pid and --fd. Do not run as root or
change service credentials to obtain access. System-owned Ollama is
outside this same-UID observer's ordinary operator scope.

## VERIFY
    python3 -B -m unittest discover -s tests/forest -p 'test_heart_drm_client_h4b.py' -v
Includes actual Linux non-DRM fd refusal and synthetic identity adapters
with real disposable descriptor reads. No actual AMD GPU trial.

## WATCH OUT FOR
A DRM client can share buffers or descriptors with other processes.
Client residency is not unique physical memory, exact model weight
allocation, complete GPU workload or verified Ollama device binding.
Other GPU APIs, unsupported drivers and distinct service UID remain
unobserved. Device-wide headroom is not allocatable capacity. Metadata
rechecks do not pin the remote open file description, exclude ABA,
or provide an atomic sample. One-second completed sampling window is
not a hard I/O deadline. No safe start, resource grant or production
permission. Do not derive P1 requirements/availability directly.

## NEXT / DECISIONS
AMD-only initial diagnostic, one explicitly selected client; no claim
of exhaustive attribution. Need Runtime-owned actual provider/runner
mapping and enforceable settings, conservative model demand and
operator-approved public trial. Independent Nurse2F review required.

## H4c // Pre-load selected accelerator budget

Operator full-Heart completion directive #7687517688. Extend the existing
H4b observer rather than CPU++ discovery or another polling service.
`observe_device(render_minor)` reads AMD device-wide VRAM before an Ollama
process exists, with exact explicit render minor, driver and device
identity, boot and two bounded samples. `evaluate_device_budget` uses
two fresh original snapshots, the larger observed used counter, an explicit
positive model demand and a separate positive policy reserve. No sum across
devices, no credit for client residency, no fallback to another GPU.
Missing demand or reserve refuses; passing arithmetic is CANDIDATE_FIT,
not proof of allocatable VRAM or authorization. Use kernel AMDGPU
mem_info_vram_total and mem_info_vram_used in bytes as documented above.
The function is importable by the existing Heart integration seam; no CLI,
background process, GPU device open, model load or provider change.
Actual selected accelerator mapping, enforcement, calibrated demand and
desktop/native validation remain Runtime/Spirit/Heart joint evidence.

## H4d // Original selected device to runtime client mapping

The existing `observe(path, pid, fd_number, expected_device=original)`
accepts the original H4c DeviceSnapshot and refuses a different boot,
kernel device identity, render minor, changed VRAM total, or a client
observation preceding the selected snapshot. Rechecks the fixed render
link and AMD driver across the observation. Uses the original selected
same-owner process membership and DRM fd identity checks; no scanning or
new device access. `selected_preload_device_matched` is a narrow observed
client/device relationship, not provider authentication, exhaustive
descendant or physical VRAM attribution, or continued enforcement.
The original pre-load capacity sample is not a fresh budget after load.
Runtime must supply independently held provider/runner identity and the
actual relevant client descriptors; Spirit owns device access enforcement.


## H4e // One-shot actual desktop pre-load capacity

After review/merge, the existing H4b CLI supports an explicitly selected
AMD render node, e.g. for a previously verified renderD128:
`/usr/bin/python3 -B scripts/forest/heart_drm_client_h4b.py preload --render-minor 128`.
No model/provider process required. Reuse H4c device readings, P0 host
MemAvailable and H3 host PSI parser. Two same-device observations inside
one completed one-second window, lower host available and higher device
used, host stall deltas and pressure flag. No device discovery, polling,
process start, ioctl, root, network, writes or guessed resource demand.
No alternate device on refusal. This is actual capacity telemetry, not
a mixed-placement fit claim, authenticated device grant or trial.
