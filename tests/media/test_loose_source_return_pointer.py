"""Native Qt pointer tests of the exact production MouseArea bodies.

A disposable ordinary Qt window supplies the minimal physical owner ports;
the full Quickshell/Wayland surface is not launched in this test.
"""
import os
from pathlib import Path
import tempfile
from PySide6.QtCore import QPoint, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]

def extract(file, ident):
    text=(ROOT/"widgets"/file).read_text()
    start=text.index("MouseArea {\n            id: "+ident)
    startbrace=text.index("{",start)
    level=1
    end=startbrace+1
    while level:
        level+=(text[end]=="{")-(text[end]=="}")
        end+=1
    return text[start:end]

app=QGuiApplication([])
case=extract("MediaDeckLooseCassette.qml","grip")
disc=extract("MediaDeckEjectedTakeDisc.qml","discGrip")
with tempfile.TemporaryDirectory(prefix="native-source-return-") as t:
    d=Path(t)/"widgets";d.mkdir()
    (d.parent/"components").symlink_to(ROOT/"components",target_is_directory=True)
    for name in ("MediaDeckLooseDiscWheel.js","MediaDeckExactObjectLedger.js","MediaDeckOpticalDropGeometry.js"):
        (d/name).write_text((ROOT/"widgets"/name).read_text())
    source='''import QtQuick
import "MediaDeckLooseDiscWheel.js" as DiscWheel
import "MediaDeckOpticalDropGeometry.js" as DiscGeometry
Item {
    id: test
    width:400; height:200
    property int cassetteReturns:0
    property int discReturns:0
    property int moves:0
    property var last:null
    property alias cassette:window.token
    property alias disc:layer.disc
    property alias pending:window.sourceReturnPending
    property alias held:layer.sourceReturnPending
    Item {
        id:window
        width:180;height:180
        property var token:Object.freeze({folder:"/demo",id:"cassette:first"})
        property bool desktopSaveHeld:false
        property bool sourceReturnPending:false
        property bool sourceReturnEnabled:true
        property bool departureClipped:false
        property bool transferring:false
        property bool receiving:false
        property bool mountedProjection:false
        property bool acceptsSeat:false
        property point offset
        property Item contentItem:test
        property string mediaNoun:"cassette"
        function move(point) {test.moves++}
        function finish(commit) {}
        function rotateLoose(step) {return false}
        function sourceReturnRequested(exact) {test.last=exact;test.cassetteReturns++}
        Timer {id:cassetteDepart}
        '''+case+'''
    }
    Item {
        id:layer
        x:200;width:180;height:180
        property var disc:Object.freeze({kind:"shelf-file",caption:"file",id:"disc:first"})
        property bool desktopSaveHeld:false
        property bool sourceReturnPending:false
        property bool pilePickable:true
        property bool inDiscTransfer:false
        property bool sourceReturnRequired:true
        property real upwardMouthY:0
        property real downwardMouthY:0
        property bool directRecorderEject:false
        property bool desktopSaveIdle:true
        property real looseFaceAngle:0
        property string ejectPile:""
        property point discGrabOffset
        property Item contentItem:test
        property var parkedOutput:({width:400,height:200})
        function sourceReturnRequested(exact) {test.last=exact;test.discReturns++}
        function discMoved(exact,point) {test.moves++}
        function discReleased(exact,point) {}
        Timer {id:discFall}
        Timer {id:discSlide}
        Timer {id:edgeMouthReveal}
        Item {id:token;anchors.fill:parent
        '''+disc+'''
        }
    }
}
'''
    (d/"test.qml").write_text(source)
    view=QQuickView();view.setSource(QUrl.fromLocalFile(str(d/"test.qml")))
    if view.status()!=QQuickView.Ready:raise RuntimeError(view.errors())
    view.show();QTest.qWait(100)
    root=view.rootObject()
    def count(name):return root.property(name)
    def click(x,y,button=Qt.RightButton):
        QTest.mouseClick(view,button,Qt.NoModifier,QPoint(x,y));QTest.qWait(30)
    click(70,70);assert count("cassetteReturns")==1
    click(270,70);assert count("discReturns")==1
    root.setProperty("pending",True);root.setProperty("held",True)
    QTest.qWait(20);click(70,70);click(270,70)
    assert count("cassetteReturns")==1 and count("discReturns")==1
    root.setProperty("pending",False);root.setProperty("held",False)
    QTest.qWait(20)
    for x in (70,270):
        QTest.mousePress(view,Qt.RightButton,Qt.NoModifier,QPoint(x,70))
        QTest.mouseMove(view,QPoint(x+35,70),20)
        QTest.mouseRelease(view,Qt.RightButton,Qt.NoModifier,QPoint(x+35,70))
        QTest.qWait(20)
    assert count("cassetteReturns")==1 and count("discReturns")==1
    click(70,70,Qt.LeftButton);click(270,70,Qt.LeftButton)
    assert count("cassetteReturns")==1 and count("discReturns")==1
    print("PASS real Qt cassette/disc right-click exact pointer, pending and right-drag refusal; left unchanged")
