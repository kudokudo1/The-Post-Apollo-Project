import pathlib, sys, unittest
from dataclasses import replace
from unittest.mock import Mock
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / "services/phone"))
from BlueFerryHostReplyPort import OriginalReply, reply_for_trusted_host, BlueFerryReplySource, resolve_notification_original

PROFILE = "123e4567-e89b-42d3-a456-426614174000"
OWNER = ":1.99"
RECIPIENT = "fixture@example.invalid"
KEY = "address:email:" + RECIPIENT
ORIGINAL = OriginalReply("fixture-original-001", PROFILE, "fictional-line-001", PROFILE+":"+KEY, RECIPIENT, "fictional reply")

class Tests(unittest.TestCase):
    def setUp(self):
        self.source = Mock()
        self.source.owner.return_value = OWNER
        self.source.status.return_value = dict(api_version=2, daemon=True, map=True, pbap=False, phone_profile_id=PROFILE)
        self.source.threads.return_value = [dict(key=KEY, name="Fixture", is_group=False, reply_ready=True,
            unread=False, messages_truncated=False, messages=[], recipients=[RECIPIENT])]
        self.source.send_direct.return_value = "/org/bluez/obex/transfer1"
        self.guard = Mock(return_value=True)
        self.held = set()
        def reserve(op, original, owner):
            if original.operation_id in self.held:
                return False
            self.held.add(original.operation_id)
            return True
        self.reserve = Mock(side_effect=reserve)
        self.finish = Mock(return_value=True)
    def go(self, original=ORIGINAL):
        return reply_for_trusted_host(original, source=self.source, guard=self.guard, reserve=self.reserve, finish=self.finish)
    def test_accept_exact_once(self):
        self.assertEqual(self.go()["state"], "PROVIDER_ACCEPTED")
        self.source.send_direct.assert_called_once_with(OWNER, RECIPIENT, ORIGINAL.body)
        self.assertEqual(self.go()["state"], "HOLD")
        self.source.send_direct.assert_called_once()
    def test_read_grant_not_send(self):
        self.guard.return_value=False
        self.assertEqual(self.go()["state"], "AUTHORIZATION_REQUIRED")
        self.source.threads.assert_not_called()
        self.source.send_direct.assert_not_called()
    def test_wrong_recipient_group_or_changed_profile(self):
        self.assertEqual(self.go(replace(ORIGINAL, recipient="other@example.invalid"))["state"], "THREAD_REFUSED")
        self.source.threads.return_value[0]["is_group"]=True
        self.assertEqual(self.go()["state"], "THREAD_REFUSED")
        self.source.send_direct.assert_not_called()
    def test_recipient_changed_after_reservation_holds_without_provider_send(self):
        rows=self.source.threads.return_value
        changed=[dict(rows[0],recipients=["other@example.invalid"])]
        self.source.threads.side_effect=[rows,changed]
        self.assertEqual(self.go()["state"],"UNKNOWN")
        self.source.send_direct.assert_not_called()
        self.assertEqual(self.finish.call_args.args[-1],"UNKNOWN")
    def test_revocation_after_reservation_holds_without_provider_send(self):
        self.guard.side_effect=[True,True,True,False]
        self.assertEqual(self.go()["state"],"UNKNOWN")
        self.source.send_direct.assert_not_called()
        self.assertEqual(self.finish.call_args.args[-1],"UNKNOWN")
    def test_timeout_held_and_no_second_send(self):
        self.source.send_direct.side_effect=TimeoutError
        self.assertEqual(self.go()["state"], "UNKNOWN")
        self.assertEqual(self.go()["state"], "HOLD")
        self.source.send_direct.assert_called_once()
        self.assertEqual(self.finish.call_args.args[-1], "UNKNOWN")
    def test_lost_commit_ack(self):
        self.finish.return_value=False
        self.assertEqual(self.go()["state"], "UNKNOWN")
        self.assertEqual(self.go()["state"], "HOLD")
        self.source.send_direct.assert_called_once()
    def test_bad_receipt(self):
        self.source.send_direct.return_value="not a transfer receipt"
        self.assertEqual(self.go()["state"], "UNKNOWN")
    def test_exact_notification_resolution_never_dispatches(self):
        first=dict(handle="opaque-handle-001",body="fictional",timestamp="2026-01-01T12:00:00+00:00",
                   outgoing=False,read=True)
        self.source.threads.return_value[0]["messages"]=[first]
        second=dict(self.source.threads.return_value[0],key="address:email:other@example.invalid",
                    recipients=["other@example.invalid"],messages=[dict(first,handle="opaque-handle-002")])
        rows=self.source.threads.return_value+[second]
        def resolve(handle="opaque-handle-001", profile=PROFILE):
            return resolve_notification_original(rows=rows, profile=profile, incoming_handle=handle,
                operation_id=ORIGINAL.operation_id,body=ORIGINAL.body)
        candidate=resolve()
        self.assertEqual(candidate.incoming_handle,first["handle"])
        self.assertEqual(candidate.original.recipient,RECIPIENT)
        self.assertEqual(candidate.original.conversation,ORIGINAL.conversation)
        self.assertEqual(candidate.original.line,"iphone-default-messaging-v1")
        self.assertIsNone(resolve("Fixture"))
        self.assertIsNone(resolve(profile="wrong-profile"))
        # Same display name in both threads does not determine destination.
        self.assertEqual(resolve("opaque-handle-002").original.recipient,"other@example.invalid")
        # Duplicate, outgoing, and group or non-ready routes never resolve.
        second["messages"]=[dict(first)]
        self.assertIsNone(resolve())
        second["messages"]=[]
        first["outgoing"]=True
        self.assertIsNone(resolve())
        first["outgoing"]=False
        rows[0]["is_group"]=True
        self.assertIsNone(resolve())
        rows[0]["is_group"]=False
        rows[0]["reply_ready"]=False
        self.assertIsNone(resolve())
        rows[0]["reply_ready"]=True
        rows[0]["recipients"]=[RECIPIENT,"other@example.invalid"]
        self.assertIsNone(resolve())
        self.source.send_direct.assert_not_called()
        self.guard.assert_not_called()
        self.reserve.assert_not_called()
    def test_provider_adapter_exact_existing_signature(self):
        # No real D-Bus. Exercise production transport method using fake iface.
        source=object.__new__(BlueFerryReplySource)
        iface=Mock()
        iface.Send.return_value="/org/bluez/obex/transfer1"
        source._iface=Mock(return_value=iface)
        self.assertEqual(source.send_direct(OWNER, RECIPIENT, ORIGINAL.body), iface.Send.return_value)
        source._iface.assert_called_once_with(OWNER)
        iface.Send.assert_called_once_with(RECIPIENT, ORIGINAL.body, timeout=60)
if __name__ == "__main__": unittest.main()
