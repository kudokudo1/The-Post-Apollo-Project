"""Actual card motion, MouseArea and exposure policy on a private Qt surface.
Only Wayland wrapper/Region and storage owner are replaced by local fixtures."""
import os, tempfile, shutil
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPoint,Qt,QObject
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as t:
    base=Path(t)
    for folder in ("widgets","components","assets/icons"):(base/folder).mkdir(parents=True)
    for name in ("MediaDeckJackPullArea.qml","MediaDeckPortableOrientation.js","MediaDeckPortableLayerState.qml","MediaDeckPortableMediaPolicy.js"):
        shutil.copy(ROOT/"widgets"/name,base/"widgets"/name)
    for name in ("SaveCardHardware.qml","GohuText.qml"):
        shutil.copy(ROOT/"components"/name,base/"components"/name)
    shutil.copy(ROOT/"assets/icons/save-card.svg",base/"assets/icons/save-card.svg")
    source=(ROOT/"widgets/ApolloSongLooseSaveCard.qml").read_text()
    source=source.replace("import Quickshell\n","").replace("import Quickshell.Wayland\n","").replace("PanelWindow {","Item {",1)
    start=source.index("    screen: unit.screen")
    end=source.index("    property bool workingMode:",start)
    source=source[:start]+'''    property var screen: unit.screen
    property Item contentItem: window
'''+source[end:]
    source="\n".join(x for x in source.splitlines() if "WlrLayershell." not in x)+"\n"
    start=source.index("    Instantiator {")
    end=source.index("    MediaDeckJackPullArea {",start)
    source=source[:start]+source[end:]
    (base/"widgets/Card.qml").write_text(source)
    qml=base/"widgets/scene.qml"
    qml.write_text("""import QtQuick
Item {
    id:root; width:520;height:500
    property bool granted:false;property int returned:0
    property real mouthY:330
    property real mouthX:250
    property bool socketVisible:true
    property alias card:card
    property var output:({name:"test",width:520,height:500})
    property var identity:({screen:output,position:Qt.point(220,90)})
    Card {
        id:card;objectName:"actualCard";anchors.fill:parent;unit:root.identity
        visualSocket:({screen:root.output,visible:root.socketVisible,point:Qt.point(root.mouthX,root.mouthY),openingWidth:61,storageOwner:root,
            admitStorage:c=>{if(c!==card||root.granted)return false;root.granted=true;return true;},
            releaseStorage:c=>{if(c!==card)return false;root.granted=false;return true;}})
        onReturned:root.returned++
    }
    Rectangle{x:root.mouthX-31;y:root.mouthY;width:62;height:3;color:"gray"}
}""")
    v=QQuickView();v.setSource(QUrl.fromLocalFile(str(qml)))
    assert v.status()==QQuickView.Ready,v.errors()
    v.show();QTest.qWait(100)
    root=v.rootObject();card=root.findChild(QObject,"actualCard")
    def pos():return card.property("cardPosition")
    def angle():return card.property("cardAngle")
    def seated():return card.property("visuallySeated")
    def drag(start,target):
        QTest.mousePress(v,Qt.LeftButton,Qt.NoModifier,start)
        for fraction in (.25,.5,.75,1):
            aim=start+(target-start)*fraction;QTest.mouseMove(v,aim,40);QTest.qWait(40)
        QTest.mouseRelease(v,Qt.LeftButton,Qt.NoModifier,target);QTest.qWait(80)
    # Upright loose face; grabbing local centre and moving downward lets
    # the chamfer/contact top become the leading edge of travel.
    assert angle()==0 and not seated()
    drag(QPoint(250,125),QPoint(250,295))
    assert seated() and root.property("granted"),(angle(),pos())
    assert abs(angle()+180)<.1 and pos().x()==280 and pos().y()==330
    grip=card.findChild(QObject,"apolloSongLooseSaveCardGrip")
    assert grip.property("height")==16 and card.property("exposureOffset")==60
    # The trailing end occupies only pixels above the real slot.
    rows=card.property("inputRows").toVariant()
    assert rows and all(r["y"]>=314 and r["y"]+r["height"]<=330 for r in rows),rows
    QTest.mouseClick(v,Qt.RightButton,Qt.NoModifier,QPoint(250,322));QTest.qWait(80)
    assert not seated() and not root.property("granted") and angle()==0 and grip.property("height")==76
    # Wrong edge, exact point but upright, must not grant.
    card.keepOnOutput(220,254,True)
    assert not card.tryVisualSeat() and not root.property("granted")
    start=QPoint(round(pos().x()+30),round(pos().y()+35))
    drag(start,QPoint(250,295))
    assert seated() and root.property("granted"),(angle(),pos())
    drag(QPoint(250,322),QPoint(250,190))
    assert not seated() and not root.property("granted"),(angle(),pos())
    # Keep subsequent test's initial pose explicit without calling seat.
    card.keepOnOutput(220,90,False)
    grip.setProperty("rotation",0);card.keepOnOutput(220,90,False)
    drag(QPoint(250,125),QPoint(250,295))
    assert seated() and root.property("granted")
    root.setProperty("socketVisible",False);QTest.qWait(80)
    assert not seated() and not root.property("granted") and angle()==0
    print("PASS actual loose SD grip: rotated contact-leading insertion, clipped trailing edge, right eject, wrong-edge refusal, host close")
