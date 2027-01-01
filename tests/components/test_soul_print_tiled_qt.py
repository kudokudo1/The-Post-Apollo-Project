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
    created=owner.create_tiled_print(2480,3508,300,icc,(0,0,0,0),True)
    assert len(created["image"]["cmyk"]["tileProofs"])==140
    assert win.createTiled(json.dumps(created["image"]),json.dumps(created["assetSources"]))
    assert win.prepare("pencil",100) and win.ink(100,20,10,40);QTest.qWait(800)
    b=find("soulBrushMouse_"+win.property("boardId"));board=find("soulArtboard_"+win.property("boardId"))
    # Centered at 2x on A4. Exact local canvas positions cross the 1280
    # tile seam; brush radius crosses y=1792 as well.
    z=2
    def point(x,y):return b.mapToScene(QPointF(x*z+board.property("docLeft")-board.x(),y*z+board.property("docTop")-board.y())).toPoint()
    a,p=point(1260,1792),point(1300,1792)
    assert b.isEnabled() and 0<a.x()<420 and 0<p.x()<420 and 0<a.y()<350,(a,p)
    QTest.mousePress(win,Qt.LeftButton,Qt.NoModifier,a);QTest.mouseMove(win,p,70);QTest.mouseRelease(win,Qt.LeftButton,Qt.NoModifier,p)
    for _ in range(100):
        if win.property("captured"):break
        QTest.qWait(50)
    captured=json.loads(win.property("captured"));r=captured["receipt"];box=r["bounds"]
    assert r["image"]["cmyk"]["version"]==3 and r["ink"]==[255,51,26,102]
    result=call({"operation":"stroke-print-cmyk","image":r["image"],"rect":[box[k] for k in ("x","y","width","height")],"ink":r["ink"],"coverage":captured["coverage"]})
    assert result["ok"],result
    assert win.finishTiled(r["serial"],json.dumps(r["image"]),json.dumps(result["image"]),json.dumps(result["assetSources"]))
    store=Tiles.TileStore(owner.asset_folder(owner.folder(False),False))
    old,_=store.open_image(created["image"]);new,_=store.open_image(result["image"])
    m=store.manifest(old,True);n=store.manifest(new,True)
    changed=[i for i,(a,b) in enumerate(zip(m["tiles"],n["tiles"])) if a!=b]
    assert len(changed)==4,changed
    def sample_pixel(x,y):
        idx=(y//256)*10+x//256;ox,oy,tw,th=Tiles.dimensions(2480,3508,idx);data=store.tile(n,idx);off=((y-oy)*tw+x-ox)*5;return tuple(data[off:off+5])
    assert sample_pixel(1279,1792)==(255,51,26,102,255) and sample_pixel(1280,1792)==(255,51,26,102,255)
    assert sample_pixel(100,100)==(0,0,0,0,0)
    # Native visible proof at exact same page seam.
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
    expected=Print.proof(Image.new("CMYK",(1,1),(255,51,26,102)),icc).getpixel((0,0))
    for x in (1279,1280):
        px=int((x+.5)*paint.property("zoom")-paint.property("offsetX"));py=int(1792.5*paint.property("zoom")-paint.property("offsetY"))
        actual=grab.image().pixelColor(px,py).getRgb()
        assert actual[3]==255 and all(abs(a-b)<=2 for a,b in zip(actual[:3],expected)),(actual,expected,px,py)
    assert win.undo() and win.property("currentPrint").toVariant()==created["image"]
    assert win.redo() and win.property("currentPrint").toVariant()==result["image"]
    doc=json.loads(win.snapshot());saved=call({"operation":"save","source":None,"document":doc});assert saved["ok"],saved
    opened=call({"operation":"open","ref":saved["entry"]["ref"]})
    assert opened["entry"]["document"]==doc and win.reopen(json.dumps(opened["entry"]),json.dumps(opened["assetSources"]))
    assert win.property("currentPrint").toVariant()==result["image"]
print("SOUL_PRINT_TILED_QT_PASS A4 actual cross-tile pointer, four changed source tiles only, exact ICC seam, undo/redo and cold archive")
