import importlib.util
from pathlib import Path
import unittest
spec=importlib.util.spec_from_file_location("pad",Path(__file__).resolve().parents[2]/"services/input/TabletPadBridge.py")
pad=importlib.util.module_from_spec(spec);spec.loader.exec_module(pad)
raw=[{"type":"tablet_pad","identifier":"0:0:Pad","name":"Pad","post_apollo_pad_controls":{"incarnation":4,"groups":[{"id":0,"modes":2,"buttons":[0,1],"rings":[0],"strips":[0]}]}}]
class Test(unittest.TestCase):
    def test_exact_group_mode_and_action(self):
        devices=pad.inventory(raw)
        base={"device":"0:0:Pad","incarnation":4,"group":0,"mode":0,"kind":"button","index":0,"direction":0,"action":"notifications"}
        self.assertTrue(pad.valid_bindings([base],devices))
        self.assertFalse(pad.valid_bindings([base,base],devices))
        for key,value in [("action","exec"),("action","sendMessage"),("incarnation",5),("mode",2),("index",2),("direction",1),("device","other")]:
            self.assertFalse(pad.valid_bindings([dict(base,**{key:value})],devices),(key,value))
        self.assertTrue(pad.valid_bindings([dict(base,kind="ring",direction=-1,action="clock")],devices))
        self.assertFalse(pad.valid_bindings([dict(base,kind="strip",direction=0)],devices))
        self.assertFalse(pad.valid_bindings([],devices))
    def test_no_fake_legacy_capability(self):
        self.assertEqual(pad.inventory([{"type":"tablet_pad","identifier":"old"}]),[])
        self.assertEqual(pad.inventory([{"type":"keyboard","identifier":"0:0:Pad","post_apollo_pad_controls":raw[0]["post_apollo_pad_controls"]}]),[])
if __name__=="__main__":unittest.main()
