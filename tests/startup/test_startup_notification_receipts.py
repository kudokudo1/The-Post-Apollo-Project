import importlib.util
import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts"))
import startup_overlay as overlay
import startup_notification_receipts as receipts

S=1_000_000_000
G="a"*32
class ReceiptTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.env=patch.dict(os.environ,{"XDG_STATE_HOME":self.tmp.name})
        self.env.start()
    def tearDown(self):
        self.env.stop();self.tmp.cleanup()
    def loaded(self,hidden=False):
        report=overlay.StartupReport(0)
        report.spawned(1*S)
        report.snapshot(True,100,75,2*S)
        report.snapshot(True,100,100,3*S)
        return receipts.from_report(report,G,hidden,123456789)
    def test_verified_ready_exact_times_and_generation(self):
        r=self.loaded()
        self.assertEqual(r["elapsedMs"],3000)
        self.assertEqual(r["outcome"],"ready")
        self.assertEqual([x["elapsedMs"] for x in r["rows"]],[1000,1000,0,1000])
        receipts.write(r);receipts.write(r)
        self.assertEqual(receipts.scan(),[r])
        self.assertFalse(receipts.ack(G,Path(self.tmp.name)/"notifications-history.json"))
    def test_hidden_remains_ready_and_failed_not_fabricated(self):
        r=self.loaded(True);self.assertTrue(r["popupSuppressed"]);self.assertEqual(r["outcome"],"ready")
        report=overlay.StartupReport(0)
        report.spawned(S);report.snapshot(True,"F",100,2*S)
        r=receipts.from_report(report,G,False,123456789)
        self.assertEqual(r["outcome"],"failed")
        self.assertEqual(r["rows"][2]["status"],"failed")
        report=overlay.StartupReport(0);report.spawned(S)
        report.stop("Readiness not verified within 10 minutes",600*S)
        r=receipts.from_report(report,G,False,123456789)
        self.assertEqual(r["outcome"],"incomplete")
        self.assertEqual(r["rows"][2]["status"],"not-started")
    def test_ack_only_persisted_matching_record(self):
        row=self.loaded();receipts.write(row)
        path=Path(self.tmp.name)/"notifications-history.json"
        path.write_text(json.dumps({"notifications":[{"id":"apollo-startup-"+G,"sourceId":"apollo-startup","context":{"generation":G,"elapsedMs":1,"outcome":"ready"}}]}))
        self.assertFalse(receipts.ack(G,path));self.assertEqual(len(receipts.scan()),1)
        path.write_text(json.dumps({"notifications":[{"id":"apollo-startup-"+G,"sourceId":"apollo-startup","context":{"generation":G,"elapsedMs":3000,"outcome":"ready"}}]}))
        self.assertTrue(receipts.ack(G,path));self.assertEqual(receipts.scan(),[])
        self.assertTrue(receipts.ack(G,path))
    def test_bounds_symlink_and_malformed(self):
        p=receipts.directory(True);r=self.loaded()
        (p/(G+".json")).symlink_to("/dev/null")
        self.assertEqual(receipts.scan(),[])
        with self.assertRaises((OSError,ValueError)):receipts.write(r)
        (p/(G+".json")).unlink()
        r["rows"][2]["status"]="ready";r["rows"][2]["percent"]=0
        with self.assertRaises(ValueError):receipts.write(r)
        r=self.loaded();receipts.write(r)
        self.assertTrue(receipts.ack(G,discard=True));self.assertEqual(receipts.scan(),[])
    def test_v2_preserves_exact_observations_and_ack_refuses_missing_evidence(self):
        report=overlay.StartupReport(0);report.spawned(S)
        marks=[{"id":"camera","elapsedMs":0},{"id":"event-loop","elapsedMs":200},{"id":"dock-frame","elapsedMs":1200}]
        report.snapshot(True,100,100,3*S,observations=marks)
        r=receipts.from_report(report,G,False,123456789)
        self.assertEqual(r["version"],2);self.assertEqual(r["milestones"],marks)
        receipts.write(r);self.assertEqual(receipts.scan(),[r])
        path=Path(self.tmp.name)/"notifications-history.json"
        item={"id":"apollo-startup-"+G,"sourceId":"apollo-startup","context":{"generation":G,"elapsedMs":3000,"outcome":"ready"}}
        path.write_text(json.dumps({"notifications":[item]}));self.assertFalse(receipts.ack(G,path))
        item["context"]["milestones"]=marks
        path.write_text(json.dumps({"notifications":[item]}));self.assertTrue(receipts.ack(G,path))
        r["milestones"]=[{"id":"private-title","elapsedMs":0}]
        self.assertFalse(receipts.valid(r))

    def test_central_lifetime_only(self):
        q=(ROOT/"services/notifications/NotificationsService.qml").read_text()
        self.assertIn("StartupPolicy.isStartup(notification)",q)
        self.assertIn("startupPopupSeconds: 60",q)
        self.assertIn('"startupPopupSeconds": StartupPolicy.timeout(startupPopupSeconds)',q)
        self.assertIn("Date.now() + timeoutFor(entry)",q)
        producer=(ROOT/"services/notifications/StartupNotificationProducer.qml").read_text()
        self.assertIn("service.pushRich(item)",producer)
        self.assertIn("service.dismissPopup(item.id)",producer)
        self.assertIn("service.historyReady&&service.policyReady",producer)
        self.assertIn("setStartupPopupSeconds(value)",(ROOT/"widgets/notifications/NotificationsHubW.qml").read_text())
        wrapper=(ROOT/"scripts/startup_overlay.py").read_text()
        self.assertIn("env=launch_env",wrapper)
        self.assertIn("measurement continues",wrapper)
        self.assertIn("write(from_report(report,generation,user_closed or orphan_failure))",wrapper)
if __name__=="__main__":unittest.main()
