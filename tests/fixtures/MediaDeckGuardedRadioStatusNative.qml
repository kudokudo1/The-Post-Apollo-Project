// Stage at the root of an isolated Wayland/D-Bus scene with the media CLI
// blocked. The owner below only supplies read-only synthetic state.
import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: h
    QtObject {
        id: owner
        property bool preferenceReady: false
        property bool dedicatedRequested: true
        property bool guardedRadioRequested: true
        property bool guardedRadioReady: false
        property bool guardedRadioDesired: true
        property bool guardedPresetRequested: false
        property bool ready: false
        property bool running: false
        property bool autoAttempted: true
        property bool canSetGuardedRadio: false
        property string phase: "idle"
        property string peer: ""
        property string failure: "LOCAL OWNER SOCKET ALREADY IN USE"
        property var preference: ({enabled:true, shared:false})
        property string savedFolder: "/fixture-only"
        property var outputOptions: []
        property var savedOutput: null
        property var suggestedOutput: null
        property int setupCalls: 0
        function startSelection() { ++setupCalls; return false; }
        function startFromLibrary() { ++setupCalls; return false; }
    }
    MediaDeckW {
        id: deck
        panelWidth: 520
        menuOpen: false
        catalogSource: "radio-browser"
        loadedMpdRoute: "shared"
        dedicatedSetupOwner: owner
        selectedOutput: Quickshell.screens[0]
    }
    TestCase { id: input; when: false }
    property var existingPlayback: null
    property int phase: 0
    property int attempts: 0

    Component.onCompleted: {
        existingPlayback = deck.playbackController;
        existingPlayback.polling = false;
        deck.menuOpen = true;  // Both routes are still blocked on open.
    }
    function find(item, name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const hit = find(child, name);
            if (hit) return hit;
        }
        return null;
    }
    function check(ok, label) {
        if (!ok) { console.error("HIFI_ROUTE_STATUS_FAIL",phase,label); Qt.callLater(()=>Qt.exit(1)); }
        return ok;
    }
    Timer {
        interval: 280; repeat: true; running: true
        onTriggered: {
            if (++h.attempts > 28) { h.check(false,"deadline"); return; }
            const footer = h.find(deck.contentItem,"mediaDeckDeferredBrowserStatus");
            const key = h.find(deck.contentItem,"mediaDeckSearchKey");
            const pager = h.find(deck.contentItem,"mediaDeckBrowserRadioPageKey");
            const entry = h.find(deck.contentItem,"mediaDeckSearchInput");
            if (!footer || !key || !pager || !entry || deck.width < 350) return;
            if (!h.check(!deck.pendingLoadController && deck.playbackController === h.existingPlayback
                    && deck.loadedMpdRoute === "shared" && owner.setupCalls === 0,
                    "status changes cannot alter existing playback, setup, or load")) return;
            switch(h.phase) {
            case 0:
                owner.preferenceReady = true;
                deck.headless.snapshot = {browse:{source:"radio-browser",nextCursor:"fixture",items:[]}};
                if (!h.check(!deck.headless.permittedRoute && h.existingPlayback.permittedRoute
                        && footer.text === "RADIO UNAVAILABLE / LOCAL OWNER SOCKET ALREADY IN USE",
                        "blocked Radio reports owner failure even while shared playback works")) return;
                input.mouseClick(key,key.width/2,key.height/2);
                input.mouseClick(pager,pager.width/2,pager.height/2);
                if (!h.check(!deck.headless.activeRequest && !h.existingPlayback.activeRequest
                        && !footer.text.includes("BUSY"),"Search and paging send nothing when blocked")) return;
                break;
            case 1:
                owner.failure = "";
                if (!h.check(footer.text === "RADIO UNAVAILABLE / OPEN LIBRARY TO START PLAYER",
                        "blocked route explains where to find setup rather than guessing busy")) return;
                owner.phase = "starting";
                if (!h.check(footer.text === "RADIO UNAVAILABLE / LOCAL PLAYER STARTING",
                        "actual startup gets its own truthful status")) return;
                owner.phase = "idle";
                owner.failure = "LOCAL SETUP FAILED";
                deck.catalogSource = "local-mpd";
                deck.searchLibrary();
                if (!h.check(footer.text === "LIBRARY UNAVAILABLE / LOCAL SETUP FAILED"
                        && !deck.headless.activeRequest, "Library reads the same failure without starting anything")) return;
                deck.catalogSource = "radio-browser";
                deck.panelWidth = 360;
                break;
            case 2:
                owner.failure = "";
                owner.peer = "fixture-peer";
                owner.ready = true;
                owner.guardedRadioReady = true;
                deck.headless.activeRequest = {action:"load", route:"fixture", generation:0};
                if (!h.check(deck.headless.permittedRoute && deck.browserRouteUnavailable === "",
                        "readiness removes the setup instruction")) return;
                deck.searchLibrary();
                if (!h.check(footer.text.includes("CONTROLLER BUSY"), "actual in-flight command stays busy")) return;
                deck.headless.activeRequest = null;
                entry.text = "X".repeat(257);
                deck.searchLibrary();
                if (!h.check(footer.text.includes("QUERY TOO LONG") && !footer.text.includes("BUSY")
                        && !deck.headless.activeRequest && !h.existingPlayback.activeRequest,
                        "invalid query neither pretends busy nor sends anything")) return;
                break;
            case 3:
                deck.catalogSource = "weather-radio";
                if (!h.check(footer.text === "WEATHER VOLUME IN WEATHER STATION",
                        "Weather stays a separate browser and route")) return;
                console.warn("HIFI_ROUTE_STATUS_NATIVE_PASS");
                Qt.callLater(()=>Qt.quit());
                return;
            }
            ++h.phase;
        }
    }
}
