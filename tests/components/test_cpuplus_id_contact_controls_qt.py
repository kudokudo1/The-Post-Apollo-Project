#!/usr/bin/env python3
"""Actual ID rail artwork and actual mounted editor action blocks; synthetic owners only."""
import os
from pathlib import Path
import tempfile
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPoint,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
def read(path):return (ROOT/path).read_text()
def block(source,start):
    at=source.index(start);at=source.index("{",at);level=0
    begin=source.rfind("\n",0,at)+1
    for i in range(at,len(source)):
        if source[i]=="{":level+=1
        elif source[i]=="}":
            level-=1
            if level==0:return source[begin:i+1]
    raise AssertionError(start)
cpu=read("widgets/CpuPlusW.qml")
detail=read("widgets/cpuplus/CpuPlusIdDetailsEditor.qml")
pane=read("widgets/cpuplus/CpuPlusIdManagementPane.qml")
account=read("widgets/cpuplus/CpuPlusIdAccountEditor.qml")
org=read("widgets/cpuplus/CpuPlusIdOrganizationLinksEditor.qml")
art=block(cpu,'NetworkSatelliteIcon {\n                                    objectName: "cpuPlusIdContactArtwork"').replace("sourceComponent: ","",1)
grids=[]
for name in ("idSaveName","idSaveContact"):
    index=detail.index('objectName: "'+name+'"')
    grids.append(block(detail[detail.rfind("Grid {",0,index):],"Grid {"))
