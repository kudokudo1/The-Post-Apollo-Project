#!/usr/bin/env bash
# Invoke only deliberately; no production app or real audio devices are used.
set -euo pipefail
root="$(cd -- "$(dirname -- "$0")/../.." && pwd)"
runtime="$(mktemp -d /var/tmp/pa-patchbay.XXXXXXXX)"
case "${1:-}" in
  "") witness=test_socket_defined_audio_patch.py ;;
  --library-deck-out) witness=test_library_deck_out_private.py ;;
  --receiver-emp) witness=test_receiver_emp_seated_private.py ;;
  --receiver-emp-speaker) witness=test_receiver_emp_speaker_private.py ;;
  --receiver-emp-channel-mode) witness=test_receiver_emp_channel_mode_private.py ;;
  *) exit 2 ;;
esac
trap 'rm -rf -- "$runtime"' EXIT
bwrap --die-with-parent --unshare-net --unshare-pid --ro-bind / / \
  --dev /dev --proc /proc --tmpfs /run --tmpfs /tmp --bind "$runtime" "$runtime" \
  /usr/bin/bash -s -- "$runtime" "$root" "$witness" <<'ISOLATED'
set -euo pipefail
runtime="$1" root="$2" witness="$3"
test ! -e /dev/snd && test ! -e /run/user
export HOME="$runtime" XDG_RUNTIME_DIR="$runtime" PIPEWIRE_RUNTIME_DIR="$runtime"
export XDG_CONFIG_HOME="$runtime/conf" XDG_DATA_HOME="$runtime/data" XDG_CACHE_HOME="$runtime/cache" XDG_STATE_HOME="$runtime/state"
export PIPEWIRE_REMOTE=pipewire-0 PA_PATCHBAY_PRIVATE=1
unset PULSE_SERVER DISPLAY WAYLAND_DISPLAY DBUS_SESSION_BUS_ADDRESS DBUS_SYSTEM_BUS_ADDRESS
mkdir -p "$XDG_CONFIG_HOME/wireplumber/wireplumber.conf.d"
printf '%s\n' 'wireplumber.profiles = { main = { hardware.audio = disabled hardware.bluetooth = disabled hardware.video-capture = disabled } }' \
  > "$XDG_CONFIG_HOME/wireplumber/wireplumber.conf.d/99-fixture.conf"
exec dbus-run-session -- /usr/bin/bash -s -- "$runtime" "$root" "$witness" <<'PRIVATE_BUS'
set -euo pipefail
runtime="$1" root="$2" witness="$3"
trap 'jobs -pr | xargs -r kill; wait || :' EXIT
pipewire > "$runtime/pipewire.log" 2>&1 &
for i in {1..80}; do [[ ! -S "$runtime/pipewire-0" ]] || break; sleep .05; done
test -S "$runtime/pipewire-0"
wireplumber > "$runtime/wireplumber.log" 2>&1 &
sleep .7
timeout 55s python3 -B "$root/tests/media/$witness" || {
  tail -n 20 "$runtime/pipewire.log" "$runtime/wireplumber.log" >&2
  exit 1
}
PRIVATE_BUS
ISOLATED
