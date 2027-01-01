#!/usr/bin/bash
# CI-only official Fedora Silverblue test. Never invoke on a workstation.
set -Eeuo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_ENVIRONMENT:-}" == github-hosted &&
   "${GITHUB_ACTOR:-}" == kudokudo1 && "${POST_APOLLO_STORAGE_VM_CI_ONLY:-}" == 1 ]] ||
  { echo "STORAGE_VM_BLOCKED // DISPOSABLE_GITHUB_ACTOR_REQUIRED"; exit 78; }
[[ -c /dev/kvm && -r /dev/kvm && -w /dev/kvm ]] ||
  { echo "STORAGE_VM_BLOCKED // KVM_UNAVAILABLE"; exit 78; }
profile="${POST_APOLLO_STORAGE_VM_PROFILE:-near-allocated}"
case "$profile" in
  near-allocated) second_serial=PASTORCI-NEAR-v1; guest_timeout=1200 ;;
  high-metadata) second_serial=PASTORCI-META-v1; guest_timeout=2000 ;;
  *) echo "STORAGE_VM_BLOCKED // UNKNOWN_DISPOSABLE_PROFILE"; exit 78 ;;
esac
[[ $# == 2 ]] || { echo "STORAGE_VM_BLOCKED // RPM_AND_EVIDENCE_DIRECTORIES_REQUIRED"; exit 78; }
rpm_dir="$(cd "$1" && pwd)"
evidence="$(cd "$2" && pwd)"
[[ -d "$evidence" && -w "$evidence" && "$evidence" != "$rpm_dir" ]] || exit 78
[[ -z "$(find "$evidence" -mindepth 1 -maxdepth 1 -print -quit)" ]] || { echo "STORAGE_VM_BLOCKED // EVIDENCE_DIRECTORY_NOT_EMPTY"; exit 78; }
(cd "$rpm_dir" && sha256sum -c --status storage-reclaim-rpm.sha256) || exit 78
for app in curl qemu-img qemu-system-x86_64 xorriso genisoimage; do command -v "$app" >/dev/null; done
repo="$(cd "$(dirname "$0")/../../.." && pwd)"
tmp="$(mktemp -d /tmp/pa-storage-silverblue-ci.XXXXXXXX)"
pid=""
phase=""
snapshot_vm() {
  local suffix="$1"
  [[ -n "$phase" && -S "$tmp/$phase.qmp" ]] || return 0
  python3 - "$tmp/$phase.qmp" "$evidence/$phase-$suffix.ppm" >"$evidence/$phase-$suffix-qmp.json" 2>"$evidence/$phase-$suffix-qmp.log" <<'PY' || true
import json,socket,sys
sock=socket.socket(socket.AF_UNIX);sock.settimeout(5);sock.connect(sys.argv[1])
file=sock.makefile("rwb")
hello=json.loads(file.readline())
print(json.dumps({"greeting":hello}))
def call(command,arguments=None):
    request={"execute":command}
    if arguments is not None: request["arguments"]=arguments
    file.write(json.dumps(request).encode()+b"\n");file.flush()
    while True:
        data=file.readline()
        if not data: raise EOFError(command)
        value=json.loads(data)
        if "return" in value or "error" in value:
            print(json.dumps({command:value}));return
call("qmp_capabilities")
call("query-status")
call("query-block")
call("screendump",{"filename":sys.argv[2]})
PY
}
cleanup() {
  local rc=$?
  trap - EXIT
  if [[ -n "$pid" ]]; then
    snapshot_vm exit
    kill "$pid" >/dev/null 2>&1 || true
    wait "$pid" >/dev/null 2>&1 || true
  fi
  # QEMU stderr, both serial channels and QMP evidence already stream
  # directly to the mounted evidence directory. Even a stopped container
  # retains the bytes written before exit; only VM disks are disposable.
  printf 'exit=%s phase=%s\n' "$rc" "$phase" >"$evidence/result.txt" || true
  rm -rf -- "$tmp"
  exit "$rc"
}
trap cleanup EXIT
trap 'exit 143' TERM
trap 'exit 130' INT
iso=Fedora-Silverblue-ostree-x86_64-44-1.7.iso
iso_sha=9ccec9b075a0a4358a7209b2667156aaeeec3a6a3c8d71cada45b57fca9b4682
# Same official pinned ISO used by established CPU++ and C4b harnesses.
curl --fail --location --retry 2 --connect-timeout 20 --max-time 660 \
  "https://download.fedoraproject.org/pub/fedora/linux/releases/44/Silverblue/x86_64/iso/$iso" -o "$tmp/$iso"
printf '%s  %s\n' "$iso_sha" "$tmp/$iso" | sha256sum -c --status
mkdir "$tmp/pxe" "$tmp/seed"
xorriso -osirrox on -indev "$tmp/$iso" -extract /images/pxeboot/vmlinuz "$tmp/pxe/vmlinuz" \
  -extract /images/pxeboot/initrd.img "$tmp/pxe/initrd.img" >"$evidence/extract.log" 2>&1
[[ -s "$tmp/pxe/vmlinuz" && -s "$tmp/pxe/initrd.img" ]]
for file in post-apollo-storage-reclaim-unsigned.rpm storage-reclaim-rpm.sha256; do
  install -m 0644 "$rpm_dir/$file" "$tmp/seed/$file"
done
payload="$(base64 -w0 "$repo/tests/storage_reclaim/native_ci/guest-storage-cycle.sh")"
metadata_payload="$(base64 -w0 "$repo/tests/storage_reclaim/native_ci/metadata-pressure.py")"
cat >"$tmp/seed/ks.cfg" <<EOF
cmdline
lang en_US.UTF-8
keyboard --xlayouts=us
timezone Etc/UTC --utc
shutdown
eula --agreed
rootpw --lock
firstboot --disable
selinux --enforcing
zerombr
ignoredisk --only-use=vda
clearpart --all --initlabel --drives=vda
autopart --type=btrfs
bootloader --append="console=tty0 console=ttyS0,115200n8 systemd.show_status=1"
cdrom
ostreesetup --osname=fedora --remote=fedora --url=file:///ostree/repo --ref=fedora/44/x86_64/silverblue --nogpg
%post --erroronfail --log=/root/pa-storage-ci-install.log
install -d -m 0755 /usr/local/libexec /etc/systemd/system /var/lib
printf '%s\n' DISPOSABLE_POSTAPOLLO_STORAGE_V1 > /etc/postapollo-storage-ci-only
chmod 0600 /etc/postapollo-storage-ci-only
printf '%s\n' "$profile" > /etc/postapollo-storage-ci-profile
chmod 0600 /etc/postapollo-storage-ci-profile
echo initial > /var/lib/postapollo-storage-ci-stage
base64 -d >/usr/local/libexec/pa-storage-guest-cycle.sh <<'GUEST'
$payload
GUEST
chmod 0700 /usr/local/libexec/pa-storage-guest-cycle.sh
base64 -d >/usr/local/libexec/pa-storage-metadata-pressure.py <<'META_GUEST'
$metadata_payload
META_GUEST
chmod 0700 /usr/local/libexec/pa-storage-metadata-pressure.py
cat >/etc/systemd/system/pa-storage-boot-witness.service <<'BOOT_WITNESS'
[Unit]
Description=Disposable CPU++ Storage early boot witness
After=local-fs.target dev-ttyS1.device
Before=pa-storage-guest-cycle.service
[Service]
Type=oneshot
ExecStart=/usr/bin/bash -c 'echo "STORAGE_VM_BOOT_ENTRY // local filesystems reached"; echo "STORAGE_VM_BOOT_ENTRY // local filesystems reached" >/dev/ttyS1'
StandardOutput=journal+console
StandardError=journal+console
[Install]
WantedBy=multi-user.target
BOOT_WITNESS
cat >/etc/systemd/system/pa-storage-guest-cycle.service <<'UNIT'
[Unit]
Description=Disposable CPU++ Storage unsigned test RPM and Btrfs fixture
After=local-fs.target dbus.service dev-ttyS1.device pa-storage-boot-witness.service
Wants=pa-storage-boot-witness.service
[Service]
Type=oneshot
ExecStartPre=/usr/bin/bash -c 'echo "STORAGE_VM_ENTRY // qualification service started"; echo "STORAGE_VM_ENTRY // qualification service started" >/dev/ttyS1; test -s /usr/local/libexec/pa-storage-guest-cycle.sh'
ExecStart=/usr/bin/bash /usr/local/libexec/pa-storage-guest-cycle.sh
StandardOutput=journal+console
StandardError=journal+console
TimeoutStartSec=$guest_timeout
[Install]
WantedBy=multi-user.target
UNIT
systemctl enable pa-storage-boot-witness.service pa-storage-guest-cycle.service
systemctl set-default multi-user.target
test -s /usr/local/libexec/pa-storage-guest-cycle.sh
test -L /etc/systemd/system/multi-user.target.wants/pa-storage-guest-cycle.service
test -L /etc/systemd/system/multi-user.target.wants/pa-storage-boot-witness.service
echo STORAGE_VM_INSTALLER_STAGED >/dev/ttyS0
%end
EOF
genisoimage -quiet -volid PASTORCI -joliet -rock -o "$tmp/seed.iso" "$tmp/seed"/*
qemu-img create -q -f qcow2 "$tmp/boot.qcow2" 40G
qemu-img create -q -f qcow2 "$tmp/fresh-storage.qcow2" 8G
qemu-img create -q -f qcow2 "$tmp/near-storage.qcow2" 8G
# Installer sees only fresh VM boot disk; no host storage, NIC, or shared fs.
phase=install
qemu-system-x86_64 -machine accel=kvm -m 4096 -smp 3 -display none -monitor none \
  -kernel "$tmp/pxe/vmlinuz" -initrd "$tmp/pxe/initrd.img" \
  -append "console=ttyS0,115200 inst.repo=cdrom inst.ks=hd:LABEL=PASTORCI:/ks.cfg inst.cmdline rd.neednet=0" \
  -serial "file:$evidence/install-serial.log" \
  -qmp "unix:$tmp/install.qmp,server=on,wait=off" \
  -drive "file=$tmp/boot.qcow2,if=virtio,format=qcow2" \
  -drive "file=$tmp/$iso,if=ide,media=cdrom,readonly=on,index=0" \
  -drive "file=$tmp/seed.iso,if=ide,media=cdrom,readonly=on,index=1" \
  -nic none -no-reboot >"$evidence/install-qemu.log" 2>&1 &
pid="$!"
for ((n=0;n<750;n++)); do
  if ! kill -0 "$pid" 2>/dev/null; then break; fi
  sleep 2
done
if kill -0 "$pid" 2>/dev/null; then tail -n 70 "$evidence/install-serial.log"; echo "STORAGE_VM_BLOCKED // INSTALL_TIMEOUT"; exit 78; fi
if ! wait "$pid"; then
  pid=""
  tail -n 60 "$evidence/install-qemu.log" || true
  echo "STORAGE_VM_BLOCKED // INSTALL_QEMU_EXIT_FAILED"
  exit 78
fi
pid=""
grep -aFq STORAGE_VM_INSTALLER_STAGED "$evidence/install-serial.log" || {
  tail -n 70 "$evidence/install-serial.log"; echo "STORAGE_VM_BLOCKED // INSTALL_NOT_VERIFIED"; exit 78;
}
echo "STORAGE_VM_PASS // OFFICIAL_OFFLINE_SILVERBLUE_INSTALL"
# Separate powered-off stages prevent a blank secondary VIRTIO disk from
# participating in initial boot discovery. Install layer on the sole boot disk;
# attach the disposable data disk only after verified pending deployment.
run_phase() {
  phase="$1"
  local proof="$2" limit="$3" attach_data="$4"
  local console="$evidence/$phase-console.log" qualification="$evidence/$phase-qualification.log"
  local extra=()
  if [[ "$attach_data" == 1 ]]; then
    extra=(-drive "if=none,id=storagefixture,file=$tmp/fresh-storage.qcow2,format=qcow2"
      -device virtio-blk-pci,drive=storagefixture,serial=PASTORCI-DATA-v1
      -drive "if=none,id=nearfixture,file=$tmp/near-storage.qcow2,format=qcow2"
      -device "virtio-blk-pci,drive=nearfixture,serial=$second_serial")
  fi
  echo "STORAGE_VM_HOST_STAGE // $phase explicit_boot_disk=1 dedicated_data_disk=$attach_data"
  qemu-system-x86_64 -machine accel=kvm -m 4096 -smp 3 -display none -monitor none \
    -serial "file:$console" -serial "file:$qualification" \
    -qmp "unix:$tmp/$phase.qmp,server=on,wait=off" \
    -drive "if=none,id=bootdisk,file=$tmp/boot.qcow2,format=qcow2" \
    -device virtio-blk-pci,drive=bootdisk,bootindex=1 -boot strict=on \
    "${extra[@]}" \
    -drive "file=$tmp/seed.iso,if=ide,media=cdrom,readonly=on,index=1" \
    -nic none -no-reboot >"$evidence/$phase-qemu.log" 2>&1 &
  pid="$!"
  local entered=0
  for ((n=0;n<limit;n++)); do
    if grep -aFq 'STORAGE_VM_FAIL //' "$qualification" "$console" 2>/dev/null; then
      tail -n 110 "$qualification" || true
      tail -n 60 "$console" || true
      return 78
    fi
    if grep -aFq 'STORAGE_VM_ENTRY // qualification service started' "$qualification" 2>/dev/null; then
      if (( !entered )); then echo "STORAGE_VM_HOST_ENTRY // $phase"; fi
      entered=1
    fi
    if ! kill -0 "$pid" 2>/dev/null; then break; fi
    if (( !entered && n == 60 )); then snapshot_vm no-entry-120s; fi
    if (( !entered && n >= 150 )); then
      snapshot_vm entry-timeout
      if grep -aFq 'STORAGE_VM_BOOT_ENTRY //' "$qualification" "$console" 2>/dev/null; then
        echo "STORAGE_VM_BLOCKED // BOOT_REACHED_NO_QUALIFICATION_ENTRY phase=$phase"
      elif [[ -s "$console" ]]; then
        echo "STORAGE_VM_BLOCKED // CONSOLE_PRESENT_NO_BOOT_WITNESS phase=$phase"
      else
        echo "STORAGE_VM_BLOCKED // NO_KERNEL_CONSOLE_OR_BOOT_WITNESS phase=$phase"
      fi
      tail -n 75 "$console" || true
      tail -n 75 "$qualification" || true
      tail -n 30 "$evidence/$phase-qemu.log" || true
      return 78
    fi
    if (( n % 30 == 0 )); then grep -a 'STORAGE_VM_' "$qualification" 2>/dev/null | tail -n 12 || true; fi
    sleep 2
  done
  if kill -0 "$pid" 2>/dev/null; then
    snapshot_vm phase-timeout
    tail -n 110 "$qualification" || true
    tail -n 60 "$console" || true
    echo "STORAGE_VM_BLOCKED // QUALIFICATION_PHASE_TIMEOUT phase=$phase"
    return 78
  fi
  if ! wait "$pid"; then
    pid=""
    tail -n 60 "$evidence/$phase-qemu.log" || true
    echo "STORAGE_VM_BLOCKED // QEMU_EXIT_FAILED phase=$phase"
    return 78
  fi
  pid=""
  (( entered )) && grep -aFq "STORAGE_VM_PASS // $proof" "$qualification" || {
    tail -n 75 "$console" || true
    tail -n 75 "$qualification" || true
    tail -n 30 "$evidence/$phase-qemu.log" || true
    echo "STORAGE_VM_BLOCKED // MISSING_STAGE_RECEIPT phase=$phase proof=$proof"
    return 78
  }
  grep -a 'STORAGE_VM_' "$qualification"
}
run_phase initial REAL_PENDING_ATOMIC_LOCAL_RPM 650 0
if [[ "$profile" == high-metadata ]]; then
  run_phase installed HIGH_METADATA_RETIREMENT_STAGE_REACHED 1100 1
else
  run_phase installed READ_ONLY_AND_UNMOUNTED_TARGET_REFUSED 700 1
fi
run_phase rollback REAL_ATOMIC_ROLLBACK_REMOVED_PACKAGE_AND_POLICY 300 0
for proof in \
  'REAL_PENDING_ATOMIC_LOCAL_RPM' \
  'BOOTED_ROOT_OWNED_EXACT_PACKAGE_AND_POLICY' \
  'CANONICAL_MOUNT_AND_ALIAS_REFUSAL' \
  'STALE_TARGET_AND_UNAUTHORIZED_REQUEST_REFUSED' \
  'FRESH_ZERO_DATA_GUARD_REFUSED' \
  'REAL_RETAINED_DATA_VERIFIED' \
  'READ_ONLY_AND_UNMOUNTED_TARGET_REFUSED' \
  'REAL_ATOMIC_ROLLBACK_REMOVED_PACKAGE_AND_POLICY'; do
  grep -aFq "STORAGE_VM_PASS // $proof" "$evidence/"*-qualification.log || {
    echo "STORAGE_VM_BLOCKED // MISSING_PROOF_$proof"; exit 78;
  }
done
! grep -aFq 'STORAGE_VM_FAIL //' "$evidence/"*-qualification.log
if ! grep -aFq 'STORAGE_VM_PASS // REAL_POPULATED_EMPTY_ONLY_POSITIVE_CAPACITY' "$evidence/installed-qualification.log"; then
  echo "STORAGE_VM_BLOCKED // NO_POSITIVE_POPULATED_RECLAIM_PROOF; ROLLBACK_RECEIPT_PRESERVED"
  exit 78
fi
if [[ "$profile" == high-metadata ]]; then
  if ! grep -aFq 'STORAGE_VM_PASS // FRESH_PREFIX_RETAINED_EXACT_EXTENTS_AND_GROW' "$evidence/installed-qualification.log" ||
     ! grep -aFq 'STORAGE_VM_HIGH_METADATA_WITNESS //' "$evidence/installed-qualification.log" ||
     ! grep -aFq 'STORAGE_VM_PASS // REAL_HIGH_METADATA_EMPTY_ONLY_POSITIVE_CAPACITY' "$evidence/installed-qualification.log" ||
     ! grep -aFq 'STORAGE_VM_PASS // HIGH_METADATA_RETAINED_CHECKSUMS_VERIFIED' "$evidence/installed-qualification.log" ||
     ! grep -aFq 'STORAGE_VM_HIGH_METADATA_CORPUS_VERIFIED //' "$evidence/installed-qualification.log"; then
    echo "STORAGE_VM_BLOCKED // NO_STRICT_HIGH_METADATA_RECLAIM_PROOF; ROLLBACK_RECEIPT_PRESERVED"
    exit 78
  fi
  # The host independently binds the complete real witness to the same
  # FSID/mount, retained corpus digest, and exact positive physical delta.
  if ! python3 - "$evidence/installed-qualification.log" <<'HIGH_RESULT'
import json,sys
M=1048576
with open(sys.argv[1],encoding="utf-8",errors="replace") as stream:
    lines=stream.read().splitlines()
def rows(prefix):
    return [json.loads(line[len(prefix):]) for line in lines if line.startswith(prefix)]
def one(prefix):
    found=rows(prefix)
    assert len(found)==1,(prefix,len(found))
    return found[0]
w=one("STORAGE_VM_HIGH_METADATA_WITNESS // ")
r=one("STORAGE_VM_RECEIPT // high-metadata ")
c=one("STORAGE_VM_HIGH_METADATA_CORPUS // ")
checks=rows("STORAGE_VM_HIGH_METADATA_CORPUS_VERIFIED // ")
assert len(checks)==2 and [x["stage"] for x in checks]==["before","after"]
before,after=checks
h=r["helper"];m=r["classBefore"]["metadata"];d=r["classBefore"]["data"]
assert all((x["fsid"],x["mountId"])==(h["fsid"],h["mountId"]) for x in (w,c,before,after))
assert c["attributes"]>0 and all(x["attributes"]==c["attributes"] and x["sha256"]==c["sha256"] for x in checks)
assert w["metadataUsed"]==m["bytes_used"] and w["metadataTotal"]==m["total_bytes"]>0
assert 10*w["metadataUsed"]>=9*w["metadataTotal"]
assert w["dataUsed"]==d["bytes_used"]>0 and w["dataTotal"]==d["total_bytes"]
assert w["dataTotal"]-w["dataUsed"]>=1024*M
assert 0<=before["physicalUnallocated"]==w["physicalUnallocated"]==r["independentBefore"]==h["beforeBytes"]<=M
assert after["physicalUnallocated"]==r["independentAfter"]==h["afterBytes"] and h["afterBytes"]>h["beforeBytes"]
assert w["deviceSize"]==before["deviceSize"]==after["deviceSize"]==r["fixtureDeviceBytes"]
assert h["deltaBytes"]==h["afterBytes"]-h["beforeBytes"] and h["completedGroups"]>0 and h["capacityOutcome"]=="gained"
print("STORAGE_VM_HOST_HIGH_METADATA_RECEIPT // "+json.dumps({"physicalBefore":h["beforeBytes"],"physicalAfter":h["afterBytes"],"metadataUsed":w["metadataUsed"],"metadataTotal":w["metadataTotal"],"retainedAttributes":c["attributes"],"sha256":c["sha256"],"fsid":h["fsid"],"mountId":h["mountId"]},sort_keys=True))
HIGH_RESULT
  then
    echo "STORAGE_VM_BLOCKED // HIGH_METADATA_HOST_RECEIPT_MISMATCH; ROLLBACK_RECEIPT_PRESERVED"
    exit 78
  fi
else
if ! grep -aFq 'STORAGE_VM_PASS // FRESH_PREFIX_RETAINED_EXACT_EXTENTS_AND_GROW' "$evidence/installed-qualification.log" || ! grep -aFq 'STORAGE_VM_PASS // REAL_NEAR_ALLOCATED_EMPTY_ONLY_POSITIVE_CAPACITY' "$evidence/installed-qualification.log" || ! grep -aFq 'STORAGE_VM_PASS // NEAR_ALLOCATED_RETAINED_CHECKSUMS_VERIFIED' "$evidence/installed-qualification.log"; then
  echo "STORAGE_VM_BLOCKED // NO_POSITIVE_NEAR_ALLOCATED_RECLAIM_PROOF; ROLLBACK_RECEIPT_PRESERVED"
  exit 78
fi
fi
echo "STORAGE_VM_COMPLETE // UNSIGNED_DISPOSABLE_PACKAGE_ONLY; PRODUCTION_SIGNING_AND_DEPLOYMENT_NOT_TESTED"
