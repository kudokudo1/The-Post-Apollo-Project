#!/usr/bin/env bash
set -euo pipefail
# Never provision a developer workstation or self-hosted runner.
test "${GITHUB_ACTIONS:-}" = true
test "${RUNNER_ENVIRONMENT:-}" = github-hosted
: "${RUNNER_TEMP:?}" "${GITHUB_WORKSPACE:?}" "${GITHUB_RUN_ID:?}" "${GITHUB_RUN_ATTEMPT:?}"
test "$(id -u)" -ne 0
# Hosted VM provisioning only, not part of the product or test helper.
uid="$(id -u)"
manager_unit="user@${uid}.service"
manager_group="/sys/fs/cgroup/user.slice/user-${uid}.slice/${manager_unit}"
# The runner's user manager may lack io delegation even when the host has io.
# Provision only its exact instance, with a runtime-only drop-in on this VM.
grep -qw io /sys/fs/cgroup/cgroup.controllers
sudo -n loginctl enable-linger "$(id -un)"
sudo -n systemctl start "$manager_unit"
if ! grep -qw io "$manager_group/cgroup.controllers"; then
  # Do not restart the unit hosting this script or its runner process.
  if grep -Fq "/${manager_unit}/" /proc/self/cgroup; then
    echo "Refusing to restart the current execution group" >&2
    exit 1
  fi
  test "$GITHUB_RUN_ID" -eq "$GITHUB_RUN_ID"
  test "$GITHUB_RUN_ATTEMPT" -eq "$GITHUB_RUN_ATTEMPT"
  dropin_dir="/run/systemd/system/${manager_unit}.d"
  dropin="$dropin_dir/99-post-apollo-io-ci-${GITHUB_RUN_ID}-${GITHUB_RUN_ATTEMPT}.conf"
  sudo -n test ! -e "$dropin"
  sudo -n install -d -m 0755 "$dropin_dir"
  printf '%s\n' '[Service]' 'Delegate=cpu cpuset io memory pids' | sudo -n tee "$dropin" >/dev/null
  cleanup_delegation() {
    sudo -n rm -- "$dropin"
    sudo -n systemctl daemon-reload
  }
  trap cleanup_delegation EXIT
  sudo -n systemctl daemon-reload
  sudo -n systemctl restart "$manager_unit"
fi
cat "$manager_group/cgroup.controllers"
grep -qw io "$manager_group/cgroup.controllers"
echo KILL_USER_MANAGER_IO_DELEGATION_READY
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
