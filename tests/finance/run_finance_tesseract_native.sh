#!/usr/bin/env bash
# Isolated geometry fixture. No real finance helper exists in the test config.
set -euo pipefail
[[ ${PA_TESS_TEST:-} == CI_DISPOSABLE_ONLY ]] || exit 64
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
d=$(mktemp -d /var/tmp/pa-finance-geometry.XXXXXX)
trap 'rm -rf -- "$d"' EXIT
env -i PATH=/usr/bin:/bin LANG=C.UTF-8 /usr/bin/unshare -Urnmp --fork --mount-proc bash -s -- "$d" "$root" <<'ISOLATED'
set -euo pipefail
d=$1 root=$2
trap 'jobs -pr | xargs -r kill; wait || :' EXIT
# Mounts are private to this test; fail before Qt opens if either is denied.
mount --make-rprivate /
if [[ -d /var/home ]]; then mount -t tmpfs tmpfs /var/home; fi
if [[ -d /home && ! -L /home ]]; then mount -t tmpfs tmpfs /home; fi
if [[ -d /run/user ]]; then mount -t tmpfs tmpfs /run/user; fi
export HOME="$d/home" XDG_RUNTIME_DIR="$d" PIPEWIRE_RUNTIME_DIR="$d"
export XDG_CONFIG_HOME="$d/config" XDG_DATA_HOME="$d/data" XDG_CACHE_HOME="$d/cache"
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$d/no-system-bus"
export DBUS_SESSION_BUS_ADDRESS="unix:path=$d/no-session-bus"
export PULSE_SERVER="unix:$d/no-pulse" PIPEWIRE_REMOTE="no-pipewire"
export PYTHONNOUSERSITE=1 PA_BLOCKED_CALLS="$d/blocked.txt"
export WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1
mkdir "$d/home" "$d/candidate" "$d/bin" "$d/candidate/scripts"
# Permit only inert command-start proof. No args, accounts, tokens or URLs logged.
cat > "$d/bin/node" <<'STUB'
#!/usr/bin/bash
if [[ "${1##*/}" == "read_budget.mjs" ]]; then
    printf '%s\n' BUDGET_HELPER_BLOCKED >> "$PA_BLOCKED_CALLS"
else
    printf '%s\n' OTHER_HELPER_BLOCKED >> "$PA_BLOCKED_CALLS"
fi
exit 96
STUB
chmod +x "$d/bin/node"
export PATH="$d/bin:/usr/bin:/bin"
for entry in widgets components assets services; do ln -s "$root/$entry" "$d/candidate/$entry"; done
test ! -e "$d/candidate/scripts/finance/read_budget.mjs"
test ! -e "$d/candidate/scripts/finance"
cp "$root/tests/fixtures/FinanceTesseractNative.qml" "$d/candidate/shell.qml"
printf 'output HEADLESS-1 mode 1920x1500\n' > "$d/sway.conf"
sway --unsupported-gpu -c "$d/sway.conf" >"$d/sway.log" 2>&1 &
for i in {1..80}; do compgen -G "$d/wayland-[0-9]" >/dev/null && break; sleep .05; done
export WAYLAND_DISPLAY=$(basename "$(compgen -G "$d/wayland-[0-9]" | head -n1)")
if ! timeout 20s qs --path "$d/candidate" >"$d/fixture.log" 2>&1; then
    cat "$d/fixture.log" >&2
    exit 1
fi
rg '^.*FINANCE_TESS_(DRAG|SNAP)' "$d/fixture.log"
rg -q FINANCE_TESS_DRAG "$d/fixture.log"
rg -q FINANCE_TESS_SNAP "$d/fixture.log"
printf "FINANCE_TESS_INERT_CALLS\n"; sort "$d/blocked.txt" | uniq -c
test "$(grep -cx BUDGET_HELPER_BLOCKED "$d/blocked.txt")" = 1
test "$(grep -cvx -e BUDGET_HELPER_BLOCKED -e OTHER_HELPER_BLOCKED "$d/blocked.txt" || :)" = 0
echo FINANCE_TESS_ONLY_INERT_STARTUP_PROBE_REACHED
ISOLATED