remove=block(pane,"ActionButton {\n                            id: removeButton")
acct=block(account,'SaveButton {\n                objectName: "idSaveAccountName"')
assert "DaggerGlyph.cross" in remove and "pane.armRemove(" in remove
assert "SocialIdentityStore.removeIdentity(removeArmedId)" in pane
assert '"CONFIRM UNLINK" : "UNLINK"' in org
assert 'label: "CANCEL UNLINK"\n                labelPixelSize: 9\n                accentColor: Colors.red' in org
qml=f'''import QtQuick
import "{(ROOT/"components").as_uri()}"
import "{(ROOT/"components/DaggerGlyph.js").as_uri()}" as DaggerGlyph
Item {{
  id:root
  width:430;height:510
  property int selections:0
  property int saves:0
  property int arms:0
  property bool admitted:true
  property real railWidth:35
  property real bayWidth:140
  Rectangle {{anchors.fill: parent;color:"#16051f"}}
  ModeButton {{
    id:modeButton
    objectName:"idModeHarness"
    width:root.railWidth;height:58;x:10;y:10
    selected: root.selections>0
    customArtwork:true;bordered:true
    readonly property bool isHovered:hovered
    readonly property bool isSelected:selected
    readonly property bool isPressed:pressed
    readonly property color contentColor:primaryColor
    onTriggered:root.selections++
    Item {{
      id:modeIconSlot;anchors.horizontalCenter:parent.horizontalCenter;y:2
      width:parent.width;height:29
      {art}
    }}
  }}
  QtObject {{ id:nameField;property string text:"Draft" }}
  QtObject {{ id:emailField;property string text:"draft@example.invalid" }}
  QtObject {{ id:phoneField;property string text:"123" }}
  QtObject {{ id:labelField;property string text:"Draft account" }}
  QtObject {{
     id:detailsEditor;property bool canRename:root.admitted;property bool canSaveContact:root.admitted
     property string pendingRenameId:"";property string pendingContactId:""
     property var inspectedIdentity:({{name:"Original"}});property var contactRecord:({{email:"",phone:""}})
     property string renameFeedback:"";property string contactFeedback:""
     function saveName(){{root.saves++;pendingRenameId="test"}}
     function saveContact(){{root.saves++;pendingContactId="test"}}
  }}
  QtObject {{
     id:accountEditor;property string selectedAccountId:"";property bool canEdit:root.admitted
     property string pendingAction:""
     function saveAccountName(){{root.saves++;pendingAction="test"}}
  }}
  QtObject {{
     id:pane;property var snapshot:({{writable:root.admitted}})
     property var identities:[1,2];property bool creatingId:false;property bool creationPending:false
     property string pendingRemoveId:""
     function armRemove(id,name){{if(id==="test"&&name==="Original")root.arms++}}
  }}
  Column {{
    x:10;y:85;width:root.bayWidth;spacing:10
    {grids[0]}
    {grids[1]}
    {acct}
    Item {{
      id:idRow;width:parent.width;height:39
      property var modelData:({{id:"test",name:"Original"}})
      {remove}
    }}
  }}
}}
'''
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as scratch:
    f=Path(scratch)/"IdControls.qml";f.write_text(qml)
    view=QQuickView();view.setSource(QUrl.fromLocalFile(str(f)))
    assert view.status()==QQuickView.Status.Ready,view.errors()
    view.show();QTest.qWait(180);root=view.rootObject()
    def walk(i):
        yield i
        for c in i.childItems():yield from walk(c)
    def obj(name):return next(i for i in walk(root) if i.objectName()==name)
    def point(item):return item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
    def click(item):QTest.mouseClick(view,Qt.LeftButton,pos=point(item));QTest.qWait(70)
    def hover(item):QTest.mouseMove(view,point(item));QTest.qWait(90)
    rail=obj("idModeHarness");artwork=obj("cpuPlusIdContactArtwork")
    for width in (35,92):
        root.setProperty("railWidth",width);root.setProperty("selections",0)
        QTest.mouseMove(view,QPoint(400,20));QTest.qWait(90)
        assert artwork.property("coreOutlineStar") and artwork.property("stateName")=="medium"
        assert artwork.width()*artwork.scale()<=width-4+.01
        assert artwork.height()*artwork.scale()<=29.01
        grab=artwork.grabToImage();QTest.qWait(80);image=grab.image()
        assert not image.isNull()
        assert sum(image.pixelColor(x,y).alpha()>40 for y in range(image.height()) for x in range(image.width()))>18
        hover(rail);assert rail.property("hovered") and artwork.property("overrideInk")
        QTest.mousePress(view,Qt.LeftButton,pos=point(rail));QTest.qWait(60);assert rail.property("pressed")
        QTest.mouseRelease(view,Qt.LeftButton,pos=point(rail));QTest.qWait(80)
        assert root.property("selections")==1 and rail.property("selected")
    for width in (140,260):
        root.setProperty("bayWidth",width);QTest.qWait(100)
        for name in ("idSaveName","idSaveContact","idSaveAccountName"):
            b=obj(name);caption=next(i for i in walk(b) if i.objectName()=="saveActionCaption")
            assert not caption.isVisible() and b.property("compactIconOnly"),(name,width)
            assert b.property("actionCaption") in ("SAVE NAME","SAVE CONTACT","+ ACCOUNT NAME")
            art=next(i for i in walk(b) if i.objectName()=="saveButtonCardArtwork")
            assert art.isVisible() and art.property("artworkReady")
            pos=art.mapToItem(b,QPointF(art.width()/2,art.height()/2))
            assert abs(pos.x()-b.width()/2)<1 and abs(pos.y()-b.height()/2)<1
            grab=art.grabToImage();QTest.qWait(70);im=grab.image()
            assert not im.isNull() and sum(im.pixelColor(x,y).alpha()>40 for x in range(im.width()) for y in range(im.height()))>15
            if b.property("available"):
                hover(b);assert b.property("fillColor").name()=="#f2be4e"
    b=obj("idSaveName");hover(b);before=root.property("saves")
    click(b);assert root.property("saves")==before+1 and not b.property("available")
    click(b);assert root.property("saves")==before+1
    b=obj("idSaveContact");click(b);assert root.property("saves")==before+2
    b=obj("idSaveAccountName");click(b);assert root.property("saves")==before+3
    cancel=[i for i in walk(root) if i.property("label")=="CANCEL"]
    assert len(cancel)==2 and all(i.property("redActionFace") for i in cancel)
    remove=next(i for i in walk(root) if i.property("label")=="\u0f12\ufe0e")
    assert remove.property("destructive") and remove.property("redActionFace")
    click(remove);assert root.property("arms")==1
    root.setProperty("admitted",False);QTest.qWait(60);click(remove);assert root.property("arms")==1
print("ID_CONTACT_CONTROLS_NATIVE_PASS actual rail artwork + actual extracted owner controls, compact/wide, real hover/press/selection, exact synthetic callbacks and blocked repeats")
