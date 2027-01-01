"""No phone, credentials or real notification server; exact provider registry."""
from blueferry.notification_reply_binding import NotificationReplyBindings, MAX_LIVE
import unittest

PROFILE="11111111-1111-4111-8111-111111111111"
CHALLENGE="1"*64


class TestBindings(unittest.TestCase):
    def setUp(self):
        self.clock=0
        self.server=":1.4"
        self.map=object()
        self.profile=PROFILE
        self.owner=NotificationReplyBindings(server=lambda:self.server,
            route=lambda:(self.profile,self.map), clock=lambda:self.clock)

    def record(self,nid=42):
        b=self.owner.candidate("synthetic-handle",60000)
        self.assertTrue(self.owner.register(nid,b))
        return b

    def get(self,b,nid=42,challenge=CHALLENGE,sender=":1.4"):
        return self.owner.resolve(sender=sender,nid=nid,token=b.token,challenge=challenge)

    def test_exact_and_no_same_uid_substitute(self):
        b=self.record()
        self.assertEqual(self.get(b,sender=":1.5"),{})
        self.assertEqual(self.get(b,nid=43),{})
        actual=self.get(b)
        self.assertEqual(actual["incomingHandle"],"synthetic-handle")
        self.assertEqual(set(actual), {"schema","notificationId","token","challenge","profile","incomingHandle"})
        self.assertEqual(actual["profile"],PROFILE)
        self.assertEqual(self.get(b),{})
        self.assertTrue(self.get(b,challenge="2"*64))

    def test_no_cross_popup_reuse_and_close(self):
        b=self.record()
        self.assertTrue(self.get(b))
        new=self.record(43)
        self.assertEqual(self.get(new,43),{})
        self.owner.retire(42)
        self.assertEqual(self.get(b,challenge="2"*64),{})
        self.owner.clear()
        self.assertEqual(self.get(new,43,challenge="3"*64),{})

    def test_new_token_on_same_id_replacement(self):
        b=self.record();next_b=self.owner.replacement(42,60000)
        self.assertNotEqual(b.token,next_b.token)
        self.assertEqual(self.get(b),{})
        self.assertTrue(self.owner.register(42,next_b))
        self.assertEqual(self.get(b),{})
        self.assertTrue(self.get(next_b))

    def test_new_map_generation_and_server_replaced(self):
        b=self.record()
        self.map=object()
        self.assertEqual(self.get(b),{})
        self.assertIsNone(self.owner.replacement(42,60000))
        b=self.record();self.server=":1.55"
        self.assertEqual(self.get(b),{})
        self.assertEqual(self.get(b,sender=":1.55"),{})
        self.assertFalse(self.owner.register(42,b))
        self.assertIsNone(self.owner.candidate("",60000))

    def test_expiry_bounded_and_refuse_malformed(self):
        b=self.record()
        self.assertEqual(self.get(b,challenge="bad"),{})
        self.clock=60
        self.assertEqual(self.get(b),{})
        self.assertIsNone(self.owner.replacement(42,60000))
        for n in range(MAX_LIVE):
            self.record(n+1)
        extra=self.owner.candidate("synthetic-handle",60000)
        self.assertFalse(self.owner.register(1000,extra))
        self.assertEqual(self.get(extra,1000),{})

if __name__=="__main__":unittest.main(verbosity=2)
