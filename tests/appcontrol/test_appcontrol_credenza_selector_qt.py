"""Exercise the actual selector/list geometry and scrollbar blocks with native Qt Quick.

The production AppControl host has many unrelated services. This focused
fixture takes the exact current control QML blocks from AppControlW; the
omitted provider/delegate is a disposable list, not a substitute scrollbar.
The full host pointer check lives in AppControlCredenzaNative.qml.
"""
import os
from pathlib import Path
import tempfile

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QPoint, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

ROOT = Path(__file__).resolve().parents[2]
source = (ROOT / "widgets/AppControlW.qml").read_text()
def block(marker, end, type_name):
    start = source.rfind(type_name + " {", 0, source.index("id: " + marker))
    stop = source.index(end, start)
    return source[start:stop].rstrip()
ornate = block("appsSelectorTitle", "                // THERMAL title:", "Row")
selector = block("fileViewSelector", "        // ========================================================\n        // REMOTE VIEW SELECTOR", "Rectangle")
rail = block("resultScrollTrack", "\n    }\n\n    // Per-action lock", "Rectangle")
list_head = block("resultList", "            model: appControlWindow.selectedModeIndex", "ListView")
assert 'name: "FILES", // stable internal mode identity' in source
assert 'displayName: "CREDENZA"' in source
assert 'text: modelData.displayName ?? modelData.name' in source
assert '? "FILE CONTROL"' not in source
assert '? "SHELF CONTROL"' in source
assert 'id: applicationControlTitle\n                        objectName: "appControlDetailModeHeading"' in source
# All four rail/header state masters preserve EVERY canonical dock path,
# transform, fill/stroke role and width. Only the original transparent margin
# crop and semantic ink differ; no separate simplified geometry can drift.
import re
shelf=(ROOT/"assets/shelf/shelf-s47.svg").read_text()
canonical=re.sub(r"#5B5FD4|#DCF3FA|#ED981A|#55CFCA|#C74EC7","#C74EC7",
    shelf.replace('viewBox="0 0 160 150"','viewBox="0 10 160 126"').replace(
        'Shelf S.47 dock-weight variant: preserve approved artwork and palette, tune strokes for the 48px image.',
        'AppControl: exact canonical Shelf S.47 paths, strokes and stars; existing compact viewBox and semantic monochrome state ink only.'))
assert (ROOT/"assets/icons/appcontrol-credenza.svg").read_text()==canonical
for suffix,ink in [("-pressed","#1B0623"),("-cyan","#55CFCA"),("-orange","#ED981A")]:
    assert (ROOT/f"assets/icons/appcontrol-credenza{suffix}.svg").read_text()==canonical.replace("#C74EC7",ink)
# Actual S.47 silhouettes (two separate concave stars plus cross).
assert "M14 37Q16 45 24 47" in canonical and "M143 72Q145 79 152 81" in canonical and "M140 29V37M136 33H144" in canonical
tone_line=source[source.index('tone: modeButton.isPressed ? "pressed"'):].split("}",1)[0].strip()

