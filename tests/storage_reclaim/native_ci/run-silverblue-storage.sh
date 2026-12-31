#!/usr/bin/bash
# CI-only official Fedora Silverblue test. Never invoke on a workstation.
set -Eeuo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_ENVIRONMENT:-}" == github-hosted &&
   "${GITHUB_ACTOR:-}" == kudokudo1 && "${POST_APOLLO_STORAGE_VM_CI_ONLY:-}" == 1 ]] ||
  { echo "STORAGE_VM_BLOCKED // DISPOSABLE_GITHUB_ACTOR_REQUIRED"; exit 78; }
[[ -c /dev/kvm && -r /dev/kvm && -w /dev/kvm ]] ||
  { echo "STORAGE_VM_BLOCKED // KVM_UNAVAILABLE"; exit 78; }
[[ $# == 1 ]] || exit 78
rpm_dir="$(cd "$1" && pwd)"
(cd "$rpm_dir" && sha256sum -c --status storage-reclaim-rpm.sha256) || exit 78
for app in curl qemu-img qemu-system-x86_64 xorriso genisoimage; do command -v "$app" >/dev/null; done
repo="$(cd "$(dirname "$0")/../../.." && pwd)"
tmp="$(mktemp -d /tmp/pa-storage-silverblue-ci.XXXXXXXX)"
pid=""
cleanup() {
  if [[ -n "$pid" ]]; then kill "$pid" >/dev/null 2>&1 || true; wait "$pid" >/dev/null 2>&1 || true; fi
  rm -rf -- "$tmp"
}
trap cleanup EXIT
iso=Fedora-Silverblue-ostree-x86_64-44-1.7.iso
iso_sha=9ccec9b075a0a4358a7209b2667156aaeeec3a6a3c8d71cada45b57fca9b4682
# Same official pinned ISO used by established CPU++ and C4b harnesses.
curl --fail --location --retry 2 --connect-timeout 20 --max-time 660 \
  "https://download.fedoraproject.org/pub/fedora/linux/releases/44/Silverblue/x86_64/iso/$iso" -o "$tmp/$iso"
printf '%s  %s\n' "$iso_sha" "$tmp/$iso" | sha256sum -c --status
mkdir "$tmp/pxe" "$tmp/seed"
xorriso -osirrox on -indev "$tmp/$iso" -extract /images/pxeboot/vmlinuz "$tmp/pxe/vmlinuz" \
  -extract /images/pxeboot/initrd.img "$tmp/pxe/initrd.img" >"$tmp/extract.log" 2>&1
[[ -s "$tmp/pxe/vmlinuz" && -s "$tmp/pxe/initrd.img" ]]
for file in post-apollo-storage-reclaim-unsigned.rpm storage-reclaim-rpm.sha256; do
  install -m 0644 "$rpm_dir/$file" "$tmp/seed/$file"
done
payload="$(base64 -w0 "$repo/tests/storage_reclaim/native_ci/guest-storage-cycle.sh")"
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
bootloader --append="console=ttyS0,115200 console=tty0"
cdrom
ostreesetup --osname=fedora --remote=fedora --url=file:///ostree/repo --ref=fedora/44/x86_64/silverblue --nogpg
%post --erroronfail --log=/root/pa-storage-ci-install.log
install -d -m 0755 /usr/local/libexec /etc/systemd/system /var/lib
printf '%s\n' DISPOSABLE_POSTAPOLLO_STORAGE_V1 > /etc/postapollo-storage-ci-only
chmod 0600 /etc/postapollo-storage-ci-only
echo initial > /var/lib/postapollo-storage-ci-stage
base64 -d >/usr/local/libexec/pa-storage-guest-cycle.sh <<'GUEST'
$payload
GUEST
chmod 0700 /usr/local/libexec/pa-storage-guest-cycle.sh
cat >/etc/systemd/system/pa-storage-guest-cycle.service <<'UNIT'
[Unit]
Description=Disposable CPU++ Storage unsigned test RPM and Btrfs fixture
After=local-fs.target dbus.service
ConditionPathExists=/etc/postapollo-storage-ci-only
ConditionPathExists=/run/ostree-booted
[Service]
Type=oneshot
ExecStart=/usr/bin/bash /usr/local/libexec/pa-storage-guest-cycle.sh
TimeoutStartSec=1200
[Install]
WantedBy=multi-user.target
UNIT
systemctl enable pa-storage-guest-cycle.service
systemctl set-default multi-user.target
echo STORAGE_VM_INSTALLER_STAGED >/dev/ttyS0
%end
EOF
genisoimage -quiet -volid PASTORCI -joliet -rock -o "$tmp/seed.iso" "$tmp/seed"/*
qemu-img create -q -f qcow2 "$tmp/boot.qcow2" 40G
qemu-img create -q -f qcow2 "$tmp/fresh-storage.qcow2" 8G
# Installer sees only fresh VM boot disk; no host storage, NIC, or shared fs.
qemu-system-x86_64 -machine accel=kvm -m 4096 -smp 3 -display none -monitor none \
  -kernel "$tmp/pxe/vmlinuz" -initrd "$tmp/pxe/initrd.img" \
  -append "console=ttyS0,115200 inst.repo=cdrom inst.ks=hd:LABEL=PASTORCI:/ks.cfg inst.cmdline rd.neednet=0" \
  -serial "file:$tmp/install-serial.log" \
  -drive "file=$tmp/boot.qcow2,if=virtio,format=qcow2" \
  -drive "file=$tmp/$iso,if=ide,media=cdrom,readonly=on,index=0" \
  -drive "file=$tmp/seed.iso,if=ide,media=cdrom,readonly=on,index=1" \
  -nic none -no-reboot >"$tmp/install-qemu.log" 2>&1 &
pid="$!"
for ((n=0;n<750;n++)); do
  if ! kill -0 "$pid" 2>/dev/null; then break; fi
  sleep 2
done
if kill -0 "$pid" 2>/dev/null; then tail -n 70 "$tmp/install-serial.log"; echo "STORAGE_VM_BLOCKED // INSTALL_TIMEOUT"; exit 78; fi
wait "$pid"; pid=""
grep -aFq STORAGE_VM_INSTALLER_STAGED "$tmp/install-serial.log" || {
  tail -n 70 "$tmp/install-serial.log"; echo "STORAGE_VM_BLOCKED // INSTALL_NOT_VERIFIED"; exit 78;
}
echo "STORAGE_VM_PASS // OFFICIAL_OFFLINE_SILVERBLUE_INSTALL"
# Independent, brand-new disposable data device is attached ONLY after install.
qemu-system-x86_64 -machine accel=kvm -m 4096 -smp 3 -display none -monitor none \
  -serial "file:$tmp/guest-serial.log" \
  -drive "file=$tmp/boot.qcow2,if=virtio,format=qcow2" \
  -drive "if=none,id=storagefixture,file=$tmp/fresh-storage.qcow2,format=qcow2" \
  -device virtio-blk-pci,drive=storagefixture,serial=PASTORCI-DATA-v1 \
  -drive "file=$tmp/seed.iso,if=ide,media=cdrom,readonly=on,index=1" \
  -nic none >"$tmp/guest-qemu.log" 2>&1 &
pid="$!"
for ((n=0;n<1800;n++)); do
  if grep -aFq 'STORAGE_VM_FAIL //' "$tmp/guest-serial.log" 2>/dev/null; then tail -n 110 "$tmp/guest-serial.log"; exit 78; fi
  if ! kill -0 "$pid" 2>/dev/null; then break; fi
  if (( n % 30 == 0 )); then grep -a 'STORAGE_VM_' "$tmp/guest-serial.log" 2>/dev/null | tail -n 12 || true; fi
  sleep 2
done
if kill -0 "$pid" 2>/dev/null; then tail -n 110 "$tmp/guest-serial.log"; echo "STORAGE_VM_BLOCKED // GUEST_TIMEOUT"; exit 78; fi
wait "$pid"; pid=""
# All phases must exit normally, not merely print a partial success marker.
for proof in \
  'REAL_PENDING_ATOMIC_LOCAL_RPM' \
  'BOOTED_ROOT_OWNED_EXACT_PACKAGE_AND_POLICY' \
  'STALE_TARGET_AND_UNAUTHORIZED_REQUEST_REFUSED' \
  'REAL_BTRFS_EMPTY_ONLY_AND_RETAINED_DATA_VERIFIED' \
  'READ_ONLY_AND_UNMOUNTED_TARGET_REFUSED' \
  'REAL_ATOMIC_ROLLBACK_REMOVED_PACKAGE_AND_POLICY'; do
  grep -aFq "STORAGE_VM_PASS // $proof" "$tmp/guest-serial.log" || {
    tail -n 110 "$tmp/guest-serial.log"; echo "STORAGE_VM_BLOCKED // MISSING_PROOF_$proof"; exit 78;
  }
done
! grep -aFq 'STORAGE_VM_FAIL //' "$tmp/guest-serial.log"
grep -a 'STORAGE_VM_' "$tmp/guest-serial.log"
echo "STORAGE_VM_COMPLETE // UNSIGNED_DISPOSABLE_PACKAGE_ONLY; PRODUCTION_SIGNING_AND_DEPLOYMENT_NOT_TESTED"
