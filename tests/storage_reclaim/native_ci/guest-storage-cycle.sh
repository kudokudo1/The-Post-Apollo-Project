#!/usr/bin/bash
# Runs only inside a fresh networkless GitHub-hosted Fedora KVM guest.
set -Eeuo pipefail
export LC_ALL=C
# ttyS0 remains the independent kernel/systemd console. This device is
# attached by the disposable host runner before each installed guest boot.
exec >/dev/ttyS1 2>&1
echo "STORAGE_VM_GUEST_SCRIPT_ENTRY // shell entered"
stage=/var/lib/postapollo-storage-ci-stage
store=/var/lib/postapollo-storage-ci-assets
marker=/etc/postapollo-storage-ci-only
pkg=post-apollo-storage-reclaim
helper=/usr/libexec/post-apollo-btrfs-reclaim
policy=/usr/share/polkit-1/actions/org.postapollo.storage.reclaim.policy
fixture_alias=/mnt/postapollo-storage-ci-volume
fixture="$fixture_alias"
seed=/mnt/postapollo-storage-ci-seed
device_path=/dev/disk/by-id/virtio-PASTORCI-DATA-v1
fail() { echo "STORAGE_VM_FAIL // $1"; exit 78; }
trap 'rc=$?; if (( rc != 0 )); then echo "STORAGE_VM_FAIL // UNEXPECTED_EXIT_$rc"; systemctl poweroff --no-block || true; fi' EXIT
[[ -f "$marker" && "$(cat "$marker")" == DISPOSABLE_POSTAPOLLO_STORAGE_V1 ]] || fail "GUEST_MARKER"
[[ "$(stat -c '%u %a' "$marker")" == "0 600" ]] || fail "GUEST_MARKER_OWNER"
profile_marker=/etc/postapollo-storage-ci-profile
[[ -f "$profile_marker" && "$(stat -c '%u %a' "$profile_marker")" == "0 600" ]] || fail "FIXTURE_PROFILE_MARKER"
profile="$(cat "$profile_marker")"
case "$profile" in
  near-allocated) second_serial=PASTORCI-NEAR-v1; second_label=PASTORCI_NEAR ;;
  high-metadata) second_serial=PASTORCI-META-v1; second_label=PASTORCI_META ;;
  *) fail "DISPOSABLE_PROFILE_UNKNOWN" ;;
