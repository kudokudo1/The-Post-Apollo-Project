import json,socket,struct,threading,time,unittest,sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"services/input"))
import TabletMappingGuardian as g
import SwayTabletMappingTransport as t
class Server:
    def __init__(self,chan):
        self.chan=chan;self.generation=7;self.output="A";self.matrix=[1,0,0,0,1,0];self.commands=[]
    def exact(self,n):
        b=bytearray()
        while len(b)<n:
            data=self.chan.recv(n-len(b))
            if not data:raise EOFError()
            b.extend(data)
        return b
    def run(self):
        try:
            while True:
                magic,length,kind=t.HEADER.unpack(self.exact(t.HEADER.size))
                raw=self.exact(length).decode()
                if kind==t.GET_OUTPUTS:r=[{"active":True,"name":n,"post_apollo_output_generation":i,"rect":{"x":(i-1)*100,"y":0,"width":100,"height":100},"transform":"normal"} for n,i in [("A",1),("B",2)]]
                elif kind==t.GET_INPUTS:r=[{"identifier":"12:34:Test Tablet","type":"tablet_tool","post_apollo_tablet_mapping":{"kind":"output","output":self.output,"incarnation":21,"generation":self.generation},"libinput":{"calibration_matrix":self.matrix}}]
                else:
                    import shlex
                    fields=shlex.split(raw);self.commands.append(fields)
                    assert fields[:4]==["input","12:34:Test Tablet","post_apollo_tablet_map","21"]
                    assert int(fields[4])==self.generation
                    assert fields[5]=="output"
                    self.output=fields[6];self.matrix=list(map(float,fields[8:]));self.generation+=1;r=[{"success":True}]
                encoded=json.dumps(r).encode();self.chan.sendall(t.HEADER.pack(t.MAGIC,len(encoded),kind)+encoded)
        except (EOFError,OSError):pass
class Choice:
    def wait(self,deadline):return "revert"
class Test(unittest.TestCase):
    def test_private_wire_solve_preview_rollback(self):
        a,b=socket.socketpair();s=Server(b);worker=threading.Thread(target=s.run,daemon=True);worker.start()
        try:
            owner=t.Transport(a);prior=owner.read("12:34:Test Tablet",time.monotonic()+2)
            # Same known synthetic four-corner affine candidate as native UI.
            solved=(1.25,0,-.125,0,1/.9,-.03/.9)
            result=g.Guardian(owner).run(prior,g.Mapping("output","B"),solved,Choice(),lambda r:None)
            self.assertEqual(result.state,"reverted")
            self.assertEqual(s.output,"A");self.assertEqual(s.matrix,[1,0,0,0,1,0]);self.assertEqual(len(s.commands),2)
        finally:a.close();b.close();worker.join(1)
    def test_unverified_old_compositor_and_injection_refused(self):
        with self.assertRaises(ValueError):t.parse_snapshot([{"identifier":"a","type":"tablet_tool"}],[],"a","private")
        prior=g.Snapshot("private",(g.Output("A",1,(0,0,10,10),"normal"),),g.Device("a;exec x",1,1,g.Mapping("output","A"),None))
        with self.assertRaises(ValueError):t.command(prior,g.Mapping("output","A"),None)
if __name__=="__main__":unittest.main()
