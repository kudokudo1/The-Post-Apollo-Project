"""Lifetime-bound rehearsal of a dedicated TASKS service process.

Only a private R3n.2 migrated fixture can enter. No live path, automatic
re-admission, production authorization or hostile same-UID protection.
"""
import hashlib
import json
from pathlib import Path
import secrets
import time
from .owner_authority import Authority
from .custody import guard,read_bytes
from .observation import observe,identity,valid
from .TaskHierarchySqliteR3c2 import check
from .TaskSharedAdmissionR3l3 import SharedAdmission
from .transport import unique

def _hash(raw):return hashlib.sha256(raw).hexdigest()

class OwnedSession:
    def __init__(self,root,review):
        guard(root)
        check(type(review) is dict and set(review)=={"sourceDigest","identity","confirmed"}
              and review["confirmed"] is True and valid(review["identity"]),"EXACT_TEST_REVIEW_REQUIRED")
        self.root=root;self.file=root/"hierarchy-r3c2.db"
        self.closed=False;self.epoch=None
        self.authority=Authority(root/"handoff-test.db","owner-"+secrets.token_hex(24))
        try:
            a=self.authority.snapshot()
            self.source_digest=a["sourceHash"]
            check(a["phase"]=="RECOVERY_REVIEW" and a["pendingStage"] is None
                  and self.source_digest==review["sourceDigest"],"FROZEN_SOURCE_REQUIRED")
            self.activation=read_bytes(root/"R3N2_TEST_ADMISSION")
            prior=json.loads(self.activation,object_pairs_hook=unique)
            check(type(prior) is dict and set(prior)=={"epoch","sourceDigest","identity"}
                  and prior["sourceDigest"]==self.source_digest
                  and valid(prior["identity"]) and prior["identity"]["revision"]==0
                  and type(prior["epoch"]) is int and prior["epoch"]<a["epoch"],"INVALID_HANDOFF_RECORD")
            self.origin=prior["identity"]
            self.check_source()
            current=observe(self.file)
            check(identity(current)==review["identity"] and current["result"]["state"]["revision"]>=self.origin["revision"],
                  "REVIEW_BASELINE_CHANGED")
            self.last=identity(current)
            self.adapter=SharedAdmission(self.file,clock=lambda:time.time_ns()//1000000)
            self.adapter.baseline(self.last["revision"],self.last["digest"])
            self.epoch=self.authority.admit_reviewed_test_sqlite(a["epoch"],self.source_digest)
        except BaseException:
            self.authority.close()
            self.closed=True
            raise
    def check_source(self):
        guard(self.root)
        source=read_bytes(self.root/"legacy-fixture.json")
        check(_hash(source)==self.source_digest and read_bytes(self.root/"legacy-fixture.backup")==source,
              "FROZEN_SOURCE_CHANGED")
        check(read_bytes(self.root/"R3N2_TEST_ADMISSION")==self.activation,"HANDOFF_RECORD_CHANGED")
        online=self.root/"tasks-r3l3-cutover-backup"/"hierarchy-r3c2.db"
        guard(online.parent)
        check(identity(observe(online))==self.origin,"HANDOFF_BACKUP_CHANGED")
    def baseline(self,revision,digest):
        check(not self.closed and self.epoch is not None,"OWNER_CLOSED")
        a=self.authority.snapshot()
        check(a["phase"]=="TEST_SQLITE_ACTIVE" and a["epoch"]==self.epoch
              and a["pendingStage"] is None and a["sourceHash"]==self.source_digest,"OWNER_FENCE_CHANGED")
        self.check_source()
        current=observe(self.file)
        check(identity(current)==self.last and revision==self.last["revision"] and digest==self.last["digest"],
              "STALE_OR_EXTERNAL_DATABASE_CHANGE")
        return current
    def _operation(self,revision,digest,invoke,*,read_only=False,folder=False,notes=False):
        try:
            before=self.baseline(revision,digest)
            result=invoke()
            self.check_source()
            after=observe(self.file)
            if read_only:
                check(after==before,"REVIEW_CHANGED_SOURCE")
            else:
                check(after["result"]["state"]["revision"]==revision+1,"WRITE_NOT_CONFIRMED")
                if folder:
                    check(result["revision"]==revision+1 and result["digest"]==after["result"]["digest"],
                          "WRITE_NOT_CONFIRMED")
                else:
                    check((result["result"] if notes else result)==after["result"],"WRITE_NOT_CONFIRMED")
                self.last=identity(after)
            return result
        except BaseException:
            # Never use the legacy writer after failure or replay a request.
            self.close()
            raise
    def submit(self,surface,method,revision,digest,args):
        return self._operation(revision,digest,
            lambda:self.adapter.submit(surface,method,revision,digest,args),notes=surface=="NOTES")
    def project_edit(self,project_id,revision,digest,command):
        return self._operation(revision,digest,
            lambda:self.adapter.project_edit(project_id,revision,digest,command),folder=True)
    def recovery_preview(self,revision,digest,method):
        return self._operation(revision,digest,
            lambda:self.adapter.recovery_preview(revision,digest,method),read_only=True)
    def close(self):
        if self.closed:return
        self.closed=True
        try:
            if self.epoch is not None:self.authority.revoke_test_sqlite(self.epoch)
        finally:self.authority.close()
    def __enter__(self):return self
    def __exit__(self,*args):self.close()
