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
    original,png=Print.create(48,32,300,icc,(0,0,0,0))
    created=owner.admit_print_pair(original,png,300);assert win.createPrint(created["image"],created["source"])
    def stroke(tool,opacity,ink,y,commit=True,changeInk=False):
        assert win.prepare(tool,opacity) and win.ink(*ink);QTest.qWait(300)
        b=find("soulBrushMouse_"+win.property("boardId"))
        p=b.mapToScene(QPointF(b.width()*10/48,b.height()*y/32)).toPoint()
        q=b.mapToScene(QPointF(b.width()*31/48,b.height()*y/32)).toPoint()
        assert b.isEnabled() and b.isVisible() and 0<p.x()<420 and 0<p.y()<350,(p,q,b.width(),b.height())
        QTest.mousePress(win,Qt.LeftButton,Qt.NoModifier,p)
        if changeInk:assert win.ink(25,25,25,25)
        QTest.mouseMove(win,q,70);QTest.mouseRelease(win,Qt.LeftButton,Qt.NoModifier,q)
        for _ in range(80):
            if win.property("captured"):break
            QTest.qWait(50)
        assert win.property("captured") and win.property("pending"),(tool,win.property("captured"))
        result=json.loads(win.property("captured"));r=result["receipt"];box=r["bounds"]
        assert r["ink"]==[int(v*255/100+.5) for v in ink] and r["mark"]["tool"]==tool,r
        mask=base64.b64decode(result["coverage"]);assert len(mask)==box["width"]*box["height"] and any(mask)
        returned=call({"operation":"stroke-print-cmyk","image":r["image"],"rect":[box[k] for k in ("x","y","width","height")],"ink":r["ink"],"coverage":result["coverage"]})
        assert returned["ok"],returned
        before,_=Print.decode(owner.read_print_source(owner.folder(False),r["image"]))
        after,_=Print.decode(owner.read_print_source(owner.folder(False),returned["image"]))
        expected=before.copy();expected.paste(tuple(r["ink"]),(box["x"],box["y"],box["x"]+box["width"],box["y"]+box["height"]),Image.frombytes("L",(box["width"],box["height"]),mask))
        assert expected.tobytes()==after.tobytes()
        if not commit:
            assert win.cancel() and not win.finish(r["serial"],r["image"],returned["image"],returned["source"])
        else:assert win.finish(r["serial"],r["image"],returned["image"],returned["source"])
        assert not win.property("pending")
        QTest.qWait(250)
        return r,mask,returned
    a,am,first=stroke("pencil",100,(100,0,0,0),10,changeInk=True)
    assert 255 in am and a["mark"]["opacity"]==100
    firstsrc=owner.read_print_source(owner.folder(False),first["image"])
    pix,_=Print.decode(firstsrc);assert pix.getpixel((20,10))==(255,0,0,0) and pix.getpixel((20,26))==(0,0,0,0)
    # Actual selected artboard updates to the ICC proof, not a white coverage
    # mark or the naive RGB picker swatch.
    stack=[find("soulArtboard_"+win.property("boardId"))];paint=None
    while stack:
        item=stack.pop()
        if item.objectName()=="soulSceneArtworkComposite_"+win.property("boardId"):paint=item;break
        stack.extend(item.childItems())
    assert paint is not None;QTest.qWait(450);assert paint.property("sampleReady")
    zoom=paint.property("zoom");x=int(20.5*zoom-paint.property("offsetX"));y=int(10.5*zoom-paint.property("offsetY"))
    grab=paint.grabToImage();QTest.qWait(120);sample=grab.image().pixelColor(x,y).getRgb()[:3]
    expected=Print.proof(pix,icc).getpixel((20,10));assert all(abs(a-b)<=2 for a,b in zip(sample,expected)),(sample,expected)

    b,bm,second=stroke("brush",50,(0,100,0,0),23)
    assert b["mark"]["opacity"]==50 and b["mark"].get("stabilizer")==20 and b["mark"].get("brush",{}).get("hardness")==1,b
    assert any(0<v<255 for v in bm) and max(bm)<=129
    assert win.undo();QTest.qWait(150);assert win.property("currentPrint").toVariant()==first["image"]
    assert win.redo();QTest.qWait(150);assert win.property("currentPrint").toVariant()==second["image"]
    assert win.property("timeline").toVariant()["rows"][-1]["label"]=="CMYK brush stroke"
    stroke("pencil",100,(0,0,100,0),15,commit=False)
    assert win.property("currentPrint").toVariant()==second["image"]
print("SOUL_PRINT_STROKE_QT_PASS real pointer, native AA/stabilized coverage, opaque four-channel edits, exact stored source and undo/redo")
