#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/shelf-audio-owner.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind / / --dev /dev --proc /proc --tmpfs /tmp --tmpfs /run --bind "$run" "$run" \
 /usr/bin/env -i PATH=/usr/bin HOME="$run" XDG_RUNTIME_DIR="$run" PYTHONPATH="$root/scripts/media" /usr/bin/python3 -B "$root/tests/media/test_shelf_audio_owner_native.py" "$run"
