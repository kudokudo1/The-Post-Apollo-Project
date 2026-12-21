#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/hifi-discovery-run.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/MediaDeckDiscoveryInlineNative.qml" "$run/shell.qml"
for path in components assets services modules; do ln -s "$root/$path" "$run/$path"; done
# Audit the real URL construction and X pointer path; replace only the final
# desktop-opening effect in a private copy. No browser/network is contacted.
mkdir -p "$run/widgets"
for path in "$root"/widgets/*; do
 [[ ${path##*/} == MediaDeckDiscoveryPane.qml ]] || ln -s "$path" "$run/widgets/${path##*/}"
done
python3 - "$root/widgets/MediaDeckDiscoveryPane.qml" "$run/widgets/MediaDeckDiscoveryPane.qml" <<'PYOPEN'
from pathlib import Path
import sys
src = Path(sys.argv[1]).read_text()
target = "return Qt.openUrlExternally(officialUrl);"
assert src.count(target) == 1
src = src.replace("id: pane", 'id: pane\n    property string fixtureOpenedUrl: ""', 1)
src = src.replace(target, "fixtureOpenedUrl = officialUrl; return true;")
Path(sys.argv[2]).write_text(src)
PYOPEN
mkdir -p "$run/scripts/media"
for path in "$root"/scripts/*; do
 [[ ${path##*/} == media ]] || ln -s "$path" "$run/scripts/${path##*/}"
done
for path in "$root"/scripts/media/*; do
 [[ ${path##*/} == hifi_jamendo_discovery.py ]] || ln -s "$path" "$run/scripts/media/${path##*/}"
done
cat > "$run/scripts/media/hifi_jamendo_discovery.py" <<'PYFIX'
import json
import sys

if sys.argv[1:] == ["search", "jazz"]:
    print(json.dumps({"ok": True, "items": [
        {"id": "101", "title": "Can download", "download": True},
        {"id": "102", "title": "Listening only", "download": False},
        {"id": "invalid", "title": "Invalid provider ID", "download": True},
    ]}))
elif sys.argv[1:] == ["save", "101"]:
    print(json.dumps({"ok": True, "file": "fixture-101"}))
else:
    print(json.dumps({"ok": False, "error": "UNEXPECTED FIXTURE COMMAND"}))
    sys.exit(1)
PYFIX
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1
export HOME="$run" XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1
unset WAYLAND_DISPLAY SWAYSOCK DISPLAY POST_APOLLO_JAMENDO_CLIENT_ID
printf "xwayland disable\noutput HEADLESS-1 mode --custom 1700x1300\n" >"$run/sway.conf"
install -m 755 /usr/bin/sway /tmp/sway
/tmp/sway -c "$run/sway.conf" >"$run/sway.log" 2>&1 & p=$!
trap "kill $p 2>/dev/null || true" EXIT
for ((i=0;i<100;i++)); do [[ -S "$run/wayland-1" ]] && break; sleep .05; done
export WAYLAND_DISPLAY=wayland-1
for width in 360 520; do
 PA_DISCOVERY_WIDTH=$width timeout 40s qs --no-color -p "$run/shell.qml" >"$run/$width.log" 2>&1 || { tail -60 "$run/$width.log"; exit 1; }
 rg "DISCOVERY_INLINE_PASS" "$run/$width.log"
done
' native "$run"
