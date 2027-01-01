import json,struct,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"services/input"))
import MouseButtonLearnBridge as b
ID="3141:32774:Keyboard";INC=12
def frame(kind,value):
    raw=json.dumps(value).encode();return bytearray(b.HEADER.pack(b.MAGIC,len(raw),kind)+raw)
class Wire:
    def __init__(self,*messages):
        self.rx=bytearray();self.tx=[]
        for t,v in messages:self.rx+=frame(t,v)
    def recv(self,size):
        chunk=self.rx[:min(size,5)];del self.rx[:len(chunk)];return bytes(chunk)
    def sendall(self,data):
        magic,length,kind=b.HEADER.unpack(data[:b.HEADER.size]);self.tx.append((kind,json.loads(data[b.HEADER.size:]) if length else None))
    def settimeout(self,_):pass
def inputs(**kw):return [{"identifier":ID,"type":"keyboard","post_apollo_mouse_learn":{"incarnation":INC},**kw}]
def receipt(**kw):return {"version":1,"event":"learned","incarnation":INC,"kind":"keyboard","code":2,**kw}
class Test(unittest.TestCase):
    def test_exact(self):
        w=Wire((b.INPUTS,inputs()),(b.LEARN,{"success":True,"incarnation":INC}),(b.EVENT,receipt()))
        self.assertEqual(b.capture(w,ID,INC,"keyboard"),{"status":"learned","incarnation":INC,"kind":"keyboard","code":2})
        self.assertEqual(w.tx,[(100,None),(103,{"op":"learn","device":ID,"incarnation":INC})])
    def test_stale_duplicate_old(self):
        for rows in (inputs()*2,inputs(post_apollo_mouse_learn={"incarnation":13}),inputs(post_apollo_mouse_learn=None)):
            w=Wire((b.INPUTS,rows));self.assertEqual(b.capture(w,ID,INC,"keyboard"),{"status":"refused"});self.assertEqual(len(w.tx),1)
    def test_refusal_and_revocation(self):
        w=Wire((b.INPUTS,inputs()),(b.LEARN,{"success":False}))
        self.assertEqual(b.capture(w,ID,INC,"keyboard"),{"status":"refused"})
        for kind in ("expired","revoked"):
            w=Wire((b.INPUTS,inputs()),(b.LEARN,{"success":True,"incarnation":INC}),(b.EVENT,{"version":1,"event":kind,"incarnation":INC}))
            self.assertEqual(b.capture(w,ID,INC,"keyboard"),{"status":kind})
    def test_spoof(self):
        for bad in (receipt(incarnation=13),receipt(code=29),receipt(kind="pointer"),receipt(text="private"),receipt(version=2)):
            w=Wire((b.INPUTS,inputs()),(b.LEARN,{"success":True,"incarnation":INC}),(b.EVENT,bad))
            with self.assertRaises(ValueError):b.capture(w,ID,INC,"keyboard")
if __name__=="__main__":unittest.main()
