"""Real Qt Quick image rendering of the exact launcher art policy."""
from pathlib import Path
import os, tempfile
from PySide6.QtGui import QGuiApplication
from PySide6.QtCore import QUrl, Qt
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

ROOT = Path(__file__).resolve().parents[2]
app = QGuiApplication([])
view = QQuickView()
policy = (ROOT / "widgets/AppControlNativeArtwork.js").as_uri()
qml = f'''
import QtQuick
import "{policy}" as NativeArtwork
Item {{
    width: 240; height: 100
    property string route: "camera"
    Rectangle {{ anchors.fill: parent; color:"#1B0623" }}
    Image {{
        objectName:"row"; property bool imageReady:status===Image.Ready; x:12; y:10; width:22; height:22
        source: Qt.resolvedUrl("{(ROOT / 'widgets').as_uri()}/" + NativeArtwork.artwork(parent.route, width))
        sourceSize.width:52; sourceSize.height:52
        fillMode:Image.PreserveAspectFit; smooth:false
    }}
    Image {{
        objectName:"detail"; property bool imageReady:status===Image.Ready; x:58; y:10; width:52; height:52
        source: Qt.resolvedUrl("{(ROOT / 'widgets').as_uri()}/" + NativeArtwork.artwork(parent.route, width))
        sourceSize.width:52; sourceSize.height:52
        fillMode:Image.PreserveAspectFit; smooth:false
    }}
}}
'''
with tempfile.TemporaryDirectory() as tmp:
    source = Path(tmp)/"fixture.qml"; source.write_text(qml)
    view.setSource(QUrl.fromLocalFile(str(source))); view.show(); QTest.qWait(150)
    assert view.status() == QQuickView.Ready, view.errors()
    root = view.rootObject()
    from PySide6.QtCore import QObject
    row = root.findChild(QObject, "row"); detail = root.findChild(QObject,"detail")
    def pixels():
        QTest.qWait(150)
        assert row.property("imageReady") and detail.property("imageReady")
        return view.grabWindow()
    camera=pixels()
    assert camera.pixelColor(84,36).name()=="#1b0623", "hollow lens"
    for x,y,w in [(12,10,22),(58,10,52)]:
        ink=sum(camera.pixelColor(i,j).blue()>130 for i in range(x,x+w) for j in range(y,y+w))
        print("Camera rendered extent",w,"ink pixels",ink)
        assert ink>20
    root.setProperty("route","zoom"); zoom=pixels()
    assert zoom==camera, "same Camera family geometry"
    root.setProperty("route","settings"); board=pixels()
    assert board!=camera
    assert sum(board.pixelColor(i,j).green()>130 for i in range(58,110) for j in range(10,62))>20
    print("Actual Qt Quick image render PASS: compact/detail Camera, identical Zoom, Settings")
