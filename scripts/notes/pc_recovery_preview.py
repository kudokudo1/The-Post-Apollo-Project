"""Read-only recovery comparison of one exact selected PC history generation.

No raw source, asset data, file names, note IDs, bodies, titles or restoration
grant leave the canonical Notes owner. Neither source nor backup is modified.
"""
import base64
import binascii


def _bytes(value,limit,owner):
    if type(value) is not str or not 0<len(value)<=4*((limit+2)//3):
        raise owner.Rejected("RECOVERY_SNAPSHOT_INVALID")
    try: raw=base64.b64decode(value,validate=True)
    except (ValueError,binascii.Error):raise owner.Rejected("RECOVERY_SNAPSHOT_INVALID") from None
    if not 0<len(raw)<=limit or base64.b64encode(raw).decode("ascii")!=value:
        raise owner.Rejected("RECOVERY_SNAPSHOT_INVALID")
    return raw


def _decode(raw,expected,owner,e):
    # Same canonical snapshot format and existing source, media and reserved
    # reference validators as the owner capture; accept actual historical
    # legacy or strict owner marker, not a newly invented source schema.
    snap=owner.migration.decode(raw)
    if (type(snap) is not dict or set(snap)!={"version","sourceHash","source","owner","assets"}
        or type(snap["version"]) is not int or snap["version"]!=1
        or snap["sourceHash"]!=expected or e.encode(snap)!=raw):
        raise owner.Rejected("RECOVERY_SNAPSHOT_INVALID")
    policy=_bytes(snap["owner"],4096,owner)
    if policy not in (owner.JSON_OWNER,owner.STRICT_OWNER):raise owner.Rejected("RECOVERY_SNAPSHOT_INVALID")
    if snap["source"] is None:
        if expected!="ABSENT":raise owner.Rejected("RECOVERY_SNAPSHOT_INVALID")
        model={"notes":[],"folders":[],"nextId":1,"nextFolderId":1}
        version=0
    else:
        source=_bytes(snap["source"],owner.MAX_SOURCE,owner)
        if owner.digest(source)!=expected:raise owner.Rejected("RECOVERY_SNAPSHOT_INVALID")
        data,model=owner.migration.legacy(source)
        version=data["version"]
    assets=snap["assets"]
    storage=owner.attachment_storage
    if type(assets) is not dict or len(assets)>storage.MAX_ASSETS:raise owner.Rejected("RECOVERY_SNAPSHOT_INVALID")
    total=0
    with owner.attachment_errors():
        for name,encoded in assets.items():
            if type(name) is not str or storage.NAME.fullmatch(name) is None:
                raise owner.Rejected("RECOVERY_SNAPSHOT_INVALID")
            contents=_bytes(encoded,storage.MAX_BYTES,owner)
            total+=len(contents)
            if total>storage.MAX_TOTAL or storage.sha(contents)!=name.split(".")[0]:
                raise owner.Rejected("RECOVERY_SNAPSHOT_INVALID")
            owner.attachment_media.validate(name.rsplit(".",1)[1],contents)
        references=storage.references(model)
        if any(ref[6:] not in assets for ref in references):
            raise owner.Rejected("RECOVERY_SNAPSHOT_INVALID")
    return {"model":model,"version":version,"assets":assets,"assetBytes":total,"references":len(references),"policy":policy}


def _counts(current,backup):
    common=set(current)&set(backup)
    changed=sum(current[k]!=backup[k] for k in common)
    return {"current":len(current),"backup":len(backup),"currentOnly":len(set(current)-set(backup)),
            "backupOnly":len(set(backup)-set(current)),"changed":changed,"same":len(common)-changed}


def _records(c,b,kind):
    current={r["id"]:r for r in c["model"][kind]}
    backup={r["id"]:r for r in b["model"][kind]}
    return _counts(current,backup)


def _order(c,b,kind):
    a=[r["id"] for r in c["model"][kind]]
    z=[r["id"] for r in b["model"][kind]]
    common=set(a)&set(z)
    return [k for k in a if k in common]!=[k for k in z if k in common]


def preview(root,expected,selection,owner,*,plan_only=False,verified_consumer=None):
    h=owner.sibling("pc_backup_history")
    out={"version":1,"owner":"notes","status":"HOLD","scope":"JSON_SOURCE_AND_ASSETS_ONLY",
         "generation":None,"sequence":0,"receiptSha256":None,"currentSourceHash":None,
         "comparison":None,"canRestore":False,"canWrite":False,"canDelete":False}
    fields={"generation","receiptSha256","enrollmentReceiptSha256"}
    if plan_only:
        fields.add("auditAnchor")
        out={"version":1,"owner":"notes","status":"HOLD","scope":"JSON_SOURCE_AND_ASSETS_ONLY",
             "plan":None,"planSha256":None,"canRestore":False,"canWrite":False,"canDelete":False}
    try:
        if (type(selection) is not dict or set(selection)!=fields
            or not h._match(selection["generation"],h.GENERATION)
            or not h._match(selection["receiptSha256"],h.DIGEST)
            or not h._match(selection["enrollmentReceiptSha256"],h.DIGEST)):
            return out
        with owner.ownership(root,initialize=False) as lock:
            # Verify the *current* reviewed scope independently from the
            # selected generation, and keep both pinned to the same owner.
            current_bytes=owner.read_general_capture_snapshot_locked(root,expected,lock)
            with h._custody(root,owner) as (e,original,enrollment,fd,current,exact):
                if enrollment!=selection["enrollmentReceiptSha256"]:return out
                rows=h._history(h._registry(root,owner),owner,e,(original,enrollment))
                if plan_only:
                    anchor=selection["auditAnchor"]
                    actual={"count":len(rows),"headReceiptSha256":rows[-1][1] if rows else "ABSENT"}
                    if (type(anchor) is not dict or set(anchor)!={"count","headReceiptSha256"}
                        or type(anchor["count"]) is not int or anchor!=actual or not rows):
                        return out
                selected=next((r for r in rows if r[0]["generation"]==selection["generation"]),None)
                if selected is None or selected[1]!=selection["receiptSha256"]:return out
                plan,receipt=selected
                backup_bytes=h._artifact(fd,plan["generation"],owner,plan)
                c=_decode(current_bytes,expected,owner,e)
                b=_decode(backup_bytes,plan["sourceHash"],owner,e)
                relation={"notes":_records(c,b,"notes"),"folders":_records(c,b,"folders"),
                    "assets":_counts(c["assets"],b["assets"]),
                    "currentAssetBytes":c["assetBytes"],"backupAssetBytes":b["assetBytes"],
                    "currentReferences":c["references"],"backupReferences":b["references"],
                    "currentSchema":c["version"],"backupSchema":b["version"],
                    "sourceExact":expected==plan["sourceHash"],
                    "assetInventoryExact":c["assets"]==b["assets"],
                    "ownerPolicyExact":c["policy"]==b["policy"],
                    "snapshotExact":current_bytes==backup_bytes,
                    "allocationChanged":any(c["model"][k]!=b["model"][k] for k in ("nextId","nextFolderId")),
                    "noteOrderChanged":_order(c,b,"notes"),"folderOrderChanged":_order(c,b,"folders")}
                # Fail closed on any changed current/selected bytes or receipt
                # between comparison and final independent evidence readback.
                if (owner.read_general_capture_snapshot_locked(root,expected,lock)!=current_bytes
                    or h._artifact(fd,plan["generation"],owner,plan)!=backup_bytes
                    or h._history(h._registry(root,owner),owner,e,(original,enrollment))!=rows):
                    return out
                exact()
                if plan_only:
                    # Deterministic inert recipe. Exact identity, bytes and
                    # comparison only; does not choose/create a target or
                    # grant restoration, overwrite or data movement.
                    recipe={"version":1,"mode":"DETACHED_REVIEW_ONLY",
                        "generation":plan["generation"],"sequence":plan["sequence"],"receiptSha256":receipt,
                        "enrollmentReceiptSha256":enrollment,"auditAnchor":actual,
                        "current":{"sourceHash":expected,"snapshotSha256":owner.digest(current_bytes),
                                   "snapshotBytes":len(current_bytes),"assetManifestSha256":owner.digest(e.encode(c["assets"]))},
                        "retained":{"sourceHash":plan["sourceHash"],"snapshotSha256":owner.digest(backup_bytes),
                                    "snapshotBytes":len(backup_bytes),"assetManifestSha256":owner.digest(e.encode(b["assets"]))},
                        "comparison":relation,"preserveCurrent":True,"preserveHistory":True,
                        "targetSelected":False,"requiresNewApproval":True}
                    digest=owner.digest(e.encode(recipe))
                    if verified_consumer is not None:
                        # Internal, fixed owner adapters only. The CLI never
                        # accepts a callback or a materialization operation.
                        def revalidate():
                            if (owner.read_general_capture_snapshot_locked(root,expected,lock)!=current_bytes
                                or h._artifact(fd,plan["generation"],owner,plan)!=backup_bytes
                                or h._history(h._registry(root,owner),owner,e,(original,enrollment))!=rows):
                                raise owner.Rejected("RECOVERY_EVIDENCE_CHANGED")
                            exact()
                        return verified_consumer(recipe,digest,backup_bytes,current["path"],revalidate,e)
                    out.update(status="VERIFIED_PLAN",plan=recipe,planSha256=digest)
                    return out
                out.update(status="VERIFIED_PREVIEW",generation=plan["generation"],sequence=plan["sequence"],
                    receiptSha256=receipt,currentSourceHash=expected,comparison=relation)
                return out
    except (OSError,ValueError,TypeError,KeyError,UnicodeError,RecursionError):
        return out
