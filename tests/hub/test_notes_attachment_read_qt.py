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

# R2e.1: exercise actual visual caption/removal controls without storage.
view.resize(440,720)
item.setProperty("sourceBody",token)
item.setProperty("attachmentReceipts",{})
item.setProperty("imageEditingEnabled",True)
item.setProperty("writable",True)
QTest.qWait(100)
def control(name):
    found=[x for x in walk(item) if x.objectName()==name]
    assert len(found)==1,(name,len(found))
    return found[0]
def click(name):
    obj=control(name)
    assert obj.property("enabled") and obj.property("visible"),name
    point=obj.mapToScene(obj.boundingRect().center()).toPoint()
    QTest.mouseClick(view,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point)
    QTest.qWait(50)
edits=[]
item.attachmentEditRequested.connect(lambda *args:edits.append(args))
caption=control("notesImageCaptionInput")
caption.forceActiveFocus()
QTest.qWait(30)
assert item.property("imageTextFocus")
caption.setProperty("text","New caption")
click("notesImageCaptionApply")
assert edits==[(token,0,len(token), "asset:"+"a"*64+".svg","caption","New caption")],edits
assert item.property("sourceBody")==token
click("notesImageRemove")
assert len(edits)==1
assert control("notesImageRemove").property("text")=="CONFIRM REMOVE"
item.setProperty("writable",False)
QTest.qWait(50)
assert not control("notesImageRemove").property("enabled")
item.setProperty("writable",True)
QTest.qWait(50)
assert control("notesImageRemove").property("text")=="REMOVE"
click("notesImageRemove")
assert len(edits)==1
click("notesImageRemove")
assert edits[-1]==(token,0,len(token),"asset:"+"a"*64+".svg","remove","")
assert len(edits)==2 and item.property("sourceBody")==token
item.setProperty("imageEditingEnabled",False)
QTest.qWait(50)
assert not control("notesImageRemove").property("visible")
print("R2e.1 native caption focus, exact edit requests, two-click removal, permission reset and read-only projection PASS")

# R2e.2: actual geometry and edit requests for saved layout metadata.
ref="asset:"+hashlib.sha256(svg).hexdigest()+".svg"
layout_source='![Diagram]('+ref+' "pa-layout:50:right")'
item.setProperty("sourceBody",layout_source)
item.setProperty("attachmentReceipts",{ref:{"ref":ref,"bytes":len(svg),"base64":base64.b64encode(svg).decode()}})
item.setProperty("imageEditingEnabled",True)
item.setProperty("writable",True)
for _ in range(40):
    QTest.qWait(50)
    image=control("notesReadAttachmentImage")
    if image.property("visible"):break
assert image.property("visible")
assert abs(image.width()-image.parentItem().width()/2)<1
assert abs(image.x()-image.parentItem().width()/2)<1
assert abs(image.height()-image.width())<1
assert control("notesImageWidth50").property("highlighted")
assert control("notesImageAlignright").property("highlighted")
edits.clear()
click("notesImageWidth25")
assert edits==[(layout_source,0,len(layout_source),ref,"layout","25:right")],edits
click("notesImageAlignleft")
assert edits[-1]==(layout_source,0,len(layout_source),ref,"layout","50:left")
assert item.property("sourceBody")==layout_source
item.setProperty("sourceBody",layout_source.replace("50:right","25:left"))
QTest.qWait(100)
image=control("notesReadAttachmentImage")
assert abs(image.width()-image.parentItem().width()/4)<1
assert abs(image.x())<1
print("R2e.2 native proportional image geometry and layout edit requests PASS")

# R2e.3: actual native move controls and boundary eligibility.
move_source="Before paragraph\n\n"+layout_source.replace("50:right","25:left")+"\n\nAfter paragraph"
item.setProperty("sourceBody",move_source)
view.resize(500,900)
QTest.qWait(150)
edits.clear()
click("notesImageMoveup")
assert edits==[(move_source,move_source.index("!["),move_source.index("\n\nAfter"),ref,"move","up")],edits
assert item.property("sourceBody")==move_source
click("notesImageMovedown")
assert edits[-1][-2:]==("move","down")
first=layout_source.replace("50:right","25:left")+"\n\nBefore paragraph\n\nAfter paragraph"
item.setProperty("sourceBody",first)
QTest.qWait(100)
assert not control("notesImageMoveup").property("enabled")
assert control("notesImageMovedown").property("enabled")
item.setProperty("sourceBody","    indented\n\n"+first)
QTest.qWait(100)
assert not control("notesImageMoveup").property("enabled")
assert not control("notesImageMovedown").property("enabled")
print("R2e.3 native movement controls, exact draft request and disabled unsafe boundaries PASS")

