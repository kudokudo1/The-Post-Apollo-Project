import QtQuick
import Quickshell
import "ApolloSongGearCatalog.js" as Catalog

// Shell lifetime only. A widget emits create intent; it never owns gear.
Scope {
    id: workspace
    property var deck: null
    property var units: []
    property int nextSerial: 1
    function onDeckOutput(screen) {
        const target = deck?.screen;
        return !!screen && !!target && (screen === target
            || (!!screen.name && screen.name === target.name));
    }
    function spawn(type, screen, landing) {
        if (!screen || !Catalog.get(type)) return false;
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
            cordId: modelData.id
            sourceScreen: modelData.screen
            hardwareScale: workspace.onDeckOutput(sourceScreen) ? workspace.deck.sharedJackScale : .8
            registry: workspace.onDeckOutput(sourceScreen) ? workspace.deck.patchRegistry : null
            cordsVisible: workspace.deck?.cordsVisible !== false
            layoutHasInlineMode: modelData.inlineMode
            inlineSwitchEnabled: layoutHasInlineMode
            initialA: Qt.point(modelData.position.x + 12, modelData.position.y)
            initialB: Qt.point(modelData.position.x + 72, modelData.position.y)
        }
    }
    Variants {
        model: workspace.units.filter(unit => unit.type === "usb-c")
        MediaDeckUsbCLead {
            required property var modelData
            layoutCanRestore: true
            cordId: modelData.id
            cordsVisible: workspace.deck?.cordsVisible !== false
            sourceScreen: modelData.screen
            hardwareScale: workspace.onDeckOutput(sourceScreen) ? workspace.deck.baseJackScale : .8
            registry: workspace.onDeckOutput(sourceScreen) ? workspace.deck.digitalCordRegistry : null
            initialA: Qt.point(modelData.position.x + 12, modelData.position.y + 50)
            initialB: Qt.point(modelData.position.x + 72, modelData.position.y + 50)
        }
    }
}
