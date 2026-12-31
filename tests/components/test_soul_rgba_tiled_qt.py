"""Real RGB tiled raster pointer, page, and archive owner."""
import os,tempfile,base64,json,sys,subprocess
from io import BytesIO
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
import rgba_tile_store as RGBA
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_rgba_tiled_harness.qml").resolve())))
    assert engine.rootObjects();win=engine.rootObjects()[0];QTest.qWait(350)
    def find(name):
        todo=[win.contentItem()]
        while todo:
            i=todo.pop()
            if i.objectName()==name:return i
            todo.extend(i.childItems())
        raise AssertionError(name)

    def stroke(rgb,x,y,x2=None,y2=None):
        win.setProperty("captured","")
        assert win.ink(*rgb)
        b=find("soulBrushMouse_"+win.property("boardId"));board=find("soulArtboard_"+win.property("boardId"))
        def point(x,y):return b.mapToScene(QPointF(x*2+board.property("docLeft")-board.x(),y*2+board.property("docTop")-board.y())).toPoint()
        a,p=point(x,y),point(x if x2 is None else x2,y if y2 is None else y2)
        assert b.isEnabled() and 0<a.x()<520 and 0<a.y()<420 and 0<p.x()<520 and 0<p.y()<420,(a,p)
        QTest.mousePress(win,Qt.LeftButton,Qt.NoModifier,a);QTest.mouseMove(win,p,25);QTest.mouseRelease(win,Qt.LeftButton,Qt.NoModifier,p)
        return drain()
    def current():
        v=win.property("currentMark");return v.toVariant() if hasattr(v,"toVariant") else v
    def drain(cancel_after=None):
        original=current()
        count=0
        result=None
        while win.property("pending"):
            for _ in range(500):
                if win.property("captured") or not win.property("pending"):break
                QTest.qWait(20)
            if not win.property("pending"):break
            assert win.property("captured"),"region timeout"
            packet=json.loads(win.property("captured"));win.setProperty("captured","")
            r=packet["receipt"];box=r["bounds"]
            assert current()==original,"partially applied raster gesture"
            result=owner.run({"operation":"patch-rgba-tiled","basis":r["rgbaBasis"],"width":r["width"],"height":r["height"],"rect":[box[k] for k in ("x","y","width","height")],"rgba":packet["rgba"],"mask":packet["mask"]})
            count+=1
            if cancel_after==count:
                assert win.cancel() and current()==original
                assert not win.finish(r["rgbaSerial"],r["step"],json.dumps(result))
                return original,count
            assert result["ok"] and win.finish(r["rgbaSerial"],r["step"],json.dumps(result))
            for _ in range(500):
                if win.property("captured") or not win.property("pending"):break
                QTest.qWait(10)
        QTest.qWait(50)
        assert result is not None and current()==result["mark"]
        return result["mark"],count
    assert win.createBoard(2480,3508)
    win.prepare();QTest.qWait(650)
    first,_=stroke((255,17,34),1260,1792,1300,1792)
    assert len(first["tiles"])==140
    second,_=stroke((40,100,220),1260,1792,1300,1792)
    assert sum(a!=b for a,b in zip(first["tiles"],second["tiles"]))==4
    assert win.undo() and win.property("currentMark").toVariant()==first
    assert win.redo() and win.property("currentMark").toVariant()==second
    assert win.addRaster();QTest.qWait(250)
    other,_=stroke((120,231,3),1278,1792,1282,1792)
    assert len(other["tiles"])==140
    # A native 1000-pixel gesture must span multiple staging regions and
    # create exactly one history operation. Fill uses the same raster owner.
    assert win.setWidthPick(1000)
    large,n=stroke((45,34,221),1240,1754,1290,1754)
    assert n>1 and sum(a!=b for a,b in zip(other["tiles"],large["tiles"]))>4,n
    assert win.undo() and current()==other
    assert win.redo() and current()==large
    win.setProperty("captured","");assert win.fill(768,1024,1024,1024)
    unchanged,n=drain(cancel_after=2);assert unchanged==large and n==2
    win.setProperty("captured","");assert win.fill(768,1024,1024,1024)
    filled,n=drain();assert n==4,n
    assert win.undo() and current()==large
    assert win.redo() and current()==filled
    other=filled
    doc=json.loads(win.snapshot());saved=owner.run({"operation":"save","source":None,"document":doc});assert saved["ok"]
    opened=owner.run({"operation":"open","ref":saved["entry"]["ref"]})
    assert opened["entry"]["document"]==doc
    assert win.reopen(json.dumps(opened["entry"]),json.dumps(opened["assetSources"]))
    assert win.property("currentMark").toVariant()==other
    # Actual shared native export renders the cold reopened tiled layers, not
    # a synthetic PNG from the owner. Decode its production transport.
    import canvas_export as Export
    records=[]
    win.exportTile.connect(lambda value:records.append(value.toVariant() if hasattr(value,"toVariant") else value))
    assert win.exportNow()
    for _ in range(2000):
        if win.property("exportDone"):break
        QTest.qWait(50)
    assert win.property("exportDone") and not win.property("exportFailure"),win.property("exportFailure")
    header={"format":"png","width":2480,"height":3508,"dpi":300,"paper":None,"name":"RGBA"}
    assert len(records)==len(list(Export.rows(2480,3508)))
    stream=BytesIO(("\n".join(json.dumps(r) for r in [header,*records,{"end":True}])+"\n").encode())
    _,image=Export.receive(stream)
    # Filled area outside the brush; exact half-alpha, no seams.
    for pos in [(1023,1024),(1024,1024),(768,1279),(768,1280)]:
        px=image.getpixel(pos);assert 125<=px[3]<=130 and all(abs(a-b)<=2 for a,b in zip(px[:3],(17,34,51))),(pos,px)
    assert image.getpixel((0,0))[3]==0
    image.close();records.clear();stream.close()
    assert win.createBoard(64,64)
    win.prepare();QTest.qWait(500)
    for i in range(258):
        latest,_=stroke((i%256,255-i%256,(3*i)%256),30,30,33,30)
    assert len(latest["tiles"])==1 and len(win.property("layers").toVariant()[-1]["content"])==1
    print("SOUL_RGBA_TILED_QT_PASS A4 independent real pointer layers, 1000px multi-region pointer/fill atomic cancel, undo/cold/export, 258 actual native edits")
