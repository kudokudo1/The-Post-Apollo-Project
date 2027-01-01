# CPU++ Storage Reclaim Fedora package

This source package is part of Post Apollo, but it is **not** a release or
automatic installation. The only package contents are the reviewed
`scripts/post-apollo-btrfs-reclaim` helper, its one-shot Polkit policy and
the repository license. No daemon, timer, boot service, post-install
script, SELinux relaxation, or automatic balance is installed.

## Review build (no root, no keys)

Fedora 44 build dependencies: rpm-build, redhat-rpm-config, rpm2cpio,
cpio, Python 3, diffutils, findutils and git. The build recipe reads the
source revision's timestamp (or an explicit SOURCE_DATE_EPOCH), builds in
an isolated temporary directory, verifies root:root mode declarations and
byte-exact extracted payload with RPM metadata, and emits an **unsigned**
RPM and SHA-256 manifest outside the checkout.

The hosted review job builds the same input twice in Fedora 44 and compares
the entire RPM, then exposes a short-retention artifact explicitly named
UNSIGNED-REVIEW-ONLY. It never signs or installs on the runner.

## Actual qualification

The separate hosted KVM job boots a pinned official Fedora Silverblue 44
ISO with networking disabled, stages the exact SHA-matched unsigned
local RPM in a fresh disposable Atomic deployment, reboots, verifies
root ownership and loaded one-shot policy under enforcing SELinux, then
powers down the verified pending deployment, boots on the explicit original
disk with a separate fresh 8 GiB virtual drive bearing the test serial,
and formats only that fresh drive. The final rollback boot runs without
the data fixture attached. It tests the installed helper against the real Btrfs
kernel, refuses stale/unauthorized/read-only/unmounted targets, compares
independent physical allocation receipts and retained file checksums, and
rolls back the local RPM across another boot. V2 requires a positive measured physical-unallocated delta on an
actually populated volume with a committed empty allocated data group;
a no-op, decrease, disappearing group or absent group is reported as a
blocked qualification, never as recovered space. The guest independently
records data/metadata/system logical and physical used/total before and
after, then checks retained data and rollback even if positive proof is
absent. The guest has no
production release key or root trust enrollment. Each boot has independent
kernel/systemd and qualification serial channels, a pre-operation entry
witness, an early no-entry watchdog, QEMU stderr and QMP screenshot/status
diagnostics preserved outside VM cleanup as hosted artifacts. The first
qualification attempt had an empty guest log after a successful installer;
the improved witness distinguishes a boot failure from an entered test
failure, and does not extend the original silent timeout. The successor reached the pending deployment, installed boot, root-owned package and actual policy, stale/unauthorized refusals, and the fresh Btrfs fixture. Its first helper invocation returned nonzero; the former guest swallowed the refusal receipt. The guest now records the full first-attempt result before abort, and logs read-only installed guard-stage witnesses (including exact mount ID/FSID, allocation flags, exclusive operation, balance status and device allocation). A refusal never triggers another balance. The next run showed a correct filesystem UUID, pinned mount ID, writable filesystem, valid allocation flags and device bytes, but `mounted-rw:false` and `stale-target`. Its shutdown console named the mount `/var/mnt/postapollo-storage-ci-volume`; the fixture had passed the Silverblue alias `/mnt/postapollo-storage-ci-volume`. The fixture now derives the literal decoded kernel mountinfo target by exact mount ID (same contract as the collector), records the requested/resolved paths and actual mount row, and proves the alias is refused. That fixture-only correction left the V1 production guard and helper bytes unchanged. Direct authorized-root
kernel execution and unauthenticated Polkit refusal in the disposable
guest do not prove successful interactive desktop authentication.

## Production availability

1. Obtain a green exact-revision disposable package/VM qualification and
   independent review of the root helper and Polkit boundary.
2. Use an already authorized release signing identity and establish
   expected trusted package provenance in the existing deployment process.
   The unsigned fixture and its checksum are not production trust.
3. With the operator's separate deployment authorization, stage the signed
   local package in the normal Fedora Silverblue deployment transaction
   (or normal Fedora package transaction on mutable Fedora). Verify the
   transaction really contains this package, then boot/activate the
   deployment with the operator's approval.
4. Reopen CPU++ System > Storage > CAP. The ordinary unprivileged installed
   helper probe checks the exact installed root-owned helper and policy;
   only then can Reclaim Space be armed and explicitly authorized through
   the existing system authentication agent.

No workstation install, signer enrollment, reboot, or real reclaim is
implied by a review build or VM test. See the governing
`MODEL/contracts/cpuplus-storage-empty-data-reclaim.md` for operation
scope and failure semantics.


