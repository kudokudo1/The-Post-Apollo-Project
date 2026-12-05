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
