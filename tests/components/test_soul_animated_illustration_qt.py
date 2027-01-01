"""Actual composited artwork through Soul workspace, top-first layer list and native input."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QCoreApplication,QPointF
from PySide6.QtGui import QGuiApplication,QKeyEvent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
with tempfile.TemporaryDirectory() as d:
    # Bare Qt only lacks the unused Quickshell external process boundary.
    # No renderer, document, keyboard or TextInput replacement.
    q=Path(d)/"Quickshell";q.mkdir();(q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p}}\n")
    io=q/"Io";io.mkdir();(io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"Process.qml").write_text("import QtQuick\nQtObject{property bool running:false;property bool stdinEnabled:false;property var command;property var stdout;signal started();signal exited(int code);onRunningChanged:if(running)throw 'unexpected process';function write(v){throw 'unexpected write'}}\n")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:''}\n")
    # CPU location service is not exercised; keep it explicitly unavailable.
    location=Path(d)/"qs"/"services"/"location";location.mkdir(parents=True)
    (location/"qmldir").write_text("module qs.services.location\nsingleton PlaceRegistry 1.0 PlaceRegistry.qml\n")
    (location/"PlaceRegistry.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{readonly property string storageState:'unavailable';readonly property var effectivePlace:null}\n")
    engine.addImportPath(d)
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_animated_illustration_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)



    import subprocess,sys
    def props():return json.loads(window.animation())
    def click(name):
        i=find(name);assert i.isVisible() and i.isEnabled(),name
        p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(120)
    def reveal(name):
        i=find(name);v=find("soulNewCanvasViewport"); y=i.mapToItem(v,QPointF(0,0)).y()+v.property("contentY")
        v.setProperty("contentY",max(0,min(v.property("contentHeight")-v.height(),y-5)));QTest.qWait(100)
    dialog=find("soulCanvasNewDialog")
    dialog.setProperty("pixelWidth",64);dialog.setProperty("pixelHeight",64)
    reveal("soulNewAnimationInfo");click("soulNewAnimationInfo")
    assert find("soulNewAnimationExplanation").isVisible()
    reveal("soulNewAnimatedIllustration");click("soulNewAnimatedIllustration")
    assert dialog.property("animatedIllustration") and dialog.property("celCount")==24
    QTest.qWait(200);click("soulNewOkay")
    assert not window.property("opened"),dialog.property("notice")
    QTest.qWait(200);data=props();assert len(data["layers"])==24 and data["selected"]=="layer-1",data
    assert [l["id"] for l in data["layers"] if l["visible"]]==["layer-1"]
    def sample():
        assert window.sample(),props()
        for _ in range(120):
            QTest.qWait(25);v=window.property("editorBytes")
            if v is not None:
                v=v.toVariant() if hasattr(v,"toVariant") else v
                if v:return bytes(v)
        raise AssertionError(window.property("error"))
    def pixel():
        raw=sample();return tuple(raw[(15*64+15)*4:(15*64+15)*4+4])
    assert window.pigment("#ff0000") and pixel()==(255,0,0,255)
    click("soulCelNext");assert props()["selected"]=="layer-2",props()
    assert pixel()==(0,0,0,0)
    assert window.pigment("#0000ff") and pixel()==(0,0,255,255)
    click("soulCelPrevious");assert props()["selected"]=="layer-1" and pixel()==(255,0,0,255)
    assert window.choose(23) and pixel()==(0,0,0,0)
    assert window.pigment("#00ff00") and pixel()==(0,255,0,255)
    assert window.protectedOperations()
    snap=json.loads(window.snapshot());assert snap["animation"]["activeCelId"]=="layer-24" and "timelapse" not in snap
    script=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
    env=dict(os.environ,XDG_DATA_HOME=d)
    def call(request):
        run=subprocess.run([sys.executable,"-B",str(script)],input=json.dumps(request)+"\n",text=True,capture_output=True,env=env,check=True)
        return json.loads(run.stdout)
    saved=call({"operation":"save","source":None,"document":snap})["entry"]
    opened=call({"operation":"open","ref":saved["ref"]})["entry"]
    assert opened["document"]==snap
    import copy
    for change in ("duplicate","missing","active","visibility","selected","cmyk","extra","ordinaryLimit"):
        bad=copy.deepcopy(snap);a=bad["animation"]
        if change=="duplicate":a["celIds"][1]=a["celIds"][0]
        elif change=="missing":a["celIds"][1]="layer-99"
        elif change=="active":a["activeCelId"]="layer-2"
        elif change=="visibility":bad["layers"][1]["visible"]=True
        elif change=="selected":bad["selectedLayerId"]="layer-1"
        elif change=="cmyk":bad["metadata"]["colorExpression"]="CMYK"
        elif change=="extra":a["fps"]=24
        else:
            for i in range(25,33):
                item=copy.deepcopy(bad["layers"][0]);item.update(id="layer-"+str(i),name="Extra "+str(i));bad["layers"].append(item)
            bad["nextLayerId"]=33
        refused=subprocess.run([sys.executable,"-B",str(script)],input=json.dumps({"operation":"save","source":None,"document":bad})+"\n",text=True,capture_output=True,env=env)
        assert refused.returncode!=0 or json.loads(refused.stdout).get("ok") is False,(change,refused.stdout)

    assert window.reopen(json.dumps(opened)),props();QTest.qWait(150)
    assert pixel()==(0,255,0,255)
    assert window.choose(0) and pixel()==(255,0,0,255)
    assert window.choose(1) and pixel()==(0,0,255,255)
    print("PASS: actual New Canvas animated checkbox/info, 24 editable independent cels, native next/previous, real RGBA isolation, exact archive cold open, protected cel identities")
