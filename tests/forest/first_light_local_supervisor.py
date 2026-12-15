"""Fixed local unit entrypoint. Only retained original coordinator handles."""
from pathlib import Path
import sys

if __name__ == "__main__":
    fixed = Path("/run/forest-first-light/source/tests/forest")
    if Path(__file__) != fixed / "first_light_local_supervisor.py":
        raise SystemExit(2)
    sys.path.insert(0, str(fixed))

from first_light_hosted_r15 import require
from first_light_provider_r14 import LocalProviderPin
from first_light_supervisor_r20 import (
    retain_local_original_handles, prepare_local_original, _decimal)
from first_light_diagnostics_r25 import emit, reason
from h14d_resource_witness import DEVELOPMENT_PROFILE


def main(argv):
    require(len(argv) == 15 or (len(argv) == 16 and argv[15] == DEVELOPMENT_PROFILE),
            "R20_ORIGINAL_ARGUMENTS")
    args, sha, digest, size = argv[:12], *argv[12:15]
    profile_options = {"resource_profile": DEVELOPMENT_PROFILE} if len(argv) == 16 else {}
    pin = LocalProviderPin(digest, _decimal(size))
    emit("SUPERVISOR_HANDLES_BEGIN")
    with retain_local_original_handles(args, reviewed_sha=sha, local_pin=pin, **profile_options) as inp:
        emit("SUPERVISOR_HANDLES_DONE")
        prepare_local_original(inp)


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except Exception as exc:
        emit(reason(exc), failure=True)
        raise SystemExit(2)
