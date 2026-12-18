#!/usr/bin/bash
# Mount the actual test Deck from a disposable config in an isolated network.
set -euo pipefail
[[ ${PA_DECK_PENDING_TEST:-} == CI_DISPOSABLE_ONLY ]] || { echo 'Disposable CI only' >&2; exit 69; }
if [[ ${1:-} != --private-stage ]]; then
  repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
  stage="$(mktemp -d /var/tmp/pa-deck-deferred.XXXXXXXX)"
  trap 'rm -rf -- "$stage"' EXIT
  for dir in components widgets modules services assets scripts; do
    cp -a -- "$repo/$dir" "$stage/"
  done
  cp -- "$repo/tests/media/fixtures/MediaDeckDeferredPollingFakeCli.py"         "$stage/scripts/media/media_controller_cli.py"
  cp -- "$repo/tests/media/fixtures/MediaDeckDeferredPollingNative.qml" "$stage/mq-deck.qml"
  cd "$stage"
  export PA_DECK_HOST_NET_NS="$(readlink /proc/self/ns/net)"
  unshare --user --map-root-user --net /usr/bin/bash "$repo/tests/media/run_deferred_deck_native.sh" --private-stage
  exit
fi
# Reinforce that direct invocation never uses a real checkout or real sockets.
case "$PWD" in /var/tmp/pa-deck-deferred.*) ;; *) exit 69;; esac
[[ $(id -u) == 0 && -f mq-deck.qml && ! -e .git && -n ${PA_DECK_HOST_NET_NS:-} \
   && "$(readlink /proc/self/ns/net)" != "$PA_DECK_HOST_NET_NS" ]] || exit 69
export XDG_RUNTIME_DIR="$PWD/native-runtime" DBUS_SESSION_BUS_ADDRESS="unix:path=$PWD/not-a-bus" QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_HEADLESS_OUTPUTS=1 XDG_SESSION_TYPE=wayland
unset DISPLAY WAYLAND_DISPLAY SWAYSOCK
mkdir -p -m700 "$XDG_RUNTIME_DIR"
printf 'xwayland disable\noutput * mode 1440x900\n' > sway.conf
/usr/bin/sway -c "$PWD/sway.conf" > sway.log 2>&1 &
p=$!
trap 'kill "$p" 2>/dev/null || true' EXIT
for i in $(seq 1 100); do if [ -S "$XDG_RUNTIME_DIR/wayland-1" ]; then break; fi; sleep .05; done
export WAYLAND_DISPLAY=wayland-1
for entry in complete:520 complete:360 close:520 source:520 selection:520; do
  export PA_DECK_PENDING_DATA="$PWD/witness-$entry" PA_DECK_PENDING_MODE="${entry%:*}" PA_DECK_PENDING_WIDTH="${entry##*:}"
  mkdir -p "$PA_DECK_PENDING_DATA/home"
  export HOME="$PA_DECK_PENDING_DATA/home" XDG_CONFIG_HOME="$PA_DECK_PENDING_DATA/home" XDG_DATA_HOME="$PA_DECK_PENDING_DATA/home" XDG_CACHE_HOME="$PA_DECK_PENDING_DATA/home" XDG_STATE_HOME="$PA_DECK_PENDING_DATA/home"
  timeout 12s /usr/bin/qs --no-color -p "$PWD/mq-deck.qml" > "$PA_DECK_PENDING_DATA/run.log" 2>&1 || { tail -20 "$PA_DECK_PENDING_DATA/run.log"; exit 1; }
  rg 'DECK_DEFERRED_NATIVE_PASS' "$PA_DECK_PENDING_DATA/run.log"
  /usr/bin/python3 -B -c 'import json,os,pathlib;p=pathlib.Path(os.environ["PA_DECK_PENDING_DATA"]); calls=[json.loads(l)[0] for l in (p/"calls.jsonl").read_text().splitlines()]; mut=[op for op in calls if op!="snapshot"]; assert mut==(["select","load","play"] if os.environ["PA_DECK_PENDING_MODE"]=="complete" else []),calls; print(calls)'
done
