# Independent high-metadata qualification (disposable hosted Fedora only)

The unchanged V2 helper has a real near-allocated witness in run 53140239478:
physical unallocated 1,048,576 → 5,235,539,968 bytes, six completed empty-data
groups, retained checksums and real atomic RPM rollback. That witness did not
establish high metadata: the committed metadata used before reclaim was
2,097,152 / 268,435,456 bytes. The original full-data workload had used
7,618,560 bytes before its contiguous scratch deletion.

This separate hosted matrix variant uses the same unsigned reproducible review
RPM and official pinned offline Fedora Silverblue, but a fresh independent
second 8 GiB virtual disk with serial PASTORCI-META-v1. The existing ordinary
and near-allocated variant remains separate. No actual user device is attached.

1. Reuse exact fresh-prefix and ordinary file-allocation geometry, require
   independently measured physical unallocated at most 1 MiB.
2. Before deleting scratch data, write retained *normal* empty files with
   deterministic bounded ordinary user extended attributes. The kernel's actual
   Btrfs node size is checked first. Commit each batch, shrinking from 128
   attributes to 16 and then four as metadata increases. Bound to 40,000
   attributes, stop immediately on a failed write/sync or unallocated drift;
   no force-chunk knob, metadata allocation control, delete-on-error or retry.
   Target 93% actual metadata occupancy to allow the small metadata release
   caused by the existing ordinary scratch deletion.
3. Verify the exact metadata corpus and checksum all previously retained
   ordinary files. Only delete the same contiguous majority of disposable
   scratch files. Independently require all of:
   - physical unallocated ≤1,048,576 bytes;
   - metadata used / logical metadata total ≥90%, using integer arithmetic;
   - nonzero data, internally free data ≥1 GiB;
   - committed empty AND populated data groups;
   - metadata corpus survives and previously retained data survives.
4. The strict witness reads the actual Btrfs sysfs class counters and the
   independent Btrfs-progs SPACE_INFO filesystem usage -b byte counts, plus
   pinned DEV_INFO physical allocation. The duplicate metadata profile is
   confirmed. The workload never invokes BALANCE_START; the existing exact
   installed V2 reclaim-empty-data is called at most once after the gates.
   The actual physical unallocated delta must be positive, with a nonzero
   completed-group receipt. Processed chunks alone do not count.
5. Verify exact retained metadata attributes and data checksums again. Do not
   convert profile, move partial groups, or retry on refusal. The separate
   boot-volume atomic rollback is still staged on ordinary expected pressure/
   retirement failure; the host insists on exact rollback and all strict high
   receipts before success. An unreproduced workload is BLOCKED, not PASS.

Btrfs-progs cmds/filesystem-usage.c blob f03a0a70d7b75cec41eaf93bdb241dd7669ac57d
documents raw class SPACE_INFO output; Linux fs/btrfs/sysfs.c blob
6d2cb40cc7e7ee334675d01cb57282ad7afad6ce exposes actual nodesize. Linux
fs/btrfs/xattr.c blob 3df0e7be4e8a734ed9bd0b37043b5ceea58391d1 uses ordinary
leaf-bounded xattrs. These are not production tuning knobs.

Local tests cover exact thresholds, raw parser, actual small temporary xattr
corpus (mocked counters), mutation detection, stop on ENOSPC, physical drift,
and source guard/rollback contracts. The host additionally matches the exact
FSID/mount, successful pre/post metadata corpus digest and independent raw
metadata/physical receipt; a missing or mismatched record cannot pass. The hosted kernel experiment is required;
no local or production qualification is claimed. The fixture thresholds do
not change V2 admission, runtime flags, package, signing or deployment.

Run 53146231248, high-metadata job 164575191653, independently reached
249,692,160 / 268,435,456 bytes (93.02%) and exactly 1,048,576 physical bytes
unallocated with 14,528 attributes. It stopped at CORPUS_INVENTORY_CHANGED
before deleting scratch or invoking V2; atomic rollback remained qualified.
Linux v6.18 fs/btrfs/inode.c blob 6282911e536f08d3833448b01bcd08aa751445a3
shows that btrfs_opendir snapshots the last directory index and readdir stops
at that index. The fixture had opened its corpus directory before creating
any batches; listdir(fd) shares that open description. Fresh openat(".")
enumeration after commits now checks the same pinned directory inode and the
same exact generated-name set, followed by unchanged attribute/digest checks.
A regression models the stale directory snapshot and verifies exact refusal
with bounded missing/extra generated-name diagnostics. The old failure did
not record names; actual hosted correction still needs a new full witness.
