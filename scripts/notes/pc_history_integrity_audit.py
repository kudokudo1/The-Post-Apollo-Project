"""Explicit read-only bounded PC history audit; existing canonical Notes owner.
Each batch revalidates the complete owner metadata chain and pinned custody;
at most two actual artifacts are inspected. No automatic continuation.
"""
BATCH_SIZE=2


def audit(root,selection,owner):
    h=owner.sibling("pc_backup_history")
    preview=owner.sibling("pc_recovery_preview")
    out={"version":1,"owner":"notes","status":"HOLD","anchor":None,"firstSequence":0,
         "nextSequence":None,"results":[],"canRestore":False,"canWrite":False,"canDelete":False}
    try:
        if (type(selection) is not dict or set(selection)!={"enrollmentReceiptSha256","anchor","nextSequence"}
            or not h._match(selection["enrollmentReceiptSha256"],h.DIGEST)
            or type(selection["nextSequence"]) is not int or not 1<=selection["nextSequence"]<=999999999999):
            return out
        claimed=selection["anchor"];first=selection["nextSequence"]
        if claimed is None:
            if first!=1:return out
        elif (type(claimed) is not dict or set(claimed)!={"count","headReceiptSha256"}
            or type(claimed["count"]) is not int or not 1<=claimed["count"]<=999999999999
            or not h._match(claimed["headReceiptSha256"],h.DIGEST) or first>claimed["count"]):
            return out
        with owner.ownership(root,initialize=False):
            with h._custody(root,owner) as (e,original,enrollment,fd,current,exact):
                if enrollment!=selection["enrollmentReceiptSha256"]:return out
                rows=h._history(h._registry(root,owner),owner,e,(original,enrollment))
                anchor={"count":len(rows),"headReceiptSha256":rows[-1][1] if rows else "ABSENT"}
                if claimed is not None and claimed!=anchor:return out
                if not rows:
                    exact()
                    out.update(status="EMPTY",anchor=anchor)
                    return out
                if first>len(rows):return out
                chosen=rows[first-1:first-1+BATCH_SIZE]
                results=[]
                for plan,receipt in chosen:
                    result={"sequence":plan["sequence"],"receiptSha256":receipt,
                            "snapshotBytes":plan["snapshotBytes"],"status":"FAILED"}
                    try:
                        # Use the same pinned, strict artifact reader and
                        # exact source/asset decoder as selected recovery.
                        raw=h._artifact(fd,plan["generation"],owner,plan)
                        preview._decode(raw,plan["sourceHash"],owner,e)
                        if h._artifact(fd,plan["generation"],owner,plan)==raw:
                            result["status"]="VERIFIED"
                    except (OSError,ValueError,TypeError,KeyError,UnicodeError,RecursionError):
                        # Failed verification, not necessarily proven damage;
                        # retain no content or path and continue this batch.
                        pass
                    results.append(result)
                # A changed original custody or metadata chain invalidates
                # the entire batch. Never aggregate incompatible anchors.
                exact()
                if h._history(h._registry(root,owner),owner,e,(original,enrollment))!=rows:return out
                following=first+len(results)
                out.update(status="BATCH",anchor=anchor,firstSequence=first,
                    nextSequence=following if following<=len(rows) else None,results=results)
                return out
    except (OSError,ValueError,TypeError,KeyError,UnicodeError,RecursionError):
        return out
