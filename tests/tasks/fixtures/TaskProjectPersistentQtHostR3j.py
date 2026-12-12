"""Native test bridge only; no default path, live registry or production activation."""
import json
from concurrent.futures import ThreadPoolExecutor
from PySide6.QtCore import QObject, Signal, Slot, Qt
from TaskProjectDirectHostR3i import DirectHost

class Bridge(QObject):
    completed=Signal(str)
    delivered=Signal(str)
    def __init__(self,file,project):
        super().__init__()
        self.host=DirectHost(file,project)
        self.pool=ThreadPoolExecutor(max_workers=1)
        self.pending=False
        self.closed=False
        self.delivered.connect(self.finish,Qt.ConnectionType.QueuedConnection)
    def snapshot(self):
        s=self.host.snapshot()
        status=self.host.history_status()
        s.update(status)
        return s
    def launch(self,work):
        if self.closed or self.pending:return
        self.pending=True
        def run():
            try:
                work()
                result={"ok":True,"snapshot":self.snapshot()}
            except Exception as e:
                result={"ok":False,"error":str(e)[:160]}
                # A failed or interrupted edit must be reconciled, never replayed.
                try:result["snapshot"]=self.snapshot()
                except Exception:pass
            self.delivered.emit(json.dumps(result,ensure_ascii=True,allow_nan=False))
        self.pool.submit(run)
    @Slot(str)
    def finish(self,result):
        self.pending=False
        if not self.closed:self.completed.emit(result)
    @Slot()
    def requestSnapshot(self):
        self.launch(lambda:None)
    @Slot(int,str,str)
    def requestEdit(self,revision,digest,command):
        self.launch(lambda:self.host.execute(revision,digest,json.loads(command)))
    def close(self):
        self.closed=True
        self.pool.shutdown(wait=True,cancel_futures=True)
