"""Native exact Open actions using existing Git keyboard, Hospital and message owners."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QPointF,Qt,QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine,QQmlProperty
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
repo=Path(__file__).resolve().parents[2]
with tempfile.TemporaryDirectory() as temp:
    module=Path(temp)/"Quickshell";module.mkdir()
    (module/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (module/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {}\n")
    (Path(temp)/"qs").symlink_to(repo,target_is_directory=True)
    engine.addImportPath(temp)
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("open_key_specialized_harness.qml"))))
    assert engine.rootObjects()
    window=engine.rootObjects()[0];QTest.qWait(350)
    def walk(item):
        yield item
        for child in item.childItems():yield from walk(child)
    def find(name,parent=window.contentItem()):
        return next(i for i in walk(parent) if i.objectName()==name)
    def variant(value):return value.toVariant() if hasattr(value,"toVariant") else value
    def art(parent):return [i for i in walk(parent) if i.objectName()=="openKeyArtwork" and i.isVisible()]
    def click(item):
        pos=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
        QTest.mouseMove(window,pos);QTest.qWait(40)
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos);QTest.qWait(60)
    hospital=find("hospitalOpen")
    assert art(hospital) and QQmlProperty.read(hospital,"border.color").name()=="#ed981a"
    assert find("openActionRenderedCaption",hospital).property("text")=="OPEN ROOM"
    assert hospital.property("label")=="OPEN ROOM"
    click(hospital);assert window.property("hospitalActions")==1
    click(find("hospitalDisabled"));assert window.property("hospitalActions")==1
    assert not art(find("hospitalOrdinary"))
    git=find("actualGitWork")
    buttons=[i for i in walk(git) if i.property("label")=="OPEN" and i.isVisible()]
    action=next(i for i in buttons if i.property("openKey"))
    status=next(i for i in buttons if not i.property("openKey"))
    assert art(action) and not art(status)
    assert find("openActionRenderedCaption",action).isVisible()
    assert find("openActionRenderedCaption",action).property("text")=="OPEN"
    assert art(action)[0].property("horizontal")
    assert QQmlProperty.read(action,"border.color").name()=="#ed981a"
    click(action);assert window.property("issueActions")==1 and action.property("keyboardSelected")
    assert variant(window.property("openedRow"))["number"]==42
    # Existing registered keyboard owner calls the same exact signal;
    # changing only its artwork must not introduce a second handler.
    action.triggered.emit();QTest.qWait(35);assert window.property("issueActions")==2
    feed=find("actualFeed")
    actions=[i for i in walk(feed) if i.property("openKey") and i.isVisible()]
    assert len(actions)==2 and all(art(i) for i in actions)
    assert {find("openActionRenderedCaption",i).property("text").upper() for i in actions}=={"OPEN FILE","OPEN DIFF"}
    for action in actions:
        click(action)
        assert window.property("lastAction") in ("OPEN_FILE","OPEN_DIFF")
    assert {variant(i.property("modelData"))["action"] for i in actions}=={"OPEN_FILE","OPEN_DIFF"}
    file=next(i for i in actions if variant(i.property("modelData"))["action"]=="OPEN_FILE")
    click(file);assert window.property("lastValue")=="fixture.qml"
    if os.environ.get("PA_OPEN_SPECIALIZED_SCREENSHOT"):window.grabWindow().save(os.environ["PA_OPEN_SPECIALIZED_SCREENSHOT"])
    print("OPEN_SPECIALIZED_NATIVE_PASS Hospital exact action and disabled state; Git pointer/keyboard and status filter; message file/diff exact action and payload")
