"""Native local focus routing after open, idle selector, header fallback and text."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QCoreApplication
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_shortcut_focus_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)


    def state():return json.loads(window.state())
    view=find("soulWorkspaceViewport")
    assert view.hasActiveFocus(),"auto-open work area did not focus"
    thickness=find("soulStrokeFader_thickness");opacity=find("soulStrokeFader_opacity")
    assert thickness.property("maximumValue")==200 and thickness.property("currentValue")==10,(state(),thickness.property("maximumValue"),thickness.property("currentValue"))
    assert opacity.property("maximumValue")==100 and opacity.property("currentValue")==100
    assert thickness.property("verticalTrackPaint") is None and opacity.property("verticalTrackPaint") is not None
    for key,tool in [(Qt.Key_P,"1:1"),(Qt.Key_B,"1:2"),(Qt.Key_B,"1:5"),(Qt.Key_E,"1:3"),(Qt.Key_G,"2:3"),(Qt.Key_V,"2:2"),(Qt.Key_T,"3:2"),(Qt.Key_U,"3:1"),(Qt.Key_U,"3:4"),(Qt.Key_W,"2:1"),(Qt.Key_M,"2:0"),(Qt.Key_H,"3:6")]:
        QTest.keyClick(window,key);QTest.qWait(25);assert state()["tool"]==tool,(key,state())
        if tool=="1:1":assert thickness.property("maximumValue")==1000 and thickness.property("currentValue")==10
    # Clicking an actual idle fader must not make ordinary shortcuts inert.
    from PySide6.QtCore import QPointF
    fader=find("soulStrokeFader_thickness")
    fader.forceActiveFocus();QTest.qWait(50)
    assert fader.hasActiveFocus()
    QTest.keyClick(window,Qt.Key_P);assert state()["tool"]=="1:1"
    # Full-window header fallback is intentionally scoped to this window.
    find("soulTestHeader").forceActiveFocus();QTest.keyClick(window,Qt.Key_B);assert state()["tool"]=="1:2"
    window.setHelp(True);QTest.qWait(50)
    QTest.keyClick(window,Qt.Key_P);assert state()["tool"]=="1:2"
    window.setHelp(False);QTest.qWait(80)
    assert view.hasActiveFocus()
    QTest.keyClick(window,Qt.Key_P);assert state()["tool"]=="1:1"
    # Existing real editable Hotkeys action and close should round-trip even
    # while the Help Loader is creating its page in this event turn.
    QTest.keyClick(window,Qt.Key_Slash,Qt.ControlModifier|Qt.ShiftModifier)
    QTest.qWait(150)
    assert state()["help"] and find("soulHelpPanel").property("page")=="hotkeys"
    editor=find("soulHotkeysPage")
    editor.beginCapture("open-hotkeys")
    QTest.keyClick(window,Qt.Key_Escape);QTest.qWait(80)
    assert state()["help"] and not editor.property("capturing"),"capture cancellation must not dismiss Help"
    editor.beginCapture("open-hotkeys")
    assert find("soulHotkeyCaptureFocus").hasActiveFocus()
    QTest.keyClick(window,Qt.Key_O,Qt.ControlModifier)
    QTest.qWait(75)
    window.setHelp(False);QTest.qWait(75)
    assert view.hasActiveFocus()
    QTest.keyClick(window,Qt.Key_O,Qt.ControlModifier)
    QTest.qWait(75)
    assert state()["help"]
    window.resetHotkeys();window.setHelp(False);QTest.qWait(75)
    QTest.keyClick(window,Qt.Key_Slash,Qt.ControlModifier|Qt.ShiftModifier)
    # This intentionally has no settle wait, like the failed hosted phase 7.
    QTest.keyClick(window,Qt.Key_Escape)
    QTest.qWait(150)
    assert not state()["help"], ("Escape failed to dismiss Hotkeys",state(),window.activeFocusItem().objectName())
    assert view.hasActiveFocus()
    text=find("eyedropperText");text.forceActiveFocus()
    for key in [Qt.Key_P,Qt.Key_B,Qt.Key_I,Qt.Key_H,Qt.Key_W]:QTest.keyClick(window,key)
    assert text.property("text")=="pbihw" and state()["tool"]=="1:1"
    # Native independent scroll thumb travel at compact workspace dimensions.
    window.resize(580,420);QTest.qWait(250)
    for name,horiz in [("soulWorkspaceVerticalBar",False),("soulWorkspaceHorizontalBar",True)]:
        bar=find(name)
        start_track=bar.mapToScene(QPointF(1 if horiz else bar.width()/2,bar.height()/2 if horiz else 1)).toPoint()
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,start_track);QTest.qWait(80)
        h=json.loads(window.scrollHandle(name));at=QPointF(h["sx"],h["sy"]).toPoint()
        end=at+type(at)(20 if horiz else 0,0 if horiz else 20)
        QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,at)
        QTest.mouseMove(window,at+type(at)(8 if horiz else 0,0 if horiz else 8),30)
        QTest.mouseMove(window,end,60);QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,end);QTest.qWait(80)
        h=json.loads(window.scrollHandle(name));print("SCROLL_WITNESS",name,h,view.property("contentX"),view.property("contentY"))
        assert abs(h["x" if horiz else "y"]-20)<2,(name,h)
    window.resize(1120,790);QTest.qWait(150)
    # Independent actual pointer drag into the first pane slot of snap rail.
    window.prepareRail();QTest.qWait(100)
    arr=json.loads(window.arrowWitness())
    assert 9<=arr["ow"]<=arr["w"]-2+.01 and 7<=arr["oh"]<=arr["h"]-4+.01,arr
    assert min(abs(arr["ow"]-(arr["w"]-2)),abs(arr["oh"]-(arr["h"]-4)))<.01,arr
    print("ARROW_WITNESS",arr)
    grip=find("soulPanePlacementGrip_3");rail=find("soulRail_upper-2")
    start=grip.mapToScene(QPointF(grip.width()/2,grip.height()/2)).toPoint()
    end=rail.mapToScene(QPointF(rail.width()*.85,rail.height()/2)).toPoint()
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,start)
    QTest.mouseMove(window,start+type(start)(8,0),35);QTest.mouseMove(window,end,80)
    QTest.qWait(80)
    held=json.loads(window.placementState())
    assert held["kind"]=="pane" and held["preview"]["railId"]=="upper-2" and held["rail"]!="upper-2",held
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,end);QTest.qWait(120)
    after=json.loads(window.placementState());assert after["rail"]=="upper-2" and not after["kind"],after
    pane=find("soulNumberedPane_3")
    assert abs(pane.width()-held["preview"]["width"])<1,(pane.width(),held)
    print("SOUL_FIRST_RAIL_PLACEMENT_NATIVE_PASS actual held preview and exact committed width")
    assert window.setSkySettings();QTest.qWait(150)
    assert json.loads(window.skyState())=={"settings":True,"visible":True,"reader":False,"mode":"random"},window.skyState()
    window.closeSkySettings();QTest.qWait(100)
    assert json.loads(window.skyState())=={"settings":False,"visible":False,"reader":False,"mode":"grid"},window.skyState()
    print("SOUL_SKY_VISIBLE_OWNER_PASS inset setting procedural canvas and no hidden astronomical reader")
    print("SOUL_SHORTCUT_FOCUS_NATIVE_PASS opening focus, actual tool defaults/cycles, idle fader, header, overlay recovery, text")
