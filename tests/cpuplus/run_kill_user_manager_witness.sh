#!/usr/bin/env bash
set -euo pipefail
# Never provision a developer workstation or self-hosted runner.
test "${GITHUB_ACTIONS:-}" = true
test "${RUNNER_ENVIRONMENT:-}" = github-hosted
: "${RUNNER_TEMP:?}" "${GITHUB_WORKSPACE:?}" "${GITHUB_RUN_ID:?}" "${GITHUB_RUN_ATTEMPT:?}"
test "$(id -u)" -ne 0
# Hosted VM provisioning only, not part of the product or test helper.
sudo -n loginctl enable-linger "$(id -un)"
sudo -n systemctl start "user@$(id -u).service"
export XDG_RUNTIME_DIR="/run/user/$(id -u)"
export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
# systemctl can reach the private manager socket before the public
# session bus has registered org.freedesktop.systemd1. Qualify the
# exact broker endpoint the product uses, not just systemctl access.
systemctl --user start dbus.service
test -S "$XDG_RUNTIME_DIR/bus"
systemctl --user show-environment >/dev/null
ready=0
for attempt in $(seq 1 20); do
  if /usr/bin/busctl --address="$DBUS_SESSION_BUS_ADDRESS" --timeout=1s \
      --auto-start=no --allow-interactive-authorization=no --no-pager \
      call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus \
      GetNameOwner s org.freedesktop.systemd1 >"${RUNNER_TEMP}/kill-manager-owner.log" 2>&1; then
    if grep -Eq '^s ":[0-9]+[.][0-9]+"$' "${RUNNER_TEMP}/kill-manager-owner.log"; then
      ready=1
      break
    fi
  fi
  sleep 0.25
done
cat "${RUNNER_TEMP}/kill-manager-owner.log"
if test "$ready" -ne 1; then
  systemctl --user --no-pager status dbus.service || true
  sudo -n journalctl --no-pager -n 30 -u "user@$(id -u).service" || true
  exit 1
fi
echo KILL_USER_MANAGER_PUBLIC_BUS_READY
POST_APOLLO_MANAGER_CI=DISPOSABLE_ONLY python3 -B tests/cpuplus/test_kill_user_manager_limits.py --disposable-user-unit \
  2>&1 | tee "${RUNNER_TEMP}/kill-user-manager.log"
systemd-run --user --wait --pipe --collect \
  --unit="app-post-apollo-scope-harness-${GITHUB_RUN_ID}-${GITHUB_RUN_ATTEMPT}.service" \
  --slice=app.slice --property=RuntimeMaxSec=120 \
  --working-directory="$GITHUB_WORKSPACE" --setenv=POST_APOLLO_MANAGER_CI=DISPOSABLE_ONLY \
  /usr/bin/python3 -B tests/cpuplus/test_kill_user_manager_limits.py --disposable-user-scope \
  2>&1 | tee -a "${RUNNER_TEMP}/kill-user-manager.log"
for kind in SERVICE SCOPE; do
  for controller in CPU SWAP TASKS IO; do
    grep -Fx "KILL_USER_MANAGER_${kind}_${controller}_REAL_ROUNDTRIP" "${RUNNER_TEMP}/kill-user-manager.log"
  done
done
