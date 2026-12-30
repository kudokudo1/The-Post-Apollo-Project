#!/usr/bin/env python3
"""Developer review only: validate a user-exported exact appearance package.

Output is data on stdout, not an installed bundle or source-tree mutation.
"""
import argparse
import sys
from pathlib import Path
import profile_store_candidate as owner
import bundled_loadout_contract as bundle


def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--source",required=True)
    ap.add_argument("--id",required=True)
    ap.add_argument("--name",required=True)
    ap.add_argument("--revision",type=int,required=True)
    ap.add_argument("--reviewed-font",action="append",default=[])
    ap.add_argument("--approve-public-appearance",action="store_true")
    args=ap.parse_args()
    try:
        source=owner.parse(bundle.read_bounded(Path(args.source),bundle.MAX_PACKAGE,owner),bundle.MAX_PACKAGE)
        package=bundle.prepare(source,args.id,args.name,args.revision,args.reviewed_font,args.approve_public_appearance,owner)
        # Canonical bytes: digest for the reviewed catalog manifest is the
        # exact output file sha256 (no trailing newline).
        sys.stdout.buffer.write(owner.encode(package))
    except (ValueError,OSError,owner.Rejected) as exc:
        print("REFUSED:",str(exc),file=sys.stderr);return 2
    return 0


if __name__=="__main__":sys.exit(main())
