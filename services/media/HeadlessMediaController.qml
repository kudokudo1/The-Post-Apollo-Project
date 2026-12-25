import QtQuick
import "../../components/MediaFormatArtwork.js" as MediaFormats
import Quickshell
import Quickshell.Io

// Thin local UI client for the persistent, user-private Hi-Fi controller.
// This component never starts MPD or the server and never issues mpc commands.
// Closing the deck only stops UI observation, not music playback.
Scope {
    id: bridge

    property bool polling: false
    // Opt in only from Hi-Fi. Local-only and independent Weather consumers
    // keep their respective existing behavior.
    property bool deckInternetScoped: false
    property bool deckInternetReady: false
    onDeckInternetReadyChanged: if (!deckInternetReady && queuedIntent
            && networkRequest(queuedIntent.action,queuedIntent.args,queuedIntent.target))
        cancelDeferredIntent("HI-FI INTERNET WAS WITHDRAWN")

    function networkRequest(action,args,target) {
        const picked=args.indexOf("--source");
        const source=picked>=0 ? args[picked+1] : target?.source || loaded?.ref?.source || "";
        return (["search","playlist","inspect","select","load","queue-add","play"].includes(action)
            && ["youtube","radio-browser","direct-stream"].includes(source))
            || (ownedDeckRadioRoute && ["search","inspect","select","load","play"].includes(action));
    }
    property bool ownedHifiRoute: false
    property bool ownedDeckRadioRoute: false
    property bool ownedOpticalRoute: false
    property string ownedHifiPeer: ""
    property bool routeReady: true
    property bool requireOwnedPeer: false
    readonly property bool permittedRoute: routeReady && (!requireOwnedPeer || ownedHifiPeer !== "")
    readonly property string routeKey: !permittedRoute ? "blocked"
        : ownedOpticalRoute ? "optical:" + ownedHifiPeer
        : ownedDeckRadioRoute ? "deck-radio:" + ownedHifiPeer
        : ownedHifiRoute ? "owned:" + ownedHifiPeer : "shared"
    property string requestRoute: ""
    // Empty leaves the legacy Weather caller unchanged. The Hi-Fi owner
    // supplies one opaque version of its currently visible gesture context.
    property string intentContext: ""
    property string intentSelectionContext: ""
    property string deferredMessage: ""
    readonly property string deferredAction: queuedIntent ? queuedIntent.action : ""
    property var queuedIntent: null
    property var activeRequest: null
    property int routeGeneration: 0
    // Legacy Hi-Fi leaves default; Weather RADIO uses a scoped catalog.
    // Only browsing/selection are per-client, MPD playback stays shared.
    property string radioClient: "default"
    property int pollingInterval: 2400
    property var snapshot: null
    property string message: "SELECT A STATION TO LOAD"
    property string errorText: ""
    property string pendingAction: ""
    signal loadFinished(var ref)
    signal libraryFolderRequestFinished(bool accepted, string reason)
    signal libraryCassettePlayFinished(bool accepted, string reason)
    signal libraryFavoritePlayFinished(bool accepted, string reason)
    signal libraryCassetteEjectFinished(bool accepted, string reason)
    signal deckQueueAddFinished(bool accepted, string reason)
    signal deckQueueRemoveFinished(bool accepted, string reason)
    // Snapshot polling is read-only observation, not a user-initiated load.
    // Never pulse/disable the cassette or transport keys every 2.4 seconds.
    readonly property bool busy: commandProcess.running && pendingAction !== "snapshot"
    readonly property string playbackState:
        snapshot && snapshot.session ? String(snapshot.session.state || "unloaded") : "unknown"
    readonly property bool ownsPlayback:
        !!(snapshot && snapshot.session && snapshot.session.ownedByController)
    readonly property var loaded:
        snapshot && snapshot.loaded ? snapshot.loaded : null
    readonly property var browse:
        snapshot && snapshot.browse ? snapshot.browse : null
    readonly property var selection:
        snapshot && snapshot.selection ? snapshot.selection : null
    property var inspectedItem: null
    property var deckQueue: null

    function readDeckQueue(quiet = false) {
        return startRequest("queue", [], null, null, quiet);
    }

    function addDeckQueueTrack(ref) {
        if (!ownedHifiRoute || ownedDeckRadioRoute || !requireOwnedPeer || !ownedHifiPeer
                || ref?.source !== "local-mpd" || ref?.kind !== "track"
                || typeof ref.id !== "string" || !ref.id.length || ref.id.length > 4096
                || ref.id.includes("://")) return false;
        return startRequest("queue-add", ["--source=local-mpd", "--", ref.id], null, null);
    }

    function canRemoveDeckQueueTrack(item) {
        const session = snapshot?.session;
        return !!(ownedHifiRoute && !ownedDeckRadioRoute && requireOwnedPeer && ownedHifiPeer
            && permittedRoute && !activeRequest && deckQueue && item?.ref?.source === "local-mpd"
            && item.ref.kind === "track" && typeof item.ref.id === "string" && !item.ref.id.includes("://")
            && /^[0-9]+$/.test(item.queueId || "") && session?.observed === true
            && String(session.current?.queueId ?? "") !== String(item.queueId)
            && sameOwner(deckQueue.stamp, ownerStamp(snapshot))
            && deckQueue.items.some(row => row.queueId === item.queueId && row.ref?.id === item.ref.id));
    }

    function removeDeckQueueTrack(item) {
        if (!canRemoveDeckQueueTrack(item)) return false;
        // Its exact managed controller peer pins the MPD process that minted this queue ID.
        return startRequest("queue-remove", ["--", item.queueId], null, null);
    }

    function playDeckQueueRow(item) {
        if (!deckQueue || !item?.ref || item.ref.source !== "local-mpd"
                || item.ref.id.includes("://") || !/^[0-9]+$/.test(item.queueId || "")
                || !deckQueue.items.some(row => row.queueId === item.queueId && row.ref?.id === item.ref.id))
            return false;
        return startRequest("queue-play", ["--queue-id=" + item.queueId, "--file=" + item.ref.id],
                            deckQueue.stamp, null);
    }

    function ownerStamp(value) {
        return value && /^[0-9a-f]{32}$/.test(String(value.ownerEpoch || ""))
                && Number.isInteger(value.generation) && value.generation >= 0
            ? {epoch: value.ownerEpoch, generation: value.generation} : null;
    }

    function sameOwner(a, b) {
        return !!(a && b && a.epoch === b.epoch && a.generation === b.generation);
    }

    function playTarget(value) {
        const entry = value?.loaded;
        const ref = entry?.ref;
        const queueId = String(entry?.queueId || "");
        const stageId = String(entry?.stageId || "");
        const legacy = /^[0-9]+$/.test(queueId) && !stageId;
        const staged = !queueId && (ownedHifiRoute || ownedDeckRadioRoute) && requireOwnedPeer && !!ownedHifiPeer
            && /^(?:[0-9a-f]{32}|[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})$/.test(stageId)
            && ["radio-browser", "direct-stream"].includes(ref?.source);
        if ((!legacy && !staged) || !ref
                || !["local-mpd", "radio-browser", "direct-stream"].includes(ref.source)
                || typeof ref.id !== "string" || !ref.id.length || ref.id.length > 4096)
            return null;
        return {queueId: queueId, stageId: stageId, source: ref.source, id: ref.id};
    }

    function samePlayTarget(a, b) {
        return !!(a && b && a.queueId === b.queueId && a.stageId === b.stageId && a.source === b.source && a.id === b.id);
    }

    function cancelDeferredIntent(reason) {
        const candidate = queuedIntent;
        if (!candidate) return false;
        queuedIntent = null;
        deferredMessage = reason || (candidate.action.toUpperCase() + " CANCELED // CONTEXT CHANGED");
        if (candidate.action === "load") loadFinished(null);
        return true;
    }

    function startRequest(action, args, expected, target, quiet = false, opticalSeat = false) {
        if (commandProcess.running || activeRequest || !permittedRoute)
            return false;
        const remote = deckInternetScoped && networkRequest(action,args,target);
        if (remote && !deckInternetReady) {
            deferredMessage="HI-FI INTERNET OFF / RAISE ANTENNA";
            return false;
        }
        const argv = [
            "/usr/bin/python3",
            Quickshell.shellPath("scripts/media/media_controller_cli.py")
        ];
        if (ownedOpticalRoute) {
            if (!ownedHifiPeer) return false;
            argv.push("--owned-optical","--owned-optical-peer",ownedHifiPeer);
        } else if (ownedDeckRadioRoute) {
            if (!ownedHifiPeer) return false;
            argv.push("--owned-deck-radio","--owned-deck-radio-peer",ownedHifiPeer);
        } else if (ownedHifiRoute) {
            argv.push("--owned-hifi");
            if (ownedHifiPeer) argv.push("--owned-hifi-peer",ownedHifiPeer);
        }
        if (remote) argv.push("--hifi-antenna");
        if (opticalSeat) argv.push("--optical-seat");
        if (expected)
            argv.push("--expect-owner-epoch", expected.epoch, "--expect-generation", String(expected.generation));
        argv.push(action);
        for (let i = 0; i < args.length; i++)
            argv.push(String(args[i]));
        if (target)
            argv.push(target.stageId ? "--expect-stage-id" : "--expect-queue-id",
                      target.stageId || target.queueId, "--expect-source", target.source,
                      "--expect-media-id=" + target.id);
        pendingAction = action;
        requestRoute = routeKey;
        activeRequest = {action: action, route: routeKey, generation: routeGeneration,
                         client: radioClient, deferred: !!expected, loadReported: false, quiet: quiet,
                         exactTarget: target};
        commandProcess.exec(argv);
        return true;
    }

    function issue(action, additionalArgs) {
        const args = (additionalArgs || []).map(value => String(value));
        if (!permittedRoute) return false;
        if (!activeRequest && !commandProcess.running) {
            if (action !== "snapshot") deferredMessage = "";
            const strict = ownedDeckRadioRoute && ["select","load","play","pause","stop"].includes(action);
            const expected = strict ? ownerStamp(snapshot) : null;
            const target = strict && action === "play" ? playTarget(snapshot) : null;
            if (strict && (!expected || (action === "play" && !target))) {
                deferredMessage = action.toUpperCase() + " NOT SENT // WAIT FOR VERIFIED RADIO STATUS";
                refresh();
                return false;
            }
            return startRequest(action, args, expected, target);
        }
        if (!intentContext || action === "snapshot" || activeRequest?.action !== "snapshot")
            return false;
        if (action === "stop") {
            cancelDeferredIntent("PENDING ACTION CANCELED // RETRY STOP");
            if (deferredMessage !== "PENDING ACTION CANCELED // RETRY STOP")
                deferredMessage = "STOP NOT SENT // RETRY AFTER STATUS CHECK";
            return false;
        }
        if (queuedIntent) {
            deferredMessage = queuedIntent.action.toUpperCase() + " PENDING // NEW ACTION NOT SENT";
            return false;
        }
        if (!["search", "inspect", "select", "load", "play"].includes(action)
                || (action === "load" && !args.includes("--uri"))) {
            deferredMessage = action.toUpperCase() + " NOT SENT // RETRY AFTER STATUS CHECK";
            return false;
        }
        const expected = ownerStamp(snapshot);
        const target = action === "play" ? playTarget(snapshot) : null;
        if (!expected || (action === "play" && (!target || snapshot?.session?.observed !== true))) {
            deferredMessage = action.toUpperCase() + " NOT SENT // WAIT FOR VERIFIED STATUS";
            return false;
        }
        queuedIntent = {action: action, args: args, context: intentContext, route: routeKey,
                        selectionContext: action === "search" ? null : intentSelectionContext,
                        generation: routeGeneration, client: radioClient,
                        expected: expected, target: target};
        deferredMessage = action.toUpperCase() + " PENDING // CHECKING PLAYER";
        // true means ownership of the user gesture was accepted; only the
        // actual command receipt (or cancellation) completes a LOAD.
        return true;
    }

    function drainDeferred(fresh) {
        const candidate = queuedIntent;
        if (!candidate) return;
        if (!fresh || !sameOwner(candidate.expected, ownerStamp(snapshot))
                || (candidate.action === "play" && (snapshot?.session?.observed !== true
                    || !samePlayTarget(candidate.target, playTarget(snapshot))))) {
            cancelDeferredIntent(candidate.action.toUpperCase() + " NOT SENT // PLAYER STATUS CHANGED");
            return;
        }
        if (!intentContext || candidate.context !== intentContext || candidate.route !== routeKey
                || candidate.generation !== routeGeneration || candidate.client !== radioClient
                || (candidate.selectionContext !== null && candidate.selectionContext !== intentSelectionContext)) {
            cancelDeferredIntent();
            return;
        }
        // No second queue/implicit PLAY. Start this exact request once.
        if (startRequest(candidate.action, candidate.args, candidate.expected, candidate.target)) {
            queuedIntent = null;
            deferredMessage = candidate.action.toUpperCase() + " SENT // WAITING FOR PLAYER";
        } else {
            cancelDeferredIntent(candidate.action.toUpperCase() + " NOT SENT // RETRY");
        }
    }

    function playLibraryCassette(folder, expected) {
        return ownedHifiRoute && !ownedDeckRadioRoute && !ownedOpticalRoute && requireOwnedPeer
            && permittedRoute && !!expected && sameOwner(expected,ownerStamp(snapshot))
            && snapshot?.libraryFolder?.state === "ready" && snapshot.libraryFolder.activeFolder === folder
            && startRequest("library-cassette-play", ["--folder="+folder], expected, null);
    }

    function ejectLibraryCassette(folder, expected, cue) {
        return ownedHifiRoute && !ownedDeckRadioRoute && !ownedOpticalRoute && requireOwnedPeer
            && permittedRoute && !!expected && sameOwner(expected,ownerStamp(snapshot))
            && cue?.source === "local-mpd" && samePlayTarget(cue,playTarget(snapshot))
            && snapshot?.libraryFolder?.activeFolder === folder
            && startRequest("library-cassette-eject", ["--folder="+folder], expected, cue);
    }

    function playLibraryFavorite(folder, path) {
        return ownedHifiRoute && !ownedDeckRadioRoute && requireOwnedPeer && !!ownedHifiPeer
            && typeof folder === "string" && folder.charAt(0) === "/" && folder.length <= 4096
            && typeof path === "string" && path.startsWith(folder + "/") && path.length <= 4096
            && startRequest("library-favorite-play", ["--folder=" + folder, "--file=" + path], null, null);
    }

    function changeLibraryFolder(folder) {
        return ownedHifiRoute && !ownedDeckRadioRoute && requireOwnedPeer && !!ownedHifiPeer
            && typeof folder === "string" && folder.charAt(0) === "/" && folder.length <= 4096
            && startRequest("library-folder-set", ["--folder=" + folder], null, null);
    }

    function refresh() {
        if (radioClient === "default")
            issue("snapshot", []);
        else
            issue("snapshot", ["--client", radioClient]);
    }

    // All browsing/selection requests use the same versioned CLI and private socket.
    // None of these methods starts playback or mutates another player's audio.
    function searchMedia(source, query, cursor) {
        if ((source !== "local-mpd" && source !== "youtube"
                && source !== "radio-browser")
                || typeof query !== "string"
                || (query.trim().length === 0 && source === "youtube")
                || query.length > 256)
            return false;
        const args = [query, "--source", source];
        if (cursor !== undefined && cursor !== null && cursor !== "") {
            if ((source !== "youtube" && source !== "radio-browser")
                    || typeof cursor !== "string"
                    || cursor.length > 256)
                return false;
            args.push("--cursor", cursor);
        }
        if (source === "radio-browser" && radioClient !== "default")
            args.push("--client", radioClient);
        return issue("search", args);
    }

    function mediaRefArgs(ref) {
        if (!ref || typeof ref.id !== "string" || !ref.id.length
                || ref.id.length > 4096
                || (ref.source !== "local-mpd" && ref.source !== "youtube"
                    && ref.source !== "direct-stream"
                    && ref.source !== "radio-browser"))
            return null;
        const args = [ref.id, "--source", ref.source];
        if (ref.source === "radio-browser" && radioClient !== "default")
            args.push("--client", radioClient);
        return args;
    }

    function inspectMedia(ref) {
        const args = mediaRefArgs(ref);
        return args !== null && issue("inspect", args);
    }

    // SELECT stages media; LOAD queues it without autoplay; PLAY is separate.
    function selectMedia(ref) {
        const args = mediaRefArgs(ref);
        return args !== null && issue("select", args);
    }

    function loadSelectedMedia() {
        if (intentContext) {
            if (selection?.source === "direct-stream") return loadRadio(selection.id);
            return loadMedia(selection);
        }
        if (radioClient !== "default")
            return issue("load", ["--client", radioClient]);
        return issue("load", []);
    }

    // Contextual ENTER cues an exact local track or guarded radio station
    // without autoplay. YouTube and collection loading stay unavailable.
    function loadMedia(ref, favorite) {
        const args = mediaRefArgs(ref);
        if (args === null || (ref.source !== "local-mpd"
                              && ref.source !== "radio-browser"))
            return false;
        if (favorite === true) {
            if (ref.source !== "radio-browser" || radioClient !== "default"
                    || !/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/.test(ref.id))
                return false;
            return issue("load", ["--uri", ref.id, "--source", ref.source, "--favorite"]);
        }
        if (ref.source === "radio-browser" && radioClient !== "default")
            return issue("load", ["--uri", ref.id, "--source", ref.source,
                                  "--client", radioClient]);
        return issue("load", ["--uri", ref.id, "--source", ref.source]);
    }

    function loadRadio(url) {
        if (typeof url !== "string" || !url.startsWith("https://"))
            return false;
        return issue("load", ["--source", "direct-stream", "--uri", url]);
    }

    function isOpticalTrack(ref) {
        return ref?.source === "local-mpd" && ref.kind === "track"
            && typeof ref.id === "string" && ref.id.length <= 4096 && ref.id.length > 4
            && !ref.id.includes("://") && !ref.id.split("/").includes("..")
            && !/[\r\n]/.test(ref.id) && MediaFormats.audioSeatAllowed(ref.id);
    }
    // Legacy WAV callers remain WAV-specific.
    function isOpticalWav(ref) { return isOpticalTrack(ref) && /\.wav$/i.test(ref.id); }
    function canCueOpticalWav(ref) { return isOpticalWav(ref) && canCueOpticalTrack(ref); }
    function cueOpticalWav(ref) { return canCueOpticalWav(ref) && cueOpticalTrack(ref); }
    function opticalLeaseHere(lease) {
        return !!(lease && ownedHifiRoute && !ownedDeckRadioRoute && permittedRoute && !errorText
            && routeKey === lease.route && ownerStamp(snapshot)?.epoch === lease.epoch
            && isOpticalTrack(lease.ref) && /^[0-9]+$/.test(lease.queueId));
    }
    function opticalLoadedMatches(lease) {
        const target = playTarget(snapshot);
        return opticalLeaseHere(lease) && target?.source === lease.ref.source
            && target.id === lease.ref.id && target.queueId === lease.queueId;
    }
    function opticalCurrentMatches(lease) {
        const session = snapshot?.session, item = session?.current;
        return opticalLeaseHere(lease) && session?.observed === true && session.ownedByController === true
            && ["play","pause"].includes(session.state) && String(item?.queueId ?? "") === lease.queueId
            && item?.ref?.source === lease.ref.source && item.ref.id === lease.ref.id;
    }
    function canPreviewOpticalTrack(ref) {
        // A read-only observer can finish during the insertion animation;
        // an actual command or stale/missing route cannot be raced this way.
        return ownedHifiRoute && !ownedDeckRadioRoute && permittedRoute && !errorText
            && (!activeRequest || activeRequest.action === "snapshot") && !queuedIntent
            && !!ownerStamp(snapshot) && snapshot?.session?.observed === true
            && ["stop","unloaded"].includes(playbackState) && isOpticalTrack(ref);
    }
    function canCueOpticalTrack(ref) {
        return !activeRequest && !commandProcess.running && canPreviewOpticalTrack(ref);
    }
    function cueOpticalTrack(ref, parkedQueueId = "") {
        if (!canCueOpticalTrack(ref)) return false;
        const expected = parkedQueueId ? playTarget(snapshot) : null;
        if (parkedQueueId && (expected?.queueId !== parkedQueueId || expected.id !== ref.id
                || expected.source !== ref.source)) return false;
        return startRequest("load", ["--uri",ref.id,"--source","local-mpd"],ownerStamp(snapshot),expected,false,true);
    }
    function canOpticalTransport(action,lease) {
        if (!opticalLeaseHere(lease) || activeRequest || commandProcess.running || queuedIntent
                || snapshot?.session?.observed !== true) return false;
        if (action === "play") return opticalLoadedMatches(lease)
            && (["stop","unloaded"].includes(playbackState) || opticalCurrentMatches(lease));
        return ["pause","stop","rewind5","forward5"].includes(action)
            && opticalCurrentMatches(lease) && (action !== "pause" || playbackState === "play");
    }
    function seekOpticalCue(lease,positionMs) {
        if(!ownedOpticalRoute||!canOpticalTransport("rewind5",lease)||!Number.isInteger(positionMs)||positionMs<0)return false;
        return startRequest("optical-cue-seek",[positionMs],ownerStamp(snapshot),
            {stageId:"",queueId:lease.queueId,source:lease.ref.source,id:lease.ref.id},false,false);
    }
    function opticalTransport(action,lease) {
        if (!canOpticalTransport(action,lease)) return false;
        const seconds = action === "rewind5" ? ["-5"] : action === "forward5" ? ["5"] : [];
        const command = seconds.length ? "seek" : action;
        return startRequest(command,seconds,ownerStamp(snapshot),
            {stageId:"",queueId:lease.queueId,source:lease.ref.source,id:lease.ref.id},false,true);
    }

    function transport(action) {
        const commands = {
            "play": ["play"],
            "pause": ["pause"],
            "stop": ["stop"],
            "previous": ["previous"],
            "next": ["next"],
            "rewind5": ["seek", "-5"],
            "forward5": ["seek", "5"]
        };
        const cmd = commands[action];
        if (!cmd)
            return false;
        return issue(cmd[0], cmd.slice(1));
    }

    function reportLoad(ref) {
        if (!activeRequest || activeRequest.action !== "load" || activeRequest.loadReported)
            return;
        activeRequest.loadReported = true;
        loadFinished(ref);
    }

    function commandFailed(reason) {
        if (activeRequest?.quiet) { deckQueue = null; return false; }
        reportLoad(null);
        errorText = reason;
        message = errorText;
        if (activeRequest?.deferred) deferredMessage = reason;
        return false;
    }

    function acceptResponse(raw, exitCode) {
        let payload;
        try {
            payload = JSON.parse(String(raw || ""));
            if (!payload || payload.version !== 1 || typeof payload.ok !== "boolean"
                    || (payload.ok && (!payload.result || typeof payload.result !== "object"
                        || Array.isArray(payload.result))))
                throw new Error("Unexpected controller response");
        } catch (err) {
            return commandFailed("BAD CONTROLLER RESPONSE");
        }
        if (payload.ok && exitCode !== 0)
            return commandFailed("CONTROLLER RESPONSE NOT VERIFIED");
        if (!payload.ok)
            return commandFailed(payload.error
                ? String(payload.error.code || "CONTROLLER REFUSED") : "CONTROLLER REFUSED");
        if (!activeRequest?.quiet) errorText = "";
        if (pendingAction === "library-cassette-eject") {
            const receipt = payload.result.ejected, expected = activeRequest?.exactTarget;
            if (!expected || receipt?.queueId !== expected.queueId || receipt.ref?.source !== expected.source
                    || receipt.ref?.id !== expected.id || payload.result.commandIssued !== true
                    || payload.result.session?.observed !== true
                    || !["stop","unloaded"].includes(payload.result.session.state))
                return commandFailed("EXACT CASSETTE EJECT NOT CONFIRMED");
            snapshot = Object.assign({},snapshot || {},{loaded:null,session:payload.result.session,
                ownerEpoch:payload.ownerEpoch,generation:payload.generation});
        } else if (pendingAction === "snapshot") {
            snapshot = payload.result;
        } else if (pendingAction === "queue") {
            const stamp = ownerStamp(payload);
            if (!stamp || !Array.isArray(payload.result.items))
                return commandFailed("QUEUE RESPONSE NOT VERIFIED");
            deckQueue = {stamp: stamp, items: payload.result.items};
        } else {
            // Search and staged selection update local view data immediately.
            // The next snapshot reconciles this with the persistent controller.
            if (pendingAction === "queue-remove") {
                const stamp = ownerStamp(payload);
                if (!deckQueue || !stamp || !/^[0-9]+$/.test(payload.result.removed || "")
                        || payload.result.commandIssued !== true)
                    return commandFailed("QUEUE REMOVAL NOT VERIFIED");
                deckQueue = {stamp, items: deckQueue.items.filter(row => row.queueId !== payload.result.removed)};
            }
            if (pendingAction === "library-folder-set" && payload.result.libraryFolder) {
                snapshot = Object.assign({}, snapshot || {}, {libraryFolder: payload.result.libraryFolder});
            } else if (pendingAction === "search" && payload.result.browse) {
                snapshot = Object.assign({}, snapshot || {},
                                         { browse: payload.result.browse });
                inspectedItem = null;
            } else if (pendingAction === "select" && payload.result.selection) {
                snapshot = Object.assign({}, snapshot || {},
                                         { selection: payload.result.selection });
            } else if (pendingAction === "inspect" && payload.result.item) {
                inspectedItem = payload.result.item;
            }
            const receipt = ownerStamp(payload);
            const prior = ownerStamp(snapshot);
            if (receipt && (prior?.epoch === receipt.epoch || !prior))
                snapshot = Object.assign({}, snapshot || {},
                                         {ownerEpoch: receipt.epoch, generation: receipt.generation});
            else if (receipt && prior.epoch !== receipt.epoch)
                snapshot = null;  // Do not relabel data from a previous controller.
            if (pendingAction === "load") {
                const result=payload.result;
                const ref=result?.loaded?.ref;
                if (ref && result.commandIssued === true) {
                    snapshot=Object.assign({},snapshot || {},{loaded:result.loaded,session:result.session,radioHealth:null});
                    reportLoad(ref);
                } else return commandFailed("LOAD NOT CONFIRMED");
            }
            if ((pendingAction === "queue-play" || pendingAction === "library-favorite-play")
                    && payload.result.commandIssued === true && payload.result.loaded?.ref)
                snapshot = Object.assign({}, snapshot || {}, {loaded: payload.result.loaded,
                    session: payload.result.session, radioHealth: null});
            if (activeRequest?.deferred) deferredMessage = "";
            // A successful command result is NOT evidence of audible output.
            message = pendingAction.toUpperCase() + " / COMMAND ACCEPTED";
            followup.restart();
        }
        return true;
    }

    function finishRequest(request, raw, exitCode, exitStatus) {
        if (!request || activeRequest !== request || commandProcess.running)
            return;
        let fresh = false;
        if (request.generation === routeGeneration && request.route === routeKey && request.client === radioClient) {
            if (exitStatus !== 0 || (exitCode !== 0 && !String(raw || "").trim()))
                commandFailed("CONTROLLER CONNECTION FAILED");
            else
                fresh = acceptResponse(raw,exitCode);
        }
        pendingAction = "";
        requestRoute = "";
        activeRequest = null;
        if (request.action === "library-folder-set")
            libraryFolderRequestFinished(fresh, errorText);
        if (request.action === "library-favorite-play")
            libraryFavoritePlayFinished(fresh, errorText);
        if (request.action === "library-cassette-play")
            libraryCassettePlayFinished(fresh, errorText);
        if (request.action === "library-cassette-eject")
            libraryCassetteEjectFinished(fresh,errorText);
        if (request.action === "queue-add")
            deckQueueAddFinished(fresh, errorText);
        if (request.action === "queue-remove")
            deckQueueRemoveFinished(fresh, errorText);
        if (request.action === "snapshot") drainDeferred(fresh);
        if (permittedRoute && polling && request.generation !== routeGeneration)
            followup.restart();
    }

    function invalidateRoute() {
        routeGeneration++;
        cancelDeferredIntent();
        reportLoad(null);
        requestRoute="";
        snapshot=null;
        inspectedItem=null;
        deckQueue=null;
        errorText="";
        message="SELECT A STATION TO LOAD";
        followup.stop();
        // An already-dispatched user command could be mutating its old
        // backend. Never preempt it or accept its response as the new route.
        if (permittedRoute && polling && !activeRequest) followup.restart();
    }

    onRouteKeyChanged: invalidateRoute()
    onRadioClientChanged: invalidateRoute()
    onIntentContextChanged: if (queuedIntent && queuedIntent.context !== intentContext) cancelDeferredIntent()
    onIntentSelectionContextChanged: if (queuedIntent && queuedIntent.selectionContext !== null
                                            && queuedIntent.selectionContext !== intentSelectionContext)
                                        cancelDeferredIntent()
    onPollingChanged: if (!polling) cancelDeferredIntent()

    Process {
        id: commandProcess
        stdout: StdioCollector { id: stdoutCollector }
        onExited: function(exitCode, exitStatus) {
            const request=bridge.activeRequest;
            const raw=stdoutCollector.text;
            // A new Process.exec is only allowed after this Process retires.
            Qt.callLater(() => bridge.finishRequest(request,raw,exitCode,exitStatus));
        }
    }

    Timer {
        id: followup
        interval: 250
        repeat: false
        onTriggered: bridge.refresh()
    }

    Timer {
        interval: bridge.pollingInterval
        repeat: true
        running: bridge.polling
        triggeredOnStart: true
        onTriggered: bridge.refresh()
    }
}
