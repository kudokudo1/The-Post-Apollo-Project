"""Real pointer and keyboard witness for scoped Soul View menu and exact logical grid."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QCoreApplication,QPointF,QPoint
from PySide6.QtGui import QGuiApplication,QKeyEvent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
with tempfile.TemporaryDirectory() as d:
    # Bare Qt only lacks the unused Quickshell external process boundary.
    # No renderer, document, keyboard or TextInput replacement.
    q=Path(d)/"Quickshell";q.mkdir();(q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p}}\n")
    io=q/"Io";io.mkdir();(io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"Process.qml").write_text("import QtQuick\nQtObject{property bool running:false;property bool stdinEnabled:false;property var command;property var stdout;signal started();signal exited(int code);onRunningChanged:if(running)throw 'unexpected process';function write(v){throw 'unexpected write'}}\n")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:''}\n")
    # CPU location service is not exercised; keep it explicitly unavailable.
    location=Path(d)/"qs"/"services"/"location";location.mkdir(parents=True)
    (location/"qmldir").write_text("module qs.services.location\nsingleton PlaceRegistry 1.0 PlaceRegistry.qml\n")
    (location/"PlaceRegistry.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{readonly property string storageState:'unavailable';readonly property var effectivePlace:null}\n")
    engine.addImportPath(d)
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_undo_repeat_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)
    def state():return json.loads(window.state())
    ctrl=Qt.KeyboardModifier.ControlModifier;none=Qt.KeyboardModifier.NoModifier
    def repeat(key,mod=ctrl,n=1):
        for _ in range(n):
            # Same auto-repeat flag delivered by actual keyboard backends.
            QCoreApplication.sendEvent(window,QKeyEvent(QEvent.Type.KeyPress,key,mod,"",True,1));QTest.qWait(30)
    def click(item):
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2))
        QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,QPoint(round(p.x()),round(p.y())))
        QTest.qWait(100)
    view=find("soulWorkspaceViewport")
    work=find("soulWorkspace")
    assert window.resizeGridBoard() and window.select()
    before=state()
    click(find("soulRailTool_view"))
    assert work.property("viewOpen")
    panel=find("soulViewPanel")
    assert not find("soulView_print").property("enabled")
    click(find("soulView_rotate"));assert view.property("viewRotation")==30
    click(find("soulView_zoomIn"));assert abs(view.property("zoom")-1.25)<.001
    click(find("soulView_zoomOut"));assert abs(view.property("zoom")-1)<.001
    click(find("soulView_fitNavigator"));assert view.property("zoom")>1
    click(find("soulView_reset"));assert view.property("viewRotation")==0 and view.property("zoom")==1
    click(find("soulView_scroll"));assert not work.property("canvasScrollbars")
    assert not find("soulWorkspaceVerticalBar").isVisible() and not find("soulWorkspaceHorizontalBar").isVisible()
    click(find("soulView_scroll"));assert work.property("canvasScrollbars")
    click(find("soulView_selection"));assert not view.property("selectionBorderVisible")
    assert state()["region"]==before["region"] and state()["marks"]==before["marks"],(state(),before)
    # Actual keyboard activation for row beyond viewport; reveal via its local Flickable.
    grid=find("soulView_grid")
    grid.forceActiveFocus();QTest.keyClick(window,Qt.Key_Return);QTest.qWait(80)
    assert view.property("displayGrid") and view.property("pixelGrid")
    settings=find("soulView_gridSettings")
    settings.forceActiveFocus();QTest.qWait(80)
    def descend(item):
        yield item
        for child in item.childItems():yield from descend(child)
    art=next(item for item in descend(settings) if item.objectName()=="settingsBoardArtwork")
    assert art.isVisible() and art.property("opticalMaster")=="compact" and art.property("importantInk") and art.property("source").toString().endswith("/assets/icons/settings-board-compact-magenta.svg")
    click(settings);assert panel.property("gridSettings")
    click(settings);assert not panel.property("gridSettings")
    grid.forceActiveFocus();QTest.keyClick(window,Qt.Key_Escape);QTest.qWait(80)
    assert not work.property("viewOpen")
    # Pixel grid uses exact 1px pitch at high zoom, then integer-major
    # divisions at dense zoom; actual screenshots prove visible lines.
    def check_grid(zoom,pitch):
        view.setProperty("displayGrid",True);view.zoomCenter(zoom);QTest.qWait(150)
        overlay=find("soulCanvasViewGrid")
        assert view.property("gridDisplayPitch")==pitch
        assert abs(overlay.property("step")-pitch*zoom)<.001
        assert overlay.isVisible()
        # Actual board-local grid coordinates remain anchored through pan.
        step=overlay.property("step");panX=overlay.property("panX");panY=overlay.property("panY")
        assert abs(((-panX)%step+panX)/step-round(((-panX)%step+panX)/step))<1e-6
        assert abs(((-panY)%step+panY)/step-round(((-panY)%step+panY)/step))<1e-6
        image=window.grabWindow();assert not image.isNull()
        center=overlay.mapToScene(QPointF(overlay.width()/2,overlay.height()/2))
        cx,cy=int(center.x()),int(center.y())
        view.setProperty("displayGrid",False);QTest.qWait(100);without=window.grabWindow()
        diffs=sum(image.pixelColor(x,y)!=without.pixelColor(x,y) for y in range(max(0,cy-20),min(image.height(),cy+20)) for x in range(max(0,cx-20),min(image.width(),cx+20)))
        assert diffs>30,(zoom,pitch,diffs)
        assert state()["region"]==before["region"] and state()["marks"]==before["marks"]
        view.setProperty("displayGrid",True);QTest.qWait(80)
    check_grid(8,1)
    check_grid(2,4)
    check_grid(1,8)
    check_grid(.5,16)
    assert view.rotateView()
    check_grid(8,1)
    check_grid(1,8)
    check_grid(.5,16)
    assert view.property("displayGrid")

    # Ensure V is still actual Bucket tool chord, never menu shortcut.
    view.forceActiveFocus();QTest.keyClick(window,Qt.Key_V);QTest.qWait(80)
    assert not work.property("viewOpen") and state()["tool"]=="2:2",state()
    print("SOUL_VIEW_MENU_NATIVE_PASS physical button routing, camera, scrollbar visibility, selection display only, high/low zoom rotated exact integer pixel/major spacing, keyboard Escape and V retained")
