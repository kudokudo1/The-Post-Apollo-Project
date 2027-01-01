#!/usr/bin/env bash
set -euo pipefail
[[ ${PA_CONSOLE_AREA_TEST:-} == CI_DISPOSABLE_ONLY ]] || exit 64
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
backend=${1:-software}
[[ "$backend" = software || "$backend" = rhi ]] || exit 64
d=$(mktemp -d "${PA_CONSOLE_TEST_TMP:-/var/tmp}/pa-console-area.XXXXXX")
trap 'rm -rf -- "$d"' EXIT
unshare -Urnp --fork --mount-proc bash -s -- "$d" "$root" "$backend" <<'ISOLATED'
set -euo pipefail
d=$1 root=$2 backend=$3
trap 'jobs -pr | xargs -r kill; wait || :' EXIT
export HOME="$d" XDG_RUNTIME_DIR="$d" PIPEWIRE_RUNTIME_DIR="$d"
export XDG_CONFIG_HOME="$d/config" XDG_DATA_HOME="$d/data" XDG_CACHE_HOME="$d/cache"
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$d/no-system-bus"
export DBUS_SESSION_BUS_ADDRESS="unix:path=$d/no-session-bus"
export PULSE_SERVER="unix:$d/no-pulse" PIPEWIRE_REMOTE="no-pipewire"
unset DISPLAY WAYLAND_DISPLAY
export WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1
export QT_QUICK_BACKEND="$backend" LIBGL_ALWAYS_SOFTWARE=1 QSG_RHI_BACKEND=opengl
mkdir "$d/candidate" "$d/bin"
printf '%s\n' '#!/usr/bin/sh' 'exit 96' > "$d/bin/git"
cp "$d/bin/git" "$d/bin/gh"
chmod +x "$d/bin/git" "$d/bin/gh"
export PATH="$d/bin:$PATH" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
unset GH_TOKEN GITHUB_TOKEN GH_CONFIG_DIR
for entry in widgets components scripts assets services modules; do ln -s "$root/$entry" "$d/candidate/$entry"; done
cp "$root/tests/fixtures/CpuPlusAreaLifetimeNative.qml" "$d/candidate/shell.qml"
printf 'xwayland disable\noutput HEADLESS-1 mode 1920x1200\n' > "$d/sway.conf"
sway --unsupported-gpu -c "$d/sway.conf" >"$d/sway.log" 2>&1 &
for i in {1..80}; do compgen -G "$d/wayland-[0-9]" >/dev/null && break; sleep .05; done
export WAYLAND_DISPLAY=$(basename "$(compgen -G "$d/wayland-[0-9]" | head -n1)")
export SWAYSOCK=$(compgen -G "$d/sway-ipc*.sock" | head -n1)
if ! timeout 100s qs --path "$d/candidate" >"$d/cpu.log" 2>&1; then
    cat "$d/cpu.log" >&2; exit 1
fi
rg -q 'CONSOLE_AREA_LIFETIME_PASS' "$d/cpu.log"
rg 'CONSOLE_CLOSE_TIMING|CONSOLE_CLOSE_FRAME|CONSOLE_AREA_LIFETIME_PASS' "$d/cpu.log"
ISOLATED
