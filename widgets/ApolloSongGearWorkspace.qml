import QtQuick
import Quickshell
import "ApolloSongGearCatalog.js" as Catalog

// Shell lifetime only. A widget emits create intent; it never owns gear.
Scope {
    id: workspace
    property var units: []
    property int nextSerial: 1
    function spawn(type, screen) {
        if (!screen || !Catalog.get(type)) return false;
        const onScreen = units.filter(unit => unit.screen === screen);
        const position = Catalog.origin(onScreen.length, screen.width, screen.height);
        const item = Catalog.allocate(type, nextSerial);
        if (!position || !item) return false;
        nextSerial++;
        units = [...units, Object.assign(item, {screen, position})];
        return true;
    }
    Variants {
        model: workspace.units
        ApolloSongLooseGear {
            required property var modelData
            unit: modelData
        }
    }
}
