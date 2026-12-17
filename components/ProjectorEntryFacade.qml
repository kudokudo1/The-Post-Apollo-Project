import QtQuick

// Public shell entry only: no surface, loader, position outside policy,
// executable, persistence or actor registration. Actor custody must be
// supplied by the eventual packaged host, not inferred by this façade.
QtObject {
    id: entry
    property var localOwner: null
    property var actorOwner: null
    property string ownerMode: "shell"
    property bool actorCustodyReady: false

    readonly property var activeOwner: ownerMode === "shell"
        ? (!actorOwner && localOwner ? localOwner : null)
        : ownerMode === "actor" && !localOwner && actorCustodyReady && actorOwner
            ? actorOwner : null
    readonly property bool menuOpen: !!activeOwner && activeOwner.menuOpen === true

    function toggle() {
        const owner = activeOwner;
        return !!owner && typeof owner.toggle === "function" && owner.toggle() === true;
    }

    function openKnowledgeReference(value) {
        const owner = activeOwner;
        return !!owner && typeof owner.openKnowledgeReference === "function"
            && owner.openKnowledgeReference(value) === true;
    }
}
