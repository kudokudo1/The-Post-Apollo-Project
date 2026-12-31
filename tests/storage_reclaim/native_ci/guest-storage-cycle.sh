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
fixture=/mnt/postapollo-storage-ci-volume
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
  nochange() {
    local required="$1"; shift
    local out rc=0
    out="$("$@" 2>&1)" || rc=$?
    [[ "$rc" != 0 ]] || fail "REFUSAL_SUCCEEDED"
    printf '%s' "$out" | python3 -c 'import json,sys; r=json.load(sys.stdin); assert r["state"]==sys.argv[1],r' "$required" || fail "WRONG_REFUSAL"
  }
  nochange authorization-required runuser -u nobody -- "$helper" reclaim-empty-data "$fixture" "$fsid" "$mid"
  # No agent and no active authenticated user session in this guest.
  auth_rc=0
  timeout 15s runuser -u nobody -- /usr/bin/pkexec --disable-internal-agent "$helper" reclaim-empty-data "$fixture" "$fsid" "$mid" >/run/pa-storage-denied.log 2>&1 || auth_rc=$?
  [[ "$auth_rc" == 126 || "$auth_rc" == 127 ]] || fail "UNAUTHORIZED_POLKIT_REQUEST_NOT_VERIFIABLY_REFUSED"
  nochange stale-target "$helper" reclaim-empty-data "$fixture" 00000000-0000-0000-0000-000000000000 "$mid"
  nochange stale-target "$helper" reclaim-empty-data "$fixture" "$fsid" "$((mid+1))"
  echo "STORAGE_VM_PASS // STALE_TARGET_AND_UNAUTHORIZED_REQUEST_REFUSED"
  check_reclaim() {
    local label="$1" before after result
    # Independent btrfs-progs receipt. No data changes performed between
    # these readbacks in this fixture; autonomous reclaim can be reported.
    btrfs balance status "$fixture" | grep -F 'No balance found' || fail "BALANCE_PREEXISTS"
    before="$(btrfs filesystem usage -b "$fixture" | awk '/Device unallocated:/{print $3; exit}')"
    result="$("$helper" reclaim-empty-data "$fixture" "$fsid" "$mid")" || fail "REAL_KERNEL_RECLAIM_REFUSED_$label"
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
