"""Exact C5 signed custody-spend reference continuity, no real authority."""
import unittest
import json
import socket

import test_phone_custodian_head_wire as F
from PhoneCustodianProtocol import AUDIENCE,ROLE_RECORD,ROLES,canonical,PhoneC5Hold
from PhoneCustodianContinuity import PROOF,continuity_wire
from PhoneCustodianHeadWire import verify_current_head_query,current_head_receipt,RECEIPT

def transition(q,previous,previous_seq,head,index,**changes):
    return canonical(dict(dict(schema=ROLE_RECORD,audience=AUDIENCE,
        role=ROLES["custody-spend"],decision="SPENT",intentSha256="%064x"%(100+index),
        consumer=q["consumer"],operationId="fixture-operation-%d"%index,
        grantRef="fixture-grant",grantGeneration=1,revocationGeneration=q["revocationGeneration"],
        challenge="%064x"%(200+index),historyEpoch=q["historyEpoch"],
        previousHeadSha256=previous,previousSequence=previous_seq,headSha256=head,
        sequence=previous_seq+1),**changes))

class Continuity(unittest.TestCase):
    def setUp(self):
        self.f=F.Wire();self.f.setUp()
    def proof(self,q,*,changes=None,drop=False,wrong_key=False,terminal="c"*64,segment_count=2,outer_changes=None):
        v=verify_current_head_query(q.enrolled,q.wire,q.signature,now=F.NOW)
        head_wire=current_head_receipt(v,q.wire,head=terminal,sequence=8+segment_count,now=F.NOW)
        edges=[]
        prev=F.HEAD
        for i in range(segment_count):
            head=terminal if i==segment_count-1 else chr(ord("b")+i)*64
            updates=changes if i==1 and changes else {}
            edge=transition(v,prev,8+i,head,i,**updates)
            edges.append((edge,F.sign(self.f.roles["reviewer" if wrong_key else "custody-spend"],ROLES["custody-spend"],edge)))
            prev=head
        if drop:edges.pop()
        wire=continuity_wire(v,q.wire,head_wire,F.sign(self.f.roles["current-history"],RECEIPT,head_wire),edges)
        if outer_changes:wire=canonical(dict(json.loads(wire),**outer_changes))
        return wire,F.sign(self.f.roles["current-history"],PROOF,wire)
    def test_exact_zero_one_two_edge_proofs_hold(self):
        for count in (0,1,2):
            q=self.f.request(require_continuity=True);proof=self.proof(q,segment_count=count,terminal=F.HEAD if count==0 else "f"*64)
            r=q.accept(*proof,now=F.NOW,require_continuity=True)
            self.assertEqual(r["verifiedReferenceSpan"],count)
            self.assertFalse(r["independentCurrentHistoryVerified"]);self.assertFalse(r["productionAuthority"])
    def test_omitted_gap_fork_wrong_scope_duplicate_and_wrong_role(self):
        for changes in ({"previousSequence":7},{"sequence":11},{"previousHeadSha256":"f"*64},
                        {"consumer":"notifications-phone"},{"historyEpoch":"9"*32},{"revocationGeneration":8},
                        {"operationId":"fixture-operation-0"},{"challenge":"%064x"%200},
                        {"headSha256":F.HEAD},{"grantGeneration":True},{"decision":"APPROVED"}):
            q=self.f.request(require_continuity=True)
            with self.assertRaises(PhoneC5Hold):q.accept(*self.proof(q,changes=changes),now=F.NOW,require_continuity=True)
        for kwargs in ({"drop":True},{"wrong_key":True},{"outer_changes":{"enrollmentRef":"2"*32}}):
            q=self.f.request(require_continuity=True)
            with self.assertRaises(PhoneC5Hold):q.accept(*self.proof(q,**kwargs),now=F.NOW,require_continuity=True)
    def test_no_downgrade_or_replay(self):
        q=self.f.request(require_continuity=True)
        with self.assertRaises(PhoneC5Hold):q.accept(*self.f.reply(q),now=F.NOW,require_continuity=True)
        with self.assertRaises(PhoneC5Hold):q.accept(*self.proof(q),now=F.NOW,require_continuity=True)
        q=self.f.request(require_continuity=True)
        with self.assertRaises(PhoneC5Hold):q.accept(*self.f.reply(q),now=F.NOW,require_continuity=False)
        q=self.f.request(require_continuity=True);other=self.f.request(require_continuity=True)
        with self.assertRaises(PhoneC5Hold):other.accept(*self.proof(q),now=F.NOW,require_continuity=True)
    def test_conflicting_local_policy_no_wire_send(self):
        q=self.f.request(require_continuity=True)
        a,b=socket.socketpair(socket.AF_UNIX,socket.SOCK_SEQPACKET)
        with a,b:
            a.settimeout(1);b.setblocking(False)
            with self.assertRaises(PhoneC5Hold):q.exchange(a,clock=lambda:F.NOW,require_continuity=False)
            with self.assertRaises(BlockingIOError):b.recv(1)
    def test_overlong_chain_refused(self):
        q=self.f.request(require_continuity=True)
        with self.assertRaises(PhoneC5Hold):self.proof(q,segment_count=3)
if __name__=="__main__":unittest.main()
