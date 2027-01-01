#!/usr/bin/env python3
"""Actual notification footer route and unchanged MiniButton chassis; inert owners."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPoint,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest
root=Path(__file__).resolve().parents[2]
src=(root/"widgets/notifications/NotificationsHubW.qml").read_text()
def block(start):
    i=src.index(start);a=src.index("{",i);depth=0
    for b in range(a,len(src)):
        if src[b]=="{":depth+=1
        elif src[b]=="}":
            depth-=1
            if depth==0:return src[i:b+1]
    raise AssertionError(start)
mini=block("component MiniButton: Rectangle")
button=block("MiniButton {\n                                    id: bringHereButton").replace("NotificationsService.","service.")
qml=f'''import QtQuick
import QtQuick.Controls as Controls
import "{(root/"components").as_uri()}"
Item {{
    id:root;width:240;height:100
    property int social:0
    property int fallback:0
    property bool socialReady:true
    QtObject {{id:notificationEntry;property string notificationId:"fixture";property string sourceId:"app";property string source:"Fixture"}}
    QtObject {{id:service;function requestSocialDestination(id){{if(id==="fixture")root.social++;return root.socialReady}}}}
    function bringAppHere(id,name){{if(id==="app"&&name==="Fixture")root.fallback++}}
    Rectangle{{anchors.fill:parent;color:"#16051f"}}
    {mini}
    Row {{x:30;y:30;{button}}}
}}
'''
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as scratch:
    f=Path(scratch)/"NotificationKey.qml";f.write_text(qml)
    view=QQuickView();view.setSource(QUrl.fromLocalFile(str(f)))
    assert view.status()==QQuickView.Ready,view.errors()
    view.show();QTest.qWait(120);pane=view.rootObject()
    def walk(i):
        yield i
        for c in i.childItems():yield from walk(c)
    b=next(i for i in walk(pane) if i.objectName()=="notificationBringHere")
    a=next(i for i in walk(b) if i.objectName()=="openControlArtwork")
    art=next(i for i in walk(a) if i.objectName()=="openKeyArtwork")
    assert b.width()==30 and b.height()==24 and b.property("label")==""
    assert a.isVisible() and not a.property("horizontal") and a.property("rightFacing")
    assert art.property("source").toString().endswith("/assets/icons/open-key-right.svg")
    assert a.width()==20 and a.height()==20
    grab=art.grabToImage();QTest.qWait(100);im=grab.image()
    assert not im.isNull() and sum(im.pixelColor(x,y).alpha()>40 for x in range(im.width()) for y in range(im.height()))>15
    pt=b.mapToScene(QPointF(b.width()/2,b.height()/2)).toPoint()
    QTest.mouseMove(view,pt);QTest.qWait(70);assert b.property("hovered")
    QTest.mouseClick(view,Qt.LeftButton,pos=pt);QTest.qWait(60)
    assert pane.property("social")==1 and pane.property("fallback")==0
    pane.setProperty("socialReady",False)
    QTest.mouseClick(view,Qt.LeftButton,pos=pt);QTest.qWait(60)
    assert pane.property("social")==2 and pane.property("fallback")==1
print("NOTIFICATION_BRING_KEY_NATIVE_PASS actual approved right-facing artwork, unchanged exact social-first/fallback route, 30x24 pointer hit")
