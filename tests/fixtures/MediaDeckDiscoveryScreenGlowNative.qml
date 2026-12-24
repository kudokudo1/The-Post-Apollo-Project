import QtQuick
import QtTest
import Quickshell
import qs.components as Components
import "widgets"
ShellRoot {
    id: root
    property int phase: 0
    property int turns: 0
    property bool dispatching: false
    property var pane
    property var resultView
    property var formerTrack
    property int listSettlePolls: 0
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
    function fail(text) { console.error("DISCOVERY_SCREEN_GLOW_FAIL " + phase + " " + text); Qt.exit(1); }
    function labels(item) {
        let matches = item.glowInViewport !== undefined ? [item] : [];
        for (const child of item.children || []) matches = matches.concat(labels(child));
        return matches;
    }
    function effect(label) { return label && find(label, "mediaDeckScreenTextHashGlow"); }
    function canonical(label, foreground, expectedGlow) {
        const glow = effect(label);
        return glow && glow.sourceAttached && glow.safeSource.text === label.text
            && Qt.colorEqual(label.color, foreground) && Qt.colorEqual(glow.color, expectedGlow)
            && glow.radius === Components.VisualLanguage.textHashRadius
            && glow.samples === Components.VisualLanguage.textHashSamples
            && glow.opacity === Components.VisualLanguage.textHashOpacity;
    }
    function visibleRowsMatch() {
        const rows = labels(resultView);
        return rows.some(label => label.visible && label.glowInViewport && label.text.length)
            && rows.every(label => !!effect(label) === (label.visible && label.glowInViewport && !!label.text.length));
    }
    Timer {
        interval: 135
        repeat: true
        running: true
        onTriggered: {
            if (root.dispatching) return;
            if (++root.turns > 90) return root.fail("timeout");
            const header = root.named("mediaDeckDiscoveryHeader");
            const footer = root.named("mediaDeckDiscoveryStatus");
            const white = Components.Colors.white;
            const cyan = Components.Colors.cyan;
            const orange = Components.Colors.orange;
            switch (root.phase) {
            case 0:
                root.formerTrack = root.named("mediaDeckDisplayTrack");
                if (!root.formerTrack?.visible) return;
                if (!root.canonical(root.formerTrack, white, cyan)) return root.fail("existing screen lost canonical glow");
                if (root.click("mediaDeckChooseDiscovery")) root.phase++;
                return;
            case 1: {
                root.pane = root.named("mediaDeckDiscoveryPane");
                root.resultView = root.named("mediaDeckDiscoveryResults");
                if (!root.pane?.visible || !root.resultView || !header || !footer) return;
                if (!root.canonical(header, cyan, cyan) || !root.canonical(footer, cyan, cyan))
                    return root.fail("Discovery header/status do not use canonical screen glow");
                if (header.text !== "DISCOVER APOLLO / CATALOG" || header.font.pixelSize !== 14
                    || footer.font.pixelSize !== 8 || header.elide !== Text.ElideRight || root.effect(root.formerTrack))
                    return root.fail("screen content, metrics, or hidden screen glow changed");
                const rows = root.labels(root.resultView);
                const selected = rows.find(label => label.text === "▶ Jamendo");
                const other = rows.find(label => label.text.trim() === "SoundCloud");
                if (!selected || !other) return;
                if (!root.canonical(selected, orange, orange) || !root.canonical(other, white, cyan)
                    || selected.textFormat !== Text.PlainText || !root.visibleRowsMatch())
                    return root.fail("Directory row ink or viewport glow changed");
                if (root.click("mediaDeckBrowserSelectKey")) root.phase++;
                return;
            }
            case 2:
                if (root.pane.sourceName !== "Jamendo") return;
                // Render only synthetic records, never invoke discovery/network/download workers.
                root.pane.items = Array.from({length:20}, (_,i) => ({id:String(i+1), title:"FIXTURE TRACK " + i,
                    artist:"TEST ARTIST", download:true}));
                root.pane.highlight(0);
                root.phase++;
                return;
            case 3: {
                // Every synthetic row has identical artist metadata. The
                // delegate iteration may start with an off-viewport cached
                // row; inspect the actual selected row, not the first match.
                const selectedRow = root.named("mediaDeckDiscoveryRow_0");
                if (!selectedRow?.visible) return;
                const rows = root.labels(selectedRow);
                const selected = rows.find(label => label.text === "▶ FIXTURE TRACK 0");
                const artist = rows.find(label => label.text === "TEST ARTIST · Jamendo · Download available");
                if (!selected || !artist) return;
                if (!root.canonical(selected, orange, orange) || !root.canonical(artist, cyan, cyan)
                    || artist.font.pixelSize !== 8)
                    return root.fail("track metadata glow or color changed");
                // ListView can add cached delegate rows between frames;
                // verify the entire viewport on a bounded settled frame.
                if (!root.visibleRowsMatch()) {
                    const unsettled = root.labels(root.resultView)
                        .filter(label => !!root.effect(label) !== (label.visible && label.glowInViewport && !!label.text.length))
                        .map(label => [label.text, label.visible, label.glowInViewport, !!root.effect(label)]);
                    if (++root.listSettlePolls > 6) return root.fail("persistent viewport glow mismatch "+JSON.stringify(unsettled));
                    console.info("DISCOVERY_VIEWPORT_SETTLING "+JSON.stringify(unsettled));
                    return;
                }
                root.listSettlePolls=0;
                root.pane.highlight(19);
                root.phase++;
                return;
            }
            case 4: {
                const rows = root.labels(root.resultView);
                const selected = rows.find(label => label.text === "▶ FIXTURE TRACK 19");
                if (!selected || !selected.glowInViewport) return;
                if (!root.canonical(selected, orange, orange) || !root.visibleRowsMatch())
                    return root.fail("glow did not follow list viewport");
                root.pane.chooseProvider(1);
                root.phase++;
                return;
            }
            case 5: {
                const hint = root.labels(root.pane).find(label => label.text.includes("Search opens SoundCloud"));
                if (!hint?.visible) return;
                if (!root.canonical(hint, white, cyan) || hint.wrapMode !== Text.WordWrap)
                    return root.fail("wrapped external-provider hint lacks canonical glow");
                if (root.click("mediaDeckChooseEmpress")) root.phase++;
                return;
            }
            case 6:
                if (root.pane.visible || deck.transportMode !== "mpris" || !root.formerTrack.visible) return;
                if (root.labels(root.pane).some(label => root.effect(label))
                    || root.formerTrack.text !== "NO EXTERNAL PLAYER"
                    || !root.canonical(root.formerTrack, white, cyan))
                    return root.fail("hidden Discovery glow retained or Empress glow lost");
                console.info("DISCOVERY_SCREEN_GLOW_PASS " + deck.panelWidth);
                Qt.exit(0);
            }
        }
    }
}
