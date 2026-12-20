import QtQuick
import Quickshell
import "ApolloSongGearCatalog.js" as Catalog

// Shell lifetime only. A widget emits create intent; it never owns gear.
Scope {
    id: workspace
    property var deck: null
    property var units: []
    property int nextSerial: 1
    property bool layoutRosterBusy: false
    function beginLooseRoster(plan, screens) {
        if (layoutRosterBusy) return null;
        const before = units;
        const serialBefore = nextSerial;
        const removed = new Set(plan.remove);
        if ([...removed].some(id => !before.some(unit => unit.id === id
            && ["analog","analog-mode","usb-c"].includes(unit.type)))) return null;
        const ids = new Set(before.map(unit => unit.id));
        const additions = [];
        let serialAfter = nextSerial;
        for (const cord of plan.add) {
            const match = /^apollosong-gear-([1-9][0-9]{0,8})$/.exec(cord.id);
            const compatible = screens.filter(screen => plan.outputKey(screen) === cord.output);
            const kind = Catalog.get(cord.kind);
            if (!match || ids.has(cord.id) || !kind || !["analog","analog-mode","usb-c"].includes(kind.type)
                    || compatible.length !== 1 || !layoutParkFits(cord,compatible[0])) return null;
            const screen = compatible[0];
            ids.add(cord.id);
            serialAfter = Math.max(serialAfter,Number(match[1])+1);
            additions.push(Object.assign({},kind,{id:cord.id,screen,
                position:Qt.point(cord.ends[0].x,cord.ends[0].y),
                layoutEnds:cord.ends.map(e => ({x:e.x,y:e.y,angle:e.angle})),layoutMode:cord.mode}));
        }
        layoutRosterBusy=true;
        units=[...before.filter(unit => !removed.has(unit.id)), ...additions];
        nextSerial=serialAfter;
        return {finish:ok => {
            if (!ok) {
                workspace.units=before;
                workspace.nextSerial=serialBefore;
            }
            workspace.layoutRosterBusy=false;
        }};
    }
    function layoutParkFits(cord,screen) {
        const xOk = end => end.x >= 0 && end.x < screen.width;
        const yOk = end => end.y >= 0 && end.y < screen.height;
        return cord.ends.length === 2 && cord.ends.every(end => xOk(end) && yOk(end));
    }
    function onDeckOutput(screen) {
        const target = deck?.screen;
        return !!screen && !!target && (screen === target
            || (!!screen.name && screen.name === target.name));
    }
    function spawn(type, screen, landing) {
        if (layoutRosterBusy || !screen || !Catalog.get(type)) return false;
        const onScreen = units.filter(unit => unit.screen === screen);
        const position = Catalog.anchoredOrigin(landing, screen.width, screen.height,
            onScreen.map(unit => unit.position)) ?? Catalog.origin(onScreen.length, screen.width, screen.height);
        const item = Catalog.allocate(type, nextSerial);
        if (!position || !item) return false;
        nextSerial++;
        units = [...units, Object.assign(item, {screen, position})];
        return true;
    }
    Variants {
        model: workspace.units.filter(unit => unit.type === "speaker")
        ApolloSongLooseGear {
            required property var modelData
            unit: modelData
            deckWindow: workspace.deck
        }
    }
    Variants {
        model: workspace.units.filter(unit => unit.type === "microphone")
        MediaDeckWidgetPatchBay {
            required property var modelData
            widgetId: modelData.id
            sourceScreen: modelData.screen
            hostVisible: true
            face: Qt.rect(0, 0, 0, 0)
            detachedMicrophone: true
            detachedA: Qt.point(modelData.position.x + speakerWidth / 2, modelData.position.y + 7)
            deckWindow: workspace.deck
        }
    }
    Variants {
        model: workspace.units.filter(unit => unit.head === "analog")
        MediaDeckApolloSongAnalog {
            required property var modelData
            layoutCanRestore: true
            layoutRosterFrozen: workspace.layoutRosterBusy
            cordId: modelData.id
            sourceScreen: modelData.screen
            hardwareScale: workspace.onDeckOutput(sourceScreen) ? workspace.deck.sharedJackScale : .8
            registry: workspace.onDeckOutput(sourceScreen) ? workspace.deck.patchRegistry : null
            cordsVisible: workspace.deck?.cordsVisible !== false
            layoutHasInlineMode: modelData.inlineMode
            inlineSwitchEnabled: layoutHasInlineMode
            initialA: modelData.layoutEnds?.[0] ? Qt.point(modelData.layoutEnds[0].x,modelData.layoutEnds[0].y)
                : Qt.point(modelData.position.x + 12, modelData.position.y)
            initialB: modelData.layoutEnds?.[1] ? Qt.point(modelData.layoutEnds[1].x,modelData.layoutEnds[1].y)
                : Qt.point(modelData.position.x + 72, modelData.position.y)
            firstLooseAngle: modelData.layoutEnds?.[0]?.angle ?? 0
            secondLooseAngle: modelData.layoutEnds?.[1]?.angle ?? 0
            channelMode: modelData.layoutMode ?? "stereo"
        }
    }
    Variants {
        model: workspace.units.filter(unit => unit.type === "usb-c")
        MediaDeckUsbCLead {
            required property var modelData
            layoutCanRestore: true
            layoutRosterFrozen: workspace.layoutRosterBusy
            cordId: modelData.id
            cordsVisible: workspace.deck?.cordsVisible !== false
            sourceScreen: modelData.screen
            hardwareScale: workspace.onDeckOutput(sourceScreen) ? workspace.deck.baseJackScale : .8
            registry: workspace.onDeckOutput(sourceScreen) ? workspace.deck.digitalCordRegistry : null
            initialA: modelData.layoutEnds?.[0] ? Qt.point(modelData.layoutEnds[0].x,modelData.layoutEnds[0].y)
                : Qt.point(modelData.position.x + 12, modelData.position.y + 50)
            initialB: modelData.layoutEnds?.[1] ? Qt.point(modelData.layoutEnds[1].x,modelData.layoutEnds[1].y)
                : Qt.point(modelData.position.x + 72, modelData.position.y + 50)
            firstLooseAngle: modelData.layoutEnds?.[0]?.angle ?? 180
            secondLooseAngle: modelData.layoutEnds?.[1]?.angle ?? 180
        }
    }
}