qml = """
import QtQuick
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import "../components"
import "appcontrol"
Rectangle {
    id: root
    width: 310; height: 610; color: Colors.dark
    property alias fileMode: appControlWindow.fileViewMode
    property alias selectedMode: appControlWindow.selectedModeIndex
    readonly property bool iconReady: credenzaIcon.status === Image.Ready
    property bool keyboardCursor: false
    property int activations: 0
    readonly property string actualTone: railIcon.tone
    readonly property bool railReady: railIcon.status === Image.Ready
    QtObject {
        id: appControlWindow
        property int selectedModeIndex: 2
        property int fileViewMode: 0
        property bool keyboardActive: false
        readonly property int fileViewBrowse: 0
        readonly property int fileViewSearch: 1
        readonly property int favoritesModeIndex: 0
        readonly property int appsModeIndex: 1
        readonly property int filesModeIndex: 2
        readonly property int runModeIndex: 3
        readonly property int windowsModeIndex: 4
        readonly property int remoteModeIndex: 5
        readonly property int thermalModeIndex: 6
        readonly property int killModeIndex: 7
        readonly property int systemModeIndex: 8
        function setFileViewMode(mode) { fileViewMode=mode }
        function fileBreadcrumbText() { return "SYNTHETIC // BROWSE" }
    }
    Rectangle { id: searchHeader; width: parent.width; height: 70; color: Colors.black
        Item { x:15; y:9; width:parent.width-30; height:22
            """ + ornate + """
        }
    }
    Item { id: favoritesModeSelector; height: 78 }
    Item { id: favoritesBottomSubmodes; height: 40 }
    Item { id: runPrefixSelector; height: 42 }
    Item { id: appLaunchSelector; height: 42 }
    Item { id: remoteViewSelector; height: 42 }
    Item { id: runListSelector; height: 42 }
    Item { id: appSourceSelector; height: 42 }
    Item { id: windowListSelector; height: 42 }
    Item { id: thermalViewSelector; height: 42 }
    Item { id: killHunterControls; property int topSelectorHeight: 42; property int bottomSelectorHeight: 40 }
""" + list_head + """
        model: 100
        delegate: Rectangle { width: resultList.width - 20; height: 50; color: index % 2 ? Colors.black : Colors.dark }
    }
""" + selector + "\n" + rail + """
    ModeButton {
        id: modeButton
        x: 90; y: 7; width: 80; height: 55
        objectName: "testRailButton"
        customArtwork: true
        readonly property bool isPressed: pressed
        readonly property bool isSelected: selected
        readonly property bool isHovered: hovered
        readonly property bool isRailCursor: root.keyboardCursor
        customPrimaryGlowSource: railIcon
        onTriggered: { selected = !selected; root.activations++ }
        AppControlCredenzaIcon {
            id: railIcon
            objectName: "testRailIcon"
            anchors.centerIn: parent
            """ + tone_line + """
        }
    }
    AppControlCredenzaIcon {
        id: credenzaIcon
        objectName: "testCredenzaIcon"
        x: 20; y: 20; width: 28; height: 26
    }
}
"""
app = QGuiApplication.instance() or QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="pa-credenza-qt-") as tmp:
    folder = Path(tmp)
    (folder / "widgets").mkdir()
    (folder / "assets").symlink_to(ROOT / "assets", target_is_directory=True)
    (folder / "components").symlink_to(ROOT / "components", target_is_directory=True)
    (folder / "widgets/appcontrol").symlink_to(ROOT / "widgets/appcontrol", target_is_directory=True)
    path = folder / "widgets/Witness.qml"
    path.write_text(qml)
    view = QQuickView()
    view.setResizeMode(QQuickView.SizeRootObjectToView)
    view.setSource(QUrl.fromLocalFile(str(path)))
    assert view.status() == QQuickView.Ready, [e.toString() for e in view.errors()]
    view.show()
    QTest.qWait(220)
    root = view.rootObject()
    # QObject children differ from scene descendants for Repeater delegates.
    def find(item, name):
        if item.objectName() == name:
            return item
        for child in item.childItems():
            hit = find(child, name)
            if hit is not None:
                return hit
        return None
    def item(name):
        value = find(root, name)
        assert value is not None, name
        return value
    sel = item("appControlFileViewSelector")
    row = item("appControlFileViewSelectorRow")
    search = item("appControlFileSearchModeButton")
    browse = item("appControlFileBrowseModeButton")
    track = item("appControlResultScrollTrack")
    handle = item("appControlResultScrollHandle")
    viewport = item("appControlResultList")
    icon = item("testCredenzaIcon")
    def absolute(obj, x, y):
        p = obj.mapToScene(QPoint(int(x), int(y)))
        return QPoint(round(p.x()), round(p.y()))
    def click(obj, x, y):
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, absolute(obj, x, y))
        QTest.qWait(70)
    for w, h in ((310, 610), (310, 820), (420, 820)):
        view.resize(w, h)
        QTest.qWait(100)
        assert abs(track.y() - (sel.y() + sel.height())) < .1
        title=item("appControlSelectorOrnateWords")
        ornaments=item("appControlSelectorOrnateTitle")
        assert title.property("text")=="CREDENZA" and ornaments.isVisible()
        assert "⋆" in item("appControlSelectorLeftOrnament").property("text")
        assert "⋆" in item("appControlSelectorRightOrnament").property("text")
        assert ornaments.width()<=ornaments.parentItem().width() and ornaments.x()>=0
        assert abs(viewport.y() - track.y() - 8) < .1
        assert abs(row.x() - 7) < .1
        assert abs(sel.width() - row.x() - search.x() - search.width() - 7) < .1
        assert track.isVisible()
        # Actual pointer adjacent to the formerly overlapped right border:
        # this coordinate is horizontally in the scroll rail, vertically above it.
        point = absolute(search, search.width()-3, search.height()/2)
        assert point.x() >= track.x() and point.y() < track.y()
        click(search, search.width()-3, search.height()/2)
        assert root.property("fileMode") == 1
        image = view.grabWindow()
        # Exact selector right edge remains magenta, rather than cyan rail.
        border = absolute(search, search.width()-1, search.height()/2)
        candidates = [image.pixelColor(border.x()+dx, border.y()) for dx in range(-2, 3)]
        magenta = [px for px in candidates if px.red() > 130 and px.blue() > px.green()+40]
        assert magenta, [px.name() for px in candidates]
        px = magenta[0]
        click(browse, browse.width()/2, browse.height()/2)
        assert root.property("fileMode") == 0
        # Track still jumps/drags only the actual ListView.
        click(track, track.width()/2, track.height()-2)
        assert viewport.property("contentY") > track.property("maxContentY")*.85
        QTest.mousePress(view, Qt.LeftButton, Qt.NoModifier, absolute(handle, handle.width()/2, handle.height()/2))
        QTest.mouseMove(view, absolute(track, track.width()/2, 1))
        QTest.mouseRelease(view, Qt.LeftButton, Qt.NoModifier, absolute(track, track.width()/2, 1))
        QTest.qWait(60)
        assert viewport.property("contentY") < track.property("maxContentY")*.15
        assert root.property("iconReady")
        ink = [image.pixelColor(x, y) for x in range(20,48) for y in range(20,46)]
        assert any(p.red()>130 and p.blue()>p.green()+40 for p in ink)
        print("ACTUAL_SELECTOR_RAIL_QT_PASS",w,h,track.y(),viewport.y(),px.name())
    # The real ModeButton pointer states select each artwork master without
    # touching the isolated default magenta top/detail header icon.
    rail_button=item("testRailButton")
    rail_icon=item("testRailIcon")
    def assert_tone(tone, expected):
        QTest.qWait(120)
        assert root.property("actualTone")==tone and root.property("railReady"), root.property("actualTone")
        shot=view.grabWindow()
        pt=absolute(rail_icon,0,0)
        # At least one actual ink pixel, rather than a merely assigned tone.
        rgb=[shot.pixelColor(pt.x()+x,pt.y()+y) for x in range(28) for y in range(26)]
        assert any(max(abs(a-b) for a,b in zip((p.red(),p.green(),p.blue()), expected))<=8 for p in rgb), (tone,expected)
        # Both original stars remain visible as distinct pixels outside the cabinet.
        if tone=="idle":
            for x,y in [(2,8),(25,14)]:
                neighbors=[shot.pixelColor(pt.x()+i,pt.y()+j) for i in range(max(0,x-1),min(28,x+2)) for j in range(max(0,y-1),min(26,y+2))]
                assert any(p.green()>120 and p.blue()>120 and p.red()<120 for p in neighbors),(x,y,[p.name() for p in neighbors])
    for w,h in ((310,610),(420,820)):
        view.resize(w,h);QTest.qWait(100)
        QTest.mouseMove(view,QPoint(250,15))
        assert rail_icon.width()==28 and rail_icon.height()==26
        assert_tone("idle",(85,207,202))
        root.setProperty("keyboardCursor",True)
        assert_tone("hover",(237,152,26))
        root.setProperty("keyboardCursor",False)
        p=absolute(rail_button,rail_button.width()/2,rail_button.height()/2)
        QTest.mouseMove(view,p)
        assert_tone("hover",(237,152,26))
        prior=root.property("activations")
        QTest.mousePress(view,Qt.LeftButton,Qt.NoModifier,p)
        assert_tone("pressed",(27,6,35))
        QTest.mouseRelease(view,Qt.LeftButton,Qt.NoModifier,p)
        assert root.property("activations")==prior+1
        assert_tone("selected",(199,78,199))
        QTest.mouseMove(view,QPoint(250,15))
        assert_tone("selected",(199,78,199))
        click(rail_button,rail_button.width()/2,rail_button.height()/2)
        assert root.property("activations")==prior+2
        QTest.mouseMove(view,QPoint(250,15));assert_tone("idle",(85,207,202))
    print("CREDENZA_ACTUAL_MODE_BUTTON_STARS_STATE_PASS")
    view.close()
