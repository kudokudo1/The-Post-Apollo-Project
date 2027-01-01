"""Actual native QML gate pointer lifecycle; exit callback is synthetic."""
import os
from pathlib import Path
import tempfile
import shutil
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,Qt,QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as t:
    root=Path(t)
    shutil.copy(ROOT/"widgets/PowerExitCheckpointGate.qml",root/"PowerExitCheckpointGate.qml")
    qml=root/"scene.qml"
    qml.write_text("""import QtQuick
Rectangle{
    id:root;width:300;height:180
    property int started:0
    property int canceled:0
    property string exited:""
    property int exitCount:0
    PowerExitCheckpointGate{
        id:gate;objectName:"gate"
        startCheck:()=>{root.started++;return true}
        cancelCheck:()=>{root.canceled++}
        onExitRequested:action=>{root.exited=action;root.exitCount++}
    }
    Rectangle{x:0;width:100;height:50;color:"red";MouseArea{anchors.fill:parent;onClicked:gate.request("logout")}}
    Rectangle{x:100;width:100;height:50;color:"orange";MouseArea{anchors.fill:parent;onClicked:gate.request("reboot")}}
    Rectangle{x:200;width:100;height:50;color:"black";MouseArea{anchors.fill:parent;onClicked:gate.request("shutdown")}}
    Rectangle{y:60;x:0;width:100;height:50;color:"green";MouseArea{anchors.fill:parent;onClicked:gate.cancel()}}
    Rectangle{y:60;x:100;width:100;height:50;color:"blue";MouseArea{anchors.fill:parent;onClicked:gate.retry()}}
    Rectangle{y:60;x:200;width:100;height:50;color:"purple";MouseArea{anchors.fill:parent;onClicked:gate.continueWithoutSave()}}
}""")
    view=QQuickView();view.setSource(QUrl.fromLocalFile(str(qml)))
    assert view.status()==QQuickView.Ready,view.errors()
    view.show();QTest.qWait(60)
    node=view.rootObject();gate=node.findChild(QObject,"gate")
    def click(x,y):QTest.mouseClick(view,Qt.LeftButton,Qt.NoModifier,QPoint(x,y));QTest.qWait(20)
    def counts():return node.property("started"),node.property("exitCount")
    click(50,20);assert counts()==(1,0)
    click(150,20);assert counts()==(1,0) # duplicate/substitute refused
    click(50,80);assert node.property("canceled")==1;assert not gate.complete(0,True);assert counts()==(1,0)
    click(150,20);assert counts()==(2,0)
    assert not gate.complete(22,True) and gate.property("phase")=="failed" and gate.property("failureCode")==22
    click(150,80);assert counts()==(3,0)
    assert gate.complete(0,True) and node.property("exited")=="reboot"
    click(250,20);assert counts()==(4,1)
    assert not gate.complete(0,False) # crash, no false success
    click(250,80);assert counts()==(4,2) and node.property("exited")=="shutdown"
    click(50,20);assert gate.complete(10,True) and counts()==(5,3) and node.property("exited")=="logout"
    print("PASS native actual Power gate: cancel/late receipt, duplicate, retry, override, crash, unmanaged path")
