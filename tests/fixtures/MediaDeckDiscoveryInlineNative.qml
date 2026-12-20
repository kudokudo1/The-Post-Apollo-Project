import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: root
    property int phase: 0
    property int turns: 0
    property bool dispatching: false
    property string baseCatalog
    property string baseMode
    property var chrome
    property var display
    property var key
    property var bezel
    property rect bounds
    TestEvent { id: pointer }
    MediaDeckW {
        id: deck
        menuOpen: true
        selectedOutput: Quickshell.screens[0]
        panelLeftMargin: 255
        panelWidth: Number(Quickshell.env("PA_DISCOVERY_WIDTH"))
        splitHifiPlayers: false
        anchors.top: true
        anchors.left: true
    }
    function find(parent, name) {
        if (!parent) return null;
        if (parent.objectName === name) return parent;
        for (const child of parent.children ?? []) {
            const match = find(child, name);
            if (match) return match;
        }
        return null;
    }
    function named(name) { return find(deck.contentItem, name); }
    function click(name) {
        const item = named(name);
        if (!item?.visible) return false;
        dispatching = true;
        try { return pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0); }
        finally { dispatching = false; }
    }
    function fail(text) { console.error("DISCOVERY_INLINE_FAIL " + phase + " " + text); Qt.exit(1); }
    Timer {
        interval: 135
        repeat: true
        running: true
        onTriggered: {
            if (root.dispatching) return;
            const pane = root.named("mediaDeckDiscoveryPane");
            const header = root.named("mediaDeckDiscoveryHeader");
            const field = root.named("mediaDeckDiscoveryQuery");
            const shade = root.named("mediaDeckSearchPowerShade");
            if (++root.turns > 80) { root.fail("timeout " + (pane?.sourceName ?? "")); return; }
            switch (root.phase) {
            case 0:
                root.chrome = root.named("mediaDeckBrowserControls");
                root.display = root.named("mediaDeckMainScreenPocket");
                root.key = root.named("mediaDeckCatalogSourceKey");
                root.bezel = root.named("mediaDeckSearchBezel");
                if (!root.chrome || !root.display || !root.key || !root.bezel) return;
                root.bounds = Qt.rect(root.key.x,root.key.y,root.key.width,root.key.height);
                root.baseCatalog = deck.catalogSource;
                root.baseMode = deck.transportMode;
                if (root.click("mediaDeckChooseDiscovery")) root.phase++;
                return;
            case 1:
                if (!pane?.visible || !header?.visible) return;
                if (!root.find(root.display,"mediaDeckDiscoveryPane") || pane.rows.length !== 8 || pane.height < 110
                    || root.chrome.discovery !== pane || !root.chrome.visible || root.key.modeName !== "Catalog")
                    return root.fail("directory not inside original screen/controls");
                if (root.click("mediaDeckCatalogSourceKey")) root.phase++;
                return;
            case 2:
                if (pane.sourceName !== "Jamendo") return root.fail("physical toggle did not enter Jamendo");
                field.forceActiveFocus();
                field.text = "jazz";
                field.textEdited();
                if (!pane.query.length) return root.fail("search text was not entered");
                if (root.click("mediaDeckSearchKey")) root.phase++;
                return;
            case 3:
                if (!pane.searchStatus || pane.searchStatus === "SEARCHING JAMENDO…") return;
                if (deck.catalogSource !== root.baseCatalog || deck.transportMode !== root.baseMode || root.chrome.queryText !== "")
                    return root.fail("Discovery modified stock browser/transport");
                if (root.click("mediaDeckCatalogSourceKey")) root.phase++;
                return;
            case 4:
                if (pane.sourceName !== "SoundCloud" || root.key.modeName !== "SoundCloud" || !pane.canSearch)
                    return root.fail("physical toggle did not enter SoundCloud");
                if (root.click("mediaDeckCatalogSourceKey")) root.phase++;
                return;
            case 5:
                if (pane.sourceName !== "Bandcamp" || shade.opacity < .99) return;
                if (field.enabled || root.bezel.opacity !== 1 || root.named("mediaDeckSearchKey").available)
                    return root.fail("unsupported provider has wrong powered-off appearance or action");
                const b=root.bounds;
                if (root.key.x!==b.x||root.key.y!==b.y||root.key.width!==b.width||root.key.height!==b.height)
                    return root.fail("physical key moved");
                if (!root.named("mediaDeckBrowserBackKey").available) return root.fail("physical B unavailable");
                if (root.click("mediaDeckBrowserBackKey")) root.phase++;
                return;
            case 6:
                if (!pane.directory || pane.rows.length!==8) return;
                if (!root.named("mediaDeckBrowserBackKey").available) return root.fail("physical B unavailable");
                if (root.click("mediaDeckBrowserBackKey")) root.phase++;
                return;
            case 7:
                if (pane.visible || deck.catalogSource !== root.baseCatalog || deck.transportMode !== root.baseMode)
                    return root.fail("B did not restore stock browser/transport");
                if (root.click("mediaDeckChooseEmpress")) root.phase++;
                return;
            case 8:
                if (deck.transportMode !== "mpris" || shade.opacity < .99) return;
                if (root.bezel.opacity !== 1 || root.named("mediaDeckSearchInput").visible)
                    return root.fail("Empress search not black/inactive");
                console.info("DISCOVERY_INLINE_PASS " + deck.panelWidth);
                Qt.exit(0);
            }
        }
    }
}
