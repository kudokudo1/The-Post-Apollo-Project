#!/usr/bin/env python3
"""Explicit developer-only export of an admitted Loadout revision for review.

Reads the existing owner and emits data only. Never writes the user store,
repository, bundled defaults, or active appearance.
"""
import argparse
import json
import sys
from pathlib import Path
import profile_store_candidate as owner


def export(path, ref):
    owner.require(owner.valid_ref(ref, owner.LOADOUT_DOMAIN) and ref["revision"] > 0,
                  "INVALID_USER_LOADOUT_REFERENCE")
    admitted = owner.run(path, {"operation": "open", "ref": ref})
    doc = admitted["document"]
    owner.require(owner.reference(owner.LOADOUT_DOMAIN, doc) == ref, "PROFILE_REFERENCE_CHANGED")
    return {"kind": "hologram-factory-review-candidate", "version": 1,
            "sourceRef": ref, "sourceDocument": doc, "reviewRequired": True,
            "coverage": doc["scope"], "activeEligible": False}


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--store", required=True, help="Explicit existing Hologram archive owner")
    ap.add_argument("--ref", required=True, help="Exact reference JSON from the saved receipt")
    args = ap.parse_args()
    try:
        ref = json.loads(args.ref)
        print(json.dumps(export(args.store, ref), ensure_ascii=False, sort_keys=True, separators=(",", ":")))
    except (ValueError, OSError, owner.Rejected) as exc:
        print(json.dumps({"ok": False, "reason": str(exc)}))
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
