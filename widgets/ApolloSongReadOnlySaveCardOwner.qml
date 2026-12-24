import QtQuick

// Common exact owner endpoint for a physical SD card. This component does
// not read files or grant writes: its owner supplies a narrow row projection.
// Geometry remains explicit, supplied by the host's real visible mouth.
QtObject {
    id: owner
    required property var inventory
    required property var storageIdentity
    required property string storageKey
    required property string storageLabel
    required property var screen
    required property var readRows
    property bool hostVisible:false
    property point mouthPoint:Qt.point(0,0)
    property real openingWidth:0

    readonly property var saveCardVisualSocket: ({
        screen:owner.screen,
        visible:owner.hostVisible && !!owner.storageIdentity && !!owner.screen && owner.openingWidth>=60,
        openingWidth:owner.openingWidth,
        point:owner.mouthPoint,
        storageOwner:owner,
        storageKey:owner.storageKey,
        storageLabel:owner.storageLabel,
        allowedOperations:Object.freeze(["read"]),
        admitStorage:card=>owner.admitStorage(card),
        releaseStorage:card=>owner.releaseStorage(card),
        openStorageView:card=>owner.openStorageView(card)
    })
    property var saveCardStorageLease:null
    property bool saveCardStorageViewOpen:false
    readonly property bool saveCardStorageMounted: !!saveCardStorageLease && saveCardVisualSocket.visible
        && saveCardStorageLease.screen===screen && saveCardStorageLease.identity===storageIdentity
        && saveCardStorageLease.storageKey===storageKey
        && saveCardStorageLease.card?.unit===saveCardStorageLease.unit
        && inventory?.active(saveCardStorageLease.unit)===true
        && inventory?.association(saveCardStorageLease.unit)?.storageKey===storageKey
        && saveCardStorageLease.card?.visuallySeated && saveCardStorageLease.card?.visualSocketReady
        && saveCardStorageLease.card?.visualSocket?.storageOwner===owner
    onSaveCardStorageMountedChanged: if (!saveCardStorageMounted) {
        saveCardStorageViewOpen=false;
        saveCardStorageLease=null;
    }
    readonly property var saveCardStorageRows: saveCardStorageMounted && saveCardStorageViewOpen
        ? readRows() : Object.freeze([])

    function admitStorage(card) {
        if (!card || saveCardStorageLease || !card.visuallySeated || !card.visualSocketReady
                || !saveCardVisualSocket.visible || card.unit?.screen!==screen || card.screen!==screen
                || card.inventory!==inventory || card.visualSocket!==saveCardVisualSocket
                || inventory?.active(card.unit)!==true) return false;
        if (inventory.associate(card.unit,saveCardVisualSocket)!==true) return false;
        saveCardStorageLease=Object.freeze({card,unit:card.unit,screen,identity:storageIdentity,storageKey});
        saveCardStorageViewOpen=true;
        return true;
    }
    function releaseStorage(card) {
        if (!saveCardStorageLease || saveCardStorageLease.card!==card) return false;
        saveCardStorageViewOpen=false;
        saveCardStorageLease=null;
        return true;
    }
    function openStorageView(card) {
        if (!saveCardStorageMounted || saveCardStorageLease.card!==card) return false;
        saveCardStorageViewOpen=true;
        return true;
    }
    function closeStorageView() {
        if (!saveCardStorageMounted) return false;
        saveCardStorageViewOpen=false;
        return true;
    }
}
