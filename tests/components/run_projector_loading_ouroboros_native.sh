#!/usr/bin/env bash
set -euo pipefail
[[ ${PA_TESS_TEST:-} == CI_DISPOSABLE_ONLY ]] || exit 64
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
d=$(mktemp -d /var/tmp/pa-hifi-tess.XXXXXX)
trap 'rm -rf -- "$d"' EXIT
unshare -Urnp --fork --mount-proc bash -s -- "$d" "$root" <<'ISOLATED'
set -euo pipefail
d=$1 root=$2
trap 'jobs -pr | xargs -r kill; wait || :' EXIT
export HOME="$d" XDG_RUNTIME_DIR="$d" PIPEWIRE_RUNTIME_DIR="$d"
export XDG_CONFIG_HOME="$d/config" XDG_DATA_HOME="$d/data" XDG_CACHE_HOME="$d/cache"
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$d/no-system-bus"
export DBUS_SESSION_BUS_ADDRESS="unix:path=$d/no-session-bus"
export PULSE_SERVER="unix:$d/no-pulse"
export PIPEWIRE_REMOTE="no-pipewire"
unset DISPLAY WAYLAND_DISPLAY
export WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1
mkdir "$d/candidate" "$d/bin"
printf '%s\n' '#!/usr/bin/sh' 'exit 96' > "$d/bin/git"
cp "$d/bin/git" "$d/bin/gh"
chmod +x "$d/bin/git" "$d/bin/gh"
export PATH="$d/bin:$PATH" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
unset GH_TOKEN GITHUB_TOKEN GH_CONFIG_DIR
for entry in widgets components scripts assets services; do ln -s "$root/$entry" "$d/candidate/$entry"; done
cp "$root/tests/fixtures/ProjectorLoadingOuroborosNative.qml" "$d/candidate/shell.qml"
printf 'output HEADLESS-1 mode 1920x1800\n' > "$d/sway.conf"
sway --unsupported-gpu -c "$d/sway.conf" >"$d/sway.log" 2>&1 &
for i in {1..80}; do compgen -G "$d/wayland-[0-9]" >/dev/null && break; sleep .05; done
export WAYLAND_DISPLAY=$(basename "$(compgen -G "$d/wayland-[0-9]" | head -n1)")
export SWAYSOCK=$(compgen -G "$d/sway-ipc*.sock" | head -n1)
run() {
    if ! PA_LOADING_FAILURE="$1" SWAYSOCK="$2" timeout 18s qs --path "$d/candidate" >"$d/$1.log" 2>&1; then
        cat "$d/$1.log" >&2
        exit 1
    fi
    rg 'LOADING_OWNER_PASS' "$d/$1.log"
}
run 0 "$SWAYSOCK"
run 1 "$d/no-observer-socket"
ISOLATED
