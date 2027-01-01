import QtQuick
import Quickshell
import "components" as Components
import "widgets"

ShellRoot {
    id: fixture
    property int phase: 0
    property int actorToggles: 0
    property int actorRequests: 0
    property var exactReader: null
    property var exactSelection: null
    ProjectorW { id: realProjector }
    Components.ProjectorEntryFacade { id: localEntry; localOwner: realProjector }
    QtObject {
        id: actor
        property bool menuOpen: false
        function toggle() {
            fixture.actorToggles++;
            menuOpen = !menuOpen;
            return true;
        }
        function openKnowledgeReference(value) {
            fixture.actorRequests++;
            return value === "fixture-reference";
        }
    }
    Components.ProjectorEntryFacade {
        id: actorEntry
        ownerMode: "actor"
        actorOwner: actor
    }
    Components.ProjectorEntryFacade {
        id: ambiguousEntry
        ownerMode: "actor"
        localOwner: realProjector
        actorOwner: actor
        actorCustodyReady: true
    }
    function find(item,name) {
        if (!item) return null;
        if (item.objectName===name) return item;
        for (const child of item.children??[]) {
            const result=find(child,name);if(result)return result;
        }
        return null;
    }
    function check(state, label) {
        if (!state) {
            console.error("PROJECTOR_ENTRY_FAIL", label);
            Qt.quit();
        }
        return state;
    }
    Timer {
        interval: 160; repeat: true; running: true
        onTriggered: {
            if (fixture.phase++ === 0) {
                if (!fixture.check(!localEntry.menuOpen && !realProjector.menuOpen, "cold local stays closed")
                    || !fixture.check(!localEntry.openKnowledgeReference("not a reference") &&
                                       !realProjector.menuOpen, "invalid reference cannot open Projector")
                    || !fixture.check(localEntry.toggle(), "dock routes to actual Projector")) return;
            } else if (fixture.phase === 2) {
                if (!fixture.check(localEntry.menuOpen && realProjector.menuOpen, "open state mirrors actual owner")) return;
                realProjector.keepOpen = true;
                if (!fixture.check(!localEntry.toggle() && localEntry.menuOpen, "owner keep-open refusal never falls through")) return;
                realProjector.keepOpen = false;
                if (!fixture.check(localEntry.toggle() && !localEntry.menuOpen, "close routes to actual owner")
                    || !fixture.check(!actorEntry.toggle() && !ambiguousEntry.toggle() &&
                                       !ambiguousEntry.openKnowledgeReference("fixture-reference") &&
                                       !realProjector.menuOpen && fixture.actorToggles === 0 && fixture.actorRequests === 0,
                                       "absent grants and dual ownership route nowhere")) return;
                actorEntry.actorCustodyReady = true;
                if (!fixture.check(actorEntry.toggle() && actorEntry.menuOpen && fixture.actorToggles === 1 &&
                                    actorEntry.openKnowledgeReference("fixture-reference") &&
                                    !actorEntry.openKnowledgeReference("refused") && fixture.actorRequests === 2 &&
                                    !realProjector.menuOpen, "admitted replacement is sole request path")) return;
                actorEntry.actorCustodyReady = false;
                if (!fixture.check(!actorEntry.menuOpen && !actorEntry.toggle() &&
                                    fixture.actorToggles === 1 && !realProjector.menuOpen,
                                    "custody loss neither dispatches nor reopens local")) return;
                if (!fixture.check(localEntry.toggle(), "reopen actual Projector for Creator Soul")) return;
                realProjector.selectHelpPage("soul");
            } else if (fixture.phase === 3) {
                const selection=fixture.find(realProjector.contentItem,"projectorCreatorDocumentSelection");
                const reader=fixture.find(realProjector.contentItem,"prismSoulReader");
                if (!fixture.check(selection && selection.active && reader && reader.visible &&
                                    reader.documentSelectionOwner===selection,
                                    "actual top-level SOUL/CREATOR SOUL mounts the common owner")) return;
                fixture.exactSelection=selection;fixture.exactReader=reader;
                selection.selectAll();
                const copied=selection.selectedText;
                if (!fixture.check(copied.includes("CREATOR SOUL") && copied.includes("FAVORITES") &&
                                    copied.includes("Orange, Pink and Cyan") &&
                                    !copied.includes("DOCUMENTS"),
                                    "actual mode, chapter and active authored text share one document scope")) return;
                realProjector.selectHelpPage("prism");
            } else if (fixture.phase === 4) {
                const selection=fixture.find(realProjector.contentItem,"projectorCreatorDocumentSelection");
                if (!fixture.check(selection && !selection.active && !selection.selectedText,
                                    "leaving Creator Soul revokes all document selection")) return;
                realProjector.selectHelpPage("soul");
            } else if (fixture.phase === 5) {
                const selection=fixture.find(realProjector.contentItem,"projectorCreatorDocumentSelection");
                const reader=fixture.find(realProjector.contentItem,"prismSoulReader");
                if (!fixture.check(selection===fixture.exactSelection && reader===fixture.exactReader &&
                                    selection.active && reader.visible && reader.documentSelectionOwner===selection,
                                    "same exact Creator owner and reader are retained after navigation")) return;
                localEntry.toggle();
                console.info("PROJECTOR_ENTRY_NATIVE_PASS");
                Qt.quit();
            }
        }
    }
}
