import copy
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
WORKER = ROOT/"scripts/media/desktop_gear_store.py"


class DesktopGear(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)

    def invoke(self, action, *, refused=False, **packet):
        p = subprocess.run([sys.executable, "-B", str(WORKER)],
            input=json.dumps(dict(action=action, **packet))+"\n", capture_output=True,
            text=True, env={"POST_APOLLO_QS_DATA_DIR":self.tmp.name}, check=False)
        self.assertEqual(p.returncode,2 if refused else 0,p.stdout+p.stderr)
        r=json.loads(p.stdout)
        self.assertEqual(r["state"],"refused" if refused else "ok")
        return r.get("rows")

    @staticmethod
    def item(kind, serial=1):
        ends=[{"x":61.5,"y":17,"angle":90}]
        if kind not in {"speaker","microphone","antenna","save-card-volume"}:
            ends.append({"x":99,"y":35,"angle":180})
        return {"id":"px3-antenna" if kind=="antenna" else "save-card:volume:"+("a"*32) if kind=="save-card-volume" else f"apollosong-gear-{serial}",
            "type":kind,"output":"DP-1","ends":ends}

    def test_restart_reposition_and_resume_exact_objects(self):
        originals=[self.item(kind,i+1) for i,kind in enumerate(
            ["analog","hdmi","usb-c","usb-c-rs232","ethernet","rca:video","speaker","microphone","antenna","save-card-volume"])]
        self.assertEqual(self.invoke("load"),[])
        for row in originals:
            self.assertIn(row,self.invoke("park",row=row,expected=None))
        self.assertEqual(self.invoke("load"),originals)
        old=originals[0]
        new=copy.deepcopy(old)
        new["ends"][1]["x"]=131
        self.assertIn(new,self.invoke("park",row=new,expected=old))
        self.invoke("resume",row=old,expected=old,refused=True)
        self.assertNotIn(new,self.invoke("resume",row=new,expected=new))
        self.assertEqual(self.invoke("load"),originals[1:])

    def test_save_card_pose_is_not_a_generic_or_granted_identity(self):
        row=self.item("save-card-volume")
        self.assertEqual(self.invoke("park",row=row,expected=None),[row])
        for key in ("save-card:1","save-card:volume:bad","apollosong-gear-1"):
            other=copy.deepcopy(row); other["id"]=key
            self.invoke("park",row=other,expected=None,refused=True)
        for field in ("storageKey","storagePath","label","grant","mounted"):
            other=copy.deepcopy(row); other[field]=True
            self.invoke("park",row=other,expected=row,refused=True)
        self.assertEqual(self.invoke("load"),[row])
        self.assertEqual(self.invoke("resume",row=row,expected=row),[])

    def test_desktop_record_cannot_contain_socket_or_permissions(self):
        for field in ("socket","route","internet","stream","data"):
            for kind in ("hdmi","usb-c-rs232","microphone","antenna","save-card-volume"):
                row=self.item(kind); row["ends"][0][field]="tray:hdmi"
                self.invoke("park",row=row,expected=None,refused=True)
        row=self.item("antenna")
        row["antennaSeated"]=True
        self.invoke("park",row=row,expected=None,refused=True)
        self.assertEqual(self.invoke("load"),[])


if __name__ == "__main__":
    unittest.main()
