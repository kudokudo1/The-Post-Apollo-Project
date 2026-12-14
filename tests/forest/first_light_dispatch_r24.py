"""Exact hosted workflow entrypoint; no default/automatic execution.

Run only on a reviewed fresh GitHub-hosted public workflow triggered by
the operator with explicit disposition. No persistent service, local
workstation operation, protected data, rerun or provider fallback.
"""
from dataclasses import replace
import json
import os
from pathlib import Path
import secrets
import sys

if __name__ == "__main__":
    sys.path.insert(0, str(Path(__file__).resolve().parent))

from first_light_authority_r24 import (validate_dispatch, new_disposition,
    require_spirit_observers, reviewed_ref)
from first_light_coordinator_r21 import (prepare_coordinator, _invoke_original_unit,
    HOST_KEYS)
from first_light_hosted_r15 import require
from first_light_diagnostics_r25 import emit, reason


def run(argv):
    require(os.geteuid() == 0 and len(argv) == 8, "R24_DISPATCH_ARGUMENTS")
    workspace, sha, run_id, event_path, actor, triggering, uid, gid = argv
    workspace = Path(workspace)
    require(Path(__file__).resolve() == workspace /
            "tests/forest/first_light_dispatch_r24.py"
            and os.environ.get("GITHUB_SHA") == sha
            and os.environ.get("GITHUB_REF") == reviewed_ref(sha)
            and os.environ.get("GITHUB_RUN_ID") == run_id
            and os.environ.get("GITHUB_EVENT_NAME") == "workflow_dispatch"
            and os.environ.get("GITHUB_RUN_ATTEMPT") == "1",
            "R24_DISPATCH_SOURCE")
    fd = os.open(event_path, os.O_RDONLY | os.O_NOFOLLOW | os.O_CLOEXEC)
    try:
        data = os.read(fd, 131073)
        require(0 < len(data) <= 131072 and not os.read(fd,1), "R24_EVENT_LIMIT")
        event = json.loads(data)
    finally:
        os.close(fd)
    validate_dispatch(event, reviewed_sha=sha,run_id=run_id,
                      actor=actor,triggering_actor=triggering)
    # Must be available before acquiring or launching anything.
    require_spirit_observers()
    metadata = {key:os.environ[key] for key in HOST_KEYS}
    emit("DISPATCH_VALIDATED")
    token = secrets.token_hex(16)
    with prepare_coordinator(token=token, reviewed_sha=sha,checkout=workspace,
            reader_uid=int(uid),reader_gid=int(gid),metadata=metadata) as (inputs,_):
        approval = new_disposition(token,event=event,reviewed_sha=sha,
            run_id=run_id,actor=actor,triggering_actor=triggering)
        try:
            terminal = _invoke_original_unit(replace(inputs,disposition_fd=approval))
            require(terminal.inference_verified and terminal.empty_observed
                    and terminal.exit_status == 0 and terminal.result is not None,
                    "R24_ORIGINAL_RESULT_HOLD")
            # Fixed public result only, not a production settlement or UI grant.
            print(json.dumps({"status":"FIRST_LIGHT_PUBLIC_RESULT",
                "reviewed_sha":sha,"run_id":run_id,"result":terminal.result,
                "original_empty":True,"production_authority":False},
                ensure_ascii=True,sort_keys=True),flush=True)
        finally:
            os.close(approval)


if __name__ == "__main__":
    try:
        run(sys.argv[1:])
    except Exception as exc:
        emit(reason(exc), failure=True)
        print("FIRST_LIGHT_HOLD",flush=True)
        raise SystemExit(2)
