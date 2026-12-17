#!/usr/bin/env bash
# A separate hardware-free PipeWire graph; the normal session is never exposed.
set -euo pipefail
SRC=$(realpath -e -- "$(dirname -- "$0")/apollo_mixer_aux_bus_native.py")
D=$(mktemp -d /dev/shm/apollo-aux.XXXXXX)
trap 'rm -rf -- "$D"' EXIT
install -m 600 "$SRC" "$D/trial.py"
mkdir -m 700 "$D/home" "$D/runtime"
unshare --map-user="$(id -u)" --map-group="$(id -g)" --net \
    bwrap --ro-bind /usr /usr --ro-bind /etc /etc \
    --symlink usr/bin /bin --symlink usr/lib /lib --symlink usr/lib64 /lib64 \
    --proc /proc --dev /dev --dir /run --tmpfs /tmp --dir /dev/shm \
    --bind "$D" "$D" --clearenv --setenv PATH /usr/bin \
    --setenv APOLLO_PRIVATE_AUDIO_FIXTURE 1 \
    --setenv HOME "$D/home" --setenv XDG_RUNTIME_DIR "$D/runtime" \
    --chdir "$D" dbus-run-session -- python3 trial.py
