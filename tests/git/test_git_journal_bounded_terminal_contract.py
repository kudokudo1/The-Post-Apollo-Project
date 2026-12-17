#!/usr/bin/env python3
"""Independent bounded witness must fail closed; synthetic files only."""
import json
import os
from pathlib import Path
import sys
import tempfile

assert os.environ.get("POST_APOLLO_GIT_RETIREMENT_SMOKE") == "CI_DISPOSABLE_ONLY"
sys.path.insert(0, str(Path(__file__).resolve().parent / "fixtures"))
from gitw_bounded_terminal import observe_checkpoint, terminal_from_unchanged_checkpoint

with tempfile.TemporaryDirectory(prefix="gitw-witness-", dir="/tmp") as path:
    root = Path(path)
    base, delta = root / "checkpoint", root / "sidecar"
    session = "ab" * 20
    repo = str(root / "generated-local")
    before, after = "ac" * 20, "bd" * 20
    intent = {"session":session, "before":{"repository":repo,"requestId":1}, "head":before}
    row = {"id":"terminal", "kind":"CONTROL/PULL","status":"COMPLETE","repository":repo,
           "before":{"head":before},"after":{"repository":repo,"head":after},
           "metadata":{"custodySession":session,"custodyRequestId":1,"durableSession":True}}
    canonical = json.dumps({"schemaVersion":1,"checkpointGeneration":7,"entries":[{"id":"different"}]},
                           separators=(",", ":")).encode()

    def write_overlay(entries, generation=7):
        delta.write_text(json.dumps({"deltaVersion":1, "baseGeneration":generation, "records":entries}))

    base.write_bytes(canonical)
    write_overlay([row])
    witness = observe_checkpoint(base, session)
    assert witness and witness.generation == 7
    def match(current=witness, phase="AFTER", succeeded=True):
        return terminal_from_unchanged_checkpoint(base, delta, current, intent, "terminal", phase, succeeded, after)
    assert match()
    assert not match(phase="CANCEL", succeeded=False), "terminal status must agree with exact phase"
    write_overlay([dict(row, metadata=dict(row["metadata"], custodySession="wrong"))])
    assert not match(), "forged owner/session denied"
    write_overlay([dict(row, after=dict(row["after"], head=before))])
    assert not match(), "forged post-Git evidence denied"
    write_overlay([row, dict(row, id="competing-id")])
    assert not match(), "duplicate request correlation denied"
    write_overlay([row, dict(row)])
    assert not match(), "ambiguous exact id denied"
    write_overlay([row], generation=6)
    assert not match(), "stale sidecar denied"
    delta.write_text("{broken}")
    assert not match(), "malformed sidecar denied"
    write_overlay([row])
    write_overlay([row] + [{"id":str(i)} for i in range(47)])
    assert not match(), "rollover boundary must use full verification"
    write_overlay([row])
    replacement = base.with_name("replacement")
    replacement.write_bytes(canonical)
    replacement.replace(base)
    assert not match(), "same bytes but changed object requires full verification"
    witness2 = observe_checkpoint(base, session)
    assert witness2 and match(witness2)
    base.write_bytes(canonical.replace(b"different", b"d1fferent"))
    assert not match(witness2), "same inode and size but changed content not equivalent"
    base.write_bytes(b" " + canonical)
    assert observe_checkpoint(base, session) is None, "legacy envelope does not qualify"
    base.write_bytes(canonical.replace(b'{"id":"different"}', b'{"id":"different"},'))
    assert observe_checkpoint(base, session) is None, "trailing comma is not canonical"
    base.write_bytes(canonical.replace(b'{"id":"different"}', b'{"id":"terminal"}'))
    assert not match(observe_checkpoint(base, session)), "preexisting terminal ID requires full recovery verifier"
    base.write_bytes(canonical.replace(b'{"id":"different"}', json.dumps(row).encode()))
    assert observe_checkpoint(base, session) is None, "old record claims current custody session"
    base.write_bytes(canonical)
    assert not match(observe_checkpoint(base, "42" * 20)), "another witness session denied"
print("GitW bounded terminal verification negative cases: PASS")
