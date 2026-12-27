"""Public synthetic Log Cabin continuity through original B1/B3/M4/B4f."""
from __future__ import annotations

from dataclasses import replace
import json
from pathlib import Path
import os
import sqlite3
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts" / "forest"))
from session_journal_v0 import ForestSessionJournal, JournalRefusal, bootstrap_synthetic
from turn_bridge_b3 import ForestTurnBridge, BridgeRefusal, bootstrap_attempts_synthetic
from local_terminal_outbox_b4f import (
    ForestLocalTerminalOutboxInspector, bootstrap_local_terminal_outbox_synthetic,
)
from history_public_fixture_m4 import (
    PublicViewRef, HistoryPageRef, history_public_fixture_in_transaction,
)
from context_first_tree_m2 import ContextRefusal
from shared_context_b6r1 import TaskContext, BarkAttachment
import log_cabin_rehearsal as cabin


class LogCabinTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="forest-log-cabin-public-fixture-")
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        # Independent stores are explicitly selected by this *test host*.
        # None is inferred from HOME or a production root.
        for name in ("original", "cabin", "reopened"):
            (self.root / name).mkdir(mode=0o700)
        self.source_path = self.root / "original" / "journal.sqlite"
        self.cabin_path = self.root / "cabin" / "journal.sqlite"
        self.restore_path = self.root / "reopened" / "journal.sqlite"
        self.receipt_path = self.root / "cabin" / "fixture-receipt.json"
        self.source = self.new_file(self.source_path)
        # Preserve the real open WAL as part of SQLite's consistent backup;
        # copying only the main file would not establish the same witness.
        self.assertEqual(self.source.execute("PRAGMA journal_mode=WAL").fetchone()[0],"wal")
        self.source.execute("PRAGMA wal_autocheckpoint=0")
        bootstrap_synthetic(self.source)
        bootstrap_attempts_synthetic(self.source)
        bootstrap_local_terminal_outbox_synthetic(self.source)
        self.journal = ForestSessionJournal(self.source)
        self.calls = []
        self.now = 200
        def synthetic_stream(*,model,**_kwargs):
            self.calls.append(model)
            yield {"event":"STARTED","provider":"ollama","model":model}
            yield {"event":"DELTA","text":"Public reply"}
            yield {"event":"COMPLETE","provider":"ollama","model":model,"text":"Public reply"}
        self.bridge = ForestTurnBridge(
            self.journal,clock_ms=lambda:self.now,streamer=synthetic_stream,
            synthetic_terminal_outbox=True,
        )

        self.committed = self.new_session(100, "Public committed question")
        completed = list(self.exchange(self.committed))
        self.committed_attempt = completed[0]["attempt_id"]
        self.original_page = self.page(self.journal,self.committed,2,limit=16)["messages"]
        self.journal.set_state(cabin.PUBLIC_OWNER,self.committed,expected_revision=2,
                               next_state="PAUSED",now_ms=201)

        self.aborted = self.new_session(210, "Public stopped question")
        self.now = 220
        aborted = self.exchange(self.aborted)
        self.aborted_attempt = next(aborted)["attempt_id"]
        aborted.close()
        self.journal.set_state(cabin.PUBLIC_OWNER,self.aborted,expected_revision=1,
                               next_state="ARCHIVED",now_ms=221)

        self.reserved = self.new_session(230, "Public uncertain question")
        self.now = 240
        self.inflight = self.exchange(self.reserved)
        self.reserved_attempt = next(self.inflight)["attempt_id"]
        # The original reservation remains in-flight during the fixture
        # backup. No fake model stream is started for this second attempt.
        self.addCleanup(self.inflight.close)
        self.scope = cabin.FixtureScope((
            cabin.SessionPin(self.committed,3,"PAUSED"),
            cabin.SessionPin(self.aborted,2,"ARCHIVED"),
            cabin.SessionPin(self.reserved,1,"OPEN"),
        ))

    def new_file(self,path):
        fd = os.open(path,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW,0o600)
        os.close(fd)
        return self.open_file(path)

    def open_file(self,path,readonly=False):
        uri=path.as_uri()+("?mode=ro" if readonly else "?mode=rw")
        db=sqlite3.connect(uri,uri=True,timeout=2)
        db.execute("PRAGMA foreign_keys=ON")
        self.addCleanup(db.close)
        return db

    def new_session(self,now,body):
        sid=self.journal.create_session(cabin.PUBLIC_OWNER,cabin.PUBLIC_TREE,
                                        "Public synthetic fixture",now_ms=now)["session_id"]
        self.journal.append_turn(cabin.PUBLIC_OWNER,sid,expected_revision=0,role="user",
                                 body=body,now_ms=now+1)
        return sid

    def exchange(self,sid):
        return self.bridge.exchange(owner=cabin.PUBLIC_OWNER,session_id=sid,
                                    expected_revision=1,model="qwen3:1.7b")

    def page(self,journal,sid,revision,after=0,limit=1,generation=1):
        ctx=TaskContext(cabin.PUBLIC_OWNER,cabin.PUBLIC_TREE,None,
                        "public-task","public-exec",generation,"INTERACTIVE")
        attach=BarkAttachment(ctx,"bark-fixture","requester-fixture",
                              "release-fixture","seat-fixture","recipient-fixture",
                              "CHERRY",generation)
        view=PublicViewRef(attach,"fixture_request_"+str(generation).zfill(3))
        ref=HistoryPageRef(view,sid,revision,after,limit)
        journal.db.execute("BEGIN")
        try:
            return history_public_fixture_in_transaction(journal,ref,current=ref)
        finally:
            journal.db.rollback()

    def terminal(self,journal,sid,aid):
        return ForestLocalTerminalOutboxInspector(journal).inspect(
            owner=cabin.PUBLIC_OWNER,session_id=sid,attempt_id=aid)

    def snapshot(self):
        dest=self.new_file(self.cabin_path)
        seal=cabin.seal_cabin(self.source,dest,self.scope)
        dest.close()
        # Explicit test-owned receipt containing only synthetic metadata.
        # No production opener or file path in the recovery helper.
        fd=os.open(self.receipt_path,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW,0o600)
        with os.fdopen(fd,"wb") as receipt:
            receipt.write(cabin.encode_seal(seal))
            receipt.flush()
            os.fsync(receipt.fileno())
        # Discard the in-process receipt; the reopen is pinned to the separate
        # fixture bytes and independently retained original scope.
        return cabin.decode_seal(self.receipt_path.read_bytes(),self.scope)

    def recover(self,seal):
        stored=self.open_file(self.cabin_path,readonly=True)
        dest=self.new_file(self.restore_path)
        result=cabin.reopen_cabin(stored,dest,seal)
        self.assertEqual(result,seal.snapshot)
        return ForestSessionJournal(dest), ForestSessionJournal(stored)

    def test_exact_separate_recovery_reopens_original_public_continuity(self):
        # A consistent on-disk Cabin independently reopens into a third file.
        self.assertTrue(self.source_path.with_name("journal.sqlite-wal").is_file())
        self.assertGreater(self.source_path.with_name("journal.sqlite-wal").stat().st_size,0)
        seal=self.snapshot()
        self.assertEqual(seal.snapshot.row_counts,(3,4,3,2))
        restored,stored=self.recover(seal)
        self.assertEqual(restored.session(cabin.PUBLIC_OWNER,self.committed)["state"],"PAUSED")
        with self.assertRaisesRegex(ContextRefusal,"SESSION_NOT_OPEN"):
            self.page(restored,self.committed,3)
        reopened=restored.set_state(cabin.PUBLIC_OWNER,self.committed,expected_revision=3,
                                    next_state="OPEN",now_ms=300)
        self.assertEqual(reopened["session_id"],self.committed)
        self.assertEqual(reopened["revision"],4)
        with self.assertRaisesRegex(ContextRefusal,"STALE_REVISION"):
            self.page(restored,self.committed,3)
        first=self.page(restored,self.committed,4,after=0,limit=1,generation=2)
        second=self.page(restored,self.committed,4,after=1,limit=1,generation=3)
        self.assertEqual(first["messages"]+second["messages"],self.original_page)
        self.assertFalse(first["complete"])
        self.assertTrue(second["complete"])
        self.assertEqual(first["messages"],self.original_page[:1])
        for j in (self.journal,stored):
            self.assertEqual(j.session(cabin.PUBLIC_OWNER,self.committed)["state"],"PAUSED")
            self.assertEqual(j.session(cabin.PUBLIC_OWNER,self.committed)["revision"],3)
        with self.assertRaisesRegex(JournalRefusal,"INVALID_TRANSITION"):
            restored.set_state(cabin.PUBLIC_OWNER,self.aborted,expected_revision=2,
                               next_state="OPEN",now_ms=301)

    def test_reserved_and_terminal_lineage_never_become_retry_authority(self):
        seal=self.snapshot()
        # The original later aborts. The sealed snapshot remains the exact
        # earlier revision/attempt cut, not an update to or rollback of source.
        self.inflight.close()
        self.assertEqual(self.terminal(self.journal,self.reserved,self.reserved_attempt)
                         ["forestWriteState"],"FOREST_ABORTED")
        restored,stored=self.recover(seal)
        for sid,aid,expected,event in (
            (self.committed,self.committed_attempt,"FOREST_COMMITTED","LOCAL_COMMITTED"),
            (self.aborted,self.aborted_attempt,"FOREST_ABORTED","LOCAL_ABORTED"),
            (self.reserved,self.reserved_attempt,"FOREST_RESERVED","LOCAL_EVENT_NOT_OBSERVED"),
        ):
            a=self.terminal(restored,sid,aid)
            b=self.terminal(stored,sid,aid)
            self.assertEqual(a,b)
            self.assertEqual(a["forestWriteState"],expected)
            self.assertEqual(a["localTerminalEvent"],event)
            self.assertEqual(a["c5Settlement"],"UNKNOWN_HOLD")
            self.assertFalse(a["safeToRetryInference"])
            self.assertFalse(a["terminalReceiptAuthenticated"])
            self.assertFalse(a["productionAuthority"])
        counter=[]
        def forbidden_stream(**kwargs):
            counter.append(kwargs)
            raise AssertionError("Must not dispatch replay")
        bridge=ForestTurnBridge(restored,clock_ms=lambda:400,streamer=forbidden_stream,
                                synthetic_terminal_outbox=True)
        with self.assertRaisesRegex(BridgeRefusal,"ATTEMPT_ALREADY_EXISTS"):
            list(bridge.exchange(owner=cabin.PUBLIC_OWNER,session_id=self.reserved,
                                 expected_revision=1,model="qwen3:1.7b"))
        self.assertEqual(counter,[])
        self.assertEqual(len(restored.turns(cabin.PUBLIC_OWNER,self.reserved)),1)
        self.assertEqual(len(self.calls),1)

    def test_foreign_or_stale_scope_refuses_before_body_read_and_copy(self):
        dest=self.new_file(self.cabin_path)
        wrong=cabin.FixtureScope(tuple(replace(p,revision=p.revision+1)
                                       for p in self.scope.sessions))
        seen=[]
        def auth(action,table,column,*_):
            if action==sqlite3.SQLITE_READ and column in ("body","title"):
                seen.append(column)
                return sqlite3.SQLITE_DENY
            return sqlite3.SQLITE_OK
        self.source.set_authorizer(auth)
        try:
            with self.assertRaisesRegex(cabin.CabinRefusal,"FIXTURE_SCOPE_OR_REVISION_CHANGED"):
                cabin.seal_cabin(self.source,dest,wrong)
        finally:
            self.source.set_authorizer(None)
        self.journal.create_session("foreign-fixture-owner",cabin.PUBLIC_TREE,
                                    "Synthetic foreign",now_ms=250)
        self.source.set_authorizer(auth)
        try:
            with self.assertRaisesRegex(cabin.CabinRefusal,"FIXTURE_SCOPE_OR_REVISION_CHANGED"):
                cabin.seal_cabin(self.source,dest,self.scope)
        finally:
            self.source.set_authorizer(None)
        self.assertEqual(seen,[])
        self.assertEqual(dest.execute("PRAGMA user_version").fetchone()[0],0)

    def test_occupied_or_same_file_not_overwritten(self):
        alias=self.open_file(self.source_path)
        with self.assertRaisesRegex(cabin.CabinRefusal,"DISTINCT_FIXTURE_FILES_REQUIRED"):
            cabin.seal_cabin(self.source,alias,self.scope)
        dest=self.new_file(self.cabin_path)
        seal=cabin.seal_cabin(self.source,dest,self.scope)
        with self.assertRaisesRegex(cabin.CabinRefusal,"EMPTY_FIXTURE_TARGET_REQUIRED"):
            cabin.seal_cabin(self.source,dest,self.scope)
        self.assertEqual(cabin._audit(dest,self.scope),seal.snapshot)

    def test_changed_cabin_refuses_non_destructive_reopen(self):
        seal=self.snapshot()
        stored=self.open_file(self.cabin_path)
        stored.execute("UPDATE forest_turns SET body='Changed public fixture' "
                       "WHERE session_id=? AND ordinal=1",(self.committed,))
        stored.commit()
        dest=self.new_file(self.restore_path)
        with self.assertRaisesRegex(cabin.CabinRefusal,"FIXTURE_SEAL_MISMATCH"):
            cabin.reopen_cabin(stored,dest,seal)
        self.assertEqual(dest.execute("PRAGMA user_version").fetchone()[0],0)
        self.assertEqual(self.journal.turns(cabin.PUBLIC_OWNER,self.committed)[0]["body"],
                         "Public committed question")

    def test_unknown_schema_and_attached_file_refused_before_copy(self):
        dest=self.new_file(self.cabin_path)
        attached=self.root/"original"/"other.sqlite"
        other=self.new_file(attached)
        other.close()
        self.source.execute("ATTACH DATABASE ? AS other",(str(attached),))
        try:
            with self.assertRaisesRegex(cabin.CabinRefusal,"ONE_FILE_FIXTURE_REQUIRED"):
                cabin.seal_cabin(self.source,dest,self.scope)
        finally:
            self.source.execute("DETACH DATABASE other")
        self.source.execute("CREATE TABLE unexpected_fixture_table (value TEXT)")
        self.source.commit()
        with self.assertRaisesRegex(cabin.CabinRefusal,"FIXTURE_SCHEMA_MISMATCH"):
            cabin.seal_cabin(self.source,dest,self.scope)
        self.assertEqual(dest.execute("PRAGMA user_version").fetchone()[0],0)

    def test_persisted_receipt_refuses_scope_and_digest_substitution(self):
        seal=self.snapshot()
        original=self.receipt_path.read_bytes()
        self.assertEqual(cabin.decode_seal(original,self.scope),seal)
        wrong=cabin.FixtureScope(tuple(replace(p,revision=p.revision+1)
                                       for p in self.scope.sessions))
        with self.assertRaisesRegex(cabin.CabinRefusal,"FIXTURE_SEAL_SCOPE_CHANGED"):
            cabin.decode_seal(original,wrong)
        with self.assertRaisesRegex(cabin.CabinRefusal,"INVALID_FIXTURE_SEAL"):
            cabin.decode_seal(original+b"\xff",self.scope)
        malformed=json.loads(original)
        malformed["rowCounts"][0]=True
        with self.assertRaisesRegex(cabin.CabinRefusal,"INVALID_FIXTURE_SEAL"):
            cabin.decode_seal(json.dumps(malformed).encode("ascii"),self.scope)
        duplicate=original.replace(b'"owner":',b'"owner":"foreign","owner":',1)
        with self.assertRaisesRegex(cabin.CabinRefusal,"INVALID_FIXTURE_SEAL"):
            cabin.decode_seal(duplicate,self.scope)
        # Valid-looking changed digest is NOT authenticated: reading it alone
        # doesn't prove anything. Actual original-copy verification refuses.
        altered=json.loads(original)
        altered["digest"]="0"*64
        self.receipt_path.write_bytes(json.dumps(altered).encode("ascii"))
        false_seal=cabin.decode_seal(self.receipt_path.read_bytes(),self.scope)
        stored=self.open_file(self.cabin_path,readonly=True)
        target=self.new_file(self.restore_path)
        with self.assertRaisesRegex(cabin.CabinRefusal,"FIXTURE_SEAL_MISMATCH"):
            cabin.reopen_cabin(stored,target,false_seal)
        self.assertEqual(target.execute("PRAGMA user_version").fetchone()[0],0)

    def test_source_revision_changes_during_backup_never_seal(self):
        dest=self.new_file(self.cabin_path)
        original=cabin._copy
        def changed(source,target):
            original(source,target)
            self.journal.append_turn(cabin.PUBLIC_OWNER,self.reserved,expected_revision=1,
                                     role="user",body="Later synthetic trigger",now_ms=300)
        with patch.object(cabin,"_copy",side_effect=changed):
            with self.assertRaisesRegex(cabin.CabinRefusal,"FIXTURE_SCOPE_OR_REVISION_CHANGED"):
                cabin.seal_cabin(self.source,dest,self.scope)
        recovered=self.new_file(self.restore_path)
        with self.assertRaisesRegex(cabin.CabinRefusal,"FIXTURE_SEAL_REQUIRED"):
            cabin.reopen_cabin(dest,recovered,None)
        self.assertEqual(recovered.execute("PRAGMA user_version").fetchone()[0],0)


if __name__=="__main__":
    unittest.main()
