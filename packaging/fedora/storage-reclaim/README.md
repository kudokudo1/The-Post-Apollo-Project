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
rolls back the local RPM across another boot. A kernel no-op (no empty
groups) is reported as such, never as recovered space. The guest has no
production release key or root trust enrollment. Each boot has independent
kernel/systemd and qualification serial channels, a pre-operation entry
witness, an early no-entry watchdog, QEMU stderr and QMP screenshot/status
diagnostics preserved outside VM cleanup as hosted artifacts. The first
qualification attempt had an empty guest log after a successful installer;
the improved witness distinguishes a boot failure from an entered test
failure, and does not extend the original silent timeout. The successor reached the pending deployment, installed boot, root-owned package and actual policy, stale/unauthorized refusals, and the fresh Btrfs fixture. Its first helper invocation returned nonzero; the former guest swallowed the refusal receipt. The guest now records the full first-attempt result before abort, and logs read-only installed guard-stage witnesses (including exact mount ID/FSID, allocation flags, exclusive operation, balance status and device allocation). A refusal never triggers another balance. The next run showed a correct filesystem UUID, pinned mount ID, writable filesystem, valid allocation flags and device bytes, but `mounted-rw:false` and `stale-target`. Its shutdown console named the mount `/var/mnt/postapollo-storage-ci-volume`; the fixture had passed the Silverblue alias `/mnt/postapollo-storage-ci-volume`. The fixture now derives the literal decoded kernel mountinfo target by exact mount ID (same contract as the collector), records the requested/resolved paths and actual mount row, and proves the alias is refused. The production guard and helper bytes are unchanged. Direct authorized-root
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
