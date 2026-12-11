"""Disposable Qt bridge; no production registry or permission."""
import json
from PySide6.QtCore import QObject, Slot
from TaskHierarchySqliteR3c2 import Error

class Bridge(QObject):
    def __init__(self,host):
        super().__init__();self.host=host
    @Slot(result=str)
    def snapshot(self):return json.dumps(self.host.snapshot())
    @Slot(str,result=bool)
    def review(self,raw):
        try:self.host.review(json.loads(raw));return True
        except (Error,ValueError):return False
    @Slot()
    def cancel(self):self.host.cancel()
    @Slot(result=str)
    def apply(self):
        try:return json.dumps({"ok":True,"snapshot":self.host.apply()})
        except Error as e:return json.dumps({"ok":False,"reason":str(e)})

