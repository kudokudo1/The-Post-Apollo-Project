#!/usr/bin/env bash
# Uses only private sockets and null sinks. Never targets the desktop graph.
set -euo pipefail
[[ "${1:-}" == "--isolated-fixture" && "$#" == 1 ]] || exit 2
REPO=$(cd "$(dirname -- "$0")/../.." && pwd)
D=$(mktemp -d /dev/shm/apollo-hifi-owner.XXXXXX)
trap 'rm -rf -- "$D"' EXIT
mkdir -m 700 "$D/runtime" "$D/home" "$D/music"
install -m 600 "$REPO/tests/media/owned_hifi_foreground_witness.py" "$D/witness.py"
unshare --map-user="$(id -u)" --map-group="$(id -g)" --net \
    bwrap --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/bin /bin \
    --symlink usr/lib /lib --symlink usr/lib64 /lib64 --proc /proc --dev /dev \
    --dir /run --tmpfs /tmp --dir /dev/shm --bind "$D" "$D" \
    --ro-bind "$REPO/scripts/media" "$D/media" --clearenv --setenv PATH /usr/bin \
    --setenv HOME "$D/home" --setenv XDG_RUNTIME_DIR "$D/runtime" \
    --chdir "$D" dbus-run-session -- python3 -B witness.py
