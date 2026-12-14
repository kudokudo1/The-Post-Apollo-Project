"""Disposable cooperative JSON-to-schema-3 SQLite handoff.

Reuse the existing durable authority/OS lock. The real fixture data writes
are gated by the same owner. No production path, activation, external-writer
exclusion or automatic restart admission.
"""
import json
import os
from pathlib import Path
from TaskSqliteWriterAuthorityFixture import Authority
from TaskHierarchySourceBackupR3c3 import paths,read_bytes,write_new,digest,plan,migrate
from TaskHierarchyBackupR3n1 import guard,observe,copy_database,MARKER,sync_file
from TaskInterruptedWriteReviewR3m4a import identity
from TaskHierarchySqliteR3c2 import check,m10l
from TaskSharedAdmissionR3l3 import SharedAdmission

class Handoff:
    def __init__(self,root,owner,*,bootstrap=False):
        guard(root)
        self.root=root
        self.source,self.backup,self.db,self.receipt,self.recovered=paths(root)
        self.online=root/"tasks-r3l3-cutover-backup"/"hierarchy-r3c2.db"
        self.activation=root/"R3N2_TEST_ADMISSION"
        self.faulted=False;self.active=False;self.prepared=None;self.last=None
        if bootstrap:
            check(not any(p.exists() or p.is_symlink() for p in
                          (self.backup,self.db,self.receipt,self.recovered,self.online.parent,self.activation)),
                  "EXISTING_HANDOFF_ARTIFACT")
            plan(read_bytes(self.source))
        self.authority=Authority(root/"handoff-test.db",owner,bootstrap=bootstrap)
    def state(self):
        s=self.authority.snapshot()
        return {"phase":("RECOVERY_REVIEW" if self.faulted else
                         "TEST_SQLITE_ACTIVE" if self.active else s["phase"]),
                "epoch":s["epoch"],"jsonReady":not self.faulted and not self.active and s["simulatedJsonStagePermitted"],
                "sqliteReady":not self.faulted and self.active and s["phase"]=="JSON_QUIESCED",
                "productionAuthorized":False}
    def json_save(self,stage,expected_source,candidate):
        check(self.state()["jsonReady"],"JSON_ADMISSION_CLOSED")
        check(type(candidate) is bytes and digest(read_bytes(self.source))==expected_source,"STALE_SOURCE")
        plan(candidate)
        self.authority.admit_stage(stage)
        try:
            pending=self.root/"legacy-fixture.pending"
            write_new(pending,candidate)
            check(digest(read_bytes(self.source))==expected_source,"SOURCE_CHANGED")
            os.replace(pending,self.source)
            sync_file(self.source)
            check(read_bytes(self.source)==candidate,"JSON_READBACK_FAILED")
            self.authority.settle_stage(stage,saved=True)
        except BaseException:
            self.faulted=True
            self.authority.settle_stage(stage,saved=False)
            raise
        return digest(candidate)
    def freeze(self):
        check(self.state()["jsonReady"],"JSON_ADMISSION_CLOSED")
        self.authority.freeze(self.authority.snapshot()["epoch"])
        try:
            first=read_bytes(self.source);second=read_bytes(self.source)
            self.authority.record_quiescence(first,second)
        except BaseException:
            self.faulted=True;raise
        return self.state()
    def source_guard(self):
        s=self.authority.snapshot()
        check(s["phase"]=="JSON_QUIESCED" and s["pendingStage"] is None,"JSON_NOT_QUIESCED")
        raw=read_bytes(self.source)
        check(digest(raw)==s["sourceHash"] and read_bytes(self.backup)==raw,"FROZEN_SOURCE_CHANGED")
        return s
    def prepare(self):
        check(not self.faulted and not self.active and self.prepared is None,"INVALID_PREPARE_STATE")
        s=self.authority.snapshot()
        check(s["phase"]=="JSON_QUIESCED" and s["pendingStage"] is None,"JSON_NOT_QUIESCED")
        try:
            info=migrate(self.root,s["sourceHash"])
            before=observe(self.db)
            self.online.parent.mkdir(mode=0o700)
            write_new(self.online.parent/"R3L3_TEST_ONLY",MARKER)
            i=identity(before)
            copy_database(self.db,self.online,i["revision"],i["digest"],i["historyDigest"])
            self.source_guard()
            check(observe(self.online)==before and observe(self.db)==before
                  and info["databaseDigest"]==i["digest"] and i["revision"]==0,"SHADOW_PARITY_FAILED")
            self.prepared={"epoch":s["epoch"],"sourceDigest":s["sourceHash"],"identity":i}
            return json.loads(json.dumps(self.prepared))
        except BaseException:
            self.faulted=True;raise
    def activate(self,review,confirmed):
        check(not self.faulted and not self.active and self.prepared is not None
              and confirmed is True and review==self.prepared,"EXACT_TEST_REVIEW_REQUIRED")
        try:
            s=self.source_guard()
            current=observe(self.db)
            check(s["epoch"]==review["epoch"] and s["sourceHash"]==review["sourceDigest"]
                  and identity(current)==review["identity"] and observe(self.online)==current,"ACTIVATION_BASELINE_CHANGED")
            # Durable evidence of explicit fixture admission, NOT reusable
            # authority after a restart. The OS owner must still be held.
            write_new(self.activation,m10l._canonical_bytes(review))
            self.last=identity(current);self.active=True
        except BaseException:
            self.faulted=True;raise
        return self.state()
    def submit(self,surface,method,revision,digest_value,args):
        check(self.state()["sqliteReady"],"SQLITE_ADMISSION_CLOSED")
        try:
            self.source_guard()
            check(read_bytes(self.activation)==m10l._canonical_bytes(self.prepared),"ADMISSION_EVIDENCE_CHANGED")
            before=observe(self.db)
            check(identity(before)==self.last and revision==self.last["revision"]
                  and digest_value==self.last["digest"],"STALE_OR_EXTERNAL_DATABASE_CHANGE")
            result=SharedAdmission(self.db).submit(surface,method,revision,digest_value,args)
            observed=observe(self.db)
            check((result["result"] if surface=="NOTES" else result)==observed["result"]
                  and observed["result"]["state"]["revision"]==revision+1,"WRITE_NOT_CONFIRMED")
            self.source_guard()
            self.last=identity(observed)
            return result
        except BaseException:
            # No JSON fallback even if the SQLite commit outcome is unknown.
            self.faulted=True;raise
    def close(self):
        self.active=False
        self.authority.close()
