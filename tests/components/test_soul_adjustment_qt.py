"""Actual P6 transfer and combine bottom row."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QCoreApplication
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_adjustment_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)



    from PySide6.QtCore import QPointF,QObject
    from PySide6.QtGui import QColor
    import base64
    def click(name):
        i=find(name);assert i.isVisible(),name
        p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
        assert 0<=p.x()<window.width() and 0<=p.y()<window.height(),(name,p)
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(120)
    assert window.prep();QTest.qWait(450)
    def layer():return window.property("liveLayer").toVariant()
    original=layer()["content"]
    def sample(name,x,y):
        item=find(name);QTest.qWait(500);result=item.grabToImage();QTest.qWait(150);image=result.image();assert not image.isNull();return image.pixelColor(x,y)
    raw=sample("styleRawLayerContent",30,25);assert raw.red()>245 and 120<=raw.alpha()<=135
    row=find("soulLayerEntry_layer-1");point=row.mapToScene(QPointF(row.width()/2,row.height()/2)).toPoint()
    QTest.mouseClick(window,Qt.RightButton,Qt.NoModifier,point);QTest.qWait(120)
    click("soulNewAdjustmentLayer")
    assert layer()["storageType"]=="adjustment",layer()
    click("soulAdjustmentHue");QTest.keyClick(window,Qt.Key_A,Qt.ControlModifier)
    for char in "120":QCoreApplication.sendEvent(window,QKeyEvent(QEvent.KeyPress,ord(char),Qt.NoModifier,char))
    click("soulAdjustmentApply")
    assert layer()["adjustment"]["hue"]==120 and not layer()["content"],layer()
    assert window.property("allLayers").toVariant()[0]["content"]==original
    assert window.property("history").toVariant()["rows"][-1]["label"]=="Edit adjustment"
    adjusted=sample("styleMiniLayerContent",15,12)
    assert adjusted.green()>245 and adjusted.red()<5 and abs(adjusted.alpha()-raw.alpha())<=2,adjusted.getRgb()
    assert sample("styleRawLayerContent",30,25)==raw
    assert sample("styleMiniLayerContent",2,2).alpha()==0
    for name in ("soulSceneArtworkComposite_"+window.property("boardId"),"soulNavigatorLayerContent"):
        item=find(name);zoom=item.property("zoom")
        x=int(30*zoom-item.property("offsetX"));y=int(25*zoom-item.property("offsetY"))
        assert 0<=x<item.width() and 0<=y<item.height(),(name,x,y)
        ink=sample(name,x,y);assert ink.green()>245 and ink.red()<5 and ink.alpha()>80,(name,ink.getRgb())
    assert window.exportTile()
    for _ in range(120):
        if window.property("exported"):break
        QTest.qWait(50)
    exported=window.property("exported").toVariant();assert exported,window.property("error")
    data=base64.b64decode(exported["rgba"]);pixel=tuple(data[(25*120+30)*4:(25*120+30)*4+4])
    assert pixel[1]>245 and pixel[0]<5 and abs(pixel[3]-raw.alpha())<=2,pixel
    assert window.rejectPaint()
    assert window.undo();assert sample("styleMiniLayerContent",15,12).red()>245
    assert window.redo();assert sample("styleMiniLayerContent",15,12).green()>245
    assert window.layerOpacity(50);p=sample("styleMiniLayerContent",15,12);assert abs(p.red()-128)<5 and abs(p.green()-128)<5 and abs(p.alpha()-raw.alpha())<=2,p.getRgb()
    assert window.layerVisibility(False);assert sample("styleMiniLayerContent",15,12).red()>245
    assert window.layerVisibility(True) and window.layerOpacity(100)
    assert window.addUpper();p=sample("styleMiniLayerContent",38,30);assert p.blue()>245 and p.red()<5,p.getRgb()
    assert window.groupAdjustment();p=sample("styleMiniLayerContent",15,12);assert p.red()>245 and p.green()<5,p.getRgb()
    assert window.moveSourceIntoGroup();p=sample("styleMiniLayerContent",15,12);assert p.green()>245 and p.red()<5,p.getRgb()
    assert window.selectAdjustment() and window.lockAdjustment(True) and window.rejectLocked() and window.lockAdjustment(False)
    click("soulPane6SecondRight_6");assert layer()["mask"]["enabled"] and window.maskStroke("#000000",100,24)
    masked=sample("styleMiniLayerContent",12,12);assert masked.red()>245 and masked.green()<5 and abs(masked.alpha()-raw.alpha())<=2,masked.getRgb()
    unmasked=sample("styleMiniLayerContent",18,12);assert unmasked.green()>245 and unmasked.red()<5,unmasked.getRgb()
    assert window.maskEnabled(False);p=sample("styleMiniLayerContent",12,12);assert p.green()>245 and p.red()<5,p.getRgb()
    assert window.maskEnabled(True);assert sample("styleMiniLayerContent",12,12).red()>245
    assert window.undo();assert sample("styleMiniLayerContent",12,12).green()>245
    assert window.redo();assert sample("styleMiniLayerContent",12,12).red()>245
    assert window.toggleMask() and window.maskStroke("#808080",100,36)
    p=sample("styleMiniLayerContent",18,12);assert abs(p.red()-127)<5 and abs(p.green()-128)<5 and abs(p.alpha()-raw.alpha())<=2,p.getRgb()
    assert window.exportTile()
    for _ in range(120):
        if window.property("exported"):break
        QTest.qWait(50)
    exported=window.property("exported").toVariant();assert exported,window.property("error")
    data=base64.b64decode(exported["rgba"]);black=tuple(data[(25*120+24)*4:(25*120+24)*4+4]);grey=tuple(data[(25*120+36)*4:(25*120+36)*4+4])
    assert black[0]>245 and black[1]<5 and abs(black[3]-raw.alpha())<=2,black
    assert abs(grey[0]-127)<5 and abs(grey[1]-128)<5 and abs(grey[3]-raw.alpha())<=2,grey
    assert window.property("allLayers").toVariant()[0]["content"]==original
    print("SOUL_ADJUSTMENT_QT_PASS real menu/create/edit, visible raw/alpha/opacity, Navigator, export, history and upper layer excluded, group isolation and lock, actual grayscale adjustment mask and History")
    # Clip the correction using actual P6's existing Clip Below control.
    # Before: red backdrop is also hue shifted. After: only blue base is
    # corrected green, and partial base alpha still composites over red.
    assert window.prepareClipped();QTest.qWait(250)
    p=sample("styleMiniLayerContent",10,10);assert p.blue()>245 and p.red()<5,p.getRgb()
    click("soulPane6LowerButton_1");assert layer()["clipBaseId"]=="layer-2",layer()
    assert window.exportTile()
    for _ in range(120):
        if window.property("exported"):break
        QTest.qWait(50)
    data=base64.b64decode(window.property("exported").toVariant()["rgba"])
    def pixel(x,y):return tuple(data[(y*120+x)*4:(y*120+x)*4+4])
    assert pixel(20,20)==(255,0,0,255) and pixel(40,40)==(0,255,0,255), (pixel(20,20),pixel(40,40))
    assert all(abs(a-b)<=2 for a,b in zip(pixel(40,60),(127,128,0,255))),pixel(40,60)
    assert window.sourceVisible(False);p=sample("styleMiniLayerContent",20,20);assert p.red()>245 and p.green()<5,p.getRgb()
    assert window.sourceVisible(True);assert window.undo();p=sample("styleMiniLayerContent",10,10);assert p.blue()>245,p.getRgb()
    assert window.redo();p=sample("styleMiniLayerContent",10,10);assert p.red()>245,p.getRgb()
    import subprocess,sys
    with tempfile.TemporaryDirectory() as disk:
        env=dict(os.environ,XDG_DATA_HOME=disk);script=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
        def call(req):return json.loads(subprocess.run([sys.executable,"-B",str(script)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
        snap=json.loads(window.snapshot());ref=call({"operation":"save","source":None,"document":snap})["entry"]["ref"]
        cold=call({"operation":"open","ref":ref})["entry"]
        assert cold["document"]==snap and window.reopen(json.dumps(cold));QTest.qWait(250)
        assert layer()["clipBaseId"]=="layer-2"
        p=sample("styleMiniLayerContent",10,10);assert p.red()>245 and p.green()<5,p.getRgb()
    print("SOUL_CLIPPED_ADJUSTMENT_NATIVE_PASS exact base, parent unaffected, partial alpha, visibility, Undo/Redo, export and cold")

    # A separate native phase on the exact clipped document exercises all
    # three v2 corrections through actual popup and gear controls.
    def chooseKind(prefix,index):
        combo=prefix+"Kind";click(combo)
        opts=find(combo+"Options");opts.setProperty("contentY",0);QTest.qWait(100)
        click(combo+"Option_"+str(index));assert find(combo).property("currentIndex")==index
    def field(name,value,scroll=None):
        i=find(name)
        if scroll:
            v=find(scroll);y=i.mapToItem(v,QPointF(0,0)).y()+v.property("contentY")
            v.setProperty("contentY",max(0,min(v.property("contentHeight")-v.height(),y-2)));QTest.qWait(120)
        click(name);QTest.keyClick(window,Qt.Key_A,Qt.ControlModifier)
        for c in str(value):QCoreApplication.sendEvent(window,QKeyEvent(QEvent.KeyPress,ord(c),Qt.NoModifier,c))
        QTest.qWait(50)
    def editAdjustment():
        r=find("soulLayerEntry_layer-3");p=r.mapToScene(QPointF(r.width()/2,r.height()/2)).toPoint()
        QTest.mouseClick(window,Qt.RightButton,Qt.NoModifier,p);QTest.qWait(120);click("soulEditAdjustmentLayer")
    def exportPixels():
        assert window.exportTile()
        for _ in range(120):
            if window.property("exported"):break
            QTest.qWait(50)
        result=window.property("exported").toVariant()
        assert result,window.property("error")
        return base64.b64decode(result["rgba"])
    def color(data,x,y):return tuple(data[(120*y+x)*4:(120*y+x)*4+4])
    assert window.prepareClipped();QTest.qWait(250);click("soulPane6LowerButton_1")
    before=exportPixels();original=window.property("allLayers").toVariant()[:2]
    editAdjustment();chooseKind("soulAdjustment",1)
    field("soulAdjustmentOutputBlack",64);field("soulAdjustmentOutputWhite",192)
    click("soulAdjustmentApply")
    assert layer()["adjustment"]=={"version":2,"kind":"levels","inputBlack":0,"inputWhite":255,"gamma":100,"outputBlack":64,"outputWhite":192},layer()
    levels=exportPixels();assert color(levels,20,20)==(255,0,0,255) and color(levels,40,40)==(64,64,192,255),color(levels,40,40)
    assert all(abs(a-b)<=2 for a,b in zip(color(levels,40,60),(159,32,96,255))),color(levels,40,60)
    assert window.undo() and exportPixels()==before;assert window.redo() and exportPixels()==levels
    editAdjustment();chooseKind("soulAdjustment",2)
    for n,value in enumerate([255,191,127,63,0]):field("soulAdjustmentPoint"+str(n),value,"soulAdjustmentFieldScroll")
    click("soulAdjustmentApply")
    assert layer()["adjustment"]=={"version":2,"kind":"curves","points":[255,191,127,63,0]},layer()
    curves=exportPixels();assert color(curves,20,20)==(255,0,0,255) and color(curves,40,40)==(255,255,0,255),color(curves,40,40)
    # Actual layer gear shares correction model and applies to same exact layer.
    click("soulLayerGear_layer-3")
    scroll=find("soulLayerPropertiesScroll");combo=find("soulLayerPropertyKind")
    scroll.setProperty("contentY",max(0,min(scroll.property("contentHeight")-scroll.height(),combo.mapToItem(scroll,QPointF(0,0)).y()+scroll.property("contentY")-2)));QTest.qWait(120)
    chooseKind("soulLayerProperty",3)
    field("soulLayerPropertyRed",0,"soulLayerPropertiesScroll");field("soulLayerPropertyGreen",0,"soulLayerPropertiesScroll");field("soulLayerPropertyBlue",100,"soulLayerPropertiesScroll")
    click("soulLayerPropertiesApply")
    assert layer()["adjustment"]=={"version":2,"kind":"black-white","red":0,"green":0,"blue":100},layer()
    bw=exportPixels();assert color(bw,20,20)==(255,0,0,255) and color(bw,40,40)==(255,255,255,255),color(bw,40,40)
    assert window.property("allLayers").toVariant()[:2]==original
    assert window.undo() and exportPixels()==curves;assert window.redo() and exportPixels()==bw
    with tempfile.TemporaryDirectory() as disk:
        env=dict(os.environ,XDG_DATA_HOME=disk);script=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
        def call(req):return json.loads(subprocess.run([sys.executable,"-B",str(script)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
        snap=json.loads(window.snapshot());ref=call({"operation":"save","source":None,"document":snap})["entry"]["ref"]
        cold=call({"operation":"open","ref":ref})["entry"]
        assert cold["document"]==snap and window.reopen(json.dumps(cold));QTest.qWait(250)
        assert exportPixels()==bw and layer()["adjustment"]["kind"]=="black-white"
    print("SOUL_CORRECTION_V2_NATIVE_PASS levels, curves, B&W through real popup/gear; exact clipped base, partial alpha, Undo/Redo, export and cold")
