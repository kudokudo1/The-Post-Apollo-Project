#!/usr/bin/env bash
# Generated takes, private Unix MPD and FIFO only.
set -euo pipefail
root="$(cd -- "$(dirname -- "$0")/../.." && pwd)"
runtime="$(mktemp -d /var/tmp/optical-take-lease.XXXXXXXX)"
trap 'rm -rf -- "$runtime"' EXIT
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind / / \
  --dev /dev --proc /proc --tmpfs /tmp --tmpfs /run --bind "$runtime" "$runtime" \
  /usr/bin/env -i PATH=/usr/bin HOME="$runtime" XDG_RUNTIME_DIR="$runtime" \
  PYTHONPATH="$root/scripts/media" /usr/bin/python3 -B "$root/tests/media/test_optical_take_lease_native.py" "$runtime"
