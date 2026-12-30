"""Actual existing preference owner: Device controls exact snapshot CAS."""
from test_phone_remembered_read import FakeSource, PROFILE, OTHER, device
import pathlib,tempfile,sys,unittest
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[2]/"services/phone"))
import PhoneRememberedRead as owner

class DeviceControls(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.path=pathlib.Path(self.temp.name)/"state"/"pref.json"
        self.source=FakeSource()
        self.observed=device()
    def action(self,*args):
        return owner.action(list(args),location=self.path,
            observer=lambda:self.observed,source_factory=lambda:self.source)
    def change(self,ticket,choice):
        return self.action("--change-read",choice,ticket["profileId"],ticket["contextKey"],str(ticket["epoch"]))
    def test_actual_independent_controls_and_revoke(self):
        initial=self.action("--permission-status")
        self.assertEqual(initial["state"],"APPROVAL_REQUIRED")
        self.assertFalse(self.path.exists())
        self.assertEqual(self.change(initial,"m")["state"],"APPROVED")
        m=self.action("--permission-status")
        self.assertTrue(m["messagesAllowed"]);self.assertFalse(m["contactsAllowed"])
        self.assertEqual(self.change(m,"b")["state"],"APPROVED")
        both=self.action("--permission-status")
        self.assertTrue(both["messagesAllowed"]);self.assertTrue(both["contactsAllowed"])
        self.assertEqual(self.change(both,"c")["state"],"APPROVED")
        c=self.action("--permission-status")
        self.assertFalse(c["messagesAllowed"]);self.assertTrue(c["contactsAllowed"])
        self.assertEqual(self.change(c,"revoke")["state"],"REVOKED")
        revoked=self.action("--permission-status")
        self.assertEqual(revoked["state"],"APPROVAL_REQUIRED")
        self.assertFalse(revoked["sendingEnabled"])
    def test_stale_profile_or_preference_refused_without_mutation(self):
        initial=self.action("--permission-status")
        self.observed=device(OTHER)
        self.assertEqual(self.change(initial,"m")["state"],"PERMISSION_CHANGED")
        self.assertFalse(self.path.exists())
        self.observed=device()
        self.assertEqual(self.change(initial,"m")["state"],"APPROVED")
        before=self.path.read_bytes()
        self.assertEqual(self.change(initial,"b")["state"],"PERMISSION_CHANGED")
        self.assertEqual(self.path.read_bytes(),before)
        m=self.action("--permission-status")
        self.assertEqual(self.action("--read","messages.read")["state"],"SNAPSHOT")
        after=self.path.read_bytes()
        self.assertEqual(self.change(m,"revoke")["state"],"PERMISSION_CHANGED")
        self.assertEqual(self.path.read_bytes(),after)
    def test_production_device_panel_wires_only_existing_scope(self):
        root=pathlib.Path(__file__).resolve().parents[2]
        pane=(root/"widgets/messanger/PhonePane.qml").read_text()
        component=(root/"widgets/messanger/PhoneReadPermissions.qml").read_text()
        self.assertIn('PhoneReadPermissions {',pane)
        self.assertIn('phonePane.toggleDeviceReadPermission(capability)',pane)
        self.assertIn('"--change-read", choice, ticket.profileId, ticket.contextKey, String(ticket.epoch)',pane)
        self.assertIn('personalStatusProcess.devicePermissionStatus ? "--permission-status" : "--status"',pane)
        self.assertIn('SEND // NOT CONNECTED YET',component)
        self.assertIn('model: ["MESSAGES", "CONTACTS"]',component)
        self.assertNotIn('messages.send', (root/"services/phone/PhoneRememberedRead.py").read_text())
    def test_no_send_or_unverified_profile(self):
        t=self.action("--permission-status")
        self.assertEqual(self.change(t,"send")["state"],"REFUSED")
        self.assertFalse(self.path.exists())
        self.observed=device(state="PAIRED_OFFLINE")
        self.assertEqual(self.action("--permission-status")["state"],"DEVICE_UNAVAILABLE")
        self.assertFalse(self.path.exists())
if __name__=="__main__":unittest.main()
