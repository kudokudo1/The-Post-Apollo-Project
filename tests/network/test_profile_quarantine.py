import pathlib
import tempfile
import unittest
from test_wifi_profiles import p, Backend, PATH, UUID
from gi.repository import GLib

class QuarantineBackend(Backend):
    bus_id="0123456789abcdef0123456789abcdef"
    def __init__(self,root):
        super().__init__()
        self.trash_store=p.quarantine.Store(root)
    def interface_names(self):return {"fixture"}
    def update_enterprise(self,path,version,settings):
        self.update(path,version,settings)

class Tests(unittest.TestCase):
    def setUp(self):
        self.root=tempfile.TemporaryDirectory()
        self.addCleanup(self.root.cleanup)
        self.b=QuarantineBackend(self.root.name)
    def list(self):
        return p.execute({"action":"list","type":"wifi"},self.b)
    def trash(self):
        return p.execute(self.b.request("trash",confirmed=True),self.b)
    def restore(self):
        return p.execute(self.b.request("restore",confirmed=True),self.b)
    def test_real_libnm_roundtrip_cold_and_secret_absence(self):
        b=self.b;prior=p.digest(b.data);r=self.trash()
        self.assertTrue(r["ok"]);self.assertEqual(r["profile"]["trashState"],"TRASHED");self.assertFalse(r["profile"]["autoconnect"])
        self.assertEqual(self.list()["profiles"],[]);self.assertEqual(len(self.list()["trashedProfiles"]),1)
        projected=p.execute({"action":"list-trash"},b);self.assertEqual(set(projected["trashedProfiles"][0]),{"id","path","owner","version","name","type","trashState","trashCanRestore","trashCanBurn"});self.assertNotIn("profiles",projected)
        text=b.trash_store.path.read_text()
        self.assertNotIn("Synthetic lab",text);self.assertNotIn("psk",text);self.assertNotIn("password",text)
        self.assertEqual(len(b.trash_store.load()),1)
        self.assertRegex(p.value(b.data["connection"],"interface-name"),r"^pa-trash-[0-9a-f]{6}$")
        # Cold helper/store owner, same native profile identity and version.
        b.trash_store=p.quarantine.Store(self.root.name)
        with self.assertRaises(p.Refused):p.execute(b.request("activate",device="/org/freedesktop/NetworkManager/Devices/7"),b)
        with self.assertRaises(p.Refused):p.execute(b.request("delete",confirmed=True),b)
        self.assertFalse(p.execute({"action":"check-wifi","ssid":"Synthetic lab"},b)["ok"])
        self.assertTrue(p.execute({"action":"check-wifi","ssid":"Unrelated"},b)["ok"])
        self.assertTrue(self.restore()["profile"]["autoconnect"])
        self.assertEqual(p.digest(b.data),prior)
        self.assertEqual(b.trash_store.load(),{})
        self.assertEqual(len(self.list()["profiles"]),1)
    def test_connect_plan_and_exact_restore_for_connect(self):
        b=self.b;self.trash()
        plan={"action":"plan-wifi-connect","ssid":"Synthetic lab","deviceName":"fixture","security":"personal","profileIds":[]}
        candidate=p.execute(plan,b)
        self.assertEqual(candidate["route"],"restore")
        self.assertEqual(candidate["profile"]["id"],UUID)
        self.assertEqual(len(b.calls),1) # plan is read-only
        self.assertFalse(p.execute(dict(plan,security="open"),b)["ok"])
        self.assertEqual(p.execute(dict(plan,ssid="unrelated"),b)["route"],"native")
        original_update=b.update_enterprise;blocked=[]
        b.update_enterprise=lambda *args:(blocked.append(True),original_update(*args))[1]
        restored=p.execute({"action":"restore-for-connect","confirmed":True,**{k:candidate["profile"][k] for k in ("id","owner","path","version")}},b)
        self.assertTrue(restored["ok"]);self.assertTrue(restored["profile"]["autoconnect"]);self.assertEqual(blocked,[True]);self.assertFalse(b.active)
        self.assertEqual(b.trash_store.load(),{})
        self.assertEqual(p.execute(plan,b)["route"],"native")

    def test_sae_transition_restores_only_compatible_existing_psk(self):
        b=self.b
        b.data["802-11-wireless"]["band"]=GLib.Variant("s","bg")
        b.data["802-11-wireless"]["bssid"]=GLib.Variant("ay",bytes([2,1,2,3,4,5]))
        self.trash()
        plan={"action":"plan-wifi-connect","ssid":"Synthetic lab","deviceName":"fixture","security":"sae","profileIds":[]}
        self.assertFalse(p.execute(plan,b)["ok"]) # SAE alone never downgrades
        observed=[]
        def aps(device,raw):
            self.assertEqual(device,"/org/freedesktop/NetworkManager/Devices/7")
            self.assertEqual(raw,b"Synthetic lab")
            return observed
        b.transition_access_points=aps
        observed.append({"bssid":"02:01:02:03:04:06","frequency":2412})
        self.assertFalse(p.execute(plan,b)["ok"])
        observed.append({"bssid":"02:01:02:03:04:05","frequency":5180})
        self.assertFalse(p.execute(plan,b)["ok"])
        observed.append({"bssid":"02:01:02:03:04:05","frequency":2412})
        chosen=p.execute(plan,b)
        self.assertEqual(chosen["route"],"restore");self.assertEqual(chosen["profile"]["id"],UUID)
        self.assertEqual(len(b.calls),1);self.assertFalse(b.active)
        receipt=p.execute({"action":"restore-for-connect","confirmed":True,**{k:chosen["profile"][k] for k in ("id","owner","path","version")}},b)
        self.assertTrue(receipt["ok"]);self.assertEqual(p.value(b.data["802-11-wireless-security"],"key-mgmt"),"wpa-psk")
        self.assertFalse(b.active)

    def test_connect_plan_prefers_live_and_requires_duplicate_choice(self):
        b=self.b;self.trash()
        path2="/org/freedesktop/NetworkManager/Settings/24";uid2="01000000-0000-4000-8000-000000000002"
        other=p.nonsecret(b.data);p.set_marker(other,None);other["connection"].pop("interface-name",None);other["connection"]["autoconnect"]=GLib.Variant("b",True);other["connection"]["uuid"]=GLib.Variant("s",uid2)
        b.paths=lambda:[PATH,path2];original_read=b.read;original_update=b.update
        records={path2:[other,100]}
        b.read=lambda path,active:(p.groups(p.encode(records[path][0])),records[path][1]) if path in records else original_read(path,active)
        def update(path,version,settings):
            if path not in records:return original_update(path,version,settings)
            assert version==records[path][1];records[path]=[p.groups(settings),version+1];b.calls.append(("update",path,version))
        b.update=update
        plan={"action":"plan-wifi-connect","ssid":"Synthetic lab","deviceName":"fixture","security":"personal","profileIds":[]}
        choice=p.execute(plan,b)
        self.assertEqual(choice["route"],"activate");self.assertEqual(choice["profile"]["id"],uid2)
        other_row=choice["profile"]
        p.execute({"action":"trash","confirmed":True,**{k:other_row[k] for k in ("id","owner","path","version")}},b)
        choice=p.execute(plan,b)
        self.assertEqual(choice["route"],"choose")
        self.assertEqual({r["id"] for r in choice["candidates"]},{UUID,uid2})
        self.assertTrue(all(r["trash"] for r in choice["candidates"]))
        self.assertEqual(len(b.calls),2);self.assertFalse(b.active)

    def test_inactive_and_stale(self):
        b=self.b;b.active=True
        with self.assertRaises(p.Refused):self.trash()
        self.assertEqual(b.calls,[]);b.active=False;self.trash()
        b.version+=1
        self.assertIn("VERSION CHANGED",self.list()["trashedProfiles"][0]["trashState"])
        with self.assertRaises(p.Refused):self.restore()
        self.assertFalse(p.value(b.data["connection"],"autoconnect",True))
    def test_cold_daemon_generation_requalifies_exact_marker_only(self):
        self.trash();b=self.b;b.owner=":1.55";b.bus_id="1234567890abcdef1234567890abcdef";b.version=1
        self.assertIn("OWNER RESTARTED",self.list()["trashedProfiles"][0]["trashState"])
        self.assertTrue(self.restore()["ok"])
    def test_burn_and_externally_removed_receipt(self):
        self.trash();b=self.b
        self.assertTrue(p.execute(b.request("burn-trashed",confirmed=True),b)["ok"])
        self.assertTrue(b.removed);self.assertEqual(b.trash_store.load(),{})
        b.removed=False;b.data=p.nonsecret(b.data);p.set_marker(b.data,None);b.data["connection"].pop("interface-name",None);b.data["connection"]["autoconnect"]=GLib.Variant("b",True);self.trash()
        b.removed=True
        self.assertEqual(self.list()["trashMissingCount"],1)
        with self.assertRaises(p.Refused):self.restore()
    def test_failure_compensation_before_commit(self):
        b=self.b
        def bad(*args):raise ValueError("synthetic failure")
        b.update_enterprise=bad
        with self.assertRaises(ValueError):self.trash()
        self.assertEqual(b.trash_store.load(),{});self.assertTrue(p.value(b.data["connection"],"autoconnect"))
    def test_changed_marker_or_nonsecret_state(self):
        self.trash();b=self.b;b.data["connection"]["id"]=GLib.Variant("s","externally changed")
        self.assertIn("PROFILE CHANGED",self.list()["trashedProfiles"][0]["trashState"])
        with self.assertRaises(p.Refused):self.restore()
        with self.assertRaises(p.Refused):p.execute(b.request("burn-trashed",confirmed=True),b)
    def test_interrupted_exact_pending_and_restore_failure(self):
        b=self.b;self.trash();rows=b.trash_store.load();rows[UUID]["phase"]="pending";b.trash_store.save(rows)
        row=self.list()["trashedProfiles"][0];self.assertTrue(row["trashCanRestore"]);self.assertIn("PENDING",row["trashState"])
        self.assertTrue(self.restore()["ok"]);self.trash()
        original_update=b.update
        def bad(*args):raise ValueError("synthetic restore failure")
        b.update=bad
        with self.assertRaises(ValueError):self.restore()
        self.assertEqual(b.trash_store.load()[UUID]["phase"],"trashed")
        b.update=original_update;self.assertTrue(self.restore()["ok"])
    def test_exact_pending_before_nm_write_reconciles_without_mutation(self):
        b=self.b;original=b.data;original_version=b.version;self.trash();rows=b.trash_store.load()
        rows[UUID]["phase"]="pending";rows[UUID]["version"]=str(original_version);b.trash_store.save(rows)
        b.data=original;b.version=original_version
        before=len(b.calls);row=self.list()["trashedProfiles"][0];self.assertTrue(row["trashCanRestore"]);self.assertFalse(row["trashCanBurn"])
        self.assertTrue(self.restore()["reconciled"]);self.assertEqual(len(b.calls),before)
    def test_false_original_autoconnect_and_coexisting_user_data(self):
        b=self.b;b.data["connection"]["autoconnect"]=GLib.Variant("b",False);b.data["connection"]["interface-name"]=GLib.Variant("s","fixture");b.data["user"]={"data":GLib.Variant("a{ss}",{"fixture.tag":"keep"})}
        before=p.digest(b.data);self.trash();r=self.restore()
        self.assertFalse(r["profile"]["autoconnect"]);self.assertEqual(p.digest(b.data),before)

if __name__=="__main__":unittest.main()