esac
metadata_pressure=/usr/local/libexec/pa-storage-metadata-pressure.py
[[ "$(stat -c '%u %a' "$metadata_pressure")" == "0 700" ]] || fail "METADATA_WORKLOAD_SCRIPT"
echo "STORAGE_VM_FIXTURE_PROFILE // $profile"
[[ -e /run/ostree-booted && "$(getenforce)" == Enforcing ]] || fail "ENFORCING_ATOMIC_BOOT"
grep -Fq 'Fedora release 44' /etc/fedora-release || fail "FEDORA44"
ostree admin status | grep -iq silverblue || fail "SILVERBLUE"
[[ "$(systemd-detect-virt)" == kvm || "$(systemd-detect-virt)" == qemu ]] || fail "NOT_VM"
[[ -z "$(find /sys/class/net -maxdepth 1 -type l ! -name lo -printf '%f ')" ]] || fail "NETWORK_NOT_ISOLATED"
phase="$(cat "$stage")"
echo "STORAGE_VM_STAGE // $phase"
case "$phase" in
initial)
  ! rpm -q "$pkg" >/dev/null 2>&1 || fail "PACKAGE_PREEXISTS"
  [[ ! -e "$helper" && ! -e "$policy" ]] || fail "HELPER_PREEXISTS"
  install -d -m 0700 "$store" "$seed"
  mount -o ro /dev/disk/by-label/PASTORCI "$seed" || fail "SEED_MISSING"
  (cd "$seed" && sha256sum -c --status storage-reclaim-rpm.sha256) || fail "RPM_DIGEST"
  rpmfile="$seed/post-apollo-storage-reclaim-unsigned.rpm"
  [[ "$(rpm -qp --qf '%{NAME} %{VERSION} %{RELEASE} %{ARCH}' "$rpmfile")" == "$pkg 1.0.0 2.fc44 noarch" ]] || fail "PACKAGE_ID"
  [[ -z "$(rpm -qp --scripts "$rpmfile")" && -z "$(rpm -qp --triggers "$rpmfile")" ]] || fail "SCRIPTLETS"
  rpm -qpi "$rpmfile" | grep -F 'Signature   : (none)' || fail "UNEXPECTED_SIGNATURE_TEST_ONLY"
  install -m 0600 "$rpmfile" "$store/post-apollo-storage-reclaim-unsigned.rpm"
  umount "$seed"
  cat /proc/sys/kernel/random/boot_id >"$store/initial-boot"
  # Local, unsigned CI RPM only. Repository/signature trust is NOT modified.
  # Disable cached remote repo fallback in this disposable guest.
  shopt -s nullglob
  for file in /etc/yum.repos.d/*.repo; do
    sed -i -E 's/^[[:space:]]*enabled[[:space:]]*=[[:space:]]*[01][[:space:]]*$/enabled=0/' "$file"
  done
  echo installing >"$stage"
  cat >/run/pa-storage-layer-worker.sh <<'WORKER'
#!/usr/bin/bash
set +e
timeout --signal=TERM --kill-after=15s 480s rpm-ostree install --cache-only \
    /var/lib/postapollo-storage-ci-assets/post-apollo-storage-reclaim-unsigned.rpm \
    >/var/tmp/pa-storage-install.log 2>&1
printf '%s\n' "$?" >/run/pa-storage-worker-result
WORKER
  chmod 0700 /run/pa-storage-layer-worker.sh
  systemd-run --quiet --unit=pa-storage-layer-worker --property=Type=exec /usr/bin/bash /run/pa-storage-layer-worker.sh
  # Independently inspect the real pending deployment, not just exit status.
  for ((n=0;n<60;n++)); do
    if timeout --signal=TERM --kill-after=3s 12s rpm-ostree status --json >/run/pa-storage-status.json 2>/dev/null &&
       python3 - /run/pa-storage-status.json <<'PY'
import json,re,sys
s=json.load(open(sys.argv[1]))
d=s.get("deployments") or []
assert len(d)>=2 and s.get("transaction") is None
head=d[0]
assert head.get("booted") is False
refs=head.get("requested-local-packages") or []
assert any(isinstance(r,str) and re.fullmatch(r"(?:sha256:[a-fA-F0-9]{64}:)?post-apollo-storage-reclaim-1\.0\.0-2\.fc44\.noarch",r) for r in refs)
PY
    then
      if [[ -s /run/pa-storage-worker-result ]]; then
        [[ "$(cat /run/pa-storage-worker-result)" == 0 ]] || fail "RPM_LAYER_WORKER_FAILED"
      fi
      echo layer_pending >"$stage"
      echo "STORAGE_VM_PASS // REAL_PENDING_ATOMIC_LOCAL_RPM"
      sync
      # The host verifies this receipt and powers the same installed disk
      # up again with the fresh data image attached only for the next phase.
      systemctl poweroff --no-block
      exit 0
    fi
    if [[ -s /run/pa-storage-worker-result && "$(cat /run/pa-storage-worker-result)" != 0 ]]; then
      tail -n 35 /var/tmp/pa-storage-install.log || true
      fail "RPM_LAYER_FAILED"
    fi
    sleep 10
  done
  fail "RPM_LAYER_PENDING_UNVERIFIED"
  ;;
installing) fail "UNAUTHORIZED_REBOOT_BEFORE_PENDING" ;;
layer_pending)
  [[ "$(cat /proc/sys/kernel/random/boot_id)" != "$(cat "$store/initial-boot")" ]] || fail "NOT_REBOOTED"
  cat /proc/sys/kernel/random/boot_id >"$store/layer-boot"
  [[ "$(rpm -q --qf '%{NAME} %{VERSION} %{RELEASE} %{ARCH}' "$pkg")" == "$pkg 1.0.0 2.fc44 noarch" ]] || fail "LAYER_ABSENT"
  verification="$(rpm -V --nomtime "$pkg")" || fail "INSTALLED_PAYLOAD_VERIFICATION"
  [[ -z "$verification" ]] || fail "INSTALLED_PAYLOAD_VERIFICATION"
  [[ "$(stat -c '%u %g %a' "$helper")" == "0 0 755" && "$(stat -c '%u %g %a' "$policy")" == "0 0 644" ]] || fail "ROOT_OWNED_PATHS"
  [[ "$("$helper" probe)" == '{"version":2,"state":"ready"}' ]] || fail "INSTALLED_HELPER_PROBE"
  pkaction --action-id org.postapollo.storage.reclaim-empty-data --verbose >"$store/polkit-action"
  grep -Eq 'implicit any:[[:space:]]+no' "$store/polkit-action" || fail "POLKIT_ANY"
  grep -Eq 'implicit inactive:[[:space:]]+no' "$store/polkit-action" || fail "POLKIT_INACTIVE"
  grep -Eq 'implicit active:[[:space:]]+auth_admin$' "$store/polkit-action" || fail "POLKIT_ONE_SHOT"
  grep -Fq 'org.freedesktop.policykit.exec.path -> /usr/libexec/post-apollo-btrfs-reclaim' "$store/polkit-action" || fail "POLKIT_PATH"
  grep -Fq 'org.freedesktop.policykit.exec.argv1 -> reclaim-empty-data' "$store/polkit-action" || fail "POLKIT_OPERATION"
  echo "STORAGE_VM_PASS // BOOTED_ROOT_OWNED_EXACT_PACKAGE_AND_POLICY"
  # The only writable test device is a fresh independent QEMU image.
  [[ -b "$device_path" ]] || fail "DEDICATED_VIRTUAL_DISK_MISSING"
  dev="$(readlink -f "$device_path")"
  [[ "$dev" == /dev/vdb && "$(lsblk -dn -o SERIAL "$dev" | xargs)" == PASTORCI-DATA-v1 ]] || fail "WRONG_TEST_DEVICE"
  [[ "$(blockdev --getsize64 "$dev")" == 8589934592 && "$(lsblk -dn -o TYPE "$dev" | xargs)" == disk ]] || fail "WRONG_TEST_DEVICE_SIZE"
  [[ "$(lsblk -nro NAME "$dev" | wc -l)" == 1 ]] || fail "TEST_DISK_NOT_EMPTY"
  ! findmnt -rn -S "$dev" >/dev/null 2>&1 || fail "TEST_DISK_ALREADY_MOUNTED"
  ! blkid "$dev" >/dev/null 2>&1 || fail "TEST_DISK_HAS_EXISTING_SIGNATURE"
  mkfs.btrfs -q -d single -m dup -L PASTORCI_DATA "$dev"
  install -d -m 0755 "$fixture"
  mount "$dev" "$fixture"
  fsid="$(blkid -s UUID -o value "$dev")"
  mid="$(findmnt -n -o ID --target "$fixture")"
  [[ "$fsid" =~ ^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$ && "$mid" =~ ^[0-9]+$ ]] || fail "TARGET_RECEIPT"
  # The collector publishes the literal decoded mount-table target, NOT an
  # arbitrary path that happens to open the same filesystem. On Silverblue
  # /mnt resolves to /var/mnt. Use the exact recorded kernel mount instance.
  fixture="$(python3 - "$fixture_alias" "$mid" "$dev" <<'CANONICAL_MOUNT'
import json,os,re,sys
requested,mid,device=sys.argv[1:]
def unescape(token):
    return re.sub(r"\\([0-7]{3})",lambda m:chr(int(m[1],8)),token)
with open("/proc/self/mountinfo",encoding="utf-8",errors="surrogateescape") as stream:
    rows=[]
    for line in stream:
        head,sep,tail=line.partition(" - ")
        fields,fs=head.split(),tail.split()
        if sep and len(fields)>=6 and len(fs)>=2 and fields[0]==mid:
            rows.append((line.rstrip("\n"),fields,fs))
assert len(rows)==1,("expected exactly one kernel mount ID",mid,rows)
line,fields,fs=rows[0]
target,source=unescape(fields[4]),unescape(fs[1])
resolved=os.path.realpath(requested)
assert target==resolved and fs[0]=="btrfs" and "rw" in fields[5].split(","),(target,resolved,fs,fields)
assert os.path.realpath(source)==os.path.realpath(device),(source,device)
print("STORAGE_VM_MOUNT_RECEIPT // "+json.dumps({"requested":requested,"resolved":resolved,"mountId":int(mid),"mountInfo":line,"source":source,"target":target},sort_keys=True),file=sys.stderr,flush=True)
print(target)
CANONICAL_MOUNT
)" || fail "CANONICAL_MOUNT_RECEIPT"
  [[ -d "$fixture" && "$(readlink -f "$fixture")" == "$fixture" ]] || fail "NONCANONICAL_FIXTURE"
  nochange() {
    local required="$1"; shift
    local out rc=0
    out="$("$@" 2>&1)" || rc=$?
    [[ "$rc" != 0 ]] || fail "REFUSAL_SUCCEEDED"
    printf '%s' "$out" | python3 -c 'import json,sys; r=json.load(sys.stdin); assert r["state"]==sys.argv[1],r' "$required" || fail "WRONG_REFUSAL"
  }
  # Independently prove the path alias is refused, even though it resolves to
  # the same mounted volume and the FSID/mount ID are correct. If a future
  # fixture image has a literal /mnt, create a guest-only test alias.
  refused_alias="$fixture_alias"
  if [[ "$refused_alias" == "$fixture" ]]; then
    refused_alias="$store/fixture-mount-alias"
    ln -s -- "$fixture" "$refused_alias"
  fi
  [[ "$refused_alias" != "$fixture" && "$(readlink -f "$refused_alias")" == "$fixture" ]] || fail "ALIAS_NOT_DISTINCT"
  [[ "$(findmnt -n -o ID --target "$refused_alias")" == "$mid" ]] || fail "ALIAS_ID_MISMATCH"
  nochange stale-target "$helper" reclaim-empty-data "$refused_alias" "$fsid" "$mid"
  echo "STORAGE_VM_PASS // CANONICAL_MOUNT_AND_ALIAS_REFUSAL"
  nochange authorization-required runuser -u nobody -- "$helper" reclaim-empty-data "$fixture" "$fsid" "$mid"
  # No agent and no active authenticated user session in this guest.
  auth_rc=0
  timeout 15s runuser -u nobody -- /usr/bin/pkexec --disable-internal-agent "$helper" reclaim-empty-data "$fixture" "$fsid" "$mid" >/run/pa-storage-denied.log 2>&1 || auth_rc=$?
  [[ "$auth_rc" == 126 || "$auth_rc" == 127 ]] || fail "UNAUTHORIZED_POLKIT_REQUEST_NOT_VERIFIABLY_REFUSED"
  nochange stale-target "$helper" reclaim-empty-data "$fixture" 00000000-0000-0000-0000-000000000000 "$mid"
  nochange stale-target "$helper" reclaim-empty-data "$fixture" "$fsid" "$((mid+1))"
  echo "STORAGE_VM_PASS // STALE_TARGET_AND_UNAUTHORIZED_REQUEST_REFUSED"
  # Read-only stage witnesses mirror the exact installed helper guards. Never
  # invoke authorized_reclaim or any BALANCE_START here; do not retry after a
  # refusal. This is only the already-validated disposable fixture.
  guard_witness() {
    local label="$1"
    python3 - "$helper" "$fixture" "$fsid" "$mid" "$label" <<'GUARD_WITNESS'
import errno,fcntl,json,os,runpy,struct,sys
helper,mount,expected_fsid,raw_mid,label=sys.argv[1:]
expected_mid=int(raw_mid)
scope=runpy.run_path(helper,run_name="postapollo_storage_readonly_witness")
def emit(stage,value):
    print("STORAGE_VM_GUARD // "+json.dumps({"label":label,"stage":stage,**value},sort_keys=True),flush=True)
def read(stage,fn):
    try:
        value=fn()
        emit(stage,{"value":value})
        return value
    except Exception as e:
        emit(stage,{"error":type(e).__name__,"errno":getattr(e,"errno",None),"detail":str(e)[:180]})
        return None
emit("expected",{"fsid":expected_fsid,"mountId":expected_mid,"effectiveUid":os.geteuid(),
                 "mount":mount,"resolvedMount":os.path.realpath(mount)})
read("installed-trust",scope["installed"])
read("mounted-rw",lambda:scope["mounted"](mount,expected_mid))
fd=read("open-readonly-directory",lambda:os.open(mount,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC))
if fd is not None:
    try:
        identity=read("fs-info",lambda:scope["fs_identity"](fd))
        read("pinned-mount-id",lambda:scope["mount_id"](fd))
        read("statvfs-flags",lambda:os.fstatvfs(fd).f_flag)
        if identity and identity[0]==expected_fsid:
            fsid,max_id,count=identity
            base="/sys/fs/btrfs/"+fsid
            for name,rel in (("metadata-flags","allocation/metadata/flags"),("data-flags","allocation/data/flags"),
                             ("data-used","allocation/data/bytes_used"),
                             ("exclusive-operation","exclusive_operation")):
                def raw(rel=rel):
                    with open(base+"/"+rel,encoding="ascii") as stream:
                        return stream.read(80).strip()
                read(name,raw)
            # Idle BALANCE_PROGRESS returns ENOTCONN. Success means an existing
            # running/paused balance. This command only reads status.
            read("balance-status",lambda:fcntl.ioctl(fd,scope["BALANCE_STATUS"],bytearray(scope["SIZE"]),True))
            ids=read("device-directory",lambda:sorted(os.listdir(base+"/devinfo")))
            if ids:
                for name in ids:
                    if not name.isdigit():
                        continue
                    def device(name=name):
                        buf=bytearray(4096)
                        struct.pack_into("=Q",buf,0,int(name))
                        fcntl.ioctl(fd,scope["DEV_INFO"],buf,True)
                        got,_,allocated,total=struct.unpack_from("=Q16sQQ",buf)
                        with open(base+"/devinfo/"+name+"/missing",encoding="ascii") as f:
                            missing=f.read(80).strip()
                        return {"devid":got,"allocatedBytes":allocated,"totalBytes":total,"missing":missing}
                    read("dev-info-"+name,device)
            read("exact-helper-unallocated",lambda:scope["unallocated"](fd,fsid,max_id,count))
    finally:
        os.close(fd)
GUARD_WITNESS
  }
  # Direct kernel allocation-class counters distinguish data, metadata and
  # system, logical versus physical. Never infer actual capacity from chunks
  # processed. This witness is scoped to the pinned, single-device VM fixture.
  allocation_classes() {
    python3 - "$fsid" <<'CLASS_WITNESS'
import json,sys
base="/sys/fs/btrfs/"+sys.argv[1]+"/allocation/"
keys=("flags","bytes_used","total_bytes","disk_used","disk_total")
classes={}
for name in ("data","metadata","system"):
    values={}
    for key in keys:
        with open(base+name+"/"+key,encoding="ascii") as stream:
            values[key]=int(stream.read(80).strip())
    assert all(v>=0 for v in values.values())
    assert values["bytes_used"]<=values["total_bytes"] and values["disk_used"]<=values["disk_total"]
    classes[name]=values
print(json.dumps(classes,sort_keys=True))
CLASS_WITNESS
  }
  # Observe committed kernel block-group records using Btrfs's read-only
  # inspect tool. The extent and optional block-group tree layouts differ
  # by mkfs feature. An absent/unstable empty group is NOT a positive test.
  observed_empty_groups() {
    local tree
    for tree in 2 11; do
      if ! btrfs inspect-internal dump-tree -t "$tree" "$dev" >"$store/block-groups-$tree.txt" 2>"$store/block-groups-$tree.err"; then
        echo "STORAGE_VM_GROUP_WITNESS // tree=$tree unavailable"
        : >"$store/block-groups-$tree.txt"
      fi
    done
    python3 - "$store/block-groups-2.txt" "$store/block-groups-11.txt" <<'GROUP_WITNESS'
import json,re,sys
groups={}
pattern=re.compile(r"key \((\d+) BLOCK_GROUP_ITEM (\d+)\)[^\n]*\n\s*block group used (\d+) chunk_objectid \d+ flags ([^\n]+)")
for filename in sys.argv[1:]:
    with open(filename,encoding="utf-8",errors="replace") as stream:
        for start,length,used,raw_flags in pattern.findall(stream.read()):
            flags=[v.strip() for v in raw_flags.split("|")]
            if "DATA" not in flags or "METADATA" in flags or "SYSTEM" in flags:
                continue
            start,length,used=map(int,(start,length,used))
            assert 0<=used<=length and length>0
            row={"start":start,"length":length,"used":used,"flags":raw_flags}
            assert start not in groups or groups[start]==row,("inconsistent block group witnesses",groups.get(start),row)
            groups[start]=row
data=sorted(groups.values(),key=lambda r:r["start"])
empty=[r for r in data if r["used"]==0]
print("STORAGE_VM_GROUP_WITNESS // "+json.dumps({"dataGroups":data,"emptyDataGroups":empty},sort_keys=True),flush=True)
sys.exit(0 if empty and any(r["used"]>0 for r in data) else 1)
GROUP_WITNESS
  }
  fixture_fs_bytes=8589934592
  check_reclaim() {
    local label="$1" before after result rc=0 before_classes after_classes before_size after_size
    btrfs balance status "$fixture" | grep -F 'No balance found' || fail "BALANCE_PREEXISTS"
    before="$(btrfs filesystem usage -b "$fixture" | awk '/Device unallocated:/{print $3; exit}')"
    before_size="$(btrfs filesystem usage -b "$fixture" | awk '/Device size:/{print $3; exit}')"
    [[ "$before_size" == "$fixture_fs_bytes" ]] || fail "FIXTURE_DEVICE_SIZE_BEFORE"
    before_classes="$(allocation_classes)" || fail "CLASS_READBACK_BEFORE"
    echo "STORAGE_VM_CLASS_RECEIPT // $label before $before_classes"
    if [[ "$label" == high-metadata ]]; then
      if ! python3 -B "$metadata_pressure" witness "$fixture" "$fsid" "$mid"; then
        echo "STORAGE_VM_BLOCKED // HIGH_METADATA_PRECONDITION_DISAPPEARED"
        return 1
      fi
    fi
    if [[ "$label" == near-allocated ]]; then
      if ! python3 - "$before" "$before_classes" <<'NEAR_RECHECK'
import json,sys
physical=int(sys.argv[1]); d=json.loads(sys.argv[2])["data"]
sys.exit(0 if 0<=physical<=1048576 and d["bytes_used"]>0 and d["total_bytes"]-d["bytes_used"]>=1073741824 else 1)
NEAR_RECHECK
      then
        echo "STORAGE_VM_BLOCKED // NEAR_ALLOCATED_PRECONDITION_DISAPPEARED"
        return 1
      fi
    fi
    guard_witness "$label-before" || echo "STORAGE_VM_GUARD // witness script failed before $label"
    result="$("$helper" reclaim-empty-data "$fixture" "$fsid" "$mid" 2>&1)" || rc=$?
    printf 'STORAGE_VM_HELPER_RECEIPT // label=%s rc=%s %s\n' "$label" "$rc" "$result"
    if (( rc != 0 )); then
      guard_witness "$label-after-refusal" || echo "STORAGE_VM_GUARD // witness script failed after $label"
      echo "STORAGE_VM_BLOCKED // REAL_KERNEL_RECLAIM_REFUSED_$label"
      return 1
    fi
    after="$(btrfs filesystem usage -b "$fixture" | awk '/Device unallocated:/{print $3; exit}')"
    after_size="$(btrfs filesystem usage -b "$fixture" | awk '/Device size:/{print $3; exit}')"
    [[ "$after_size" == "$fixture_fs_bytes" ]] || fail "FIXTURE_DEVICE_SIZE_AFTER"
    after_classes="$(allocation_classes)" || fail "CLASS_READBACK_AFTER"
    echo "STORAGE_VM_CLASS_RECEIPT // $label after $after_classes"
    local capacity_rc=0
    printf '%s\n' "$result" | python3 -c '
import json,sys
r=json.load(sys.stdin)
assert r["version"]==2 and r["state"]=="completed" and r["fsid"]==sys.argv[1] and r["mountId"]==int(sys.argv[2]),r
assert all(type(r[k]) is int and r[k]>=0 for k in ("beforeBytes","afterBytes","expectedGroups","consideredGroups","completedGroups","dataUsedBytes")),r
assert r["completedGroups"]<=r["consideredGroups"] and r["dataUsedBytes"]>0,r
before,after=int(sys.argv[3]),int(sys.argv[4])
assert r["beforeBytes"]==before and r["afterBytes"]==after,("independent physical allocation drift",r,before,after)
classes_before,classes_after=json.loads(sys.argv[6]),json.loads(sys.argv[7])
assert classes_before["data"]["bytes_used"]>0
if sys.argv[5]=="high-metadata":
    m,d=classes_before["metadata"],classes_before["data"]
    assert 0<=before<=1048576 and m["total_bytes"]>0 and 10*m["bytes_used"]>=9*m["total_bytes"]
    assert d["total_bytes"]-d["bytes_used"]>=1073741824
device_bytes=int(sys.argv[8])
assert int(sys.argv[9])==int(sys.argv[10])==device_bytes
assert sum(c["disk_total"] for c in classes_before.values())==device_bytes-before,("class total before",classes_before,before)
assert sum(c["disk_total"] for c in classes_after.values())==device_bytes-after,("class total after",classes_after,after)
delta=after-before
outcome="gained" if delta>0 else "decreased" if delta<0 else "no-change"
assert r["deltaBytes"]==delta and r["capacityOutcome"]==outcome,r
print("STORAGE_VM_RECEIPT // "+sys.argv[5]+" "+json.dumps({"helper":r,"independentBefore":before,"independentAfter":after,"fixtureDeviceBytes":device_bytes,"classBefore":classes_before,"classAfter":classes_after},sort_keys=True))
if r["completedGroups"]>0 and delta>0:
    print("STORAGE_VM_PASS // "+("REAL_HIGH_METADATA_EMPTY_ONLY_POSITIVE_CAPACITY" if sys.argv[5]=="high-metadata" else "REAL_NEAR_ALLOCATED_EMPTY_ONLY_POSITIVE_CAPACITY" if sys.argv[5]=="near-allocated" else "REAL_POPULATED_EMPTY_ONLY_POSITIVE_CAPACITY"))
else:
    print("STORAGE_VM_BLOCKED // POPULATED_BALANCE_DID_NOT_GAIN_SPACE outcome="+outcome+" groups="+str(r["completedGroups"]))
    sys.exit(3)
' "$fsid" "$mid" "$before" "$after" "$label" "$before_classes" "$after_classes" "$fixture_fs_bytes" "$before_size" "$after_size" || capacity_rc=$?
    btrfs balance status "$fixture" | grep -F 'No balance found' || fail "BALANCE_REMAINS_ACTIVE"
    if [[ "$capacity_rc" == 3 ]]; then return 1; fi
    [[ "$capacity_rc" == 0 ]] || fail "REAL_KERNEL_RECEIPT_$label"
  }
  # Fresh mkfs has zero data usage. Verify the V2 guard refuses BEFORE
  # BALANCE_START and exposes the measured kernel counter and device bytes.
  fresh_before="$(btrfs filesystem usage -b "$fixture" | awk '/Device unallocated:/{print $3; exit}')"
  fresh_classes="$(allocation_classes)" || fail "FRESH_CLASSES_BEFORE"
  echo "STORAGE_VM_CLASS_RECEIPT // fresh before $fresh_classes"
  fresh_rc=0
  fresh_result="$("$helper" reclaim-empty-data "$fixture" "$fsid" "$mid" 2>&1)" || fresh_rc=$?
  printf 'STORAGE_VM_HELPER_RECEIPT // label=fresh rc=%s %s\n' "$fresh_rc" "$fresh_result"
  [[ "$fresh_rc" != 0 ]] || fail "FRESH_ZERO_POOL_WAS_NOT_REFUSED"
  fresh_after="$(btrfs filesystem usage -b "$fixture" | awk '/Device unallocated:/{print $3; exit}')"
  fresh_after_classes="$(allocation_classes)" || fail "FRESH_CLASSES_AFTER"
  echo "STORAGE_VM_CLASS_RECEIPT // fresh after $fresh_after_classes"
  printf '%s\n' "$fresh_result" | python3 -c '
import json,sys
r=json.load(sys.stdin);before,after=int(sys.argv[1]),int(sys.argv[2])
a,b=json.loads(sys.argv[3]),json.loads(sys.argv[4])
assert r=={"version":2,"state":"empty-data-pool","dataUsedBytes":0,"unallocatedBytes":before},r
assert a["data"]["bytes_used"]==0 and b["data"]["bytes_used"]==0 and before==after,(before,after,a,b)
assert all(a[name]["disk_total"]==b[name]["disk_total"] for name in a),(a,b)
print("STORAGE_VM_PASS // FRESH_ZERO_DATA_GUARD_REFUSED")
' "$fresh_before" "$fresh_after" "$fresh_classes" "$fresh_after_classes" || fail "FRESH_ZERO_POOL_RECEIPT"
  btrfs balance status "$fixture" | grep -F 'No balance found' || fail "FRESH_GUARD_BALANCE_ACTIVE"
  # A retained real file and separately written then removed scratch files
  # exercise ordinary Btrfs allocation. Do not force kernel chunk allocation
  # or disable its background cleaner to manufacture an empty group.
  dd if=/dev/urandom of="$fixture/retained.bin" bs=1M count=32 status=none conv=fsync
  sha256sum "$fixture/retained.bin" >"$store/retained.sha256"
  for n in 1 2 3; do dd if=/dev/zero of="$fixture/filler$n" bs=1M count=768 status=none conv=fsync; done
  rm -- "$fixture/filler1" "$fixture/filler2" "$fixture/filler3"
  btrfs filesystem sync "$fixture"
  populated_classes="$(allocation_classes)" || fail "POPULATED_CLASSES"
  echo "STORAGE_VM_CLASS_RECEIPT // populated candidate $populated_classes"
  if observed_empty_groups; then
    # Exactly one attempt on an evidenced populated volume. No retry on
    # refusal, no-op, negative delta or disappearance due to the cleaner.
    if ! check_reclaim populated; then
      echo "STORAGE_VM_BLOCKED // POSITIVE_CAPACITY_NOT_VERIFIED"
    fi
  else
    echo "STORAGE_VM_BLOCKED // NO_VERIFIED_EMPTY_ALLOCATED_GROUP_IN_POPULATED_FIXTURE"
  fi
  sha256sum -c --status "$store/retained.sha256" || fail "RETAINED_DATA_CHANGED"
  [[ -f "$fixture/retained.bin" && "$(find "$fixture" -maxdepth 1 -type f | wc -l)" == 1 ]] || fail "RETAINED_ARTIFACTS_CHANGED"
  echo "STORAGE_VM_PASS // REAL_RETAINED_DATA_VERIFIED"
  # Independent constrained-allocation workload on a SECOND fresh, separately
  # identified disposable 8 GiB disk after the ordinary V2 test has ended.
  # No reformat of the ordinary fixture and no operation retry.
  # The exact 1 MiB limit mirrors the reported allocation-trap scenario;
  # neither it nor the 1 GiB internal-free witness is a production admission
  # threshold. Never force chunk allocation or disable kernel cleanup.
  # A filled 8 GiB guest can retain a small unallocated tail (21 MiB in
  # run 53126290213). Align only the synthetic Btrfs logical device size to
  # the target 1 MiB remainder. This is fixture preparation, never part of
  # V2 and never a live-host operation. A shrink that would touch ANY
  # allocated physical extent is not issued.
  device_extent_witness() {
    local stage="$1" expected_allocated="$2" device_size="$3"
    # A mounted-device raw dump can fail and its text format is not a
    # kernel contract. Query only the typed DEV_EXTENT keys on the exact
    # pinned fixture mount. This is a read-only CI witness, not a helper API.
    python3 - "$helper" "$fixture" "$fsid" "$mid" "$expected_allocated" "$device_size" "$stage" <<'DEV_EXTENTS'
import errno,fcntl,json,os,runpy,struct,sys

# Linux v6.19 UAPI btrfs.h / btrfs_tree.h: search key 104 bytes,
# flexible search_args_v2 header 112 bytes; DEV_TREE_OBJECTID=4,
# DEV_EXTENT_KEY=204, search_header=32, packed dev_extent=48 bytes.
SEARCH_V2=0xc0709411
MAX_U64=(1<<64)-1
PAGE_ITEMS=16
MAX_ITEMS=256
CAPACITY=16384

def read_extents(fd, ioctl=fcntl.ioctl):
    cursor=0
    rows=[]
    # Require the final empty page, even if a prior page contained fewer
    # than PAGE_ITEMS. Kernel response length and monotonic keys are checked
    # before advancing. One bounded read, no retry on ioctl failure.
    for _ in range(MAX_ITEMS+1):
        buf=bytearray(112+CAPACITY)
        struct.pack_into("=7Q4I4Q",buf,0,4,1,1,cursor,MAX_U64,0,MAX_U64,
                         204,204,PAGE_ITEMS,0,0,0,0,0)
        struct.pack_into("=Q",buf,104,CAPACITY)
        ioctl(fd,SEARCH_V2,buf,True)
        count=struct.unpack_from("=I",buf,64)[0]
        if not 0<=count<=PAGE_ITEMS or len(rows)+count>MAX_ITEMS:
            raise ValueError("device extent page budget exceeded")
        if count==0:
            return rows
        pos=112
        for _ in range(count):
            if pos+32+48>len(buf):
                raise ValueError("device extent record exceeds buffer")
            _,devid,offset,key_type,length=struct.unpack_from("=QQQII",buf,pos)
            pos+=32
            if devid!=1 or key_type!=204 or length!=48 or offset<cursor or offset==MAX_U64:
                raise ValueError("unexpected or repeated device extent key")
            tree,obj,logical,extent_length=struct.unpack_from("<4Q",buf,pos)
            if tree!=3 or obj!=256 or not extent_length:
                raise ValueError("unexpected device extent payload")
            rows.append((devid,offset,logical,extent_length))
            pos+=length
            cursor=offset+1
    raise ValueError("device extent inventory did not terminate")

def checked_inventory(rows,allocated,device_size):
    if not rows or not all(d==1 and start>=1048576 and length>0 and start+length<=device_size for d,start,logical,length in rows):
        raise ValueError("wrong device or extent bounds")
    if not all(a[1]+a[3]<=b[1] for a,b in zip(rows,rows[1:])):
        raise ValueError("overlapping or unordered physical extents")
    if sum(r[3] for r in rows)!=allocated:
        raise ValueError("extent inventory does not match allocated class counters")
    return {"allocated":allocated,"lastEnd":max(r[1]+r[3] for r in rows),"extents":rows}

def main():
    helper,mount,fsid,raw_mid,raw_allocated,raw_size,stage=sys.argv[1:]
    mid,allocated,device_size=map(int,(raw_mid,raw_allocated,raw_size))
    scope=runpy.run_path(helper,run_name="postapollo_storage_extent_readonly")
    fd=None
    try:
        if not scope["installed"]() or not scope["mounted"](mount,mid):
            raise ValueError("fixture mount or installed helper unavailable")
        fd=os.open(mount,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC)
        def verify():
            actual,maximum,count=scope["fs_identity"](fd)
            if (actual,maximum,count)!=(fsid,1,1) or scope["mount_id"](fd)!=mid or not scope["mounted"](mount,mid):
                raise ValueError("fixture mount/device identity changed")
            if scope["unallocated"](fd,fsid,maximum,count)!=device_size-allocated:
                raise ValueError("kernel physical allocation differs from independent counters")
        verify()
        first=checked_inventory(read_extents(fd),allocated,device_size)
        verify()
        # No filesystem operations between the complete read-only snapshots.
        second=checked_inventory(read_extents(fd),allocated,device_size)
        verify()
        if first!=second:
            raise ValueError("device extent inventory changed while observing")
        print(json.dumps(first,sort_keys=True))
        return 0
    except (OSError,ValueError,OverflowError,struct.error) as e:
        print("STORAGE_VM_NEAR_EXTENT_WITNESS_FAIL // "+json.dumps({"stage":stage,"type":type(e).__name__,"errno":getattr(e,"errno",None),"detail":str(e)[:240]},sort_keys=True),file=sys.stderr,flush=True)
        return 1
    finally:
        if fd is not None: os.close(fd)

if __name__=="__main__":
    sys.exit(main())
DEV_EXTENTS
  }
  align_near_fixture() {
    local old_free="$1" classes="$2" old_size target used inventory current_size current_free current_classes refreshed
    [[ "$old_free" =~ ^[0-9]+$ ]] || return 1
    if ((old_free<=1048576)); then return 0; fi
    # Only small alignment corrections on this exact already-verified guest
    # are admitted; this 64 MiB fixture budget is not a production threshold.
    if ((old_free>67108864)); then
      echo "STORAGE_VM_BLOCKED // NEAR_ALIGNMENT_OUTSIDE_FIXTURE_BUDGET"
      return 1
    fi
    [[ "$dev" == /dev/vdc && "$(blockdev --getsize64 "$dev")" == 8589934592
      && "$(lsblk -dn -o SERIAL "$dev" | xargs)" == "$second_serial"
      && "$(findmnt -n -o ID --target "$fixture")" == "$mid"
      && "$(blkid -s UUID -o value "$dev")" == "$fsid" ]] || fail "NEAR_ALIGNMENT_WRONG_FIXTURE"
    old_size="$(btrfs filesystem usage -b "$fixture" | awk '/Device size:/{print $3; exit}')"
    [[ "$old_size" == 8589934592 ]] || fail "NEAR_ALIGNMENT_WRONG_INITIAL_SIZE"
    used=$((old_size-old_free))
    btrfs filesystem sync "$fixture" || return 1
    inventory="$(device_extent_witness before "$used" "$old_size")" || { echo "STORAGE_VM_BLOCKED // NEAR_ALIGNMENT_EXTENT_WITNESS_UNAVAILABLE"; return 1; }
    echo "STORAGE_VM_NEAR_ALIGNMENT // before $inventory"
    target="$(python3 - "$old_size" "$old_free" "$classes" "$inventory" <<'TAIL_PLAN'
import json,sys
size,free=map(int,sys.argv[1:3])
classes,inventory=map(json.loads,sys.argv[3:])
assert size==8589934592 and 1048576<free<=67108864
target=size-free+1048576
assert sum(c["disk_total"] for c in classes.values())==inventory["allocated"]==size-free
assert target%4096==0 and target<size and inventory["lastEnd"]<=target, "requested tail is not entirely unallocated"
print(target)
TAIL_PLAN
)" || { echo "STORAGE_VM_BLOCKED // NEAR_ALIGNMENT_NO_CONTIGUOUS_FREE_TAIL"; return 1; }
    # The command is confined to the fixture size and pinned mount. No
    # partition/block-device resize, force, or relocation filter. Even a
    # successful return is insufficient without the identical extent map.
    echo "STORAGE_VM_NEAR_ALIGNMENT // planned oldSize=$old_size newSize=$target"
    if ! btrfs filesystem resize "1:$target" "$fixture"; then
      echo "STORAGE_VM_BLOCKED // NEAR_ALIGNMENT_RESIZE_REFUSED"
      return 1
    fi
    btrfs filesystem sync "$fixture" || return 1
    [[ "$(findmnt -n -o ID --target "$fixture")" == "$mid" && "$(blkid -s UUID -o value "$dev")" == "$fsid" ]] || fail "NEAR_ALIGNMENT_IDENTITY_CHANGED"
    current_size="$(btrfs filesystem usage -b "$fixture" | awk '/Device size:/{print $3; exit}')"
    current_free="$(btrfs filesystem usage -b "$fixture" | awk '/Device unallocated:/{print $3; exit}')"
    current_classes="$(allocation_classes)" || return 1
    refreshed="$(device_extent_witness after "$used" "$target")" || { echo "STORAGE_VM_BLOCKED // NEAR_ALIGNMENT_EXTENT_READBACK_UNAVAILABLE"; return 1; }
    echo "STORAGE_VM_NEAR_ALIGNMENT // after $refreshed actualSize=$current_size physicalUnallocated=$current_free classes=$current_classes"
    if [[ "$current_size" != "$target" || "$current_free" != 1048576 || "$inventory" != "$refreshed" ]]; then
      echo "STORAGE_VM_BLOCKED // NEAR_ALIGNMENT_CHANGED_PHYSICAL_EXTENTS_OR_WRONG_SIZE"
      return 1
    fi
    python3 - "$classes" "$current_classes" <<'ALIGN_CLASSES'
import json,sys
a,b=map(json.loads,sys.argv[1:])
assert all(a[k]["disk_total"]==b[k]["disk_total"] and a[k]["total_bytes"]==b[k]["total_bytes"] and a[k]["flags"]==b[k]["flags"] for k in a)
ALIGN_CLASSES
    if [[ $? != 0 ]]; then echo "STORAGE_VM_BLOCKED // NEAR_ALIGNMENT_CLASS_TOTALS_CHANGED"; return 1; fi
    fixture_fs_bytes="$target"
    echo "STORAGE_VM_PASS // NEAR_ALIGNMENT_EXACT_FREE_TAIL_ONLY"
  }
  near_allocated() {
    local value i count=0 remove_count j before_classes after_classes aligned=0 witness_ok=0 fill_ok=1
    local -a retained=()
    local -a scratch=()
    for ((i=0;i<64;i++)); do
      value="$(btrfs filesystem usage -b "$fixture" | awk '/Device unallocated:/{print $3; exit}')"
      [[ "$value" =~ ^[0-9]+$ ]] || fail "NEAR_UNALLOCATED_COUNTER"
      if ((value<=1048576)); then break; fi
      if dd if=/dev/zero of="$fixture/near-$i.bin" bs=1M count=128 status=none conv=fsync; then
        scratch+=("$fixture/near-$i.bin")
        count=$((count+1))
      else
        # ENOSPC or other I/O failure ends this attempt; only remove the
        # exact partial scratch file that the test created.
        if [[ "$profile" != high-metadata ]]; then rm -f -- "$fixture/near-$i.bin"; fi
        echo "STORAGE_VM_NEAR // bounded fill stopped without retry"
        fill_ok=0
        break
      fi
    done
    btrfs filesystem sync "$fixture"
    value="$(btrfs filesystem usage -b "$fixture" | awk '/Device unallocated:/{print $3; exit}')"
    before_classes="$(allocation_classes)" || fail "NEAR_CLASSES_FILLED"
    echo "STORAGE_VM_NEAR // filled physicalUnallocated=$value files=$count classes=$before_classes"
    # Delete an ordinary contiguous majority and retain the final quarter.
    # Separate retained checksums are created BEFORE deletion.
    # No destructive operation is issued unless the later committed witness
    # still describes the intended physical allocation trap.
    remove_count=$((count*3/4))
    for ((j=remove_count;j<count;j++)); do retained+=("${scratch[$j]}"); done
    if (("${#retained[@]}" > 0)); then
      sha256sum -- "${retained[@]}" >"$store/near-retained.sha256"
    fi
    if [[ "$profile" != high-metadata ]] || (( fill_ok )); then
      if align_near_fixture "$value" "$before_classes"; then aligned=1; fi
    fi
    if [[ "$profile" == high-metadata ]]; then
      if (( !aligned || !fill_ok )) || (("${#retained[@]}"==0)) ||
         ! python3 -B "$metadata_pressure" prepare "$fixture" "$fsid" "$mid"; then
        sha256sum -c --status "$store/near-prefix.sha256" || fail "META_PREFIX_DATA_CHANGED"
        if (("${#retained[@]}" > 0)); then
          sha256sum -c --status "$store/near-retained.sha256" || fail "META_RETAINED_DATA_CHANGED"
        fi
        echo "STORAGE_VM_BLOCKED // HIGH_METADATA_PRESSURE_NOT_REPRODUCED; NO_ACTION_OR_RETRY"
        return 0
      fi
      local deletion_ok=1
      for ((j=0;j<remove_count;j++)); do
        if ! rm -- "${scratch[$j]}"; then deletion_ok=0; break; fi
      done
      if (( !deletion_ok )) || ! btrfs filesystem sync "$fixture"; then
        sha256sum -c --status "$store/near-prefix.sha256" || fail "META_PREFIX_DATA_CHANGED"
        sha256sum -c --status "$store/near-retained.sha256" || fail "META_RETAINED_DATA_CHANGED"
        python3 -B "$metadata_pressure" verify-blocked "$fixture" "$fsid" "$mid" || fail "META_CORPUS_CHANGED"
        echo "STORAGE_VM_BLOCKED // HIGH_METADATA_SCRATCH_DELETE_STOPPED; NO_ACTION_OR_RETRY"
        return 0
      fi
      python3 -B "$metadata_pressure" verify-before "$fixture" "$fsid" "$mid" || fail "META_CORPUS_CHANGED_BEFORE_RECLAIM"
    else
      for ((j=0;j<remove_count;j++)); do rm -- "${scratch[$j]}"; done
      btrfs filesystem sync "$fixture"
    fi
    value="$(btrfs filesystem usage -b "$fixture" | awk '/Device unallocated:/{print $3; exit}')"
    after_classes="$(allocation_classes)" || fail "NEAR_CLASSES_DELETED"
    echo "STORAGE_VM_NEAR // post-delete physicalUnallocated=$value retainedFiles=${#retained[@]} classes=$after_classes"
    [[ "$value" =~ ^[0-9]+$ ]] || fail "NEAR_UNALLOCATED_COUNTER"
    if python3 - "$value" "$after_classes" <<'NEAR_WITNESS'
import json,sys
remaining=int(sys.argv[1]); classes=json.loads(sys.argv[2]); d=classes["data"]; m=classes["metadata"]
free=d["total_bytes"]-d["bytes_used"]
print("STORAGE_VM_NEAR // "+json.dumps({"physicalUnallocated":remaining,"dataUsed":d["bytes_used"],"internallyFreeData":free,"metadataUsed":m["bytes_used"],"metadataTotal":m["total_bytes"],"metadataNinetyPercent":m["total_bytes"]>0 and 10*m["bytes_used"]>=9*m["total_bytes"]},sort_keys=True))
sys.exit(0 if 0<=remaining<=1048576 and d["bytes_used"]>0 and free>=1073741824 else 1)
NEAR_WITNESS
    then witness_ok=1; fi
    if ((aligned && witness_ok)) && (("${#retained[@]}" > 0)); then
      if observed_empty_groups; then
        # Exactly one existing V2 empty-only action. No promotion to partial
        # group relocation, full balance, or metadata operation on failure.
        if [[ "$profile" == high-metadata ]]; then
          if ! check_reclaim high-metadata; then
            echo "STORAGE_VM_BLOCKED // HIGH_METADATA_POSITIVE_CAPACITY_NOT_VERIFIED"
          fi
        elif ! check_reclaim near-allocated; then
          echo "STORAGE_VM_BLOCKED // NEAR_ALLOCATED_POSITIVE_CAPACITY_NOT_VERIFIED"
        fi
      else
        echo "STORAGE_VM_BLOCKED // NEAR_ALLOCATED_NO_COMMITTED_EMPTY_DATA_GROUP"
      fi
    else
      echo "STORAGE_VM_BLOCKED // NEAR_ALLOCATED_WORKLOAD_NOT_REPRODUCED"
    fi
    sha256sum -c --status "$store/near-prefix.sha256" || fail "NEAR_PREFIX_DATA_CHANGED"
    if (("${#retained[@]}" > 0)); then
      sha256sum -c --status "$store/near-retained.sha256" || fail "NEAR_RETAINED_DATA_CHANGED"
    fi
    if [[ "$profile" == high-metadata ]]; then
      python3 -B "$metadata_pressure" verify-after "$fixture" "$fsid" "$mid" || fail "META_CORPUS_CHANGED_AFTER_RECLAIM"
      echo "STORAGE_VM_PASS // HIGH_METADATA_RETAINED_CHECKSUMS_VERIFIED"
    else
      echo "STORAGE_VM_PASS // NEAR_ALLOCATED_RETAINED_CHECKSUMS_VERIFIED"
    fi
  }
  # Retire the ordinary target with its immutable receipt intact. The second
  # test has a separate physical disk, FSID and mount instance.
  btrfs balance status "$fixture" | grep -F 'No balance found' || fail "ORDINARY_BALANCE_STATE_UNVERIFIED"
  mount -o remount,ro "$fixture"
  nochange stale-target "$helper" reclaim-empty-data "$fixture" "$fsid" "$mid"
  umount "$fixture"
  nochange stale-target "$helper" reclaim-empty-data "$fixture" "$fsid" "$mid"
  echo "STORAGE_VM_PASS // ORDINARY_READONLY_AND_UNMOUNT_REFUSALS"
  device_path="/dev/disk/by-id/virtio-$second_serial"
  [[ -b "$device_path" ]] || fail "NEAR_DISK_MISSING"
  dev="$(readlink -f "$device_path")"
  [[ "$dev" == /dev/vdc && "$(lsblk -dn -o SERIAL "$dev" | xargs)" == "$second_serial" ]] || fail "WRONG_NEAR_DEVICE"
  [[ "$(blockdev --getsize64 "$dev")" == 8589934592 && "$(lsblk -dn -o TYPE "$dev" | xargs)" == disk ]] || fail "WRONG_NEAR_DEVICE_SIZE"
  [[ "$(lsblk -nro NAME "$dev" | wc -l)" == 1 ]] || fail "NEAR_DISK_NOT_EMPTY"
  ! findmnt -rn -S "$dev" >/dev/null 2>&1 || fail "NEAR_DISK_ALREADY_MOUNTED"
  ! blkid "$dev" >/dev/null 2>&1 || fail "NEAR_DISK_HAS_SIGNATURE"
  old_fsid="$fsid"
  mkfs.btrfs -q -d single -m dup -L "$second_label" "$dev"
  mount "$dev" "$fixture"
  fsid="$(blkid -s UUID -o value "$dev")"
  mid="$(findmnt -n -o ID --target "$fixture")"
  [[ "$fsid" =~ ^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$ && "$fsid" != "$old_fsid" && "$mid" =~ ^[0-9]+$ ]] || fail "NEAR_TARGET_RECEIPT"
  [[ "$(readlink -f "$(findmnt -n -o SOURCE --target "$fixture")")" == "$dev" && "$(readlink -f "$fixture")" == "$fixture" ]] || fail "NEAR_CANONICAL_MOUNT"
  # mkfs's temporary groups leave a prefix gap: the measured prior fixture
  # began at 21 MiB, although the kernel normal allocator starts at 1 MiB.
  # On the fresh fixture, cap ONLY its huge empty tail so the prefix is the
  # largest hole. Ordinary small data writes then have an opportunity to use
  # the prefix. Do not force allocation or relocate a physical extent.
  prepare_near_prefix() {
    local size=8589934592 cap free used inv capped filled grown i now prefix_rc
    btrfs filesystem sync "$fixture" || return 1
    free="$(btrfs filesystem usage -b "$fixture" | awk '/Device unallocated:/{print $3; exit}')"
    [[ "$free" =~ ^[0-9]+$ ]] || return 1
    used=$((size-free))
    inv="$(device_extent_witness fresh-prefix-before "$used" "$size")" || return 1
    echo "STORAGE_VM_PREFIX // fresh $inv"
    cap="$(python3 - "$inv" "$size" <<'PREFIX_CAP'
import json,sys
inv=json.loads(sys.argv[1]); size=int(sys.argv[2]); rows=inv["extents"]; MiB=1048576
assert size==8192*MiB and rows and 1*MiB<rows[0][1]<=64*MiB
assert all(a[1]+a[3]==b[1] for a,b in zip(rows,rows[1:]))
target=inv["lastEnd"]+MiB
assert 512*MiB<=target<=2048*MiB and target%4096==0 and target<size
print(target)
PREFIX_CAP
)" || { echo "STORAGE_VM_BLOCKED // FRESH_PREFIX_GEOMETRY_UNAVAILABLE"; return 1; }
    if ! btrfs filesystem resize "1:$cap" "$fixture"; then
      echo "STORAGE_VM_BLOCKED // FRESH_PREFIX_EMPTY_TAIL_CAP_REFUSED"; return 1
    fi
    btrfs filesystem sync "$fixture" || return 1
    capped="$(device_extent_witness fresh-prefix-capped "$used" "$cap")" || return 1
    [[ "$inv" == "$capped" ]] || { echo "STORAGE_VM_BLOCKED // FRESH_PREFIX_CAP_CHANGED_EXTENTS"; return 1; }
    echo "STORAGE_VM_PREFIX // capped size=$cap $capped"
     : >"$store/near-prefix.sha256" || return 1
    # Small, independently fsynced retained files. No retry after ENOSPC or
    # write error. This is normal file allocation, never a force-chunk knob.
    for ((i=0;i<64;i++)); do
      if ! dd if=/dev/urandom of="$fixture/prefix-$i.bin" bs=1M count=1 status=none conv=fsync; then
        rm -f -- "$fixture/prefix-$i.bin"
        echo "STORAGE_VM_BLOCKED // FRESH_PREFIX_PREFILL_STOPPED"; return 1
      fi
      sha256sum "$fixture/prefix-$i.bin" >>"$store/near-prefix.sha256" || return 1
      btrfs filesystem sync "$fixture" || return 1
      free="$(btrfs filesystem usage -b "$fixture" | awk '/Device unallocated:/{print $3; exit}')"
      [[ "$free" =~ ^[0-9]+$ ]] || return 1
      now=$((cap-free))
      filled="$(device_extent_witness fresh-prefix-prefilled "$now" "$cap")" || return 1
      if python3 - "$inv" "$filled" <<'PREFIX_WITNESS'
import json,sys
a,b=map(json.loads,sys.argv[1:]); rows=b["extents"]
# Every original physical extent survives. A new exact first allocation
# consumes the formerly free prefix, leaving only the reserved 1 MiB.
if not set(map(tuple,a["extents"]))<=set(map(tuple,rows)):
    sys.exit(2)
sys.exit(0 if rows[0][1]==1048576 and all(x[1]+x[3]==y[1] for x,y in zip(rows,rows[1:])) else 1)
PREFIX_WITNESS
      then
        echo "STORAGE_VM_PREFIX // prefilled $filled"
        if ! btrfs filesystem resize "1:$size" "$fixture"; then
          echo "STORAGE_VM_BLOCKED // FRESH_PREFIX_GROW_REFUSED"; return 1
        fi
        btrfs filesystem sync "$fixture" || return 1
        grown="$(device_extent_witness fresh-prefix-grown "$now" "$size")" || return 1
        [[ "$grown" == "$filled" ]] || { echo "STORAGE_VM_BLOCKED // FRESH_PREFIX_GROW_CHANGED_EXTENTS"; return 1; }
        sha256sum -c --status "$store/near-prefix.sha256" || fail "PREFIX_DATA_CHANGED"
        echo "STORAGE_VM_PASS // FRESH_PREFIX_RETAINED_EXACT_EXTENTS_AND_GROW"
        return 0
      else
        prefix_rc=$?
        if [[ "$prefix_rc" != 1 ]]; then
          echo "STORAGE_VM_BLOCKED // FRESH_PREFIX_PREFILL_CHANGED_EXTENTS"; return 1
        fi
      fi
    done
    echo "STORAGE_VM_BLOCKED // FRESH_PREFIX_NOT_ALLOCATED"
    return 1
  }
  if prepare_near_prefix; then
    near_allocated
  else
    if [[ -s "$store/near-prefix.sha256" ]]; then
      sha256sum -c --status "$store/near-prefix.sha256" || fail "PREFIX_DATA_CHANGED_ON_REFUSAL"
    fi
    echo "STORAGE_VM_BLOCKED // FRESH_PREFIX_PRECONDITION_NOT_REPRODUCED"
  fi
  if [[ "$profile" == high-metadata ]]; then
    # The pressure workload may legitimately stop at ENOSPC. Preserve the
    # separate boot-volume rollback evidence even if a read-only retirement
    # cannot be completed. Never retry or start another balance.
    if ! btrfs balance status "$fixture" | grep -F 'No balance found'; then
      echo "STORAGE_VM_BLOCKED // HIGH_METADATA_RETIREMENT_STATUS_UNVERIFIED"
    elif mount -o remount,ro "$fixture"; then
      nochange stale-target "$helper" reclaim-empty-data "$fixture" "$fsid" "$mid"
      if umount "$fixture"; then
        nochange stale-target "$helper" reclaim-empty-data "$fixture" "$fsid" "$mid"
        echo "STORAGE_VM_PASS // READ_ONLY_AND_UNMOUNTED_TARGET_REFUSED"
      else
        echo "STORAGE_VM_BLOCKED // HIGH_METADATA_UNMOUNT_REFUSED"
      fi
    else
      echo "STORAGE_VM_BLOCKED // HIGH_METADATA_READONLY_REMOUNT_REFUSED"
    fi
    echo "STORAGE_VM_PASS // HIGH_METADATA_RETIREMENT_STAGE_REACHED"
  else
    btrfs balance status "$fixture" | grep -F 'No balance found' || fail "BALANCE_STATE_UNVERIFIED"
    mount -o remount,ro "$fixture"
    nochange stale-target "$helper" reclaim-empty-data "$fixture" "$fsid" "$mid"
    umount "$fixture"
    nochange stale-target "$helper" reclaim-empty-data "$fixture" "$fsid" "$mid"
    echo "STORAGE_VM_PASS // READ_ONLY_AND_UNMOUNTED_TARGET_REFUSED"
  fi
  echo rollback_pending >"$stage"
  rpm-ostree rollback || fail "ROLLBACK_REFUSED"
  echo "STORAGE_VM_PASS // ROLLBACK_STAGED"
  sync
  systemctl poweroff --no-block
  ;;
rollback_pending)
  [[ "$(cat /proc/sys/kernel/random/boot_id)" != "$(cat "$store/layer-boot")" ]] || fail "ROLLBACK_NOT_REBOOTED"
  ! rpm -q "$pkg" >/dev/null 2>&1 || fail "LAYER_REMAINS"
  [[ ! -e "$helper" && ! -e "$policy" ]] || fail "PRIVILEGED_FILES_REMAIN"
  echo done >"$stage"
  echo "STORAGE_VM_PASS // REAL_ATOMIC_ROLLBACK_REMOVED_PACKAGE_AND_POLICY"
  sync
  systemctl poweroff --no-block
  ;;
*) fail "UNEXPECTED_PHASE" ;;
esac