## Why V2 is deliberately narrower

The earlier unsigned V1 disposable Linux 6.19.10 run `53051974975`
proved one empty data group relocation completed, yet independently
matched physical unallocated bytes **decreased by 824 MiB** (8,027,897,856
to 7,163,871,232). The retained-data second operation completed zero
groups and gained zero bytes. Linux's `btrfs_may_alloc_data_chunk`
can force-allocate a replacement data chunk when its data-space
`bytes_used` counter is zero, even in an empty-only balance. The
exact per-class counters were not retained in V1.

V2 (RPM release 2) reads the exact kernel data-space usage immediately
before issuing any balance and refuses a zero data pool. It returns the
measured counter and current unallocated bytes for that refusal. Every
completed receipt now states signed before/after delta and capacity
outcome separately from group count. The app strictly requires the V2
installed helper and clearly warns red when unallocated bytes decrease.
No automatic retry; no gain is guaranteed on populated filesystems,
either. This is **not an exhausted-filesystem recovery tool**. A
general low-headroom threshold has not been qualified and is not
invented here. The user's already-wedged system must not be used as
this experiment; do not install or run this helper there.

The V2 disposable fixture first proves a fresh zero-data pool is refused,
then uses one ordinary populated-file workload, inspects committed
block-group items for real empty data allocation, and attempts the fixed
operation at most once only if evidence exists. If cleaner behavior
means no empty group persists, or completion produces no capacity gain,
the run retains the actual class evidence, reports blocked qualification,
and rolls back. There is no artificial forced allocation or cleaner
disable to create a favorable result.

## Constrained-allocation evidence extension (test only)

The additional workload writes at most 64 fresh 128 MiB ordinary files on the
already-verified disposable 8 GiB virtual disk, removes a contiguous majority,
checksums the retained files and independently measures all allocation classes.
It attempts the **unchanged V2** empty-only operation once on this new workload
only if physical unallocated is at most 1 MiB, at least 1 GiB remains free inside
data groups, the data pool is populated and committed empty data groups exist.
It records metadata pressure separately; a positive result at low metadata
usage is not proof for high-metadata-pressure recovery. The fixture reports
blocked if the desired state disappears (including normal background cleaner
behavior), no empty groups are observed, or the measured physical delta is not
positive. The retained files and Atomic rollback are still verified. No V3
helper, production headroom threshold, low-usage relocation, broad balance,
or production approval is introduced by this evidence-only experiment.

### Exact synthetic device-tail alignment follow-up

The first constrained run 53126290213 correctly refused to execute its near-full
operation: it independently found 21 MiB unallocated, not the required 1 MiB,
with 6,101,663,744 bytes free inside data chunks. Ordinary empty-only reclaim,
retained checksums and Atomic rollback passed. The follow-up retains the strict
1 MiB admission gate. Before deleting its new scratch files, on the same
serial/size/FSID/mount-ID-verified disposable 8 GiB guest disk, it inventories
all committed physical DEV_EXTENT records and matches their lengths to the
independent allocation-class totals. Only a small, completely free trailing
range may be removed from the synthetic **Btrfs logical device size**, once.
It independently rechecks every physical extent and allocation-class total,
actual logical size, unchanged identity, and exact 1 MiB remaining. No allocated
extent may intersect the proposed removed tail; a fragmented tail, failed
resize, changed allocation, or missing evidence is blocked, not retried. No
physical/host partition is resized. The subsequent one unchanged V2 attempt
still requires committed empty data groups, internal free capacity, positive
measured delta, and all retained-file checksums. This fixture alignment is
not a new Reclaim Space operation or a production recovery recommendation.
High metadata pressure remains a separate, explicitly unqualified workload.

### Typed device-extent observation follow-up

Run 53132016247 again left 21 MiB unallocated. The raw mounted-device
`dump-tree` command returned no usable inventory, and its guest-only stderr
was not retained; the exact command-level failure therefore cannot be
reconstructed. Replace that fragile textual prerequisite with the Linux 6.19
read-only `BTRFS_IOC_TREE_SEARCH_V2` query on the exact mounted guest fixture,
restricted to device tree 4, device ID 1, DEV_EXTENT key 204. The binary UAPI
record lengths, monotonic bounded pagination, single-device identity, physical
nonoverlap, and independent allocation sums are validated. Two complete
identical read-only snapshots and matching pinned mount/device/unallocated
receipts are necessary before any fixture-tail alignment. Exact ioctl or
validation refusals are now emitted to the VM serial log. No mutation API or
broader filter is introduced, and the 1 MiB / internal free data / retained
checksum / positive capacity gates and previous rollback remain unchanged.
