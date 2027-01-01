"""Actual Apollo Console rail delegate, native Qt pixels and pointer states."""
import os,re,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPoint,QPointF,Qt,QRectF
from PySide6.QtGui import QGuiApplication,QImage,QPainter
from PySide6.QtSvg import QSvgRenderer
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
cpu=(ROOT/"widgets/CpuPlusW.qml").read_text()
def block(source,start):
    at=source.index(start);at=source.index("{",at);level=0
    begin=source.rfind("\n",0,at)+1
    for i in range(at,len(source)):
        if source[i]=="{":level+=1
        elif source[i]=="}":
            level-=1
            if level==0:return source[begin:i+1]
    raise AssertionError(start)
rail=block(cpu,"Row {\n            id: modeButtonRow")
modes=cpu[cpu.index("readonly property var modes: ["):cpu.index("readonly property string currentModeDisplayName:")].strip()
assets=ROOT/"assets/icons"
for name in ["apollo-console","settings-board","settings-board-compact","settings-board-weighted"]:
    old=(assets/(name+".svg")).read_text();new=(assets/(name+"-cyan.svg")).read_text()
    # Only pigment changes, all path/clip/line geometry and transparent holes remain.
    assert re.sub(r"#[0-9A-Fa-f]{6}","HEX",old)==re.sub(r"#[0-9A-Fa-f]{6}","HEX",new)
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as tmp:
    folder=Path(tmp);stub=folder/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (stub/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {}\n")
    qml=f'''import QtQuick
import "{(ROOT/"components").as_uri()}"
import "{(ROOT/"widgets/thermal").as_uri()}"
Item {{
  id:cpuPlusWindow
  width:920;height:100
  property int selectedModeIndex:0
  property int modeGlowExperiment:0
  property bool menuOpen:true
  property bool favoritesFaceClickPulse:false
  property bool favoritesFaceBlinking:false
  function selectMode(i){{selectedModeIndex=i}}
  {modes}
  QtObject{{id:cpuChrome;property real y:0;property real managedBodyTop:10}}
  Timer{{id:favoritesFaceClickPulseTimer;interval:100}}
  Component{{id:thermalIconComponent;ThermalIcon{{}}}}
  Rectangle{{anchors.fill:parent;color:"#16051f"}}
  {rail}
}}
'''
    f=folder/"rail.qml";f.write_text(qml)
    v=QQuickView();v.engine().addImportPath(tmp);v.setSource(QUrl.fromLocalFile(str(f)))
    assert v.status()==QQuickView.Status.Ready,v.errors()
    v.show();QTest.qWait(220);root=v.rootObject()
    def walk(i):
        yield i
        for c in i.childItems():yield from walk(c)
    def find(n,i=root):return next(c for c in walk(i) if c.objectName()==n and c.isVisible())
    def buttons():return [i for i in walk(find("cpuPlusModeButtons")) if i.property("customArtwork") is True]
    def point(i):return i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
    def raster(i):
        g=i.grabToImage();QTest.qWait(100);im=g.image();assert not im.isNull();return im
    def cyan(p):return p.alpha()>70 and p.green()>p.red()*1.18 and p.blue()>p.red()*1.15
    def colors(im):return [im.pixelColor(x,y) for y in range(im.height()) for x in range(im.width()) if im.pixelColor(x,y).alpha()>70]
    for width in (420,920):
        v.resize(width,100);root.setWidth(width);root.setProperty("selectedModeIndex",0)
        QTest.mouseMove(v,QPoint(width-3,97));QTest.qWait(100)
        b=buttons();assert len(b)==7
        settings=b[6];system=find("cpuPlusSystemModeButton");contact=find("cpuPlusIdManagementModeButton")
        sysart=find("apolloConsoleArtwork",system);setart=find("settingsBoardArtwork",settings)
        assert sysart.property("artworkState")=="idle" and sysart.property("source").toString().endswith("apollo-console-cyan.svg")
        assert setart.property("source").toString().endswith("-cyan.svg")
        for art in (sysart,setart):
            pixels=colors(raster(art));assert len(pixels)>15 and sum(cyan(p) for p in pixels)>len(pixels)*.67
            assert all(p.red()<=p.green()+4 or max(p.red(),p.green(),p.blue())<45 for p in pixels)
        waves=[i for i in walk(contact) if i.objectName()=="networkWaveGlyph" and i.isVisible()]
        assert len(waves)==4 and all(i.property("color").name()=="#55cfca" for i in waves)
        for wave in waves:
            pixels=colors(raster(wave));assert pixels and sum(cyan(p) for p in pixels)>len(pixels)*.65
        def caption(button):return next(i for i in walk(button) if i.property("quietOpacity") is not None and i.isVisible())
        assert caption(settings).property("quietOpacity")==caption(system).property("quietOpacity")==.34
        assert caption(settings).property("color")==caption(system).property("color")
        for i,button,art in ((3,system,sysart),(6,settings,setart),(5,contact,None)):
            QTest.mouseMove(v,point(button));QTest.qWait(120)
            assert button.property("hovered") and caption(button).property("quietOpacity")==.48
            if art:
                assert ("hover.svg" if i==3 else "orange-contrast.svg") in art.property("source").toString()
            else:assert all(w.property("color").name()=="#ed981a" for w in waves)
            QTest.mousePress(v,Qt.LeftButton,pos=point(button));QTest.qWait(80)
            assert button.property("pressed") and caption(button).property("quietOpacity")==.42
            if art:assert art.property("source").toString().endswith("-pressed.svg")
            QTest.mouseRelease(v,Qt.LeftButton,pos=point(button));QTest.qWait(120)
            assert root.property("selectedModeIndex")==i and button.property("selected")
            if art:assert art.property("source").toString().endswith("-open.svg" if i==3 else "-magenta.svg")
            else:assert all(w.property("color").name()=="#c74ec7" for w in waves)
            root.setProperty("selectedModeIndex",0);QTest.mouseMove(v,QPoint(width-3,97));QTest.qWait(90)
        if os.environ.get("PA_CONSOLE_PREVIEW"):v.grabWindow().save(os.environ["PA_CONSOLE_PREVIEW"]+str(width)+".png")
print("CONSOLE_CYAN_RAIL_NATIVE_PASS actual delegate, cyan idle artwork and ID waves, matching captions, hover/press/selection, compact/wide")
