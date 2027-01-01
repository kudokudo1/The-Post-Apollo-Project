"""Exact AppControl Credenza detail action: icon only, same owner/pointer."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt
from PySide6.QtGui import QGuiApplication,QAccessible
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest
root=Path(__file__).resolve().parents[2]
source=(root/"widgets/AppControlW.qml").read_text()
a=source.rfind("Repeater {",0,source.index("id: fileActionsRepeater"))
depth=0
for i in range(a+len("Repeater "),len(source)):
    if source[i]=="{":depth+=1
    elif source[i]=="}":
        depth-=1
        if depth==0:break
repeater=source[a:i+1]
qml=f"""import QtQuick
import "{(root/'components').as_uri()}"
Item {{
    id: scene;width:380;height:230
    property bool directory:false
    property int opens:0
    property int lastAction:-1
    Rectangle {{anchors.fill:parent;color:"#16051f"}}
    QtObject {{
        id:appControlWindow
        property bool detailFocused:false
        property bool keyboardActive:false
        property int selectedDetailActionIndex:-1
        function activateSelectedDetailAction() {{ scene.opens++;scene.lastAction=selectedDetailActionIndex; }}
    }}
    Item {{
        id:fileControlBody;x:25;y:15;width:330;height:210
        property var safeEntry:({{isDir:scene.directory}})
        Column {{width:parent.width;spacing:7;{repeater}}}
    }}
}}"""
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as t:
    f=Path(t)/"CredenzaOpen.qml";f.write_text(qml)
    view=QQuickView();view.setSource(QUrl.fromLocalFile(str(f)))
    assert view.status()==QQuickView.Ready,view.errors()
    view.show();QTest.qWait(200);pane=view.rootObject()
    def walk(i):
        yield i
        for c in i.childItems():yield from walk(c)
    def find(name,parent,visible=False):
        return next((i for i in walk(parent) if i.objectName()==name and (not visible or i.isVisible())),None)
    art=find("openKeyArtwork",pane,True);assert art
    control=find("openControlArtwork",pane,True);assert control
    button=control
    while button and not button.property("acceptedButtons"):button=button.parentItem()
    assert button and button.width()==330 and button.height()==36
    caption=find("openActionRenderedCaption",button)
    assert caption and caption.property("text")=="OPEN" and not caption.isVisible()
    assert art.property("horizontal") and art.property("artworkVariant")=="horizontal"
    assert QAccessible.queryAccessibleInterface(button).text(QAccessible.Text.Name)=="OPEN"
    result=art.grabToImage();QTest.qWait(100)
    image=result.image();assert not image.isNull() and any(image.pixelColor(x,y).alpha()>40 for x in range(image.width()) for y in range(image.height()))
    point=button.mapToScene(QPointF(button.width()/2,button.height()/2)).toPoint()
    QTest.mouseMove(view,point);QTest.qWait(50);assert button.property("hovered")
    QTest.mouseClick(view,Qt.LeftButton,Qt.NoModifier,point);QTest.qWait(50)
    assert pane.property("opens")==1 and pane.property("lastAction")==0
    pane.setProperty("directory",True);QTest.qWait(150)
    assert not find("openKeyArtwork",pane,True)
    visible_text={i.property("text") for i in walk(pane) if i.isVisible() and isinstance(i.property("text"),str)}
    assert "ENTER DIRECTORY" in visible_text and "OPEN TERMINAL HERE" in visible_text
print("APP_CONTROL_CREDENZA_ICON_ONLY_NATIVE_PASS exact OPEN owner, horizontal key without caption, directory and terminal labels retained")