# Visual editor: a single text section followed by a protected image.
visual_source="Before paragraph\n\n"+layout_source
item.setProperty("sourceBody",visual_source)
item.setProperty("textEditingEnabled",True)
QTest.qWait(100)
text_edits=[]
item.textEditRequested.connect(lambda *args:text_edits.append(args))
click("notesTextSectionEdit")
assert item.property("sectionOpen")
assert item.property("imageTextFocus")
assert not control("notesImageRemove").property("enabled")
control("notesTextSectionInput").setProperty("text","Changed paragraph\n\n")
click("notesTextSectionApply")
assert text_edits==[(visual_source,0,visual_source.index("!["),"Changed paragraph\n\n")],text_edits
assert not item.property("sectionOpen")
assert item.property("sourceBody")==visual_source
click("notesTextSectionEdit")
control("notesTextSectionInput").setProperty("text","Discard this")
click("notesTextSectionCancel")
assert len(text_edits)==1 and not item.property("sectionOpen")
click("notesTextSectionEdit")
item.setProperty("sourceBody","External change\n\n"+layout_source)
QTest.qWait(100)
assert not item.property("sectionOpen")
assert len(text_edits)==1
print("R2e.4 native visual text apply/cancel, exact request and stale context reset PASS")

# Direct pointer gestures: one request on release; no source mutation.
from PySide6.QtCore import QPoint
item.setProperty("textEditingEnabled",False)
gesture_source="# Heading\n\n"+layout_source+"\n\nAfter"
item.setProperty("sourceBody",gesture_source)
item.setProperty("contentY",0)
view.resize(600,1100)
QTest.qWait(150)
assert control("notesImageMoveup").property("enabled")
def drag(name,dx,dy):
    obj=control(name)
    assert obj.property("visible")
    p=obj.mapToScene(obj.boundingRect().center()).toPoint()
    QTest.mousePress(view,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,p)
    QTest.mouseMove(view,p+QPoint(dx,dy),50)
    QTest.mouseRelease(view,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,p+QPoint(dx,dy))
    QTest.qWait(50)
edits.clear()
drag("notesImageDragGrip",0,-40)
assert len(edits)==1 and edits[-1][-2:]==("move","up"),edits
assert item.property("sourceBody")==gesture_source
edits.clear()
drag("notesImageResizeGrip",-150,0)
assert len(edits)==1 and edits[-1][-2:]==("layout","75:right"),edits
assert item.property("sourceBody")==gesture_source
print("R2e placement native drag and resize release-only requests PASS")

# Final display qualification: 32 occurrences of a large, highly compressed
# image must retain only preview-sized pixels, not original-sized textures.
large=QImage(4096,2048,QImage.Format.Format_RGB32)
large.fill(QColor("#2878c8"))
large_buffer=QBuffer();large_buffer.open(QIODevice.OpenModeFlag.WriteOnly)
assert large.save(large_buffer,"PNG")
raw=bytes(large_buffer.data())
assert len(raw)<2097152
large_ref="asset:"+hashlib.sha256(raw).hexdigest()+".png"
item.setProperty("imageEditingEnabled",False)
item.setProperty("textEditingEnabled",False)
item.setProperty("sourceBody","\n\n".join(["![Large]("+large_ref+")"]*32))
item.setProperty("attachmentReceipts",{large_ref:{"ref":large_ref,"bytes":len(raw),"base64":base64.b64encode(raw).decode()}})
for _ in range(160):
    QTest.qWait(50)
    previews=[x for x in walk(item) if x.objectName()=="notesReadAttachmentImage"]
    if len(previews)==32 and all(x.property("visible") for x in previews):break
assert len(previews)==32 and all(x.property("visible") for x in previews)
for image in previews:
    size=image.property("sourceSize")
    assert 0<size.width()<=640 and 0<size.height()<=640,size
    # Retain the 2:1 source ratio, not a stretched square preview.
    assert abs(image.height()-min(320,image.width()/2))<1
item.setProperty("attachmentReceipts",{})
QTest.qWait(100)
assert not any(x.property("visible") for x in previews)
item.setProperty("sourceBody","")
QTest.qWait(100)
assert not [x for x in walk(item) if x.objectName()=="notesReadAttachmentImage"]
print("R2 final: 32 large-image preview occurrences, aspect ratio and detached source release PASS")

# Check portrait and all admitted rectangular SVG dimension forms.
for kind,raw,w,h in [
    ("png",raw,4096,2048),
    ("svg",b'<svg xmlns="http://www.w3.org/2000/svg" width="100px" height="200px"><rect width="100" height="200" fill="#00D8D8"/></svg>',100,200),
    ("svg",b'<?xml version="1.0" encoding="UTF-8"?>\n<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 800 200"><rect width="800" height="200" fill="#00D8D8"/></svg>',800,200),
]:
    ref="asset:"+hashlib.sha256(raw).hexdigest()+"."+kind
    item.setProperty("sourceBody","![Ratio]("+ref+")")
    item.setProperty("attachmentReceipts",{ref:{"ref":ref,"bytes":len(raw),"base64":base64.b64encode(raw).decode()}})
    for _ in range(80):
        QTest.qWait(50)
        preview=control("notesReadAttachmentImage")
        if preview.property("visible"):break
    assert preview.property("visible"),kind
    size=preview.property("sourceSize")
    scale=min(1,640/max(w,h))
    assert (size.width(),size.height())==(round(w*scale),round(h*scale)),size
    assert abs(preview.height()-min(320,preview.width()*h/w))<1
    assert abs(preview.property("paintedWidth")/preview.property("paintedHeight")-w/h)<0.02
print("R2 final: bounded rectangular PNG and SVG preview dimensions and painted aspect ratio PASS")
