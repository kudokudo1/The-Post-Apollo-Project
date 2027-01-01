# CPU++ Storage // empty-data-group reclaim

## Scope and status

This is a reviewed source-level route, not an installed privileged operation. The
Storage meter remains observation-only until a trusted package installs the
helper and policy. The control then performs exactly one administrator-authorized
empty-data-group reclaim on the selected mounted Btrfs volume. No file deletion,
automatic balance, force, relocation of non-empty groups, metadata balance,
arbitrary filters, or privileged shell execution is admitted. Empty data groups
may not exist; completion does not guarantee newly unallocated space.
Do not use this as an emergency tool on an exhausted filesystem. V1's real
disposable test completed one empty data relocation yet physical unallocated
decreased by 824 MiB. V2 explicitly distinguishes command completion and measured
capacity delta, refuses a zero-used data pool, and requires a V2 installed helper.

## Trusted packaging boundary

Existing MemoryOperation delegates to the shared TimeResyncAuthW one-shot
Polkit agent. That installed swap helper is not reusable for Btrfs. This lane
shares the same agent and mutually exclusive system-auth coordinator; it does
not introduce a new broker, password store, or a reusable grant.

The repository now contains the review-only [Fedora RPM build recipe](../../packaging/fedora/storage-reclaim/README.md) and a hosted isolated Silverblue kernel qualification. The resulting RPM is explicitly unsigned, not a deployable trust grant. A separately authorized, reviewed Fedora RPM/Atomic layering package must
install exactly these artifacts from the reviewed release (not a mutable user
checkout). Install locations, owners and modes:

| Reviewed source | Installed location | Owner/mode |
|---|---|---|
| scripts/post-apollo-btrfs-reclaim | /usr/libexec/post-apollo-btrfs-reclaim | root:root 0755 |
| config/polkit/org.postapollo.storage.reclaim.policy | /usr/share/polkit-1/actions/org.postapollo.storage.reclaim.policy | root:root 0644 |

The executable uses /usr/bin/python3 -I, not environment-based interpreter
selection, and verifies its installed path and that every ancestor of both
artifacts is root-owned, non-writable by unprivileged users, and not a symlink.
Fedora Atomic's /usr/local normally resolves through /var/usrlocal; this route
instead uses the fixed trusted /usr/libexec path supplied by a signed package.
The policy requires active-session administrator authentication (not auth_admin_keep),
and matches the executable and exact first argument. It allows no inactive or
remote authorization shortcut. The app never runs an elevated checkout script
or sudo. Installation, package activation/reboot, and a real operation on the
user's disk remain separately approved deployment steps.

## User interaction and receipt

- System > Storage > mounted Btrfs volume > right-hand CAP > RECLAIM SPACE. Select only the
  observed mount with valid FSID and mount instance ID. First click arms; second
  click explicitly asks the existing native authorization agent. Cancel,
  target/navigation change and arm expiry disarm the request.
- After authentication, the installed owner revalidates mountinfo and opens the
  exact directory; mounts must be writable Btrfs and match the original
  filesystem UUID and kernel mount ID. The open descriptor pins the actual
  filesystem through the status check, operation, and readback.
- Refuse existing running or paused balance, an exclusive device operation,
  mixed allocation pools, missing devices, unreadable status, stale target,
  unknown counters, and read-only mounts. V2 additionally reads precisely
  `allocation/data/bytes_used` immediately before the balance and refuses
  when it is zero: the kernel can force-allocate a new data chunk in that
  condition to preserve the data profile. No arbitrary general headroom
  threshold is implied; near-full operation is not qualified. Kernel itself serializes concurrent
  starts. Every failure after issuing the operation is treated as unverified
  until actual observation. No automatic retries, cancellation or resume.
- The only action is the kernel equivalent of `btrfs balance start -dusage=0`:
  BTRFS_IOC_BALANCE_V2 using DATA (1), data.USAGE (2) with data.usage=0 and every
  other byte zero. No arbitrary executable or CLI parameters. The exact
  Linux UAPI struct has size 1024, data.flags byte offset 80, and progress
  receipt offset 424. Using the pinned fd avoids path re-resolution after
  privilege has been granted.
- The global owner remains busy while the native kernel call runs, even when the
  menu closes. The UI says it is in progress, not an invented percentage.
  Authentication wait is bounded; the already-issued kernel operation is
  not interrupted by a GUI timeout or repeated. The completion receipt reports
  actual completed group count, before/after physical unallocated bytes, signed
  delta and gained/no-change/decreased outcome; the UI warns explicitly on
  decreased capacity. A successful operation is not equivalent to gained space;
  other live workloads can change these values. Refresh the existing telemetry
  owner afterward. Recovery from a dead shell is observation + fresh
  authorization, never auto-resume or re-submit.

## Verification gate

Synthetic tests assert exact ioctl payload, mount-ID/FSID refusal, busy/paused
and mixed/permission cases, one attempt on kernel error, zero changed space,
readback and no uninstalled/arbitrary command execution. Actual native UI
preview in an isolated shell must show absent installed helper as unavailable.
Before production deployment, independently review the privileged source and
signed installation path, validate the exact Fedora Polkit action in a
disposable test VM with a disposable Btrfs volume, including interrupted,
read-only, stalled and concurrent operations, and obtain operator approval
for the trusted package installation. No live balance or installation has been
attempted for this draft.

V2 positive qualification requires a populated volume, an independently observed
committed empty allocated data group, real before/after per-class data/metadata/system
logical and physical counters, positive measured device-unallocated delta, retained
file checksum and rollback. No empty group or no positive delta is a blocked
qualification, not an artificial pass. No deployment, signer enrollment or operation
on the user's exhausted host is authorized by these tests.
