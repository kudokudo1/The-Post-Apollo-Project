#!/usr/bin/env python3
"""Actual native gold CD-R print with six physical disc rim samples."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject, QUrl, QPointF, QRectF
from PySide6.QtGui import QGuiApplication, QFontMetricsF
from PySide6.QtQml import QQmlEngine, QQmlComponent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
root=Path(__file__).resolve().parents[2]
app=QGuiApplication([]); engine=QQmlEngine(); comp=QQmlComponent(engine)
qml='''import QtQuick
import QtQuick.Window
import "../../components"
Window {
    id:w; visible:true; width:900;height:420;color:"#10091c"
    property int diameter:150
    property var names:["Swan.mp3","Blue dawn recording of summer.mp3","A very long actual recording title with three physical printed lines and more.mp3"]
    function setNames(next){names=next}
    Repeater {
        model:w.names
        delegate:MediaFormatIcon {
            required property int index
            required property string modelData
            objectName:"gold_"+index
            x:20+index*(w.diameter+16);y:20;width:w.diameter;height:width
            detailed:true;galleryPrintEnabled:true;fileName:modelData;fileSizeBytes:1234567
        }
    }
    Repeater {
        model:["mp3","flac","wav","ogg","mp4","bluray"]
        delegate:MediaFormatIcon {
            required property int index
            required property string modelData
            objectName:"rim_"+index
            x:20+index*134;y:40+w.diameter;width:120;height:width
            detailed:true;galleryPrintEnabled:true;format:modelData;fileName:"Disc."+modelData
        }
    }
}'''
comp.setData(qml.encode(),QUrl.fromLocalFile(str(root/"tests/fixtures/PhysicalCdrTest.qml")))
assert comp.isReady(),comp.errorString()
w=comp.create();assert w;QTest.qWait(350)
def child(item,name):
    if item.objectName()==name:return item
    for c in item.childItems():
        v=child(c,name)
        if v:return v
def get(name):return child(w.contentItem(),name)
def check(owner,name):
    lines=[child(owner,"discNameRule_"+str(i)) for i in range(3)]
    assert all(lines)
    body=[x.property("text") for x in lines]
    assert body[0]
    assert lines[0].y()<lines[1].y() and lines[2].y()<lines[0].y()
    for line in lines:
        text=line.property("text")
        assert QFontMetricsF(line.property("font")).horizontalAdvance(text)<=line.width()-1+0.01,(name,text,line.width())
    if body[-1].endswith("…"):assert name.startswith("".join(body)[:-1])
    else:assert "".join(body)==name,(body,name)
    return body
names=["Swan.mp3","A moderately long summer recording.mp3","A very long actual recording title with three physical printed lines and more.mp3"]
for size in (130,205):
    w.setProperty("diameter",size);w.setNames(names);QTest.qWait(140)
    for kind in ("gold",):
        counts=[]
        for i in range(3):
            b=check(get(kind+"_"+str(i)),names[i]);counts.append(sum(bool(x) for x in b))
        assert counts[0]==1 and counts[1]>=2 and counts[2]==3,(kind,size,counts)
    frame=w.grabWindow()
    for i in range(6):
        art=get("rim_"+str(i));loader=child(art,"mediaFormatDiscUndersideLip");lip=loader.property("item")
        assert lip and art.property("galleryDiscRim")
        # The source square cuts its authored lower shadow. The reconstructed
        # physical lower rim has actual pixels below that raster, with a
        # rounded falloff to surrounding transparent space.
        bottom=lip.height()/2+lip.property("radius")+lip.property("depth")+lip.property("rimStrokeWidth")/2
        assert bottom>art.height(),(i,bottom,art.height())
        center=lip.mapToScene(QPointF(lip.width()/2,bottom-.45))
        # Actual edge is dark silver/gray rather than chassis background;
        # at x +/-20mm it is above this final central row.
        x,y=round(center.x()),int(center.y())
        assert frame.pixelColor(x,y)!=frame.pixelColor(x,y+3),(i,x,y,frame.pixelColor(x,y).name())
        assert frame.pixelColor(x-20,y)==frame.pixelColor(x-20,y+3),(i,x,y)
        assert frame.pixelColor(x+20,y)==frame.pixelColor(x+20,y+3),(i,x,y)
    if os.environ.get("PA_CDR_SCREENSHOT"):
        frame.save(os.environ["PA_CDR_SCREENSHOT"]+"-"+str(size)+".png")
# A name that actually needs three rules but fits all of them is never
# elided merely because the third rule is used.
fit_name="A recording titled Summer evening road song.mp3"
w.setNames([fit_name]*3);QTest.qWait(100)
body=check(get("gold_0"),fit_name)
assert all(body) and not body[-1].endswith("…"),body
# Unicode combining, surrogate and ZWJ sequences stay intact.
unicode_name="Cafe\u0301 "*8+"👩‍🎨🎵"*10+"नमस्ते"*4+".mp3"
w.setNames([unicode_name]*3);QTest.qWait(100)
for kind in ("gold",):
    body=check(get(kind+"_0"),unicode_name)
    assert not any(line.endswith("\u200d") or line.startswith("\u0301") for line in body)
print("CDR_PHYSICAL_NATIVE_PASS center then bottom then top; compact/wide; actual complete six disc lower rims")
