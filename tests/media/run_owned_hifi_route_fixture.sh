#!/bin/bash
# Stage fixture as shell.qml in a fresh mode-0700 /tmp/hifi-native.* directory,
# plus repository components/assets/widgets/services/media/scripts/media.
# Run only inside unshare and a sandbox with /dev/snd and host sockets absent.
set -eu
[[ "${1:-}" == "--isolated-fixture" && "$PWD" == "${XDG_RUNTIME_DIR:-}" &&
   "$PWD" == /tmp/hifi-native.* && ! -e /dev/snd && ! -S "$PWD/pipewire-0" ]] || exit 2
python3 -c 'import socket; assert socket.if_nameindex() == [(1, "lo")]'
head -1 shell.qml | grep -Fq 'only inside the hardware-free dedicated Hi-Fi fixture'
export HOME=$XDG_RUNTIME_DIR PIPEWIRE_REMOTE=pipewire-0 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software POST_APOLLO_HIFI_OWNED_GAIN_UI=1 POST_APOLLO_HIFI_DECK_OWNED=1
pipewire >"$HOME/pw.log" 2>&1 & pw=$!
wireplumber >"$HOME/wp.log" 2>&1 & wp=$!
trap 'kill "${owned:-}" "$wp" "$pw" 2>/dev/null || true' EXIT
for i in $(seq 1 40); do [ -S "$HOME/pipewire-0" ] && break; sleep .1; done
for node in hifi-fixture-sink hifi-fixture-other; do
 pw-cli create-node adapter "{ factory.name=support.null-audio-sink node.name=$node media.class=Audio/Sink object.linger=true audio.position=[FL,FR] }" >/dev/null
done
sleep 1
other=$(pw-dump | python3 -c 'import json,sys;print(next(x["id"] for x in json.load(sys.stdin) if x.get("info",{}).get("props",{}).get("node.name")=="hifi-fixture-other"))')
wpctl set-default "$other"
python3 -B scripts/media/dedicated_hifi_fixture_owner.py --isolated-fixture --target hifi-fixture-sink >"$HOME/owner.log" 2>&1 & owned=$!
for i in $(seq 1 60); do [ -S "$HOME/post-apollo-media/owned-hifi.sock" ] && break; sleep .1; done
if [ ! -S "$HOME/post-apollo-media/owned-hifi.sock" ]; then cat "$HOME/owner.log"; exit 1; fi
if python3 -B scripts/media/media_controller_cli.py --owned-hifi search "fixture" --source radio-browser >"$HOME/refusal" 2>&1; then exit 1; fi
rg -q 'UNSUPPORTED' "$HOME/refusal"
timeout 9s /usr/bin/qs --log-rules 'qml.debug=true;scene.debug=true' -p shell.qml >"$HOME/qs.log" 2>&1 || { tail -50 "$HOME/qs.log"; exit 1; }
rg 'OWNED_HIFI_DECK_PLAY_FADER_PASS' "$HOME/qs.log"
pw-dump | python3 -c 'import json,sys; a=json.load(sys.stdin); p=lambda x:x.get("info",{}).get("props",{}); sources={x["id"] for x in a if p(x).get("node.name")=="mpd.post-apollo-hifi-owned"}; sinks={x["id"]:p(x).get("node.name") for x in a}; linked={sinks[x["info"]["input-node-id"]] for x in a if x.get("type","").endswith(":Link") and x["info"]["output-node-id"] in sources}; print("OWNED_HIFI_TARGET",linked); assert linked=={"hifi-fixture-sink"}'
test ! -e "$HOME/post-apollo-media/controller.sock"
kill -TERM "$owned"; wait "$owned"; owned=
test ! -e "$HOME/post-apollo-media/owned-hifi.sock"
echo OWNED_HIFI_SEPARATE_ENDPOINT_AND_TEARDOWN_PASS
