#!/usr/bin/env python3
"""Read-only Creation Station catalog bridge. No storage initialization/write/apply."""
import argparse
import json
import sys
import theme_catalog_candidate as catalog
import profile_store_candidate as profiles


def snapshot(fixture_root=None):
    browse = catalog.run({"operation": "browse"})
    bundled = []
    for summary in browse["entries"]:
        info = catalog.run({"operation": "inspect", "id": summary["id"]})
        catalog.require(info["catalogSha256"] == browse["catalogSha256"] and
                        info["entrySha256"] == summary["entrySha256"],
                        "CATALOG_REVIEW_CHANGED")
        entry = info["entry"]
        bundled.append({
            **summary, "kind": "bundled",
            "swatches": [{"name": name, "hex": color.upper()}
                         for name, color in entry["swatches"].items()],
            "provenance": info["provenance"],
        })
    user = []
    looks = []
    status = "unconfigured"
    receipt = None
    if fixture_root is not None:
        try:
            state = profiles.run(fixture_root, {"operation": "state"})
            for ident, revisions in state["state"]["profiles"]["colors"].items():
                if not revisions or profiles.look_contract.internal_palette_id(ident):
                    continue
                ref = revisions[-1]
                result = profiles.run(fixture_root, {"operation": "open", "ref": ref})
                catalog.require(result["ref"] == ref, "PROFILE_REFERENCE_CHANGED")
                doc = profiles.normalize_color(result["document"])
                user.append({"id": ident, "name": profiles.display_name(state["state"],ref), "kind": "user",
                             "ref": ref, "document": doc, "selectable": doc["version"] == 2})
            for ident,revisions in state["state"]["profiles"].get(profiles.AUTHORING_DOMAIN,{}).items():
                ref=revisions[-1]
                result=profiles.run(fixture_root,{"operation":"open","ref":ref})
                catalog.require(result["ref"]==ref,"PROFILE_REFERENCE_CHANGED")
                doc=profiles.normalize_authoring(result["document"])
                user.append({"id":ident,"name":profiles.display_name(state["state"],ref),"kind":"authoring","ref":ref,
                             "document":doc,"selectable":True,"activeEligible":False})
            for ident,revisions in state["state"]["profiles"].get(profiles.LOOK_DOMAIN,{}).items():
                ref=revisions[-1]
                result=profiles.run(fixture_root,{"operation":"resolve-look","ref":ref})
                catalog.require(result["ref"]==ref,"PROFILE_REFERENCE_CHANGED")
                looks.append({"id":ident,"name":profiles.display_name(state["state"],ref),
                    "kind":"look","ref":ref,"document":result["document"],"colorRef":result["colorRef"],
                    "palette":result["palette"],"selectable":True,"activeEligible":False})
            status = "ready"
            receipt = {"generation":state["state"]["generation"],"stateSha256":state["stateSha256"]}
        except (profiles.Rejected, OSError, KeyError, TypeError):
            user = []
            looks = []
            status = "unavailable"
    return {"ok": True, "catalogSha256": browse["catalogSha256"],
            "bundled": bundled, "user": user, "looks":looks, "userStatus": status,"archiveReceipt":receipt}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    # Explicit fixture only. Runtime deliberately provides no root.
    parser.add_argument("--fixture-root")
    args = parser.parse_args()
    try:
        print(json.dumps(snapshot(args.fixture_root), ensure_ascii=False, allow_nan=False))
    except (profiles.Rejected, OSError, KeyError, TypeError):
        print(json.dumps({"ok": False, "reason": "CATALOG_UNAVAILABLE"}))
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
