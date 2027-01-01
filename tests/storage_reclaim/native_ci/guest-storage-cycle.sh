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
  [[ "$(rpm -qp --qf '%{NAME} %{VERSION} %{ARCH}' "$rpmfile")" == "$pkg 1.0.0 noarch" ]] || fail "PACKAGE_ID"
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
assert any(isinstance(r,str) and re.fullmatch(r"(?:sha256:[a-fA-F0-9]{64}:)?post-apollo-storage-reclaim-1\.0\.0-1\.fc44\.noarch",r) for r in refs)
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
  [[ "$(rpm -q --qf '%{NAME} %{VERSION} %{ARCH}' "$pkg")" == "$pkg 1.0.0 noarch" ]] || fail "LAYER_ABSENT"
  verification="$(rpm -V --nomtime "$pkg")" || fail "INSTALLED_PAYLOAD_VERIFICATION"
  [[ -z "$verification" ]] || fail "INSTALLED_PAYLOAD_VERIFICATION"
  [[ "$(stat -c '%u %g %a' "$helper")" == "0 0 755" && "$(stat -c '%u %g %a' "$policy")" == "0 0 644" ]] || fail "ROOT_OWNED_PATHS"
  [[ "$("$helper" probe)" == '{"version":1,"state":"ready"}' ]] || fail "INSTALLED_HELPER_PROBE"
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
  check_reclaim() {
    local label="$1" before after result rc=0
    # Independent btrfs-progs receipt. No data changes performed between
    # these readbacks in this fixture; autonomous reclaim can be reported.
    btrfs balance status "$fixture" | grep -F 'No balance found' || fail "BALANCE_PREEXISTS"
    before="$(btrfs filesystem usage -b "$fixture" | awk '/Device unallocated:/{print $3; exit}')"
    guard_witness "$label-before" || echo "STORAGE_VM_GUARD // witness script failed before $label"
    result="$("$helper" reclaim-empty-data "$fixture" "$fsid" "$mid" 2>&1)" || rc=$?
    # Preserve the immutable first attempt's JSON (and any error output)
    # before a nonzero exit aborts the guest. There is never a retry.
    printf 'STORAGE_VM_HELPER_RECEIPT // label=%s rc=%s %s\n' "$label" "$rc" "$result"
    if (( rc != 0 )); then
      guard_witness "$label-after-refusal" || echo "STORAGE_VM_GUARD // witness script failed after $label"
      fail "REAL_KERNEL_RECLAIM_REFUSED_$label"
    fi
    after="$(btrfs filesystem usage -b "$fixture" | awk '/Device unallocated:/{print $3; exit}')"
    printf '%s\n' "$result" | python3 -c '
import json,sys
r=json.load(sys.stdin)
assert r["version"]==1 and r["state"]=="completed" and r["fsid"]==sys.argv[1] and r["mountId"]==int(sys.argv[2]),r
assert all(type(r[k]) is int and r[k]>=0 for k in ("beforeBytes","afterBytes","expectedGroups","consideredGroups","completedGroups")),r
assert r["completedGroups"]<=r["consideredGroups"],r
before,after=int(sys.argv[3]),int(sys.argv[4])
assert r["beforeBytes"]==before and r["afterBytes"]==after,("independent physical allocation drift",r,before,after)
print("STORAGE_VM_RECEIPT // "+sys.argv[5]+" "+json.dumps({"helper":r,"independentBefore":before,"independentAfter":after},sort_keys=True))
# Kernel no-op is valid if no empty groups remain. Do not claim bytes saved.
print("STORAGE_VM_PASS // "+("REAL_EMPTY_GROUPS_RECLAIMED" if r["completedGroups"] else "REAL_KERNEL_NO_EMPTY_GROUPS"))
' "$fsid" "$mid" "$before" "$after" "$label" || fail "REAL_KERNEL_RECEIPT_$label"
    btrfs balance status "$fixture" | grep -F 'No balance found' || fail "BALANCE_REMAINS_ACTIVE"
  }
  # Fresh mkfs may still have an empty initial data group.
  check_reclaim fresh
  # Preserve real allocated file contents across empty-only reclaim.
  dd if=/dev/urandom of="$fixture/retained.bin" bs=1M count=32 status=none conv=fsync
  sha256sum "$fixture/retained.bin" >"$store/retained.sha256"
  for n in 1 2 3; do dd if=/dev/zero of="$fixture/filler$n" bs=1M count=256 status=none conv=fsync; done
  rm -- "$fixture/filler1" "$fixture/filler2" "$fixture/filler3"
  btrfs filesystem sync "$fixture"
  check_reclaim retained
  sha256sum -c --status "$store/retained.sha256" || fail "RETAINED_DATA_CHANGED"
  [[ -f "$fixture/retained.bin" && "$(find "$fixture" -maxdepth 1 -type f | wc -l)" == 1 ]] || fail "RETAINED_ARTIFACTS_CHANGED"
  echo "STORAGE_VM_PASS // REAL_BTRFS_EMPTY_ONLY_AND_RETAINED_DATA_VERIFIED"
  mount -o remount,ro "$fixture"
  nochange stale-target "$helper" reclaim-empty-data "$fixture" "$fsid" "$mid"
  umount "$fixture"
  nochange stale-target "$helper" reclaim-empty-data "$fixture" "$fsid" "$mid"
  echo "STORAGE_VM_PASS // READ_ONLY_AND_UNMOUNTED_TARGET_REFUSED"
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
