#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/projector-cold-reader-run.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/ProjectorColdReaderNative.qml" "$run/shell.qml"
for path in widgets components scripts assets services modules; do ln -s "$root/$path" "$run/$path"; done
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1
export HOME="$run" XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1
unset WAYLAND_DISPLAY SWAYSOCK DISPLAY GH_TOKEN GITHUB_TOKEN
printf "xwayland disable\noutput HEADLESS-1 mode --custom 1500x1200\n" >"$run/sway.conf"
install -m 755 /usr/bin/sway /tmp/sway
/tmp/sway -c "$run/sway.conf" >"$run/sway.log" 2>&1 & p=$!
trap "kill $p 2>/dev/null || true" EXIT
for ((i=0;i<100;i++)); do [[ -S "$run/wayland-1" ]] && break; sleep .05; done
export WAYLAND_DISPLAY=wayland-1
python3 -B - "$run" "$2" "$3" <<PY
import os,subprocess,sys,time
run,baseline,repeats=sys.argv[1:]
for _ in range(int(repeats)):
    env=dict(os.environ,PA_PROJECTOR_COLD_BASELINE=baseline)
    start=time.monotonic(); lines=[]
    with subprocess.Popen(["/usr/bin/timeout","20s","qs","--no-color","-p",run+"/shell.qml"],
                          env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True) as p:
        for line in p.stdout:
            lines.append(line)
            if "PROJECTOR_COLD_CONSTRUCTED" in line:
                print("PROJECTOR_COLD_MS",round((time.monotonic()-start)*1000),line.strip(),flush=True)
        status=p.wait()
    marker="PROJECTOR_COLD_BASELINE_PASS" if baseline=="1" else "PROJECTOR_COLD_READER_NATIVE_PASS"
    if status!=0 or not any(marker in line for line in lines):
        print("".join(lines[-70:]));sys.exit(1)
    print(marker,flush=True)
PY
' native "$run" "${1:-0}" "${2:-1}"
