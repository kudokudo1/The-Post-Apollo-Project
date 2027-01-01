"""Actual temp configuration transaction, with injected native validator boundary."""
import os,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts"))
import ensure_post_apollo_mouse_bindings as m
ID="3141:32774:Mouse";KID="3141:32774:Keyboard"
ROWS=[{"slot":0,"identifier":ID,"kind":"pointer","code":275,"action":"git","source":"swaypx"}]
KEY=[{"slot":1,"identifier":KID,"kind":"keyboard","code":2,"action":"todo","source":"qt-focused"}]
GROUPS=[{"key":"fixture","unique":True,"endpoints":[{"identifier":ID,"kind":"pointer","codes":[275],"unique":True,"incarnation":3},{"identifier":KID,"kind":"keyboard","codes":[2],"unique":True,"incarnation":4}]}]
class Test(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.home=Path(self.tmp.name);self.env=patch.dict(os.environ,{"HOME":str(self.home),"XDG_CONFIG_HOME":str(self.home/".config")});self.env.start()
        self.config=self.home/".config/sway/config";self.config.parent.mkdir(parents=True)
        self.managed=self.home/".local/share/post-apollo/mouse-bindings";self.config.write_text("set $mod Mod4\nbindsym $mod+button8 exec user-command\n")
        self.validations=[]
    def tearDown(self):self.env.stop();self.tmp.cleanup()
    def check(self,config,candidate,validator):
        self.validations.append(candidate)
        for line in candidate.splitlines():
            if line.startswith("include ") and "profile.conf" in line or line.startswith("include ") and "mouse-bindings/" in line:
                p=Path(line.split('"')[1]);self.assertTrue(p.is_file())
        return True,"ok"
    def prepare(self,rows=ROWS):return m.prepare(self.config,self.managed,"fixture",rows,GROUPS,"fake-validator",self.check)
    def test_actual_backup_install_repeat_and_remove(self):
        old=self.config.read_text();plan=self.prepare();self.assertEqual(self.config.read_text(),old);self.assertFalse(self.managed.exists())
        backup=m.install(self.config,self.managed,plan,"fake-validator",self.check)
        self.assertEqual(Path(backup).read_text(),old);self.assertIn(old.rstrip(),self.config.read_text());self.assertIn("BTN_SIDE",plan["final"].read_text())
        plan2=self.prepare();self.assertEqual(plan2["candidate"],plan2["raw"]);self.assertIsNone(m.install(self.config,self.managed,plan2,"fake-validator",self.check))
        clear=self.prepare([]);self.assertTrue(m.install(self.config,self.managed,clear,"fake-validator",self.check));self.assertNotIn("Post-Apollo mouse profile",self.config.read_text());self.assertIn("user-command",self.config.read_text())
        self.assertTrue(plan["final"].exists(),"old immutable revision retained for backup")
    def test_exact_and_generic_conflicts(self):
        for line in ("bindsym button8 exec other","bindsym --input-device="+ID+" BTN_SIDE exec other","bindcode --whole-window 275 exec other"):
            self.config.write_text(line+"\n")
            with self.assertRaisesRegex(m.Refused,"EXISTING_BINDING_CONFLICT"):self.prepare()
        self.config.write_text("bindsym 1 exec other\n")
        with self.assertRaisesRegex(m.Refused,"EXISTING_UNMODIFIED_KEYSYM"):self.prepare(KEY)
        self.config.write_text("bindcode 10 exec other\n")
        with self.assertRaisesRegex(m.Refused,"EXISTING_BINDING_CONFLICT"):self.prepare(KEY)
    def test_include_and_dynamic_refusal(self):
        child=self.config.parent/"user.conf";child.write_text("bindsym button8 exec other\n")
        self.config.write_text('include "user.conf"\n')
        with self.assertRaisesRegex(m.Refused,"EXISTING_BINDING_CONFLICT"):self.prepare()
        self.config.write_text('mode "x" { bindsym button8 exec other }\n')
        with self.assertRaisesRegex(m.Refused,"INLINE_OR_DYNAMIC"):self.prepare()
    def test_other_device_untouched_and_modified_scope(self):
        self.config.write_text("bindsym --input-device=111:222:Other BTN_SIDE exec other\nbindsym Mod4+button8 exec other\n")
        self.assertTrue(self.prepare()["active"])
    def test_config_change_after_review_and_validator_refusal(self):
        plan=self.prepare();self.config.write_text("set $mod Mod1\n")
        with self.assertRaisesRegex(m.Refused,"CONFIG_CHANGED"):m.install(self.config,self.managed,plan,"fake-validator",self.check)
        self.assertFalse(self.managed.exists())
        with self.assertRaisesRegex(m.Refused,"COMPOSITOR_VALIDATION_REFUSED"):m.prepare(self.config,self.managed,"fixture",ROWS,GROUPS,"fake",lambda *a:(False,"private"))
    def test_modified_old_fragment_and_same_include(self):
        plan=self.prepare();m.install(self.config,self.managed,plan,"fake-validator",self.check);plan["final"].write_text("changed\n")
        with self.assertRaisesRegex(m.Refused,"OLD_FRAGMENT_MODIFIED"):self.prepare()
    def test_exact_existing_crlf_backup(self):
        old=b"set $mod Mod4\r\n# preserve original\r\n\r\n";self.config.write_bytes(old)
        plan=self.prepare();backup=m.install(self.config,self.managed,plan,"fake-validator",self.check)
        self.assertEqual(Path(backup).read_bytes(),old);self.assertTrue(self.config.read_bytes().startswith(old))
    def test_profile_token_device_generation(self):
        plan=self.prepare();g=[{**GROUPS[0],"endpoints":[{**GROUPS[0]["endpoints"][0],"incarnation":6},GROUPS[0]["endpoints"][1]]}]
        other=m.prepare(self.config,self.managed,"fixture",ROWS,g,"fake-validator",self.check)
        self.assertNotEqual(plan["token"],other["token"])
    @unittest.skipUnless(os.environ.get("PA_MOUSE_REAL_SWAY"),"native compositor validator hosted only")
    def test_actual_sway_validator(self):
        validator=os.environ["PA_MOUSE_REAL_SWAY"]
        plan=m.prepare(self.config,self.managed,"fixture",ROWS+KEY,GROUPS,validator)
        backup=m.install(self.config,self.managed,plan,validator)
        self.assertTrue(Path(backup).exists())
        self.assertIn("bindcode --no-repeat",plan["final"].read_text())
        self.assertIn("bindsym --whole-window",plan["final"].read_text())
if __name__=="__main__":unittest.main()
