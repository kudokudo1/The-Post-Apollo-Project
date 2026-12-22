import QtQuick
import Quickshell
import Quickshell.Io
import "HifiSetupPolicy.js" as OutputPolicy
import "../../widgets" as SharedWidgets

// One instance belongs to WeatherStationW, not either transient radio view.
Item {
    id: radio
    visible: false
    property bool separate: false
    property string peer: ""
    property string phase: "shared"
    property string pending: ""
    property var snapshot: null
    property var gain: null
    property string errorText: ""
    property string message: "CHOOSE A WEATHER STATION"
    readonly property bool busy: pending !== "" || phase === "starting"
    readonly property bool ready: phase === "ready"
    property bool wxRequested: false
    readonly property bool canStartWxPatch: !busy && !ready && !owner.running && !peer
    readonly property string wxPatchStatus: wxLease.status
        || (wxPatchReady ? "RESEAT WEATHER CORD / PX-6 WX" : "")
    readonly property bool wxPatchReady: ready && wxRequested && owner.running
    SharedWidgets.MediaDeckLibraryDeckOut {
        id: wxLease
        weather: true
        open: radio.wxPatchReady
        libraryPeer: radio.wxPatchReady ? radio.peer : ""
        mayAttach: open
    }
    function attachWxPatch() {
        if (!wxPatchReady || wxLease.socket) return false;
        return wxLease.request("px6:wx-in");
    }
    function detachWxPatch() {
        if (!wxLease.socket) return false;
        wxLease.clear();
        return true;
    }
    function startWxPatch() {
        if (!canStartWxPatch) return false;
        return startOwner(["--px6-wx"], true);
    }
    readonly property var loaded: snapshot?.loaded ?? null
    readonly property var browse: snapshot?.browse ?? null
    readonly property var selection: snapshot?.selection ?? null
    readonly property bool ownsPlayback: snapshot?.session?.ownedByController === true
    readonly property string playbackState: String(snapshot?.session?.state ?? "unloaded")

    // A read-only copy for the Deck. No peer, stream URL, cue identity,
    // capabilities, owner object or mutation can leave Weather.
    readonly property var deckObservation: {
        const state = radio.playbackState;
        const attached = radio.ready;
        const playing = attached && radio.ownsPlayback && (state === "play" || state === "pause");
        const level = attached && Number.isInteger(radio.gain?.percent)
            && radio.gain.percent >= 0 && radio.gain.percent <= 100 ? radio.gain.percent : null;
        return Object.freeze({attached, playing, state:playing ? state : "idle", level});
    }

    // Tickets are local object identities, not credentials and not serialized.
    // Any snapshot, lifecycle or command change invalidates an armed gesture.
    readonly property var deckActionProof: {
        if (!radio.ready || radio.busy) return null;
        const expectedController = radio.stamp();
        if (!expectedController) return null;

        const loadedRef = radio.stationRef(radio.loaded?.ref);
        const stageId = radio.loaded?.stageId;
        const queueId = radio.loaded?.queueId;
        const current = radio.snapshot?.session?.current;
        const currentRef = radio.stationRef(current?.ref);
        const currentId = current?.queueId;
        const currentOwned = radio.ownsPlayback && currentRef
                && typeof currentId === "string" && /^[0-9]+$/.test(currentId);
        const samePlaying = currentOwned && !stageId && loadedRef?.id === currentRef.id
                && queueId === currentId && radio.playbackState === "play";
        const proof = {};
        let expectedLoaded = null;
        if (loadedRef && typeof stageId === "string" && /^[0-9a-f]{32}$/.test(stageId))
            expectedLoaded = {stageId, ref:loadedRef};
        else if (loadedRef && typeof queueId === "string" && /^[0-9]+$/.test(queueId))
            expectedLoaded = {queueId, ref:loadedRef};
        if (expectedLoaded && !samePlaying)
            proof.play = {ticket:Object.freeze({}), args:{expectedController, expectedLoaded}};
        if (currentOwned && (radio.playbackState === "play" || radio.playbackState === "pause")) {
            const expectedCurrent = {queueId:currentId, ref:currentRef};
            const args = {expectedController, expectedCurrent};
            proof.stop = {ticket:Object.freeze({}), args};
            if (radio.playbackState === "play")
                proof.pause = {ticket:Object.freeze({}), args};
        }
        return proof;
    }
    readonly property string mixerGainEpoch: String(gain?.epoch || "")
    readonly property var mixerGainTicket: ready && separate && !!peer && /^[0-9a-f]{32}$/.test(mixerGainEpoch)
        ? Object.freeze({}) : null
    property var queuedMixerGain: null
    onMixerGainTicketChanged: queuedMixerGain = null
    onPendingChanged: if (pending === "") Qt.callLater(flushMixerGain)

    function flushMixerGain() {
        if (busy || !queuedMixerGain) return;
        const entry = queuedMixerGain;
        queuedMixerGain = null;
        if (entry.ticket === mixerGainTicket && entry.value !== gain?.percent)
            setGain(entry.value);
    }

    // A bounded copy of the current Weather directory page. Public station
    // IDs support stable highlighting; no URL, queue ID or controller stamp
    // is exposed to the Deck.
    readonly property var deckStationOffer: {
        const stamp = radio.stamp();
        const rows = radio.browse?.items;
        if (!radio.separate || !radio.ready || !stamp || !Array.isArray(rows))
            return [];
        const seen = new Set();
        const offer = [];
        for (const item of rows.slice(0, 50)) {
            const ref = radio.stationRef(item?.ref);
            const title = typeof item?.title === "string" ? item.title.trim().slice(0, 100) : "";
            if (!ref || !title || seen.has(ref.id) || item.playback?.available === false) continue;
            seen.add(ref.id);
            offer.push({ref, stamp, publicRow:Object.freeze({key:ref.id, title, ticket:Object.freeze({})})});
        }
        return offer;
    }

    readonly property QtObject deckControlPort: QtObject {
        readonly property var gainTicket: radio.mixerGainTicket
        readonly property int gainPercent: gainTicket && Number.isInteger(radio.gain?.percent)
            && radio.gain.percent >= 0 && radio.gain.percent <= 100 ? radio.gain.percent : -1
        readonly property string playbackPeer: gainTicket && /^[1-9][0-9]*:[1-9][0-9]*$/.test(radio.gain?.playbackPeer || "")
            ? radio.gain.playbackPeer : ""
        function requestGain(value, ticket) {
            if (!ticket || ticket !== gainTicket || gainPercent < 0
                    || !Number.isInteger(value) || value < 0 || value > 100) return false;
            if (radio.busy) {
                radio.queuedMixerGain = {value, ticket};
                return true;
            }
            return radio.setGain(value);
        }
        readonly property var stationRows: radio.deckStationOffer.map(row => row.publicRow)
        readonly property string selectedStationKey: radio.separate && radio.ready
            ? radio.stationRef(radio.selection)?.id ?? "" : ""
        readonly property bool stationCommandsReady: radio.separate && radio.ready && !radio.busy
        function requestStation(action, ticket) {
            if (!stationCommandsReady || !ticket || (action !== "select" && action !== "load"))
                return false;
            const offer = radio.deckStationOffer.find(row => row.publicRow.ticket === ticket);
            if (!offer || (action === "load" && selectedStationKey !== offer.ref.id))
                return false;
            return radio.issue(action, {ref:offer.ref, expectedController:offer.stamp});
        }
        readonly property var tickets: Object.freeze({
            play:radio.deckActionProof?.play?.ticket ?? null,
            pause:radio.deckActionProof?.pause?.ticket ?? null,
            stop:radio.deckActionProof?.stop?.ticket ?? null
        })
        function request(action, ticket) {
            if (action !== "play" && action !== "pause" && action !== "stop") return false;
            const current = radio.deckActionProof?.[action];
            if (!current || !ticket || ticket !== current.ticket || radio.busy) return false;
            return radio.issue(action, current.args);
        }
    }

    function paths(name) {
        return Quickshell.shellPath("scripts/media/" + name);
    }
    function start(node) {
        if (phase === "ready" || owner.running || busy) return false;
        const tuple = OutputPolicy.outputTuple(node);
        if (!tuple) return false;
        return startOwner(["--sink-node", tuple.name, "--sink-serial", tuple.serial], false);
    }
    function startOwner(args, wx) {
        separate = true;
        phase = "starting";
        wxRequested = wx;
        errorText = "";
        owner.command = ["/usr/bin/python3", "-B", paths("dedicated_weather_radio_owner.py"),
                         "--run"].concat(args);
        owner.running = true;
        startup.restart();
        return true;
    }
    function useShared() {
        if (busy) return false;
        separate = false; // A routing choice is never a stop operation.
        return true;
    }
    function useSeparate() {
        if (busy || !ready || !owner.running) return false;
        separate = true;
        issue("snapshot", {});
        return true;
    }
    function issue(action, args) {
        if (pending !== "" || !peer || (!ready && action !== "snapshot")) return false;
        pending = action;
        client.command = ["/usr/bin/python3", "-B", paths("weather_radio_client.py"),
                          peer, action, JSON.stringify(args)];
        client.running = true;
        return true;
    }
    function searchMedia(source, query, cursor) {
        if (source !== "radio-browser" || typeof query !== "string" || query.length > 256
                || (cursor && (typeof cursor !== "string" || cursor.length > 256))) return false;
        return issue("search", cursor ? {source, query, cursor} : {source, query});
    }
    function stamp() {
        const epoch = snapshot?.ownerEpoch, generation = snapshot?.generation;
        return typeof epoch === "string" && epoch.length && Number.isSafeInteger(generation)
                ? {ownerEpoch:epoch, generation} : null;
    }
    function stationRef(ref) {
        return ref?.source === "radio-browser" && ref?.kind === "station"
            && typeof ref.id === "string" && ref.id.length <= 128 && ref.id.length > 0
            ? {source:ref.source, kind:ref.kind, id:ref.id} : null;
    }
    function stationCommand(action, ref) {
        const expectedController = stamp(), exact = stationRef(ref);
        return !!(expectedController && exact && issue(action, {ref:exact, expectedController}));
    }
    function selectMedia(ref) { return stationCommand("select", ref); }
    function loadMedia(ref) { return stationCommand("load", ref); }
    function loadSelectedMedia() { return loadMedia(selection); }
    function transport(action) {
        const expectedController = stamp();
        if (!expectedController) return false;
        if (action === "pause" || action === "stop")
            return ownsPlayback && issue(action, {expectedController});
        if (action !== "play") return false;
        const ref = stationRef(loaded?.ref);
        const expectedLoaded = !ref ? null : loaded.stageId ? {stageId:loaded.stageId, ref}
                               : loaded.queueId ? {queueId:loaded.queueId, ref} : null;
        return !!(expectedLoaded && issue("play", {expectedLoaded, expectedController}));
    }
    function refreshGain() { return issue("weather_gain_read", {}); }
    function setGain(value) {
        return !!(gain?.epoch && Number.isInteger(value) && value >= 0 && value <= 100 &&
                  issue("weather_gain_set", {epoch:gain.epoch, percent:value}));
    }
    function handle(raw, exitCode) {
        const action = pending;
        pending = "";
        if (!peer) return; // An owner loss invalidates an in-flight response.
        let payload;
        try { payload = JSON.parse(String(raw)); } catch (_) {}
        if (exitCode !== 0 || payload?.version !== 1 || payload?.ok !== true || !payload.result) {
            errorText = String(payload?.error?.code ?? "WEATHER OWNER RESPONSE UNAVAILABLE");
            if (action.startsWith("weather_gain_")) gain = null;
            if (errorText === "STALE_CONTROLLER" || errorText === "RADIO_STAGE_CHANGED"
                    || errorText === "RADIO_CURRENT_CHANGED")
                issue("snapshot", {});
            return;
        }
        const result = payload.result;
        errorText = "";
        if (action === "snapshot") {
            if (result.playbackOwner !== "weather-radio") {
                snapshot = null;
                errorText = "WEATHER OWNER NOT VERIFIED";
                return;
            }
            snapshot = result;
            phase = "ready";
            startup.stop();
            if (!gain) refreshGain();
        } else if (action.startsWith("weather_gain_")) {
            gain = result;
        } else {
            if (action === "search" && result.browse)
                snapshot = Object.assign({}, snapshot, {browse:result.browse});
            if (action === "select" && result.selection)
                snapshot = Object.assign({}, snapshot, {selection:result.selection});
            if (action === "load" && result.loaded)
                snapshot = Object.assign({}, snapshot, {loaded:result.loaded});
            message = action.toUpperCase() + " // COMMAND ACCEPTED";
            issue("snapshot", {});
        }
    }

    Timer {
        id: startup
        interval: 12000
        onTriggered: {
            radio.errorText = "WEATHER OWNER NOT READY // CHECK OUTPUT";
            // Do not restart, or redirect commands to the shared controller.
            radio.phase = "unavailable";
        }
    }
    Process {
        id: owner
        stdout: SplitParser {
            onRead: raw => {
                const match = /^WEATHER RADIO OWNER PEER ([1-9][0-9]{0,9}:[1-9][0-9]{0,19})$/.exec(String(raw).trim());
                if (radio.phase === "starting" && match
                        && Number(match[1].split(":")[0]) === Number(owner.processId)) {
                    radio.peer = match[1];
                    radio.issue("snapshot", {});
                }
            }
        }
        onExited: {
            startup.stop();
            radio.peer = "";
            radio.wxRequested = false;
            radio.snapshot = null;
            radio.gain = null;
            radio.phase = "unavailable";
            if (!radio.errorText) radio.errorText = "WEATHER OWNER STOPPED";
        }
    }
    Process {
        id: client
        stdout: StdioCollector { id: receipt }
        onExited: (code, status) => {
            const raw = receipt.text;
            Qt.callLater(() => radio.handle(raw, code));
        }
    }
}
