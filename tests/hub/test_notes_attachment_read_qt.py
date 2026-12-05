import os
os.environ["QT_QPA_PLATFORM"]="offscreen"
from pathlib import Path
from PySide6.QtCore import QUrl,QPoint,Qt,QObject
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView,QQuickItem
from PySide6.QtTest import QTest
app=QGuiApplication([])
root=Path(__file__).resolve().parents[2]
view=QQuickView()
view.setResizeMode(QQuickView.ResizeMode.SizeRootObjectToView)
view.setSource(QUrl.fromLocalFile(str(root/"widgets/hub/NoteInteractiveRead.qml")))
assert view.status()==QQuickView.Status.Ready,[e.toString() for e in view.errors()]
item=view.rootObject()
token="![Diagram](asset:"+"a"*64+".svg)"
source="# Report\n"+token+"\n- [ ] Review\n- [x] Done"
item.setProperty("sourceBody",source)
item.setProperty("writable",True)
view.resize(400,400);view.show();QTest.qWait(100)
assert item.property("taskCount")==2
assert item.property("completedCount")==1
item.setProperty("attachmentPresentationEnabled",True)
QTest.qWait(100)
assert item.property("taskCount")==2
def walk(node):
    yield node
    for child in node.childItems():yield from walk(child)
tasks=[x for x in walk(item) if x.objectName()=="notesReadTask"]
assert len(tasks)==2
requests=[]
item.toggleRequested.connect(lambda expected,offset,checked:requests.append((expected,offset,checked)))
point=tasks[0].mapToScene(tasks[0].boundingRect().center()).toPoint()
QTest.mouseClick(view,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point)
QTest.qWait(50)
assert requests==[(source,source.index("[ ]")+1,True)],requests
assert item.property("sourceBody")==source
item.setProperty("sourceBody",source.replace("[ ]","[x]"))
QTest.qWait(50)
assert item.property("completedCount")==2
item.setProperty("attachmentPresentationEnabled",False)
QTest.qWait(50)
assert item.property("taskCount")==2
print("R1d3c actual READ component: native checkbox request, draft isolation and presentation switching PASS")

# Actual QML Image, not the separate QTextDocument fixture.
import base64,hashlib
from PySide6.QtGui import QImage,QColor
from PySide6.QtCore import QBuffer,QIODevice
svg=b'<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect x="0" y="0" width="10" height="10" fill="#ff0000"/></svg>'
png=QImage(10,10,QImage.Format.Format_RGB32);png.fill(QColor("#00ff00"))
buf=QBuffer();buf.open(QIODevice.OpenModeFlag.WriteOnly);assert png.save(buf,"PNG")
for kind,raw in (("svg",svg),("png",bytes(buf.data()))):
    ref="asset:"+hashlib.sha256(raw).hexdigest()+"."+kind
    item.setProperty("sourceBody","![Diagram]("+ref+")")
    item.setProperty("attachmentReceipts",{ref:{"ref":ref,"bytes":len(raw),"base64":base64.b64encode(raw).decode()}})
    item.setProperty("attachmentPresentationEnabled",True)
    for _ in range(40):
        QTest.qWait(50)
        images=[x for x in walk(item) if x.objectName()=="notesReadAttachmentImage"]
        if images and images[0].property("visible"):break
    assert len(images)==1 and images[0].property("visible"),kind
    assert images[0].property("height")>0
    item.setProperty("attachmentReceipts",{})
    QTest.qWait(100)
    assert not images[0].property("visible")
print("R1d3f actual QML PNG/SVG image readiness and missing receipt fallback PASS")
