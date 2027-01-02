#!/usr/bin/env python3
"""Actual mixed Favorites row, synthetic route and local favorite owners only."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPoint,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest
root=Path(__file__).resolve().parents[2]
src=(root/"widgets/cpuplus/CpuPlusFavoritesHubPane.qml").read_text()
at=src.index("id: remove\n                    openArtworkEnabled")
row=src[src.rfind("            Row {",0,at):src.index("            Rectangle {width:parent.width;height:1;color:Colors.cyan}",at)]
assert "onLeftClicked:" in row and row.count("OpenButton {")==3
qml=f'''import QtQuick
import "{(root/"components").as_uri()}"
Item {{
    id:pane;width:400;height:100
    property int opens:0
    property int changes:0
    property bool removeArmed:false
    property bool routeReady:true
    property var selectedResource:({{readOnly:true,category:"TEST"}})
    property var ownerNavigation:({{ok:routeReady,owner:"fixture",view:"test"}})
    property var exactNavigation:({{ok:routeReady,owner:"fixture",route:"item"}})
    property var appSelection:({{ok:false}})
    property var clockItemSelection:({{ok:false}})
    property var systemSelection:({{ok:false}})
    property var systemWatchSelection:({{ok:false}})
    property var thermalSelection:({{ok:false}})
    property var timeOwner:null
    property var placesOwner:null
    property var defaultOwner:QtObject{{
        property bool canEdit:true
        function setFavorite(key,on){{if(key==="f1"&&!on)pane.changes++}}
        function togglePinned(key){{if(key==="f1")pane.changes++}}
    }}
    function ownerNavigationRequested(owner,view){{if(owner==="fixture"&&view==="test")opens++}}
    function exactNavigationRequested(owner,route){{if(owner==="fixture"&&route==="item")opens++}}
    function appSelectionRequested(id){{throw new Error("unexpected")}}
    function clockItemRequested(kind,id){{throw new Error("unexpected")}}
    function systemSelectionRequested(metric){{throw new Error("unexpected")}}
    function systemWatchSelectionRequested(token){{throw new Error("unexpected")}}
    function thermalSelectionRequested(token){{throw new Error("unexpected")}}
    Rectangle{{anchors.fill:parent;color:"#16051f"}}
    {row}
}}
'''
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as temp:
    p=Path(temp)/"OpenMixed.qml";p.write_text(qml)
    view=QQuickView();view.setResizeMode(QQuickView.SizeRootObjectToView)
    view.setSource(QUrl.fromLocalFile(str(p)));assert view.status()==QQuickView.Ready,view.errors()
    view.show();QTest.qWait(150);pane=view.rootObject()
    def walk(i):
        yield i
        for c in i.childItems():yield from walk(c)
    def label(s):return next(i for i in walk(pane) if i.property("label")==s and i.isVisible())
    def art(i):return next(a for a in walk(i) if a.objectName()=="openControlArtwork")
    def point(i):return i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
    def click(i):QTest.mouseClick(view,Qt.LeftButton,pos=point(i));QTest.qWait(70)
    for width in (280,400):
        view.resize(width,100);QTest.qWait(100)
        for name,action in (("Owner","OPEN OWNER"),("Item","OPEN ITEM")):
            b=label(name);a=art(b)
            assert b.property("actionCaption")==action
            assert b.property("openArtworkEnabled") and a.isVisible()
            if name=="Owner":
                assert b.width()==b.height() and b.property("rightFacing")
                assert not a.property("horizontal") and not b.property("showLabel")
            else:
                assert a.property("horizontal") and b.property("captionFits") and b.property("showLabel")
            grab=a.grabToImage();QTest.qWait(70);im=grab.image()
            assert not im.isNull() and sum(im.pixelColor(x,y).alpha()>40 for x in range(im.width()) for y in range(im.height()))>15
            QTest.mouseMove(view,point(b));QTest.qWait(60);assert b.property("hovered")
            click(b)
    assert pane.property("opens")==4
    pane.setProperty("routeReady",False);QTest.qWait(90)
    b=label("NO ACTION");assert not art(b).isVisible() and not b.property("available") and b.property("showLabel")
    click(b);assert pane.property("opens")==4
    pane.setProperty("selectedResource",{"readOnly":False,"category":"NEW","key":"f1","isFavorite":True,"isPinned":False})
    QTest.qWait(100)
    b=label("PIN");a=art(b);assert not a.isVisible() and b.property("contentPadding")==8 and b.property("showLabel")
    click(b);assert pane.property("changes")==1
    b=label("REMOVE FAVORITE");assert not art(b).isVisible()
    click(b);assert pane.property("removeArmed") and pane.property("changes")==1
    b=label("CONFIRM REMOVE");assert b.property("destructive") and b.property("redActionFace") and not art(b).isVisible()
    click(b);assert pane.property("changes")==2 and not pane.property("removeArmed")
    assert pane.property("opens")==4
print("CPU_FAVORITES_MIXED_OPEN_NATIVE_PASS current row, actual approved artwork, exact owner/item routes, ordinary pin/remove confirmation and disabled refusal")
