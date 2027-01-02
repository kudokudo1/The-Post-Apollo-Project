#!/usr/bin/env bash
set -euo pipefail
[[ ${PA_PX7_PHYSICAL_POINTER:-} == HEADLESS_TEST_ONLY ]] || exit 64
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
backend=${1:-software}
export QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND="$backend" LIBGL_ALWAYS_SOFTWARE=1 QSG_RHI_BACKEND=opengl
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1
unset DISPLAY WAYLAND_DISPLAY SWAYSOCK POST_APOLLO_JAMENDO_CLIENT_ID
for width in 360 520; do
 for variant in cassette disc; do
    run=$(mktemp -d /tmp/px7-physical.XXXXXXXX)
    export HOME="$run" XDG_RUNTIME_DIR="$run/run" XDG_CONFIG_HOME="$run/config" XDG_CACHE_HOME="$run/cache" XDG_DATA_HOME="$run/data"
    export DBUS_SESSION_BUS_ADDRESS="unix:path=$run/no-bus" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$run/no-system" PIPEWIRE_RUNTIME_DIR="$run" PIPEWIRE_REMOTE=no-pipewire
    export PA_PX7_POINTER_WIDTH=$width PA_PX7_POINTER_CASE=$variant
    mkdir -m700 "$XDG_RUNTIME_DIR" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME" "$run/candidate" "$run/fixture-folder" "$run/fixture-other"
    cp "$root/tests/fixtures/Px7PhysicalPointerNative.qml" "$run/candidate/shell.qml"
    for path in widgets components scripts assets services modules; do ln -s "$root/$path" "$run/candidate/$path"; done
    printf 'xwayland disable\noutput HEADLESS-1 mode --custom 1900x1600\n' >"$run/sway.conf"
    cp /usr/bin/sway "$run/sway"; chmod 755 "$run/sway"
    "$run/sway" -c "$run/sway.conf" >"$run/sway.log" 2>&1 & s=$!
    q=
    trap 'if [[ -n "$q" ]]; then kill "$q" 2>/dev/null || :; fi; kill "$s" 2>/dev/null || :; wait || :; rm -rf "$run"' EXIT
    for i in {1..100}; do [[ -S "$XDG_RUNTIME_DIR/wayland-1" ]] && break; sleep .1; done
    [[ -S "$XDG_RUNTIME_DIR/wayland-1" ]] || { cat "$run/sway.log"; exit 1; }
    export WAYLAND_DISPLAY=wayland-1
    timeout 150s qs --no-color --log-rules "qml.debug=true" -p "$run/candidate/shell.qml" >"$run/qs.log" 2>&1 & q=$!
    for i in {1..600}; do rg -q PX7_PHYSICAL_STATE "$run/qs.log" && break; kill -0 "$q" 2>/dev/null || break; sleep .1; done
    if ! rg -q PX7_PHYSICAL_STATE "$run/qs.log"; then
        if kill -0 "$q" 2>/dev/null; then
            echo "PX7 fixture still initializing after 60 seconds backend=$backend width=$width $variant"
        else
            code=0; wait "$q" || code=$?
            echo "PX7 fixture exited before first mounted state: status=$code backend=$backend width=$width $variant"
        fi
        tail -120 "$run/qs.log"; exit 1
    fi
    python3 -B "$root/tests/media/px7_physical_pointer.py" "$run/qs.log" || { tail -60 "$run/qs.log"; exit 1; }
    kill "$q" "$s" 2>/dev/null || :; wait || :
    rm -rf "$run"
    trap - EXIT
 done
done
