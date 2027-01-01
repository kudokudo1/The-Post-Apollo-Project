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
        p=subprocess.run([sys.executable,"-B",owner.__file__],input=json.dumps(req)+"\n",text=True,capture_output=True)
        assert p.returncode==0,(p.returncode,p.stderr,p.stdout)
        return json.loads(p.stdout)
    import cmyk_tile_store as Tiles
    win.setProperty("stackDemo",True)
    created=owner.create_tiled_print(2480,3508,300,icc,(100,20,30,40),False)
    assert win.createTiled(json.dumps(created["image"]),json.dumps(created["assetSources"]))
    def click(name):
        i=find(name);assert i.isEnabled() and i.isVisible(),name
        p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint();QTest.mouseClick(win,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(100)
    def accept_stack():
        req=json.loads(win.property("stackRequest"))
        answer=call({"operation":"edit-print-stack","layers":req["rows"],"previous":req["previous"],**{k:req[k] for k in ("id","action","value")}})
        assert answer["ok"],answer
        assert win.finishStack(req["serial"],json.dumps(answer)),win.property("stackNotice")
        QTest.qWait(400);return answer
    QTest.qWait(500);click("soulPane6SecondRight_1");added=accept_stack()
    assert len(added["layers"])==2 and added["composite"]["cmyk"]["version"]==3 and added["composite"]["cmyk"]["stackSha256"]
    assert added["layers"][0]["image"]==created["image"]
    assert win.prepare("pencil",100) and win.ink(100,20,10,40);QTest.qWait(600)
    b=find("soulBrushMouse_"+win.property("boardId"));board=find("soulArtboard_"+win.property("boardId"))
    def point(x,y):return b.mapToScene(QPointF(x*2+board.property("docLeft")-board.x(),y*2+board.property("docTop")-board.y())).toPoint()
    a,p=point(1260,1792),point(1300,1792)
    assert b.isEnabled() and 0<a.x()<420 and 0<p.x()<420 and 0<a.y()<350,(a,p)
    QTest.mousePress(win,Qt.LeftButton,Qt.NoModifier,a);QTest.mouseMove(win,p,70);QTest.mouseRelease(win,Qt.LeftButton,Qt.NoModifier,p)
    for _ in range(100):
        if win.property("captured"):break
        QTest.qWait(50)
    capture=json.loads(win.property("captured"));r=capture["receipt"];box=r["bounds"]
    assert win.stackStroke(r["serial"],{"rect":[box[k] for k in ("x","y","width","height")],"ink":r["ink"],"coverage":capture["coverage"]})
    drawn=accept_stack()
    store=Tiles.TileStore(owner.asset_folder(owner.folder(False),False))
    def manifest(mark):return store.manifest(store.open_image(mark)[0],True)
    def changed(a,b):return sum(x!=y for x,y in zip(manifest(a)["tiles"],manifest(b)["tiles"]))
    assert drawn["layers"][0]["image"]==created["image"]
    assert changed(added["layers"][1]["image"],drawn["layers"][1]["image"])==4
    assert changed(added["composite"],drawn["composite"])==4
    assert win.beginStack("opacity","layer-2",50)
    half=accept_stack()
    assert changed(drawn["composite"],half["composite"])==4
    def pixel(mark,x,y):
        m=manifest(mark);idx=y//256*10+x//256;ox,oy,w,h=Tiles.dimensions(2480,3508,idx);off=((y-oy)*w+x-ox)*5
        return tuple(store.tile(m,idx)[off:off+5])
    desired=(178,36,28,71,255)
    assert pixel(half["composite"],1279,1792)==desired and pixel(half["composite"],1280,1792)==desired
    assert pixel(half["composite"],100,100)==(100,20,30,40,255)
    stack=[board];paint=None
    while stack:
        i=stack.pop()
        if i.objectName()=="soulSceneArtworkComposite_"+win.property("boardId"):paint=i;break
        stack.extend(i.childItems())
    assert paint is not None
    for _ in range(100):
        if paint.property("sampleReady"):break
        QTest.qWait(50)
    assert paint.property("sampleReady")
    QTest.qWait(350);grab=paint.grabToImage();QTest.qWait(150)
    expected=Print.proof(Image.new("CMYK",(1,1),desired[:4]),icc).getpixel((0,0))
    for x in (1279,1280):
        px=int((x+.5)*paint.property("zoom")-paint.property("offsetX"));py=int(1792.5*paint.property("zoom")-paint.property("offsetY"))
        actual=grab.image().pixelColor(px,py).getRgb()
        assert actual[3]==255 and all(abs(a-b)<=2 for a,b in zip(actual[:3],expected)),(actual,expected)
    win.setProperty("stackRequest","");click("soulLayerVisibility_layer-2");hidden=accept_stack()
    assert pixel(hidden["composite"],1279,1792)==(100,20,30,40,255)
    assert win.undo() and win.property("composite").toVariant()==half["composite"]
    assert win.redo() and win.property("composite").toVariant()==hidden["composite"]
    assert win.undo() and win.property("composite").toVariant()==half["composite"]
    doc=json.loads(win.snapshot());saved=call({"operation":"save","source":None,"document":doc});assert saved["ok"],saved
    opened=call({"operation":"open","ref":saved["entry"]["ref"]});assert opened["entry"]["document"]==doc
    assert win.reopen(json.dumps(opened["entry"]),json.dumps(opened["assetSources"]))
    assert win.property("composite").toVariant()==half["composite"]
print("SOUL_PRINT_TILED_STACK_QT_PASS actual A4 P6 and pointer, four changed source/composite tiles, exact CMYK opacity/ICC seam, undo/redo and cold")
