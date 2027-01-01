"""Native physical housing witness. No storage grant or mounted device."""
import os
from pathlib import Path
import tempfile
import shutil
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as t:
    base=Path(t); (base/"components").mkdir(); (base/"assets/icons").mkdir(parents=True)
    for name in ("SaveCardHardware.qml","GohuText.qml"):
        shutil.copy(ROOT/"components"/name,base/"components"/name)
    shutil.copy(ROOT/"assets/icons/save-card.svg",base/"assets/icons/save-card.svg")
    qml=base/"components/native.qml"
    qml.write_text("""import QtQuick
Rectangle {
  width:250;height:250;color:"#111019"
  SaveCardHardware { objectName:"card";x:10;y:10;width:180;height:228;assignedLabel:"STORAGE" }
  SaveCardHardware { objectName:"small";x:190;y:10;width:60;height:76;assignedLabel:"SD" }
}""")
    view=QQuickView();view.setSource(QUrl.fromLocalFile(str(qml)))
    assert view.status()==QQuickView.Ready,view.errors()
    view.show();QTest.qWait(200);image=view.grabWindow()
    root=view.rootObject()
    # Face SVG and assigned label remain loaded with canonical dimensions.
    from PySide6.QtCore import QObject
    card=root.findChild(QObject,"card")
    assert card.property("faceWidth")==168 and card.property("faceHeight")==216
    assert card.findChild(QObject,"saveCardOriginalArtwork").property("source").toString().endswith("save-card.svg")
    assert card.findChild(QObject,"saveCardAssignedLabel").property("text")=="STORAGE"
    assert root.findChild(QObject,"small").property("width")==60
    # Contact ends are confined to the molded lower edge, not the face.
    pin_pixels=0
    for y in range(219,238):
        for x in range(28,168):
            r,g,b,_=image.pixelColor(x,y).getRgb()
            pin_pixels+=r>g>b and r>55 and 9<r-g<55 and 8<g-b<65
    assert pin_pixels>=15, pin_pixels
    assert image.pixelColor(10,10).name()=="#111019"
    print("PASS actual physical Save card: original face and label, 60x76 scale, recessed lower contacts, transparent corner")
