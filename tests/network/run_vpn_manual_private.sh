#!/bin/bash
# Actual GTK provider widgets + native NetworkW, never the host bus/display.
set -euo pipefail
cd "$(dirname "$0")/../.."
repo="$PWD";work=$(mktemp -d);pid="";daemon="";service=""
trap 'for p in "$service" "$daemon" "$pid";do [ -z "$p" ]||kill "$p" 2>/dev/null||true;done;rm -rf "$work"' EXIT
chmod 755 "$work"
mkdir -p "$work"/{home,runtime,data,config,cache} "$work/candidate/scripts/network"
chmod 700 "$work/runtime"
printf '%s\n' 'xwayland disable' 'output HEADLESS-1 mode --custom 1920x1080' > "$work/sway.conf"
sway_command=(sway)
if [ "$(id -u)" = 0 ];then
    chown -R nobody "$work/home" "$work/runtime"
    install -m 755 "$(command -v sway)" "$work/sway-headless"
    sway_command=(runuser -u nobody -- env HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" "$work/sway-headless")
fi
env -u WAYLAND_DISPLAY -u DISPLAY -u SWAYSOCK HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman "${sway_command[@]}" --config "$work/sway.conf" >"$work/sway.log" 2>&1 & pid=$!
for i in {1..60};do socket=$(find "$work/runtime" -type s -name 'wayland-*' -print -quit);[ -z "$socket" ]||break;sleep .25;done
[ -n "$socket" ]||{ tail "$work/sway.log";exit 1; }
mapfile -t bus < <(dbus-daemon --session --fork --print-address=1 --print-pid=1)
daemon="${bus[1]}"
env HOME="$work/home" XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" DBUS_SYSTEM_BUS_ADDRESS="${bus[0]}" /usr/bin/python3 -B tests/network/test_vpn_manual_native.py --serve >"$work/service.log" 2>&1 & service=$!
for i in {1..30};do grep -q READY "$work/service.log"&&break;sleep .2;done
grep -q READY "$work/service.log"||{ tail "$work/service.log";exit 1; }
envArgs=(HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" DBUS_SYSTEM_BUS_ADDRESS="${bus[0]}" WAYLAND_DISPLAY="$socket" GDK_BACKEND=wayland DISPLAY=)
case "${1:-}" in
  providers)
    env -u SWAYSOCK "${envArgs[@]}" timeout 45s dbus-run-session /usr/bin/python3 -B tests/network/test_vpn_manual_native.py >"$work/native.log" 2>&1 || { tail -40 "$work/native.log";exit 1; }
    grep -q NETWORK_VPN_MANUAL_NATIVE_PASS "$work/native.log"
    echo NETWORK_VPN_MANUAL_NATIVE_PASS
    env -u SWAYSOCK "${envArgs[@]}" timeout 20s dbus-run-session /usr/bin/python3 -B tests/network/test_vpn_static_key_provider.py >"$work/static.log" 2>&1 || { tail -40 "$work/static.log";exit 1; }
    grep -q VPN_STATIC_KEY_PROVIDER_PASS "$work/static.log"
    echo VPN_STATIC_KEY_PROVIDER_PASS
    ;;
  nativeforms)
    env -u SWAYSOCK "${envArgs[@]}" timeout 45s dbus-run-session /usr/bin/python3 -B tests/network/test_vpn_native_provider.py >"$work/native.log" 2>&1 || { tail -40 "$work/native.log";exit 1; }
    grep -q NETWORK_VPN_NATIVE_PROVIDER_PASS "$work/native.log"
    echo NETWORK_VPN_NATIVE_PROVIDER_PASS
    ;;
  native-mounted)
    for entry in widgets components assets services modules;do ln -s "$repo/$entry" "$work/candidate/$entry";done
    ln -s "$repo/scripts/media" "$work/candidate/scripts/media";ln -s "$repo/scripts/hologram" "$work/candidate/scripts/hologram"
    for f in "$repo"/scripts/network/*.py;do ln -s "$f" "$work/candidate/scripts/network/${f##*/}";done
    cp tests/fixtures/NetworkVpnNativeMounted.qml "$work/candidate/shell.qml"
    env -u SWAYSOCK "${envArgs[@]}" POST_APOLLO_NETWORK_POLL_PAUSED=1 QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1 timeout 65s dbus-run-session quickshell --no-color -p "$work/candidate/shell.qml" >"$work/native.log" 2>&1 || { tail -80 "$work/native.log";exit 1; }
    grep -q NETWORK_VPN_NATIVE_MOUNTED_PASS "$work/native.log"
    ! grep -q 'fictional-stored-secret\|fictional-legacy-secret' "$work/native.log"
    echo NETWORK_VPN_NATIVE_MOUNTED_PASS
    ;;
  mounted)
    for entry in components assets services modules;do ln -s "$repo/$entry" "$work/candidate/$entry";done
    mkdir "$work/candidate/widgets"
    for path in "$repo"/widgets/*;do [ "${path##*/}" = NetworkW.qml ]&&continue;ln -s "$path" "$work/candidate/widgets/${path##*/}";done
    sed -e "s/nativeVpn.begin(selectedMode,null)/vpnEditor.begin(selectedMode,null)/" -e "s/nativeVpn.begin(vpnMode?selectedMode:row.modeId,/vpnEditor.begin(vpnMode?selectedMode:row.modeId,/" "$repo/widgets/NetworkW.qml" > "$work/candidate/widgets/NetworkW.qml"
    ln -s "$repo/scripts/media" "$work/candidate/scripts/media";ln -s "$repo/scripts/hologram" "$work/candidate/scripts/hologram"
    for f in "$repo"/scripts/network/*.py;do [ "${f##*/}" = vpn_editor.py ]&&continue;ln -s "$f" "$work/candidate/scripts/network/${f##*/}";done
    /usr/bin/python3 -B tests/network/prepare_vpn_manual_ui.py "$repo" "$work"
    cp tests/fixtures/NetworkVpnManualNative.qml "$work/candidate/shell.qml"
    env -u SWAYSOCK "${envArgs[@]}" POST_APOLLO_NETWORK_POLL_PAUSED=1 QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1 timeout 65s dbus-run-session quickshell --no-color -p "$work/candidate/shell.qml" >"$work/native.log" 2>&1 || { tail -80 "$work/native.log";exit 1; }
    grep -q NETWORK_VPN_MANUAL_UI_PASS "$work/native.log";test "$(cat "$work/vpn-editor-count")" = 3
    ! grep -q 'fictional-stored-secret\|fictional-legacy-secret' "$work/native.log"
    echo NETWORK_VPN_MANUAL_UI_PASS
    ;;
  *) echo "providers, nativeforms or mounted required";exit 64;;
esac

