import QtQuick
import "MediaDeckUtilityCaps.js" as Model

// Session-local owner, mounted once by Hi-Fi and shared across both
// keyboards even when they are in separate native windows.
QtObject {
    id: owner
    objectName: "mediaDeckInstrumentCapCustody"
    readonly property var state: internal.inventory
    readonly property var held: state.held
    readonly property var carried: Model.definition(held?.id)
    property QtObject internal: QtObject {
        property var inventory: Model.factoryInventory()
    }
    function capAt(instrument,index) { return Model.installedCap(state,instrument,index); }
    function canFit(instrument,index) { return Model.canFitHeld(state,instrument,index); }
    function exchange(instrument,index) {
        const next=Model.exchangeInstrumentCap(state,instrument,index);
        if (next===state) return false;
        internal.inventory=next;
        return true;
    }
    function cancel() {
        const next=Model.cancelInstrumentCap(state);
        if (next===state) return false;
        internal.inventory=next;
        return true;
    }
    function reset() {
        // One synchronous assignment restores both instruments and clears
        // carry. It never invokes a cap action or touches other settings.
        internal.inventory=Model.factoryInventory();
    }
}
