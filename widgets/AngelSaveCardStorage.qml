import QtQuick

// Clock's Angel observation owner adapter. No physical placement is
// implied: the Clock host must supply its actual future SD mouth geometry.
ApolloSongReadOnlySaveCardOwner {
    id: angel
    required property var observationOwner
    storageIdentity:observationOwner
    storageKey:"clock:angel:observations"
    storageLabel:"ANGEL"
    readRows:()=>observationOwner.saveCardReadRows()
}
