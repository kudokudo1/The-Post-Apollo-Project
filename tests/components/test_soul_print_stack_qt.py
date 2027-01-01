"""Real native pointer and brush coverage, then exact profile-separated edit."""
import os,tempfile,base64,json,sys,subprocess
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
from PIL import Image
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/soul"))
import canvas_archive as owner
import cmyk_print as Print
icc=Path(os.environ.get("PA_TEST_CMYK_ICC","/usr/share/color/icc/ghostscript/default_cmyk.icc")).read_bytes()
app=QGuiApplication([]);engine=QQmlApplicationEngine()
with tempfile.TemporaryDirectory() as tmp:
    d=Path(tmp);os.environ["XDG_DATA_HOME"]=tmp+"/data"
    # No astronomical subprocess is used. The actual drawing/coverage sampler
    # is unchanged; Python invokes the exact same print archive child command.
    q=d/"Quickshell";q.mkdir();(q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p;}}\n")
    io=q/"Io";io.mkdir();(io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"Process.qml").write_text("import QtQuick\nQtObject{property bool running:false;property bool stdinEnabled:false;property var command;property var stdout;signal started();signal exited(int code);onRunningChanged:if(running)throw 'unexpected sky process';function write(v){throw 'unexpected sky write'}}\n")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:''}\n")
    engine.addImportPath(tmp);engine.addImportPath(str(Path(__file__).resolve().parents[1]/"fixtures"/"qt-imports"))
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_print_stroke_harness.qml").resolve())))
    assert engine.rootObjects();win=engine.rootObjects()[0];QTest.qWait(350)
    def find(name):
        todo=[win.contentItem()]
        while todo:
            i=todo.pop()
            if i.objectName()==name:return i
            todo.extend(i.childItems())
        raise AssertionError(name)
    def call(req):
        p=subprocess.run([sys.executable,"-B",owner.__file__],input=json.dumps(req)+"\n",text=True,capture_output=True,check=True)
        return json.loads(p.stdout)
    win.setProperty("stackDemo",True)
    original,png=Print.create(48,32,300,icc,(100,20,30,40))
    created=owner.admit_print_pair(original,png,300)
    assert win.createPrint(created["image"],created["source"])
    def click(name):
        i=find(name);assert i.isEnabled() and i.isVisible(),name
        point=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint();QTest.mouseClick(win,Qt.LeftButton,Qt.NoModifier,point);QTest.qWait(100)
    def accept_stack():
        assert win.property("stackRequest")
        req=json.loads(win.property("stackRequest"))
        answer=call({"operation":"edit-print-stack","layers":req["rows"],**{k:req[k] for k in ("id","action","value")}})
        assert answer["ok"],answer
        assert win.finishStack(req["serial"],json.dumps(answer)),(req,win.property("stackNotice"))
        QTest.qWait(350)
        return answer
    QTest.qWait(400)
    click("soulPane6SecondRight_1")
    add=accept_stack()
    assert len(add["layers"])==2 and add["layers"][0]["image"]["cmyk"]["version"]==2
    assert win.property("currentPrint").toVariant()==add["layers"][1]["image"]
    assert win.prepare("pencil",100) and win.ink(100,0,0,0);QTest.qWait(300)
    b=find("soulBrushMouse_"+win.property("boardId"))
    p=b.mapToScene(QPointF(b.width()*10/48,b.height()*10/32)).toPoint()
    q=b.mapToScene(QPointF(b.width()*31/48,b.height()*10/32)).toPoint()
    QTest.mousePress(win,Qt.LeftButton,Qt.NoModifier,p);QTest.mouseMove(win,q,70);QTest.mouseRelease(win,Qt.LeftButton,Qt.NoModifier,q)
    for _ in range(80):
        if win.property("captured"):break
        QTest.qWait(50)
    receipt=json.loads(win.property("captured"));r=receipt["receipt"];box=r["bounds"]
    assert win.stackStroke(r["serial"],{"rect":[box[k] for k in ("x","y","width","height")],"ink":r["ink"],"coverage":receipt["coverage"]})
    drawn=accept_stack()
    assert drawn["layers"][0]["image"]==add["layers"][0]["image"]
    root=owner.folder(False)
    def pixels(mark):return Print.decode(owner.read_print_source(root,mark))[0]
    assert pixels(drawn["layers"][1]["image"]).getpixel((20,10))==(255,0,0,0)
    assert pixels(drawn["composite"]).getpixel((20,10))==(255,0,0,0)
    assert pixels(drawn["composite"]).getpixel((20,26))==(100,20,30,40)
    assert win.beginStack("opacity","layer-2",50)
    half=accept_stack();assert pixels(half["composite"]).getpixel((20,10))==(178,10,15,20)
    # The rendered full artboard uses single exact ICC composite, not the
    # colorimetrically different blend of individual display proofs.
    stack=[find("soulArtboard_"+win.property("boardId"))];paint=None
    while stack:
        item=stack.pop()
        if item.objectName()=="soulSceneArtworkComposite_"+win.property("boardId"):paint=item;break
        stack.extend(item.childItems())
    assert paint is not None;QTest.qWait(450);assert paint.property("sampleReady")
    zoom=paint.property("zoom");x=int(20.5*zoom-paint.property("offsetX"));y=int(10.5*zoom-paint.property("offsetY"))
    grab=paint.grabToImage();QTest.qWait(120);sample=grab.image().pixelColor(x,y).getRgb()[:3]
    expected=Print.proof(pixels(half["composite"]),icc).getpixel((20,10))
    assert all(abs(a-b)<=2 for a,b in zip(sample,expected)),(sample,expected)
    win.setProperty("stackRequest","")
    click("soulLayerVisibility_layer-2")
    hidden=accept_stack();assert pixels(hidden["composite"]).getpixel((20,10))==(100,20,30,40)
    assert win.undo();assert win.property("composite").toVariant()==half["composite"]
    assert win.redo();assert win.property("composite").toVariant()==hidden["composite"]
    win.setProperty("stackRequest","")
    click("soulPane6SecondRight_8");burn=find("soulPane6SecondRight_8")
    assert burn.property("burnArmedState") and not win.property("stackRequest")
    QTest.qWait(300);click("soulPane6SecondRight_8")
    assert burn.property("burnWorking") and win.property("stackRequest")
    assert win.cancel();QTest.qWait(100);assert burn.property("burnState")=="failure" and len(win.property("stackLayers").toVariant())==2
    win.setProperty("stackRequest","");click("soulPane6SecondRight_8");assert burn.property("burnArmedState")
    QTest.qWait(300);click("soulPane6SecondRight_8");assert burn.property("burnWorking")
    deleted=accept_stack();assert len(deleted["layers"])==1 and burn.property("burnState")=="success"
    assert win.undo();assert len(win.property("stackLayers").toVariant())==2
    doc=json.loads(win.snapshot())
    saved=call({"operation":"save","source":None,"document":doc});assert saved["ok"],saved
    opened=call({"operation":"open","ref":saved["entry"]["ref"]});assert opened["entry"]["document"]==doc
    assert win.reopen(json.dumps(opened["entry"]),json.dumps(opened["assetSources"]))
    assert win.property("composite").toVariant()==hidden["composite"]
print("SOUL_PRINT_STACK_QT_PASS native P6 Add/visibility and actual pencil, exact selected channels, native ICC composite, opacity, deletion undo/redo and cold archive")
