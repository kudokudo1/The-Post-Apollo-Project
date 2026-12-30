"""Actual 1:1 native artwork tiles, cross-tile seam, A4-sized export, guide and alpha."""
from pathlib import Path
import base64
import io
import json
import os
import sys
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
from PIL import Image
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/soul"))
import canvas_export as export
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(ROOT/"tests/fixtures/SoulCanvasExportNative.qml")))
assert engine.rootObjects()
window=engine.rootObjects()[0]
records=[]
window.received.connect(lambda r:records.append(r.toVariant() if hasattr(r,"toVariant") else r))
def render(w,h,guide):
    records.clear()
    assert window.start(w,h,guide)
    for _ in range(800):
        if window.property("complete"):break
        QTest.qWait(50)
    assert window.property("complete") and not window.property("failure"),window.property("failure")
    header={"format":"png","width":w,"height":h,"dpi":300,"paper":None,"name":"Fixture"}
    assert len(records)==len(list(export.rows(w,h))),(len(records),w,h)
    stream=io.BytesIO(("\n".join(json.dumps(r) for r in [header,*records,{"end":True}])+"\n").encode())
    meta,image=export.receive(stream)
    # Half-alpha stroke crosses the x=512 edge; y=510 makes it cross y=512 too.
    for x,y in ((500,510),(511,510),(512,510),(530,510),(530,512)):
        p=image.getpixel((x,y))
        assert (p[0]>p[1]+100 if guide else p[0]>220 and p[1]<100) and p[3]>100,(x,y,p)
        if not guide:assert 110<p[3]<150,(x,y,p)
    if not guide:
        for pos in ((25,25),(0,0),(w-1,h-1)):assert image.getpixel(pos)[3]==0,pos
    else:
        assert image.getpixel((25,25))[3]>0 and image.getpixel((w-1,h-1))[3]>0
    return image
render(600,540,False).close()
render(600,540,True).close()
render(2480,3508,False).close()
print("SOUL_CANVAS_EXPORT_NATIVE_PASS exact tiled A4 artwork, transparent hidden layer, cross seams and shared checker background")
