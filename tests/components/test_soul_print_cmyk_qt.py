"""Actual Qt document, renderer and P3 device input over real CMYK archive."""
import os
from pathlib import Path
import io,json,sys,tempfile,subprocess
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt,QCoreApplication,QEvent
from PySide6.QtGui import QGuiApplication,QKeyEvent
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
from PIL import Image
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/soul"))
import canvas_archive as owner
import cmyk_print as Print
profile=Path(os.environ.get("PA_TEST_CMYK_ICC","/usr/share/color/icc/ghostscript/default_cmyk.icc")).read_bytes()
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_print_cmyk_harness.qml").resolve())))
assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(150)
def find(name):
    pending=[window.contentItem()]
    while pending:
        item=pending.pop()
        if item.objectName()==name:return item
        pending.extend(item.childItems())
    raise AssertionError(name)
def edit(k,value):
    b=find("soulPane3WheelCmykBox_"+k);p=b.mapToScene(QPointF(b.width()/2,b.height()/2)).toPoint()
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(50)
    i=find("soulPane3WheelCmykInput_"+k);assert i.hasActiveFocus()
    for c in str(value):QCoreApplication.sendEvent(window,QKeyEvent(QEvent.KeyPress,ord(c),Qt.NoModifier,c))
    QTest.keyClick(window,Qt.Key_Return);QTest.qWait(50)
    assert i.property("text")==str(value)
def sample():
    item=find("printNativeLayerContent")
    QTest.qWait(350);assert item.property("sampleReady")
    result=item.grabToImage();QTest.qWait(120);return result.image().pixelColor(20,20).getRgb()[:3]
with tempfile.TemporaryDirectory() as td:
    os.environ["XDG_DATA_HOME"]=td
    def call(req):
        p=subprocess.run([sys.executable,"-B",owner.__file__],input=json.dumps(req)+"\n",text=True,capture_output=True,check=True)
        return json.loads(p.stdout)
    raw,proof=Print.create(48,32,300,profile,(0,0,0,0));created=owner.admit_print_pair(raw,proof,300)
    mark=created["image"]
    assert window.createPrint(mark,created["source"]);QTest.qWait(400)
    assert window.property("currentPrint") is not None and window.property("currentPrint").toVariant()==mark,(window.property("currentPrint"),window.property("boardRecord").toVariant())
    white=sample();assert white==Image.open(io.BytesIO(proof)).getpixel((0,0)),white
    assert window.attemptsRgb(),window.property("boardRecord").toVariant()
    edit("c",80);edit("m",30);edit("y",5);edit("k",20)
    change=call({"operation":"patch-print-cmyk","image":mark,"rect":[0,0,48,32],"ink":[204,77,13,51]});assert change["ok"],change
    changed=change["image"]
    assert window.applyPrint(mark,changed,change["source"]);QTest.qWait(400)
    actual=sample()
    src=owner.read_print_source(owner.folder(False),changed);pixels,icc=Print.decode(src)
    expected=Print.proof(pixels,icc).getpixel((0,0))
    assert all(abs(a-b)<=1 for a,b in zip(actual,expected)),(actual,expected)
    assert pixels.getpixel((0,0))==(204,77,13,51)
    assert window.property("timeline").toVariant()["rows"][-1]["label"]=="CMYK separation edit"
    assert window.undo() and sample()==white
    assert window.redo() and sample()==actual
    assert not window.applyPrint(mark,changed,change["source"])
    snap=json.loads(window.snapshot())
    saved=call({"operation":"save","source":None,"document":snap});assert saved["ok"],saved
    reopened=call({"operation":"open","ref":saved["entry"]["ref"]});assert reopened["ok"]
    assert window.openPrint(json.dumps(reopened["entry"]),json.dumps(reopened["assetSources"]));QTest.qWait(300)
    assert sample()==actual
    output=Path(td)/"actual-print.tiff";Print.write_new(output,src,changed["cmyk"]["profileSha256"])
    with Image.open(output) as im:assert im.mode=="CMYK" and im.getpixel((0,0))==(204,77,13,51) and im.info["icc_profile"]==icc
    assert window.separateRgb()
print("SOUL_PRINT_CMYK_QT_PASS actual archive, source/ICC managed display, exact print channels, history, cold reopen, RGB guard and ordinary RGB untouched")
