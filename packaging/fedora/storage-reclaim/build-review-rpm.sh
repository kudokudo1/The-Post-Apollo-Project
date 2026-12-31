#!/usr/bin/bash
# Build an unsigned, review-only Fedora RPM. This never installs or signs.
set -Eeuo pipefail
repo="$(cd "$(dirname "$0")/../../.." && pwd)"
[[ $# == 1 ]] || { echo "Usage: $0 OUTPUT_DIRECTORY" >&2; exit 2; }
mkdir -p -- "$1"
out="$(cd "$1" && pwd)"
[[ "$out" != "$repo" && "$out" != "$repo/"* ]] || { echo "Use an output directory outside the checkout" >&2; exit 2; }
for tool in rpmbuild rpm rpm2cpio cpio sha256sum cmp python3; do command -v "$tool" >/dev/null; done
# RPM build-time and source mtimes derive from a reviewed source revision.
if [[ -z "${SOURCE_DATE_EPOCH:-}" ]]; then
  SOURCE_DATE_EPOCH="$(git -C "$repo" log -1 --format=%ct -- scripts/post-apollo-btrfs-reclaim config/polkit/org.postapollo.storage.reclaim.policy LICENSE.md packaging/fedora/storage-reclaim)"
fi
[[ "$SOURCE_DATE_EPOCH" =~ ^[0-9]+$ ]]
export SOURCE_DATE_EPOCH
scratch="$(mktemp -d "${TMPDIR:-/tmp}/pa-storage-rpm.XXXXXXXX")"
trap 'rm -rf -- "$scratch"' EXIT
mkdir -p "$scratch"/{BUILD,BUILDROOT,RPMS,SOURCES,SPECS,SRPMS,tmp,payload}
install -m 0755 "$repo/scripts/post-apollo-btrfs-reclaim" "$scratch/SOURCES/post-apollo-btrfs-reclaim"
install -m 0644 "$repo/config/polkit/org.postapollo.storage.reclaim.policy" "$scratch/SOURCES/org.postapollo.storage.reclaim.policy"
install -m 0644 "$repo/LICENSE.md" "$scratch/SOURCES/LICENSE.md"
install -m 0644 "$repo/packaging/fedora/storage-reclaim/post-apollo-storage-reclaim.spec" "$scratch/SPECS/package.spec"
touch -d "@$SOURCE_DATE_EPOCH" "$scratch"/SOURCES/* "$scratch/SPECS/package.spec"
rpmbuild -bb \
  --define "_topdir $scratch" --define "_tmppath $scratch/tmp" \
  --define "_buildhost postapollo-review" \
  --define "use_source_date_epoch_as_buildtime 1" \
  --define "clamp_mtime_to_source_date_epoch 1" \
  --define "source_date_epoch_from_changelog 0" \
  "$scratch/SPECS/package.spec"
mapfile -t rpms < <(find "$scratch/RPMS" -type f -name 'post-apollo-storage-reclaim-*.noarch.rpm')
[[ ${#rpms[@]} == 1 ]]
rpmfile="${rpms[0]}"
[[ "$(rpm -qp --qf '%{NAME} %{VERSION} %{RELEASE} %{ARCH}' "$rpmfile")" == 'post-apollo-storage-reclaim 1.0.0 2.fc44 noarch' ]]
[[ -z "$(rpm -qp --scripts "$rpmfile")" && -z "$(rpm -qp --triggers "$rpmfile")" ]]
python3 - "$rpmfile" <<'PY'
import subprocess,sys
rpm=sys.argv[1]
out=subprocess.check_output(["rpm","-qp","--qf","[%{FILENAMES}\\t%{FILEUSERNAME}\\t%{FILEGROUPNAME}\\t%{FILEMODES:perms}\\n]",rpm],text=True)
expected={
"/usr/libexec/post-apollo-btrfs-reclaim":("root","root","-rwxr-xr-x"),
"/usr/share/polkit-1/actions/org.postapollo.storage.reclaim.policy":("root","root","-rw-r--r--"),
"/usr/share/licenses/post-apollo-storage-reclaim/LICENSE.md":("root","root","-rw-r--r--"),
}
actual={}
for line in out.splitlines():
    path,user,group,mode=line.split("\t")
    if path=="/usr/share/licenses/post-apollo-storage-reclaim" and (user,group)==("root","root") and mode.startswith("d"):
        continue
    actual[path]=(user,group,mode)
assert actual==expected,(actual,expected)
print("STORAGE_RPM_OWNERSHIP_PASS")
PY
(cd "$scratch/payload" && rpm2cpio "$rpmfile" | cpio -idm --quiet)
cmp "$scratch/payload/usr/libexec/post-apollo-btrfs-reclaim" "$repo/scripts/post-apollo-btrfs-reclaim"
cmp "$scratch/payload/usr/share/polkit-1/actions/org.postapollo.storage.reclaim.policy" "$repo/config/polkit/org.postapollo.storage.reclaim.policy"
cmp "$scratch/payload/usr/share/licenses/post-apollo-storage-reclaim/LICENSE.md" "$repo/LICENSE.md"
# Explicit review artifact, not a distribution signature or installation.
install -m 0644 "$rpmfile" "$out/post-apollo-storage-reclaim-unsigned.rpm"
(cd "$out" && sha256sum post-apollo-storage-reclaim-unsigned.rpm > storage-reclaim-rpm.sha256)
printf 'STORAGE_RPM_UNSIGNED_BUILD_PASS // %s\n' "$out/post-apollo-storage-reclaim-unsigned.rpm"
