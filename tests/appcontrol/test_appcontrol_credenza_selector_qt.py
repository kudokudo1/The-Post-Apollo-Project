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
selector = block("fileViewSelector", "        // ========================================================\n        // REMOTE VIEW SELECTOR", "Rectangle")
rail = block("resultScrollTrack", "\n    }\n\n    // Per-action lock", "Rectangle")
list_head = block("resultList", "            model: appControlWindow.selectedModeIndex", "ListView")
assert 'name: "FILES", // stable internal mode identity' in source
assert 'displayName: "CREDENZA"' in source
assert 'text: modelData.displayName ?? modelData.name' in source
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
    Rectangle { id: searchHeader; width: parent.width; height: 70; color: Colors.black }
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
    view.close()
