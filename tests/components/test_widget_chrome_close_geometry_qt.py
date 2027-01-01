#!/usr/bin/env python3
"""Disposable native WidgetChrome ordinary and externally hosted molded close geometry."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen");os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt,qInstallMessageHandler
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine,QQmlComponent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
messages=[]
def handler(kind,context,message):messages.append(message)
qInstallMessageHandler(handler)
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="widgetchrome-close-") as d:
    stub=Path(d)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    engine=QQmlEngine();engine.addImportPath(d)
    comp=QQmlComponent(engine,QUrl.fromLocalFile(str(Path(__file__).with_name("widget_chrome_close_geometry_harness.qml").resolve())))
    assert not comp.isError(),comp.errorString()
    w=comp.create();assert isinstance(w,QQuickWindow),comp.errorString()
    QTest.qWait(300)
    def geometry():return list(w.probeCloseGeometry().toVariant())
    def item(name,root=None):
        pending=[root if root is not None else w.contentItem()]
        while pending:
            i=pending.pop()
            if i.objectName()==name:return i
            pending.extend(i.childItems())
        raise AssertionError(name)
    def click_target(i):
        return i.mapToItem(w.contentItem(),QPointF(i.width()/2,i.height()/2)).toPoint()
    g=geometry()
    print("geometry",g)
    assert not any("Unable to assign QString to QPointF" in s for s in messages),messages
    assert g[0]==g[1] and g[2]==g[3]+g[4],g
    assert g[8]==-18 and g[9]==44+g[7] and g[10]==350+g[8],g
    assert g[11:13]==g[9:11] and g[13:15]==[0,0],g
    assert g[5]==g[2] and g[6]==g[4],g
    external=item("externalChrome");close=item("managedHeaderClose",item("outerHost"))
    assert close and close.parentItem()==item("outerHost")
    assert external.property("closeTopHostPoint")==QPointF(g[9],g[10])
    pos=click_target(close)
    QTest.mousePress(w,Qt.LeftButton,Qt.NoModifier,pos);QTest.qWait(70)
    pressed=geometry();assert pressed[9:13]==g[9:13],pressed
    QTest.mouseRelease(w,Qt.LeftButton,Qt.NoModifier,pos);QTest.qWait(90)
    assert w.property("requests")==1
    w.setProperty("topOriginX",74);w.setProperty("topOriginY",370);w.resizeExternal(500);QTest.qWait(200)
    updated=geometry();assert updated[7]>g[7] and updated[9]==74+updated[7] and updated[10]==352
    assert updated[11:13]==updated[9:11]
    assert not any("Unable to assign QString to QPointF" in s for s in messages)
    QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,click_target(close));QTest.qWait(100)
    assert w.property("requests")==2
    molded=item("managedHeaderClose",item("moldedChrome"))
    p=click_target(molded)
    QTest.mousePress(w,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(70)
    press=geometry();assert press[4]==6 and press[2]==press[3]+6,press
    QTest.mouseRelease(w,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(80)
    assert w.property("requests")==3
    QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,click_target(item("managedHeaderClose",item("ordinaryChrome"))));QTest.qWait(80)
    assert w.property("requests")==4
    print("WIDGET_CHROME_CLOSE_GEOMETRY_NATIVE_PASS")
