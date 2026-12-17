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
trap 'kill "${owned:-}" "${monitor:-}" "$wp" "$pw" 2>/dev/null || true' EXIT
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
# Arm graph events before removing the selected sink; this catches transient fallback.
pw-dump > "$HOME/before-loss.json"
pw-dump -m > "$HOME/loss-events.json" &
monitor=$!
sleep .25
if ! kill -0 "$monitor" 2>/dev/null; then exit 1; fi
chosen=$(python3 -c 'import json; print(next(n["id"] for n in json.load(open("before-loss.json")) if n.get("info",{}).get("props",{}).get("node.name")=="hifi-fixture-sink"))')
pw-cli destroy "$chosen" >/dev/null
sleep 1.5
kill -TERM "$monitor" 2>/dev/null || true
wait "$monitor" 2>/dev/null || true
monitor=
pw-dump > "$HOME/after-loss.json"
python3 - <<'PY'
import json
from pathlib import Path

before = json.loads(Path("before-loss.json").read_text())
after = json.loads(Path("after-loss.json").read_text())
decoder = json.JSONDecoder()
pending = Path("loss-events.json").read_text().strip()
events = []
while pending:
    batch, offset = decoder.raw_decode(pending)
    events.extend(batch)
    pending = pending[offset:].lstrip()

def props(entry):
    return (entry.get("info") or {}).get("props") or {}

chosen, = [item for item in before if props(item).get("node.name") == "hifi-fixture-sink"]
alternate, = [item for item in after if props(item).get("node.name") == "hifi-fixture-other"]
owned = {item["id"] for item in before + events + after
         if props(item).get("node.name") == "mpd.post-apollo-hifi-owned"
         and item.get("type") == "PipeWire:Interface:Node"}
def links(graph):
    return [item["info"] for item in graph
            if item.get("type") == "PipeWire:Interface:Link" and item.get("info")
            and item["info"]["output-node-id"] in owned]

assert links(before) and all(link["input-node-id"] == chosen["id"] for link in links(before))
assert events and any(item["id"] == chosen["id"] and item.get("info") is None for item in events)
assert all(link["input-node-id"] == chosen["id"] for link in links(events))
assert not links(after), "dedicated owner must not route to any sink after loss"
assert alternate["id"] != chosen["id"]
for item in before:
    if item["id"] not in owned:
        continue
    observed = props(item)
    assert str(observed["target.object"]) == str(props(chosen)["object.serial"])
    assert all(observed[name] is True for name in
               ("node.dont-fallback", "node.dont-reconnect", "node.dont-move"))
print("OWNED_HIFI_STRICT_TARGET_LOSS_PASS")
PY
test ! -e "$HOME/post-apollo-media/controller.sock"
kill -TERM "$owned"; wait "$owned"; owned=
test ! -e "$HOME/post-apollo-media/owned-hifi.sock"
echo OWNED_HIFI_SEPARATE_ENDPOINT_AND_TEARDOWN_PASS
