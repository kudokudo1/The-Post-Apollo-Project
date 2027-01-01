import sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"services/input"))
from MouseButtonInventory import join

def keys(*codes):
    m=sum(1<<c for c in codes);words=[]
    while m:words.append(f"{m&((1<<64)-1):x}");m>>=64
    return " ".join(reversed(words)) or "0"
def dev(name,ident,kind):return {"identifier":ident,"name":name,"type":kind}
def hardware(groups):return {"status":"ok","groups":groups}
def group(name,ep):return {"name":name,"vendor":"0c45","product":"8006","transport":"usb","categories":["pointer-capable"],"endpoints":ep}
def endpoint(name,caps,*codes):return {"name":name,"capabilities":caps,"kernel_capabilities":{"key":keys(*codes)}}
class Test(unittest.TestCase):
    def test_exact_keyboard_and_pointer(self):
        g=group("Generic mouse",[endpoint("Mouse",["mouse"],272,273,274,275),endpoint("Keyboard",["keyboard"],2,3,12,1,29,116)])
        r=join(hardware([g]),[dev("Mouse","3141:32774:Mouse","pointer"),dev("Keyboard","3141:32774:Keyboard","keyboard")])
        self.assertEqual([e["codes"] for e in r[0]["endpoints"]],[[275],[2,3,12]])
    def test_duplicate_sway_identifier_and_duplicate_physical(self):
        g=group("Generic mouse",[endpoint("Combo",["mouse","keyboard"],2,275)])
        r=join(hardware([g]),[dev("Combo","3141:32774:Combo","pointer"),dev("Combo","3141:32774:Combo","keyboard")])
        self.assertTrue(all(not e["unique"] and not e["codes"] for e in r[0]["endpoints"]))
        r=join(hardware([g,g]),[dev("Combo","3141:32774:Combo","keyboard")])
        self.assertTrue(all(not x["unique"] and not x["endpoints"][0]["codes"] for x in r))
    def test_no_name_only_join_or_injection(self):
        g=group("Mouse",[endpoint("Mouse",["mouse"],275)])
        r=join(hardware([g]),[dev("Mouse","3142:32774:Mouse","pointer"),dev("Mouse","3141:32774:Mouse;exec","pointer")])
        self.assertEqual(r[0]["endpoints"],[])
    def test_partial(self):
        with self.assertRaises(ValueError):join({"status":"partial","groups":[]},[])
if __name__=="__main__":unittest.main()
