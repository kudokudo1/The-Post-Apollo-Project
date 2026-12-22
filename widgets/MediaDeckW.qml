import "MediaDeckTrayRhythm.js" as TrayRhythm
import "../components/Px7FormatExamples.js" as Px7Examples
import "../components/Px9NumericEntry.js" as Px9Numeric
import "MediaDeckOpticalDropGeometry.js" as OpticalDropGeometry
import QtQuick
import "MediaDeckConnectedRail.js" as ConnectedRail
import "MediaDeckInstrumentShape.js" as InstrumentShape
import "ShelfMediaSlotPolicy.js" as ShelfTop
import "../components/MediaDeckCelestialStar.js" as CelestialStar
import "../components/PrismArtwork.js" as TrayPrismArtwork
import QtQuick.Shapes
import QtQuick.Effects as DomeEffects
import QtQuick.Window
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../services/media"
import "../components/MediaCassetteDeckState.js" as CassetteState
import "../components/MediaCassettePhysical.js" as PhysicalCassette
import "../components/Px7VoiceOGraph.js" as Px7Voice
import "../components/Px7DiscStack.js" as Px7DiscStack
import "../components/Px7DomeTrackball.js" as DomeTrackball
import "MediaDeckPx7OrbGeometry.js" as Px7Orb
import "../components/MediaFormatArtwork.js" as MediaFormats
import "../components"
import "MediaDeckPx6PatchIntent.js" as PatchIntent
import "MediaDeckJackDimensions.js" as JackDimensions
import "MediaDeckOpticalPortLayout.js" as OpticalPorts
import "MediaDeckCordGeometry.js" as CordGeometry
import "MediaDeckHdmiGeometry.js" as HdmiGeometry
import "MediaDeckTrayHdmiRail.js" as TrayHdmiRail
import "MediaDeckLooseDiscWheel.js" as DiscWheel

// Initial Hi-Fi deck chassis. Adapted from MenuTemplate.qml.template:
// a transparent PanelWindow, explicit open state, screen-edge anchors and
// three structural sections. Hardware artwork/controls come later.
PanelWindow {
    id: deck
    property string opticalDiscKind: ""
    property Component opticalDiscArtwork
    property real opticalSpindleAngle: 0
    property int mountedDiscWheelRevision: 0
    function mountedHandAngle(receipt) {
        return mountedDiscWheelRevision >= 0 ? DiscWheel.mountedAngle(receipt) : 0;
    }
    function turnExposedDisc(receipt,event) {
        if (!receipt || !event || event.buttons) return false;
        const turn = DiscWheel.delta(event.pixelDelta.y,event.angleDelta.y);
        if (!turn) return false;
        DiscWheel.turnMounted(receipt,turn);
        mountedDiscWheelRevision = (mountedDiscWheelRevision + 1) % 1000000;
        return true;
    }
    readonly property alias opticalSpindleSeat: opticalSpindle
    readonly property var opticalPlaybackLease: opticalTransport.seat
    property var desktopGearWorkspace: null
    function desktopGearWorkOn(output) {
        if (!output?.name) return false;
        if (menuOpen && (screen === output || screen?.name === output.name)) return true;
        // A real detached native face remains a work surface after the
        // main deck closes. Hidden/prestage or wrong-output owners do not.
        return [[px1Detached, px1NativeHost.item], [px2Detached, px2NativeHost.item],
            [px6Detached, px6NativeHost.item], [px7Detached, px7NativeHost.item],
            [opticalDetached, opticalNativeHost.item], [contextTrayDetached, contextNativeHost.item],
            [receiverDetached, receiverNativeHost.item]]
            .some(([detached,face])=>detached && face?.visible === true
                && face.hasExactOriginOn?.(output) === true);
    }
    readonly property bool hifiInternetIntent: contextWifiAntenna.internetIntentEnabled
    readonly property bool hifiInternetReady: deckInternetLease.ready
    MediaDeckInternetLease {
        id:deckInternetLease
        intent:deck.hifiInternetIntent
    }
    readonly property bool opticalTransportFocus: opticalOpen && opticalTransport.selected && catalogSource === "local-mpd"
        && transportMode === "mpd" && playbackController === ownedMpd && !deckQueueOpen
    readonly property var opticalTrackCandidate: opticalOpen && navigationZone === 1 && catalogSource === "local-mpd"
        && transportMode === "mpd" && playbackController === ownedMpd && !deckQueueOpen
        && !libraryFoldersOpen && !hifiOutputOpen && !pendingLoadController
        && ownedMpd.isOpticalTrack(highlightedItem?.ref) ? highlightedItem : null
    // A highlight is only a candidate, never an object or a load. X or
    // explicit tuner Select can issue this exact observed row as a disc.
    readonly property string opticalCatalogEpoch: ownedMpd.ownerStamp(ownedMpd.snapshot)?.epoch ?? ""
    readonly property var opticalLibraryDisc: !!managedOptical.musicFolder && opticalCatalogEpoch && opticalTrackCandidate
        ? Object.freeze({kind:"library", name:opticalTrackCandidate.ref.id,
            ref:opticalTrackCandidate.ref, title:opticalTrackCandidate.title, folder:managedOptical.musicFolder,
            route:opticalSameCatalog ? opticalMpd.routeKey : "",
            epoch:opticalSameCatalog ? opticalMpd.ownerStamp(opticalMpd.snapshot)?.epoch : "",
            catalogEpoch:opticalCatalogEpoch}) : null
    property var issuedOpticalCatalogDisc: null
    function sameOpticalCatalogCandidate(disc) {
        return !!disc?.catalogEpoch && issuedOpticalCatalogDisc===disc
            && ejectedTakeDisc.windows.some(s=>s.disc===disc && s.parkedOutput===screen)
            && ownedMpd.permittedRoute && !ownedMpd.errorText && disc.catalogEpoch===opticalCatalogEpoch
            && disc.folder===managedOptical.musicFolder && libraryFolderState?.activeFolder===disc.folder
            && Math.abs(opticalSpindle.discRectFor(MediaFormats.spindleKind(
                MediaFormats.formatFor(disc.name))).width-disc.diameter)<.25
            && (!disc.epoch || (opticalMpd.ownerStamp(opticalMpd.snapshot)?.epoch===disc.epoch
                && opticalMpd.routeKey===disc.route));
    }
    Process {
        id: selectedCatalogCover
        property var pendingRef: null
        stdout: StdioCollector { id: selectedCatalogCoverText }
        onExited: code => {
            const request = pendingRef;
            pendingRef = null;
            if (!request) return;
            let cover = "";
            try { if (code === 0) cover = JSON.parse(selectedCatalogCoverText.text)?.coverPng || ""; } catch (_) {}
            deck.setOutSelectedOpticalCatalog(request, cover);
        }
    }
    function setOutSelectedOpticalCatalog(request = null, coverPng = "") {
        const candidate=opticalLibraryDisc, mouth=opticalCartridgeMouth();
        if (!candidate || !mouth || opticalCartridgePacket || opticalCartridgeStaged || opticalCartridgeCdHover
                || bayCassettePreview?.which==="OPTICAL" || bayCassetteAdmission?.target?.which==="OPTICAL"
                || opticalEjectStage || opticalAudioIntent || opticalDiscPickup.landing
                || opticalDiscPickup.awaitingSeat || !ownedMpd.permittedRoute || ownedMpd.errorText
                || libraryFolderState?.state!=="ready" || libraryFolderState.activeFolder!==candidate.folder) {
            browserStatus="OPTICAL SOURCE SLOT NOT READY / DISC NOT SET OUT";
            return false;
        }
        if (opticalTransport.seat?.ref.id===candidate.ref.id
                || (parkedOpticalReceipt?.kind==="library" && parkedOpticalReceipt.ref.id===candidate.ref.id
                    && parkedOpticalReceipt.folder===candidate.folder)) {
            browserStatus="THIS DISC IS ALREADY ON TOP OR OUT";
            return false;
        }
        if (issuedOpticalCatalogDisc && ejectedTakeDisc.windows.some(s=>s.disc===issuedOpticalCatalogDisc)) {
            browserStatus="RETURN OR DISMISS THE DISC ALREADY OUT";
            return false;
        }
        const type=MediaFormats.spindleKind(MediaFormats.formatFor(candidate.name));
        const d=opticalSpindle.discRectFor(type).width;
        if (!opticalSourceCartridge.acceptsWidth(d)) {
            browserStatus="SELECTED DISC DOES NOT FIT THE OPTICAL CARTRIDGE";
            return false;
        }
        const art=MediaFormats.artworkName(MediaFormats.formatFor(candidate.name));
        if (!art) return false;
        if (!request) {
            if (selectedCatalogCover.running) return false;
            selectedCatalogCover.pendingRef={id:candidate.ref.id, folder:candidate.folder,
                epoch:candidate.catalogEpoch, output:screen};
            selectedCatalogCover.exec(["/usr/bin/python3","-B",
                Quickshell.shellPath("scripts/media/hifi_catalog_cover.py"), candidate.folder,candidate.ref.id]);
            browserStatus="PREPARING SELECTED DISC";
            return true;
        }
        if (candidate.ref.id!==request.id || candidate.folder!==request.folder
                || candidate.catalogEpoch!==request.epoch || screen!==request.output) {
            if (browserStatus==="PREPARING SELECTED DISC") browserStatus="SELECTION CHANGED / DISC NOT SET OUT";
            return false;
        }
        const exact=Object.freeze(Object.assign({},candidate,{
            coverPng, ref:Object.freeze({source:candidate.ref.source,kind:candidate.ref.kind,id:candidate.ref.id}),
            kind:"library",diameter:d,caption:candidate.title || candidate.name,
            artwork:Qt.resolvedUrl("../assets/media/"+art+".svg")
        }));
        const exit=Qt.point(mouth.x,mouth.y+opticalSourceCartridge.height+3);
        if (!ejectedTakeDisc.issueCatalog(exact,exit)) {
            browserStatus="CLEAR ROOM BELOW OPTICAL TO SET OUT DISC";
            return false;
        }
        issuedOpticalCatalogDisc=exact;
        browserStatus="DISC SET OUT / DROP ON TOP SPINDLE";
        return true;
    }
    function canSeatOpticalLibrary(disc) {
        return disc?.kind === "library" && opticalSameCatalog && managedOptical.ready
            && managedOptical.musicFolder === disc.folder && (disc.queueId
                ? !!disc.epoch && opticalMpd.routeKey === disc.route
                    && opticalMpd.ownerStamp(opticalMpd.snapshot)?.epoch === disc.epoch
                : sameOpticalCatalogCandidate(disc) || shelfCatalogDiscValid(disc))
            && opticalMpd.canPreviewOpticalTrack(disc.ref);
    }

    MediaDeckOpticalTransport {
        id: opticalTransport
        player: opticalMpd
        onEjected: exact => deck.finishOpticalEject(exact,true)
        onEjectFailed: deck.rejectOpticalEject()
    }
    PersistentHifiPlayer {
        id: managedOptical
        role: "optical"
        // Once explicitly prepared, keep export observations alive while
        // folded, detached, or switching Library views.
        observing: deck.opticalOpen || deck.opticalOwnerProbed
        musicFolder: deck.libraryFolderState?.activeFolder || ""
    }
    property bool opticalOwnerProbed: false
    readonly property bool opticalSameCatalog: !!managedOptical.musicFolder
        && opticalMpd.snapshot?.libraryFolder?.activeFolder === managedOptical.musicFolder
    HeadlessMediaController {
        id: opticalMpd
        ownedHifiRoute: true
        ownedOpticalRoute: true
        requireOwnedPeer: true
        ownedHifiPeer: managedOptical.peer
        routeReady: managedOptical.ready
        polling: routeReady && (deck.opticalOpen || opticalTransport.selected)
        onRouteKeyChanged: if (deck.opticalEjectStage?.disc.kind === "library"
                && routeKey !== deck.opticalEjectStage.current.route) {
            opticalTransport.ejecting = false;
            deck.rejectOpticalEject();
        }
        onLoadFinished: ref => {
            const expected=opticalTransport.pending;
            if (opticalTransport.takeLoadReceipt(ref) && deck.awaitingParkedLibrary) {
                const disc=deck.awaitingParkedLibrary, seat=opticalTransport.seat;
                deck.awaitingParkedLibrary=null;
                deck.finishOpticalDiscDrop(disc,deck.opticalTransferOrigin?.disc===disc
                    && !!expected?.epoch && seat?.epoch===expected.epoch && seat?.route===expected.route
                    && seat?.ref.id===disc.ref.id && seat?.ref.source===disc.ref.source
                    && (!disc.epoch || seat.epoch===disc.epoch)
                    && (!disc.queueId || seat.queueId===disc.queueId));
            }
        }
    }
    property var weatherRadioStatus: null
    property var weatherRadioTransport: null
    signal weatherRadioOpenRequested()
    readonly property bool weatherBrowserVisible:
        transportMode === "mpd" && catalogSource === "weather-radio"
    readonly property var weatherTuneRows: weatherRadioTransport?.stationRows ?? []
    readonly property int weatherTuneIndex: weatherTuner.activeIndex
    function highlightWeatherStation(index) {
        return menuOpen && weatherBrowserVisible && weatherTuner.highlight(index);
    }
    function weatherTuneTicket(letter) {
        if (!menuOpen || !weatherBrowserVisible || !weatherRadioTransport?.stationCommandsReady)
            return null;
        const row = weatherTuneRows[weatherTuneIndex];
        if (!row || (letter !== "A" && letter !== "X")) return null;
        if (letter === "A" && row.key !== weatherRadioTransport.selectedStationKey) return null;
        return row.ticket;
    }
    function activateWeatherTune(letter, ticket) {
        return !!ticket && ticket === weatherTuneTicket(letter)
            && weatherRadioTransport.requestStation(letter === "X" ? "select" : "load", ticket);
    }
    property bool passiveLibraryReturn: false
    function openWeatherRadio() {
        if (!menuOpen || !weatherBrowserVisible) return false;
        weatherRadioOpenRequested();
        return true;
    }

    property bool hifiOutputOpen: false
    property var hifiOutputHighlight: null
    readonly property var hifiDeckOutChoice: ({nickname: "START LIBRARY IN DECK OUT MODE"})
    readonly property bool hifiDeckOutCanStart: splitLibraryView && managedLibrary.canStartDeckOut
    readonly property var librarySpeakerChoice: ({nickname: "START LIBRARY IN PX-6 PATCH MODE"})
    readonly property var hifiSpeakerAuxChoice: ({nickname: "START LIBRARY IN SPEAKER + AUX MODE"})
    readonly property bool hifiSpeakerAuxCanStart: splitLibraryView && managedLibrary.canStartSpeakerAux
    readonly property var radioDeckOutChoice: ({nickname: "START RADIO IN PX-6 PATCH MODE"})
    readonly property bool radioDeckOutCanStart: splitRadioView && managedRadio.canStartRadioDeckOut
        && !libraryDeckOut.socket
    readonly property var hifiOutputRows: hifiSetup.outputOptions.concat(
        hifiDeckOutCanStart ? [hifiDeckOutChoice, librarySpeakerChoice] : radioDeckOutCanStart ? [radioDeckOutChoice] : [],
        hifiSpeakerAuxCanStart ? [hifiSpeakerAuxChoice] : [])
    readonly property int hifiOutputIndex: hifiOutputRows.indexOf(hifiOutputHighlight)
    readonly property bool hifiOutputCanChoose: hifiOutputOpen && (hifiOutputHighlight === hifiDeckOutChoice || hifiOutputHighlight === librarySpeakerChoice
        ? hifiDeckOutCanStart : hifiOutputHighlight === hifiSpeakerAuxChoice
            ? hifiSpeakerAuxCanStart : hifiOutputHighlight === radioDeckOutChoice
            ? radioDeckOutCanStart : hifiSetup.canRequestOutput(hifiOutputHighlight))
    readonly property bool hifiOutputCanOpen: menuOpen && !deckQueueOpen && (hifiSetup.outputChoiceAvailable || hifiDeckOutCanStart || radioDeckOutCanStart)
    readonly property bool jackOutputUsable: hifiOutputCanOpen && jackHousing.visible
    readonly property bool hifiOutputShortcutAvailable: hifiOutputCanOpen && !jackHousing.visible
    property bool systemMixerAvailable: false
    signal systemMixerOpenRequested()
    property bool sysApolloSongHomeOccupied: true
    property bool wxApolloSongHomeOccupied: true
    readonly property var px6ChannelSurface: sideMixerReveal.item?.channelSurface ?? null
    // The accepted cord selects the source; no player, default device, or
    // existing PX-6 strip is changed by discovering or preparing a socket.
    readonly property var px6PatchSource: patchSockets.audioSourceFor("px6:patch-in")
    readonly property string px6PatchRequest: px6PatchSource
        ? JSON.stringify([px6PatchSource.wire, px6PatchSource.port, px6PatchSource.epoch]) : ""
    readonly property string px6PatchSpeakerReadback: px6ChannelSurface?.patchTicket || ""
    property string px6PatchSpeaker: ""
    onPx6PatchSpeakerReadbackChanged:
        px6PatchSpeaker = PatchIntent.speakerReadback(px6PatchSpeaker, px6PatchSpeakerReadback)
    readonly property string px6PatchIntent: PatchIntent.key(px6PatchRequest, px6PatchSpeaker)
    property string px6PatchAttempt: ""
    property string px6PatchInFlight: ""
    property bool px6PatchReady: false
    readonly property bool px6PatchLinked: px6PatchProcess.running
        && PatchIntent.usable(px6PatchIntent,px6PatchInFlight,px6PatchReady)
    function refreshPx6Patch() {
        const intent = PatchIntent.next(px6PatchAttempt,px6PatchIntent,px6PatchInFlight);
        if (!intent || px6PatchProcess.running) return;
        px6PatchReady = false;
        px6PatchAttempt = px6PatchInFlight = intent;
        const [source, speaker] = JSON.parse(intent);
        const [,port,epoch] = JSON.parse(source);
        px6PatchProcess.exec(["/usr/bin/python3", "-B",
            Quickshell.shellPath("scripts/audio/px6_patch_input.py"), port, epoch, speaker]);
    }
    onPx6PatchIntentChanged: {
        if (!px6PatchRequest) px6PatchAttempt = "";
        if (px6PatchInFlight) {
            if (px6PatchInFlight !== px6PatchIntent) {
                px6PatchAttempt = "";
                px6PatchReady = false;
                if (px6PatchProcess.running) px6PatchProcess.running = false;
            }
        } else Qt.callLater(refreshPx6Patch);
    }
    Process {
        id: px6PatchProcess
        stdout: SplitParser {
            onRead: line => {
                if (deck.px6PatchIntent && deck.px6PatchIntent === deck.px6PatchInFlight)
                    deck.px6PatchReady = line === "PATCH IN READY";
            }
        }
        onExited: {
            deck.px6PatchReady = false;
            deck.px6PatchInFlight = "";
            Qt.callLater(deck.refreshPx6Patch);
        }
    }
    MediaDeckTrayAudio {
        id: trayAudio
        source: patchSockets.audioSourceFor("tray:audio-in")
        presented: deck.menuOpen && deck.contextTrayOutside && contextTrayMotion.ready && !deck.contextTrayDetached
    }
    function px6SocketLevel(role) { return px6ChannelSurface?.socketLevel(role) ?? "idle"; }
    readonly property string px7PlaybackSocketLevel: {
        const replay = rightSidePanel.item?.transport;
        if (!recorderControlsReady || replay?.outputRouteReady !== true || !replay.hasTake) return "idle";
        if (replay.mixerMuted) return "muted";
        return replay.playing === true ? "live" : "idle";
    }

    // The five input delegates are indexed right-to-left. WX is strip 3
    // in the fixed REC, LIB, RAD, WX, EMP, SYS bank.
    readonly property int weatherJackDelegate: 4 - 3
    readonly property Item weatherRadioJack: mixerSourcePlugItems[weatherJackDelegate] ?? null
    // Supplied by the desktop for this output only. The deck itself is
    // placed inside the bar's exclusive zone; its drag preview ignores it.
    property real desktopTopReservation: 0
    readonly property real dragScreenTop: margins.top + Math.max(0, desktopTopReservation)
    // Physical chassis, excluding the transparent shadow and sidecar surfaces.
    readonly property rect externalCordChassis: menuOpen
        ? Qt.rect(margins.left + deckFrame.x, dragScreenTop + deckFrame.y,
            deckFrame.width, deckFrame.height) : Qt.rect(0, 0, 0, 0)
    readonly property real externalCordChassisCorner: housingCornerCut
    // Docked PX-6 hardware retracts under the real right-hand deck seam.
    // This is a paint-only host declaration; it creates no closed socket.
    function cordCoverFor(socketId) {
        if (!menuOpen || !screen || externalCordChassis.width <= 0) return null;
        if (socketId === "tray:hdmi" && !contextTrayMenuOpen && !contextTrayDetached
                && contextTrayMotion.progress < .995)
            return {owner: deck, screen, face: externalCordChassis, edge: "left",
                    corner: externalCordChassisCorner};
        if (socketId.startsWith("receiver:")) {
            if (receiverDetached || receiverReveal >= .995) return null;
            return {owner: deck, screen, face: externalCordChassis, edge: "bottom",
                    corner: externalCordChassisCorner};
        }
        if (sideMixerOpen || px6Detached || !socketId.startsWith("px6:")) return null;
        const bottomMounted = [mixerAuxOut.patchId, mixerCueOut.patchId,
            mixerMixOut.patchId, mixerPatchIn.patchId].includes(socketId);
        return {owner: deck, screen, face: externalCordChassis, edge: bottomMounted ? "bottom" : "right",
                corner: externalCordChassisCorner};
    }
    function activatePx6OutputJack() {
        if (systemMixerAvailable) { systemMixerOpenRequested(); return; }
        toggleHifiOutput();
    }

    function highlightHifiOutput(index) {
        if (!hifiOutputOpen || index < 0 || index >= hifiOutputRows.length) return false;
        hifiOutputHighlight = hifiOutputRows[index];
        return true;
    }

    function toggleHifiOutput() {
        if (hifiOutputOpen) { hifiOutputOpen = false; return true; }
        if (!hifiOutputCanOpen) return false;
        libraryFolders.opened = false;
        hifiOutputOpen = true;
        const currentIndex = hifiOutputRows.indexOf(hifiSetup.output);
        highlightHifiOutput(currentIndex >= 0 ? currentIndex : 0);
        controlKeys.forceActiveFocus(Qt.OtherFocusReason);
        return true;
    }

    function chooseHifiOutput(node) {
        if (!hifiOutputOpen) return false;
        if (node === hifiDeckOutChoice || node === librarySpeakerChoice) {
            const speaker = node === librarySpeakerChoice;
            if (!hifiDeckOutCanStart || !managedLibrary.startDeckOut(speaker)) return false;
            hifiOutputOpen = false;
            browserStatus = speaker ? "LIBRARY / STARTING PX-6 PATCH MODE · SILENT UNTIL PATCHED"
                : "DECK OUT / STARTING LIBRARY · SILENT UNTIL PATCHED";
            return true;
        }
        if (node === hifiSpeakerAuxChoice) {
            if (!hifiSpeakerAuxCanStart || !managedLibrary.startSpeakerAux()) return false;
            hifiOutputOpen = false;
            browserStatus = "LIBRARY / STARTING SPEAKER + AUX · PLAY SEPARATELY";
            return true;
        }
        if (node === radioDeckOutChoice) {
            if (!radioDeckOutCanStart || !managedRadio.startRadioDeckOut()) return false;
            hifiOutputOpen = false;
            browserStatus = "RADIO / STARTING PX-6 PATCH MODE · SILENT UNTIL PATCHED";
            return true;
        }
        if (!hifiSetup.requestOutput(node)) return false;
        hifiOutputHighlight = node;
        return true;
    }

    function dismissHifiScreenOrMenus() {
        if (libraryFolders.opened) return libraryFolders.back();
        if (hifiOutputOpen) { hifiOutputOpen = false; return true; }
        if (contextTrayCompassOpen || contextTrayCanBack) { contextTrayBack(); return true; }
        if (deckFrame.dismissMenus()) return true;
        // A detached instrument is its own window. B only dismisses
        // dock-owned faces; a detached window tucks through its own control.
        if (opticalOpen && !opticalDetached) { opticalOpen = false; return true; }
        if (rightSidePanelOpen && !px7Detached) { rightSidePanelOpen = false; return true; }
        if (sideMixerOpen && !px6Detached) { sideMixerOpen = false; return true; }
        return false;
    }

    onHifiOutputCanOpenChanged: if (!hifiOutputCanOpen) hifiOutputOpen = false
    onHifiOutputOpenChanged: if (!hifiOutputOpen) hifiOutputHighlight = null

    property bool deckQueueOpen: false
    property int deckQueueViewZone: 1
    property string deckQueueSelection: ""
    MediaDeckRadioQueue { id: radioStationQueue }
    readonly property bool stationQueueMode: deckQueueOpen && splitRadioView
    property var pendingStationQueuePlay: null
    readonly property var deckQueueRows: stationQueueMode ? radioStationQueue.items : playbackController?.deckQueue?.items || []
    readonly property int deckQueueIndex: deckQueueRows.findIndex(row => queueIdentity(row) === deckQueueSelection)
    readonly property var deckQueueSelected: deckQueueIndex >= 0 ? deckQueueRows[deckQueueIndex] : null
    readonly property bool deckQueueCanPlay: deckQueueOpen && !!deckQueueSelected && (stationQueueMode
        ? !pendingStationQueuePlay && (managedRadio.ready || managedRadio.canStart || managedRadio.starting)
        : deckQueueSelected.ref?.source === "local-mpd" && typeof deckQueueSelected.ref.id === "string"
            && !deckQueueSelected.ref.id.includes("://") && !playbackController.activeRequest)
    readonly property bool canRemoveQueuedStation: stationQueueMode && !!deckQueueSelected && !pendingStationQueuePlay
    readonly property string deckQueuePlayTicket: deckQueueCanPlay
        ? JSON.stringify([playbackController.routeKey, stationQueueMode ? null : playbackController.deckQueue.stamp,
            deckQueueSelection]) : ""
    readonly property var queueAddIdentityCandidate: !menuOpen || deckQueueOpen || hifiOutputOpen || libraryFoldersOpen
        || weatherBrowserVisible || transportMode !== "mpd" || (libraryUpdateRunning && splitLibraryView) ? null
        : splitRadioView ? (highlightedItem?.ref?.source === "radio-browser"
            && highlightedItem.ref.kind === "station" && validFavoriteId(highlightedItem.ref.id)
            && radioStationQueue.canAppend(highlightedItem) ? highlightedItem : null)
        : splitLibraryView && ownedMpd.permittedRoute
            && (!libraryFavoritesView || highlightedItem?.folder === libraryFolderState?.activeFolder)
            && highlightedItem?.ref?.source === "local-mpd" && highlightedItem.ref.kind === "track"
            ? highlightedItem : null
    readonly property string queueAddIdentity: queueAddIdentityCandidate
        ? JSON.stringify([catalogSource, queueAddIdentityCandidate.ref.source, queueAddIdentityCandidate.ref.id,
            splitRadioView ? "" : ownedMpd.routeKey]) : ""
    readonly property var queueAddCandidate: splitRadioView || !ownedMpd.activeRequest
        ? queueAddIdentityCandidate : null
    readonly property string queueAddTicket: queueAddCandidate ? queueAddIdentity : ""
    // Read-only polling may keep the last verified appearance, never the
    // action ticket. A new selection/owner must earn its own verification.
    readonly property bool queueAddReadOnlyRefresh: {
        const read = ownedMpd.activeRequest;
        return splitLibraryView && !!read && read.route === ownedMpd.routeKey
            && read.generation === ownedMpd.routeGeneration
            && (read.action === "snapshot" || (read.action === "queue" && read.quiet === true));
    }
    property string queueAddLastReadyLook: ""
    onQueueAddIdentityChanged: queueAddLastReadyLook = queueAddTicket
    onQueueAddTicketChanged: if (queueAddTicket) queueAddLastReadyLook = queueAddTicket
    readonly property bool queueAddLooksReady: !!queueAddTicket || (queueAddReadOnlyRefresh
        && !!queueAddIdentity && queueAddIdentity === queueAddLastReadyLook)
    readonly property bool canRemoveQueuedSong: deckQueueOpen && !stationQueueMode
        && playbackController === ownedMpd && !!deckQueueSelected && ownedMpd.canRemoveDeckQueueTrack(deckQueueSelected)
    readonly property bool ownedMusicQueueKnown: !!ownedMpd.deckQueue
        && ownedMpd.permittedRoute && ownedMpd.sameOwner(ownedMpd.deckQueue.stamp, ownedMpd.ownerStamp(ownedMpd.snapshot))
        && ownedMpd.snapshot?.session?.observed === true
        && (!Number.isInteger(ownedMpd.snapshot.session.queueLength)
            || ownedMpd.snapshot.session.queueLength === ownedMpd.deckQueue.items.length)
    readonly property int listQueueCount: transportMode !== "mpd" || hifiOutputOpen || libraryFoldersOpen ? -1
        : splitRadioView ? radioStationQueue.items.length
        : splitLibraryView && ownedMusicQueueKnown ? ownedMpd.deckQueue.items.length : -1
    readonly property var radioCatalogQueuePositions: queuePositions(radioStationQueue.items, "radio-browser", "station")
    readonly property var musicCatalogQueuePositions: ownedMusicQueueKnown
        ? queuePositions(ownedMpd.deckQueue.items, "local-mpd", "track") : new Map()
    function queuePositions(rows, source, kind) {
        const positions = new Map();
        rows.forEach((row, index) => {
            const ref = row.ref;
            if (ref?.source !== source || ref?.kind !== kind || typeof ref.id !== "string") return;
            const id = source === "radio-browser" ? ref.id.toLowerCase() : ref.id;
            // Multiple appearances have exact positions in Queue, but no single position in Browse.
            positions.set(id, positions.has(id) ? 0 : index + 1);
        });
        return positions;
    }
    function browserQueuePosition(ref) {
        if (transportMode !== "mpd" || hifiOutputOpen || libraryFoldersOpen || typeof ref?.id !== "string") return 0;
        if (splitRadioView && ref.source === "radio-browser" && ref.kind === "station")
            return radioCatalogQueuePositions.get(ref.id.toLowerCase()) || 0;
        if (splitLibraryView && ref.source === "local-mpd" && ref.kind === "track") {
            const folder = libraryFolderState?.activeFolder;
            if (libraryFavoritesView && (!folder || !ref.id.startsWith(folder + "/"))) return 0;
            return musicCatalogQueuePositions.get(ref.id) || 0;
        }
        return 0;
    }
    readonly property var browserStationToUnqueue: catalogSource === "radio-browser" && splitRadioView
        && !pendingStationQueuePlay && highlightedItem?.ref?.source === "radio-browser"
        && highlightedItem.ref.kind === "station" && validFavoriteId(highlightedItem.ref.id)
        ? radioStationQueue.items.find(row => row.queueId === highlightedItem.ref.id.toLowerCase()) || null : null
    readonly property var browserSongToUnqueue: {
        if (catalogSource !== "local-mpd" || !splitLibraryView || !ownedMusicQueueKnown
                || libraryUpdateRunning || highlightedItem?.ref?.source !== "local-mpd"
                || highlightedItem.ref.kind !== "track") return null;
        const rows = ownedMpd.deckQueue.items.filter(row => row.ref?.id === highlightedItem.ref.id);
        // The browser does not pick one of several instances of the same file.
        return rows.length === 1 && ownedMpd.canRemoveDeckQueueTrack(rows[0]) ? rows[0] : null;
    }
    readonly property string listRemoveTicket: {
        if (!menuOpen || transportMode !== "mpd" || hifiOutputOpen || libraryFoldersOpen) return "";
        if (deckQueueOpen) {
            if (libraryUpdateRunning && playbackController === ownedMpd) return "";
            if (canRemoveQueuedStation) return JSON.stringify(["stations", radioStationQueue.revision, deckQueueSelection]);
            if (canRemoveQueuedSong) return JSON.stringify(["songs", ownedMpd.routeKey,
                ownedMpd.deckQueue.stamp, deckQueueSelection]);
            return "";
        }
        if (favoritesView && canToggleRadioFavorite && favoriteCandidateSaved)
            return JSON.stringify(["radio-favorites", favoriteCandidateId]);
        if (libraryFavoritesView && canToggleLibraryFavorite && libraryFavoriteSaved)
            return JSON.stringify(["library-favorites", libraryFavoriteCandidate.path]);
        if (browserStationToUnqueue) return JSON.stringify(["radio-browser-queue", radioStationQueue.revision,
            browserStationToUnqueue.queueId]);
        if (browserSongToUnqueue) return JSON.stringify(["library-browser-queue", ownedMpd.routeKey,
            ownedMpd.deckQueue.stamp, browserSongToUnqueue.queueId, browserSongToUnqueue.ref.id]);
        return "";
    }
    function removeHighlightedFromList(ticket) {
        if (!ticket || ticket !== listRemoveTicket) return false;
        if (deckQueueOpen) {
            if (stationQueueMode) return removeQueuedStation();
            if (!canRemoveQueuedSong || !ownedMpd.removeDeckQueueTrack(deckQueueSelected)) return false;
            browserStatus = "REMOVING FROM MUSIC QUEUE";
            return true;
        }
        if (favoritesView && favoriteCandidateSaved) return toggleRadioFavorite(favoriteCandidateId);
        if (libraryFavoritesView && libraryFavoriteSaved) return toggleLibraryFavorite(libraryFavoriteCandidate.path);
        if (browserStationToUnqueue && radioStationQueue.remove(browserStationToUnqueue.queueId)) {
            browserStatus = "STATION REMOVED FROM QUEUE";
            return true;
        }
        if (browserSongToUnqueue && ownedMpd.removeDeckQueueTrack(browserSongToUnqueue)) {
            browserStatus = "REMOVING FROM MUSIC QUEUE";
            return true;
        }
        return false;
    }

    function addHighlightedToQueue(ticket) {
        const item = queueAddCandidate;
        if (!item || !ticket || ticket !== queueAddTicket) return false;
        if (splitRadioView) {
            const added = radioStationQueue.append(item);
            browserStatus = added ? "STATION ADDED TO QUEUE" : "STATION ALREADY QUEUED OR QUEUE FULL";
            return added;
        }
        const added = ownedMpd.addDeckQueueTrack(item.ref);
        if (added) browserStatus = "ADDING TO MUSIC QUEUE";
        return added;
    }
    function removeQueuedStation() {
        if (!canRemoveQueuedStation) return false;
        const index = deckQueueIndex;
        if (!radioStationQueue.remove(deckQueueSelected.queueId)) return false;
        deckQueueSelection = "";
        highlightDeckQueue(Math.min(index, deckQueueRows.length - 1));
        browserStatus = "STATION REMOVED FROM QUEUE";
        return true;
    }
    function playQueuedStation() {
        if (!stationQueueMode || !deckQueueCanPlay) return false;
        pendingStationQueuePlay = {selection: deckQueueSelection, ref: deckQueueSelected.ref,
            started: managedRadio.starting, phase: "waiting", deadline: Date.now() + 15000};
        browserStatus = "STARTING SELECTED STATION";
        return true;
    }
    Timer {
        running: !!deck.pendingStationQueuePlay
        interval: 65
        repeat: true
        onTriggered: {
            const attempt = deck.pendingStationQueuePlay;
            if (!attempt) return;
            if (!deck.menuOpen || !deck.stationQueueMode || attempt.selection !== deck.deckQueueSelection
                    || !deck.deckQueueSelected || Date.now() >= attempt.deadline) {
                deck.pendingStationQueuePlay = null;
                deck.browserStatus = "STATION PLAY CANCELED";
                return;
            }
            if (attempt.phase === "waiting") {
                if (!managedRadio.ready && managedRadio.canStart && !managedRadio.starting && !attempt.started) {
                    deck.pendingStationQueuePlay = Object.assign({}, attempt, {started: true});
                    if (!managedRadio.run(true)) {
                        deck.pendingStationQueuePlay = null;
                        deck.browserStatus = "RADIO COULD NOT START";
                    }
                } else if (managedRadio.ready && !splitRadioMpd.activeRequest && !deck.pendingLoadController
                           && splitRadioMpd.ownerStamp(splitRadioMpd.snapshot)) {
                    deck.pendingStationQueuePlay = Object.assign({}, attempt, {
                        phase: "loading", route: splitRadioMpd.routeKey});
                    if (!deck.queueFromBrowser(splitRadioMpd, attempt.ref, true)) {
                        deck.pendingStationQueuePlay = null;
                        deck.browserStatus = "STATION COULD NOT LOAD";
                    }
                }
            } else if (attempt.phase === "loaded" && !splitRadioMpd.activeRequest) {
                deck.pendingStationQueuePlay = null;
                const loaded = splitRadioMpd.loaded;
                if (attempt.route === splitRadioMpd.routeKey && attempt.stageId === loaded?.stageId
                        && deck.matchesLoadRef(loaded?.ref, attempt.ref) && splitRadioMpd.transport("play"))
                    deck.browserStatus = "STATION PLAY REQUESTED";
                else deck.browserStatus = "STATION CHANGED / PRESS PLAY AGAIN";
            }
        }
    }
    function queueIdentity(row) {
        return row && row.ref ? JSON.stringify([row.queueId, row.ref.source, row.ref.id]) : "";
    }
    function highlightDeckQueue(index) {
        if (!deckQueueOpen || index < 0 || index >= deckQueueRows.length) return false;
        deckQueueSelection = queueIdentity(deckQueueRows[index]);
        deckQueueViewZone = 1;
        return true;
    }
    onDeckQueueOpenChanged: {
        deckQueueSelection = "";
        deckQueueViewZone = 1;
        pendingStationQueuePlay = null;
    }
    Timer {
        interval: 1800
        running: deck.menuOpen && deck.deckQueueOpen && !deck.stationQueueMode
        repeat: true
        triggeredOnStart: true
        onTriggered: deck.playbackController.readDeckQueue()
    }
    Timer {
        // The Library browser needs a readback, not a trip through Queue.
        // Only fetch when the current owned playback snapshot cannot vouch for the cache.
        interval: 850
        running: deck.menuOpen && deck.transportMode === "mpd" && deck.splitLibraryView
            && !deck.deckQueueOpen && !deck.hifiOutputOpen && !deck.libraryFoldersOpen
            && !deck.libraryUpdateRunning && ownedMpd.permittedRoute
        repeat: true
        onTriggered: if (!deck.ownedMusicQueueKnown && ownedMpd.snapshot?.session?.observed === true
                         && !ownedMpd.activeRequest && !ownedMpd.queuedIntent) ownedMpd.readDeckQueue(true)
    }
    function toggleDeckQueue() {
        if (!menuOpen || transportMode !== "mpd" || weatherBrowserVisible) return;
        libraryFolders.opened = false;
        deckQueueOpen = !deckQueueOpen;
    }
    onTransportModeChanged: { deckQueueOpen = false; libraryFolders.opened = false; }
    onPlaybackControllerChanged: deckQueueOpen = false

    readonly property bool libraryPlayerNeedsUpdate: managedLibrary.ready
        && ownedMpd.ownedHifiPeer === managedLibrary.peer
        && ownedMpd.snapshot?.session?.observed === true && !libraryFolderState
    readonly property bool libraryUpdateRunning: hifiEjectProcess.running
        && hifiEjectProcess.requestKind === "update"
    property string libraryUpgradeFolder: ""
    readonly property bool hifiEjectCheckAllowed: menuOpen && transportMode === "mpd"
        && catalogSource === "local-mpd" && !deckQueueOpen && !!dedicatedSetupOwner
        && (splitLibraryView ? !managedLibrary.ready || libraryPlayerNeedsUpdate
            : !dedicatedSetupOwner.running && !dedicatedSetupOwner.ready)
    property string hifiEjectVerified: ""
    property string hifiEjectStatus: ""
    readonly property string hifiEjectTicket: hifiEjectCheckAllowed && !hifiEjectProcess.running
        ? hifiEjectVerified : ""
    // The last verified look can survive its own read-only refresh. The
    // separate action ticket remains disabled for every running helper.
    property int libraryEjectProbeSerial: 0
    property int libraryEjectProbeIntentIssued: -1
    property var queuedLibraryEject: null
    readonly property string libraryEjectDeferralContext: {
        const session = ownedMpd.snapshot?.session;
        const active = ownedMpd.activeRequest?.action;
        if (!hifiEjectCheckAllowed || hifiOutputOpen || libraryFoldersOpen
                || pendingLoadController || pendingManagedSearch || ownedMpd.queuedIntent
                || (active && active !== "snapshot" && active !== "queue")
                || ownedMpd.errorText || ownedMpd.loaded || ownedMpd.busy
                || session?.state === "play" || session?.state === "pause"
                || (Number.isInteger(session?.queueLength) && session.queueLength !== 0)) return "";
        // The legacy player can have no controller snapshot. Its safety
        // authority is the exact-ticket probe and the helper's final check.
        if (libraryPlayerNeedsUpdate && (!session?.observed || !["unloaded", "stop"].includes(session.state)))
            return "";
        return JSON.stringify([ownedMpd.routeKey, libraryPlayerNeedsUpdate ? managedLibrary.peer : "legacy"]);
    }
    readonly property string deferredLibraryEjectTicket: hifiEjectProcess.running
        && hifiEjectProcess.requestKind === "probe" && hifiEjectVerified && libraryEjectDeferralContext
        && hifiEjectProcess.probePriorTicket === hifiEjectVerified
        && hifiEjectProcess.probeContext === libraryEjectDeferralContext
        && (queuedLibraryEject || libraryEjectProbeIntentIssued !== libraryEjectProbeSerial)
        ? "library-check:" + libraryEjectProbeSerial + ":" + hifiEjectVerified : ""
    readonly property string libraryEjectQueuedHint: queuedLibraryEject
        ? "EJECT REQUESTED / VERIFYING IDLE PLAYER" : ""
    function clearQueuedLibraryEject() {
        queuedLibraryEject = null;
        libraryEjectDeferralTimer.stop();
    }
    function finishQueuedLibraryEject(pending) {
        if (queuedLibraryEject !== pending) return;
        clearQueuedLibraryEject();
        if (pending.probe === libraryEjectProbeSerial && pending.ticket === hifiEjectTicket
                && pending.context === libraryEjectDeferralContext)
            requestHifiEject(pending.ticket);
    }
    onLibraryEjectDeferralContextChanged: if (queuedLibraryEject
            && libraryEjectDeferralContext !== queuedLibraryEject.context) clearQueuedLibraryEject()
    Timer {
        id: libraryEjectDeferralTimer
        interval: 2600
        onTriggered: {
            deck.clearQueuedLibraryEject();
            deck.browserStatus = "EJECT CHECK TIMED OUT / TRY AGAIN";
        }
    }
    property string radioRecoveryArmedPeer: ""
    readonly property bool radioRecoveryMode: menuOpen && transportMode === "mpd" && splitRadioView
        && !hifiOutputOpen
    readonly property bool radioRecoveryArmed: radioRecoveryMode && !!radioRecoveryArmedPeer
        && radioRecoveryArmedPeer === managedRadio.peer
    readonly property bool opticalEjectFocus: menuOpen
        && ((opticalOpen && !!opticalBlankDisc) || !!opticalTakePort.media || tinyVideo.selected || (!!opticalTransport.seat && opticalTransport.selected
            && catalogSource === "local-mpd" && transportMode === "mpd" && playbackController === ownedMpd
            && !deckQueueOpen))
    readonly property string opticalEjectTicket: !opticalEjectFocus || opticalEjectStage ? ""
        : opticalBlankDisc ? "optical-blank:" + opticalBlankDisc.identity
        : opticalTakePort.media ? (!opticalTakePort.busy ? "optical-take:" + JSON.stringify(opticalTakePort.ticket) : "")
        : tinyVideo.selected ? "optical-dvd:" + tinyVideo.ticket
        : !opticalTransport.pending && !opticalTransport.ejecting
            && (!opticalMpd.activeRequest || opticalMpd.activeRequest.action === "snapshot")
            ? "optical-library:" + JSON.stringify(opticalTransport.seat) : ""
    readonly property string deckEjectTicket: opticalEjectFocus ? opticalEjectTicket : radioRecoveryMode
        ? (managedRadio.canRestartRadio && !splitRadioMpd.activeRequest ? "radio:" + managedRadio.peer : "")
        : physicalTapeA ? "" : hifiEjectTicket || deferredLibraryEjectTicket
    readonly property bool deckEjectRetainLight: opticalEjectFocus ? !!opticalEjectTicket : radioRecoveryMode ? managedRadio.ready
        : !physicalTapeA && hifiEjectCheckAllowed && hifiEjectProcess.running
            && hifiEjectProcess.requestKind === "probe" && !!hifiEjectVerified
    readonly property string radioRecoveryHint: !radioRecoveryMode ? ""
        : managedRadio.restarting ? "RESTARTING HI-FI RADIO / LIBRARY UNCHANGED"
        : radioRecoveryArmed ? "PRESS EJECT AGAIN / STOPS CURRENT STATION"
        : managedRadio.recoveryNotice
    onRadioRecoveryModeChanged: if (!radioRecoveryMode) radioRecoveryArmedPeer = ""
    Timer {
        id: radioRecoveryArmTimer
        interval: 6000
        onTriggered: deck.radioRecoveryArmedPeer = ""
    }
    function requestDeckEject(ticket) {
        if (!ticket || ticket !== deckEjectTicket) return false;
        if (opticalEjectFocus) return beginOpticalEject();
        if (!radioRecoveryMode) {
            if (ticket !== deferredLibraryEjectTicket) return requestHifiEject(ticket);
            if (queuedLibraryEject) return false;
            queuedLibraryEject = {ticket: hifiEjectVerified, probe: libraryEjectProbeSerial,
                                  context: libraryEjectDeferralContext};
            libraryEjectProbeIntentIssued = libraryEjectProbeSerial;
            libraryEjectDeferralTimer.restart();
            return true;
        }
        const peer = managedRadio.peer;
        if (!radioRecoveryArmed) {
            radioRecoveryArmedPeer = peer;
            radioRecoveryArmTimer.restart();
            return true;
        }
        if (!managedRadio.restartRadio(peer)) return false;
        radioRecoveryArmedPeer = "";
        radioRecoveryArmTimer.stop();
        return true;
    }
    function requestHifiEject(ticket) {
        if (!ticket || ticket !== hifiEjectTicket) return false;
        const update = libraryPlayerNeedsUpdate;
        if (update && (ownedMpd.activeRequest || !ticket.startsWith(managedLibrary.peer + ":")))
            return false;
        clearQueuedLibraryEject();
        hifiEjectVerified = "";
        if (update) pendingManagedSearch = null;
        hifiEjectProcess.requestKind = update ? "update" : "eject";
        hifiEjectProcess.exec(["/usr/bin/python3","-B",
            Quickshell.shellPath("scripts/media/hifi_eject_idle_owner.py"),"--eject",ticket]
            .concat(update ? ["--managed-peer", managedLibrary.peer] : []));
        return true;
    }
    onHifiEjectCheckAllowedChanged: if (!hifiEjectCheckAllowed) {
        clearQueuedLibraryEject();
        hifiEjectVerified = "";
        hifiEjectStatus = "";
    }
    Timer {
        running: deck.hifiEjectCheckAllowed
        repeat: true
        triggeredOnStart: true
        interval: 3200
        onTriggered: {
            if (hifiEjectProcess.running) return;
            deck.libraryEjectProbeSerial++;
            hifiEjectProcess.probePriorTicket = deck.hifiEjectVerified;
            hifiEjectProcess.probeContext = deck.libraryEjectDeferralContext;
            hifiEjectProcess.requestKind = "probe";
            hifiEjectProcess.exec(["/usr/bin/python3","-B",
                Quickshell.shellPath("scripts/media/hifi_eject_idle_owner.py"),"--probe"]
                .concat(deck.libraryPlayerNeedsUpdate ? ["--managed-peer", managedLibrary.peer] : []));
        }
    }
    Process {
        id: hifiEjectProcess
        property string requestKind: ""
        property string probePriorTicket: ""
        property string probeContext: ""
        stdout: StdioCollector { id: hifiEjectResponse }
        onExited: (exitCode, exitStatus) => {
            const updating = requestKind === "update";
            const pending = requestKind === "probe" ? deck.queuedLibraryEject : null;
            if (!deck.hifiEjectCheckAllowed && !updating) return;
            const seenOwner = !!deck.hifiEjectVerified;
            let data = null;
            try { if (exitCode === 0 && exitStatus === 0) data = JSON.parse(hifiEjectResponse.text); } catch (_) {}
            deck.hifiEjectVerified = data?.ready && /^\d+:\d+:\d+:\d+$/.test(data.ticket)
                ? data.ticket : "";
            const blockedStart = /already running|resource temporarily unavailable/i.test(deck.dedicatedSetupOwner?.failure || "");
            if (data?.finished) {
                if (deck.dedicatedSetupOwner) deck.dedicatedSetupOwner.failure = "";
                if (updating) {
                    if (deck.libraryUpgradeFolder) hifiSetup.folder = deck.libraryUpgradeFolder;
                    deck.libraryUpgradeFolder = "";
                    managedLibrary.run(false);
                    deck.browserStatus = "LIBRARY PLAYER UPDATE // PRESS SEARCH";
                }
                deck.hifiEjectStatus = deck.splitLibraryView ? "PLAYER EJECTED // SEARCH LIBRARY" : "PLAYER EJECTED // START ONCE";
            } else if (updating || deck.libraryPlayerNeedsUpdate || requestKind === "eject" || seenOwner || deck.hifiEjectVerified || blockedStart
                       || (deck.splitLibraryView && managedLibrary.state === "existing-unverified")) {
                deck.hifiEjectStatus = data?.message || "PLAYER RECOVERY COULD NOT BE VERIFIED";
            }
            // Quickshell may still report the probe process running during
            // onExited. Dispatch after it settles and recheck the intent.
            if (pending) Qt.callLater(deck.finishQueuedLibraryEject, pending);
        }
    }

    property bool menuOpen: false
    property bool cordsVisible: false
    readonly property bool mediaWorkingMode: menuOpen || cordsVisible || desktopGearWorkOn(screen)
    property rect closedCordLauncherFace: Qt.rect(0,0,0,0)
    // All local sockets tuck under the same physical launcher, even when
    // their paint mouths use separately allocated sub-lanes.
    readonly property var internalCordLauncherOwner: !menuOpen && closedCordLauncherFace.width >= 14
        && closedCordLauncherFace.height >= 12 ? deck : null
    readonly property var cordLauncherCover: internalCordLauncherOwner && screen
        ? {owner:internalCordLauncherOwner, screen, face:closedCordLauncherFace} : null
    // Shared material; keep the original CRT and Apollo Purple finishes selectable in source.
    property string plasticPreset: "post-apollo-black"
    readonly property var plasticMaterial: Colors.forestPlastic(plasticPreset)
    readonly property var housingMaterial: plasticPreset === "post-apollo-black"
        ? Colors.shelfPlastic : plasticMaterial
    readonly property var sliderPlastic: Object.assign({}, plasticMaterial, { shallowSliderBevel: true, deeperInnerCornerFacets: true, solidUnpowered: true, unpoweredGrayWash: 0.10 })
    readonly property color externalHoverOrange: Colors.orange
    // A broad front fill keeps the controls readable. The back-right vector
    // adds restrained depth; projections go in the opposite direction.
    property bool plasticLightingPrototype: true
    readonly property var plasticSceneLight: plasticLightingPrototype
        ? ({ x: 0.57, y: -0.82, ink: Qt.lighter(housingMaterial.highlight, 1.40) }) : null

    // Translucent bands share the same contour. Wide bands fade away from
    // the edge in both directions, preserving the hardware's surface.
    function paintExternalHoverBleed(ctx, ink, face) {
        const tint = ink || deck.externalHoverOrange;
        ctx.save();
        ctx.lineJoin = "round";
        if (face) {
            const wash = ctx.createLinearGradient(0, face.top, 0, face.bottom);
            const strength = face.pressed ? 1.25 : 1.0;
            wash.addColorStop(0, Qt.alpha(tint, .28 * strength));
            wash.addColorStop(.43, Qt.alpha(tint, .17 * strength));
            wash.addColorStop(1, Qt.alpha(tint, .24 * strength));
            ctx.fillStyle = wash;
            ctx.fill();
        }
        for (const [width, alpha] of [[9, .035], [7, .055], [5, .09], [3.2, .14], [1.5, .22]]) {
            ctx.lineWidth = width;
            ctx.strokeStyle = Qt.alpha(tint, alpha);
            ctx.stroke();
        }
        ctx.restore();
    }

    component ExternalHoverBleed: Canvas {
        property bool pressedPaint: false
        property bool fillFace: true
        property color hoverTint: deck.externalHoverOrange
        property color pressTint: Colors.magenta
        readonly property color interactionTint: pressedPaint ? pressTint : hoverTint
        onInteractionTintChanged: if (visible) requestPaint()
        property real corner: 3
        property bool topRightChamfer: false
        readonly property real falloff: 5
        anchors.fill: parent
        anchors.margins: -falloff
        onVisibleChanged: if (visible) requestPaint()
        onAvailableChanged: if (available && visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            if (!visible) return;
            const l = falloff + 0.5, t = falloff + 0.5;
            const r = width - l, b = height - t;
            const c = Math.max(0, Math.min(corner, (r-l)/2, (b-t)/2));
            if (r <= l || b <= t) return;
            ctx.beginPath();
            ctx.moveTo(l + c, t);
            ctx.lineTo(r - c, t);
            if (topRightChamfer) ctx.lineTo(r, t + c);
            else ctx.quadraticCurveTo(r, t, r, t + c);
            ctx.lineTo(r, b - c);
            ctx.quadraticCurveTo(r, b, r-c, b);
            ctx.lineTo(l+c, b);
            ctx.quadraticCurveTo(l, b, l, b-c);
            ctx.lineTo(l, t+c);
            ctx.quadraticCurveTo(l, t, l+c, t);
            ctx.closePath();
            deck.paintExternalHoverBleed(ctx, interactionTint,
                fillFace ? { top: t, bottom: b, pressed: pressedPaint } : null);
        }
    }
    // Local low-contrast contact shadows. Move the paint with its cap rather
    // than stacking a second case cast or sampling the whole shell.
    component ExternalContactShadow: Canvas {
        property real offsetX: 1.0
        property real offsetY: 2.0
        property real contourWidth: parent.width
        property real contourHeight: parent.height
        property real corner: 3
        property var traceContour: null
        readonly property int overscan: 5
        x: offsetX - overscan
        y: offsetY - overscan
        width: contourWidth + 2 * overscan
        height: contourHeight + 2 * overscan
        z: -1
        opacity: 0.72
        onVisibleChanged: if (visible) requestPaint()
        onAvailableChanged: if (available) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const w = contourWidth, h = contourHeight;
            if (w <= 0 || h <= 0) return;
            ctx.translate(overscan, overscan);
            if (traceContour) {
                traceContour(ctx, w, h);
            } else {
                const l = 0.6, t = 0.6, r = w - l, b = h - t;
                const c = Math.max(0, Math.min(corner, (r - l) / 2, (b - t) / 2));
                ctx.beginPath();
                ctx.moveTo(l+c, t);
                ctx.lineTo(r-c, t);
                ctx.quadraticCurveTo(r, t, r, t+c);
                ctx.lineTo(r, b-c);
                ctx.quadraticCurveTo(r, b, r-c, b);
                ctx.lineTo(l+c, b);
                ctx.quadraticCurveTo(l, b, l, b-c);
                ctx.lineTo(l, t+c);
                ctx.quadraticCurveTo(l, t, l+c, t);
                ctx.closePath();
            }
            ctx.lineJoin = "round";
            for (const [size, alpha] of [[8, .035], [6, .05], [4, .075], [2, .10]]) {
                ctx.lineWidth = size;
                ctx.strokeStyle = Qt.rgba(.04, .024, .06, alpha);
                ctx.stroke();
            }
            ctx.fillStyle = Qt.rgba(.04, .024, .06, .27);
            ctx.fill();
        }
    }

    // One face texture, shared by the two screen pockets and the search glass.
    component HiFiGlassFace: Item {
        id: glass
        objectName: "mediaDeckGlassWash"
        property color borderInk: Colors.cyan
        property real borderStrength: 0.68
        property color backing: "transparent"
        clip: true

        function emission(alpha) {
            return Qt.rgba(borderInk.r, borderInk.g, borderInk.b,
                           borderInk.a * borderStrength * alpha);
        }

        Rectangle {
            anchors.fill: parent
            color: glass.backing
            visible: color.a > 0
        }
        Rectangle {
            id: faceEmission
            anchors.fill: parent
            // Source for the hash, not a second visible coat of ink.
            visible: false
            gradient: Gradient {
                GradientStop { position: 0; color: glass.emission(0.21) }
                GradientStop { position: 0.34; color: glass.emission(0.075) }
                GradientStop { position: 0.66; color: glass.emission(0.058) }
                GradientStop { position: 1; color: glass.emission(0.13) }
            }
        }
        TextHashGlow {
            objectName: "mediaDeckGlassWashHash"
            safeSource: requestedVisible ? faceEmission : null
            foregroundColor: glass.borderInk
            opacity: 0.62
        }
    }

    // The divider's engraved lip wraps over the adjacent plastic while
    // the independently shaded pocket still starts at the original screen edge.
    component RecessedScreenPocket: SectionFrame {
        id: pocket
        required property var housingPalette
        property bool balancedSidewalls: false
        property bool mechanicalPocket: false
        property var sceneLight: null
        borderVisible: false
        readonly property real inner: Math.min(10, width / 4, height / 4)
        readonly property real outerLipOffset: 2
        readonly property color shadow: Qt.darker(housingPalette.recess, 2.35)
        readonly property color plasticHighlight: housingPalette.highlight
        readonly property color reflection: Qt.rgba(plasticHighlight.r,
            plasticHighlight.g, plasticHighlight.b, 0.44)

        readonly property color sideReflection: Qt.alpha(reflection, 0.135)
        readonly property real sideLipStrength: 0.915

        function cyan(alpha) {
            return Qt.rgba(borderColor.r, borderColor.g, borderColor.b,
                           borderColor.a * borderOpacity * alpha);
        }

        Shape {
            parent: pocket.surfaceItem
            anchors.fill: parent
            visible: pocket.inner > 2
            z: 0.5  // above the dark fill, below the screen contents

            // The inset lighting lives on the wall polygons, not on the glass.
            ShapePath {
                strokeWidth: -1
                startX: 0; startY: 0
                fillGradient: LinearGradient {
                    x1: 0; x2: 0; y1: 0; y2: pocket.inner
                    GradientStop { position: 0; color: pocket.shadow }
                    GradientStop { position: 0.14; color: pocket.shadow }
                    GradientStop { position: 1; color: "transparent" }
                }
                PathLine { x: pocket.width; y: 0 }
                PathLine { x: pocket.width - pocket.inner; y: pocket.inner }
                PathLine { x: pocket.inner; y: pocket.inner }
            }
            ShapePath {
                strokeWidth: -1
                startX: 0; startY: 0
                fillGradient: LinearGradient {
                    x1: 0; x2: pocket.inner; y1: 0; y2: 0
                    GradientStop { position: 0; color: pocket.balancedSidewalls ? pocket.sideReflection : pocket.shadow }
                    GradientStop { position: pocket.balancedSidewalls ? 0.13 : 0.12; color: pocket.shadow }
                    GradientStop { position: 1; color: "transparent" }
                }
                PathLine { x: pocket.inner; y: pocket.inner }
                PathLine { x: pocket.inner; y: pocket.height - pocket.inner }
                PathLine { x: 0; y: pocket.height }
            }
            ShapePath {
                strokeWidth: -1
                startX: pocket.width; startY: 0
                fillGradient: LinearGradient {
                    x1: pocket.width; x2: pocket.width - pocket.inner; y1: 0; y2: 0
                    GradientStop { position: 0; color: pocket.balancedSidewalls ? pocket.sideReflection : Qt.alpha(pocket.reflection, 0.27) }
                    GradientStop { position: 0.13; color: pocket.shadow }
                    GradientStop { position: 1; color: "transparent" }
                }
                PathLine { x: pocket.width; y: pocket.height }
                PathLine { x: pocket.width - pocket.inner; y: pocket.height - pocket.inner }
                PathLine { x: pocket.width - pocket.inner; y: pocket.inner }
            }
            ShapePath {
                strokeWidth: -1
                startX: 0; startY: pocket.height
                fillGradient: LinearGradient {
                    x1: 0; x2: 0; y1: pocket.height; y2: pocket.height - pocket.inner
                    GradientStop { position: 0; color: pocket.sceneLight
                        ? Qt.tint(pocket.reflection, Qt.alpha(pocket.sceneLight.ink, 0.27)) : pocket.reflection }
                    GradientStop { position: 0.13; color: pocket.shadow }
                    GradientStop { position: 1; color: "transparent" }
                }
                PathLine { x: pocket.inner; y: pocket.height - pocket.inner }
                PathLine { x: pocket.width - pocket.inner; y: pocket.height - pocket.inner }
                PathLine { x: pocket.width; y: pocket.height }
            }
        }

        Loader {
            parent: pocket.surfaceItem
            anchors.fill: parent
            active: pocket.inner > 2
            z: 0.55
            sourceComponent: Shape {
                id: facets
                objectName: "mediaDeckScreenRimFacets"
                // Keep the subpixel ink on pixel centers rather than
                // between raster samples in the standard 1× deck view.
                readonly property real edgeInset: Math.floor(pocket.inner - 1) + 0.5
                readonly property color strong: Qt.alpha(pocket.plasticHighlight, 0.54)
                ShapePath {
                    strokeWidth: 0.75
                    strokeColor: facets.strong
                    fillColor: "transparent"
                    startX: 0.75; startY: facets.height - 0.75
                    PathLine { x: facets.edgeInset; y: facets.height - facets.edgeInset }
                }
                ShapePath {
                    strokeWidth: 0.75
                    strokeColor: facets.strong
                    fillColor: "transparent"
                    startX: facets.width - 0.75; startY: facets.height - 0.75
                    PathLine { x: facets.width - facets.edgeInset; y: facets.height - facets.edgeInset }
                }
                ShapePath {
                    strokeWidth: 0.75
                    strokeColor: facets.strong
                    fillColor: "transparent"
                    startX: 0.75; startY: 0.75
                    PathLine { x: facets.edgeInset; y: facets.edgeInset }
                }
                ShapePath {
                    strokeWidth: 0.75
                    strokeColor: facets.strong
                    fillColor: "transparent"
                    startX: facets.width - 0.75; startY: 0.75
                    PathLine { x: facets.width - facets.edgeInset; y: facets.edgeInset }
                }
            }
        }

        Loader {
            parent: pocket.surfaceItem
            anchors.fill: parent
            active: !!pocket.sceneLight && pocket.inner > 2
            z: 0.56
            sourceComponent: Shape {
                objectName: "mediaDeckCassetteInnerReflection"
                // The rear light strikes the opposite wall of a recess.
                // Limit the reflection to the bottom bevel; the glass starts inside it.
                ShapePath {
                    strokeWidth: -1
                    startX: 0; startY: pocket.height
                    fillGradient: LinearGradient {
                        x1: pocket.width * 0.22
                        y1: pocket.height
                        x2: x1 + pocket.width * 0.37 * (pocket.sceneLight?.x ?? 0)
                        y2: y1 + pocket.inner * (pocket.sceneLight?.y ?? 0)
                        GradientStop { position: 0; color: Qt.alpha(pocket.sceneLight?.ink ?? "transparent", 0.23) }
                        GradientStop { position: 0.58; color: Qt.alpha(pocket.sceneLight?.ink ?? "transparent", 0.06) }
                        GradientStop { position: 1; color: "transparent" }
                    }
                    PathLine { x: pocket.inner; y: pocket.height - pocket.inner }
                    PathLine { x: pocket.width - pocket.inner; y: pocket.height - pocket.inner }
                    PathLine { x: pocket.width; y: pocket.height }
                }
            }
        }

        // Clip the glass texture to the face, clear of the plastic walls.
        Loader {
            parent: pocket.surfaceItem
            anchors.fill: parent
            anchors.margins: pocket.inner
            active: deck.menuOpen && deck.visible && width > 0 && height > 0
            z: 0.6
            sourceComponent: HiFiGlassFace {
                borderInk: pocket.borderColor
                borderStrength: pocket.borderOpacity
            }
        }

        // Rotate the existing title divider into four sides. Its one-pixel
        // lit cut is at local y=1, so the cut is now one pixel OUTSIDE the
        // screen. The shading straddles the bevel without moving anything.
        Repeater {
            parent: pocket.surfaceItem
            model: [
                { side: "top", x: -2, y: -pocket.outerLipOffset, angle: 0, span: pocket.width + 4, strength: 0.83 },
                { side: "right", x: pocket.width + pocket.outerLipOffset, y: -2, angle: 90, span: pocket.height + 4, strength: pocket.balancedSidewalls ? pocket.sideLipStrength : 1 },
                { side: "bottom", x: pocket.width + 2, y: pocket.height + pocket.outerLipOffset, angle: 180, span: pocket.width + 4, strength: 1 },
                { side: "left", x: -pocket.outerLipOffset, y: pocket.height + 2, angle: -90, span: pocket.height + 4, strength: pocket.balancedSidewalls ? pocket.sideLipStrength : 0.83 }
            ]
            EngravedPlasticDivider {
                required property var modelData
                objectName: "mediaDeckScreenOuterLip_" + modelData.side
                x: modelData.x
                y: modelData.y
                width: modelData.span
                height: 1
                transformOrigin: Item.TopLeft
                rotation: modelData.angle
                material: pocket.housingPalette
                ink: pocket.cyan(modelData.strength)
                glowActive: deck.menuOpen
                visible: pocket.inner > 2
                z: 0.75
            }
        }
    }
    // The dock module owns the open state. Writing menuOpen from inside
    // this panel would replace the parent's declarative QML binding.
    signal closeRequested()

    // The shared Tesseract control edits a 0–100 tick, not the Wayland
    // surface itself. Hi-Fi owns a width curve; its stacked controls need
    // the existing height and don't scale their interaction targets.
    property bool resizePreferencesEnabled: false
    property bool resizePreferencesStarted: false
    property bool resizeTouched: false
    property string layoutPositionOutput: ""
    readonly property bool layoutPositionInUse: !!screen?.name && layoutPositionOutput === screen.name
    property int layoutDefaultLeft: 200
    property bool layoutRecoveryArmed: false
    property bool layoutPositionLocked: false
    property bool layoutDimensionLocked: false
    readonly property bool layoutHasDetached: receiverDetached || px6Detached || px7Detached || opticalDetached
        || contextTrayDetached || contextTrayDetachQueued
    readonly property bool layoutMotionSettled: [mixerSlide,recorderSlide,receiverReveal,
        opticalMotion.progress,contextTrayMotion.progress].every(value => value === 0 || value === 1)
    readonly property bool layoutBusy: !!plugDragLayer.owner || sideRecorderCapture.busy
        || rightSidePanel.item?.transport?.playing === true
        || rightSidePanel.item?.transport?.replayPaused === true
        || rightSidePanel.item?.transport?.captureBusy === true
        || rightSidePanel.item?.transport?.scrubbing === true
        || opticalTransport.pending || opticalTransport.ejecting || !!opticalMpd.activeRequest
        || (opticalTransport.activeSeat && ["play","pause"].includes(opticalMpd.playbackState))
    // Movement belongs to the docked chassis only. Detached native windows
    // keep their own position; save/restore and sizing keep the stricter gate.
    readonly property bool layoutCanMove: menuOpen && !!screen?.name
        && layoutMotionSettled && !layoutBusy && !pendingNativeDockMap
    readonly property bool layoutReady: layoutCanMove && !layoutHasDetached
    readonly property bool layoutSameViewport: !!dockedLayout.saved && !!screen
        && dockedLayout.saved.output === screen.name
        && dockedLayout.saved.width === screen.width && dockedLayout.saved.height === screen.height
        && dockedLayout.saved.top === Math.round(desktopTopReservation)
    MediaDeckDockedLayoutStore {
        id: dockedLayout
        enabled: deck.resizePreferencesStarted
        onStateChanged: Qt.callLater(deck.recoverDockedLayout)
    }
    onLayoutReadyChanged: if (layoutReady) Qt.callLater(recoverDockedLayout)
    onLayoutSameViewportChanged: if (layoutSameViewport) Qt.callLater(recoverDockedLayout)
    function currentDockedLayout() {
        if (!layoutReady || panelWidth !== modelWidth || panelLeftMargin !== restingChassisLeft
                || (sideMixerOpen && !sideMixerCanOpen) || (rightSidePanelOpen && !rightSidePanelCanOpen)
                || (opticalOpen && !opticalCanOpen) || (receiverBayOpen && receiverBayOpenHeight <= 0)
                || (contextTrayManualOpen && contextTrayWidth <= 0)
                || panelTopMargin < 0 || panelTopMargin + chassisHeight > deckUsableHeight) return null;
        return {version: 1, output: screen.name, width: screen.width, height: screen.height,
            caseHeight: chassisHeight, top: Math.round(desktopTopReservation), x: panelLeftMargin, y: panelTopMargin, tick: sizeTick,
            locks: {position: layoutPositionLocked, dimension: layoutDimensionLocked},
            open: {receiver: receiverBayOpen, px6: sideMixerOpen, px7: rightSidePanelOpen,
                optical: opticalOpen, tray: contextTrayManualOpen}};
    }
    function recoverDockedLayout() {
        if (!layoutRecoveryArmed || !layoutReady || dockedLayout.state === "loading"
                || dockedLayout.state === "saving") return false;
        layoutRecoveryArmed = false;
        if (!layoutSameViewport || dockedLayout.state !== "ready") return false;
        const state = dockedLayout.saved;
        if (state.x + widthForLayoutTick(state.tick) + 8 > screen.width
                || state.y + state.caseHeight > deckUsableHeight) return false;
        // Explicit restore wins over the legacy scalar load or queued save.
        // No layout restore writes either preferences file.
        sizeSaveTimer.stop();
        resizeTouched = true;
        layoutPositionOutput = screen.name;
        panelLeftMargin = state.x;
        panelTopMargin = state.y;
        sizeTick = state.tick;
        receiverBayOpen = state.open.receiver;
        if (!px6Detached) sideMixerOpen = state.open.px6;
        rightSidePanelOpen = state.open.px7;
        opticalOpen = state.open.optical;
        contextTrayManualOpen = state.open.tray;
        layoutPositionLocked = state.locks.position;
        layoutDimensionLocked = state.locks.dimension;
        return true;
    }
    function requestLayoutPosition(output, x, y) {
        if (!layoutCanMove || layoutPositionLocked || !screen || screen.name !== output
                || !deckFrame.managedManagementOwnerActive || ![x,y].every(Number.isFinite))
            return false;
        const left = Math.round(x + framePaintLeft);
        const top = Math.round(y - desktopTopReservation + castTop);
        if (left < 8 || left + panelWidth + surfaceRight > screen.width
                || top < 0 || top + chassisHeight > deckUsableHeight) return false;
        layoutRecoveryArmed = false;
        layoutPositionOutput = screen.name;
        panelLeftMargin = left;
        panelTopMargin = top;
        return true;
    }
    readonly property string layoutStatus: layoutHasDetached ? "DOCK ALL HI-FI PANELS FIRST"
        : layoutBusy ? "PAUSE ACTIVE HI-FI CONTROLS FIRST"
        : dockedLayout.state === "loading" ? "READING SAVED LAYOUT"
        : dockedLayout.state === "saving" ? "SAVING LAYOUT"
        : dockedLayout.state === "invalid" || dockedLayout.state === "error" ? "LAYOUT STORAGE UNAVAILABLE"
        : dockedLayout.saved && !layoutSameViewport ? "SAVED FOR A DIFFERENT DISPLAY OR DISPLAY SIZE"
        : dockedLayout.saved ? "LAYOUT SAVED FOR THIS DISPLAY" : "NO SAVED HI-FI LAYOUT"
    property int sizeTick: 67
    readonly property var sizeStops: [
        { tick: 0, width: 360, label: "COMPACT" },
        { tick: 33, width: 440, label: "MEDIUM" },
        { tick: 67, width: 520, label: "STANDARD" },
        { tick: 100, width: 640, label: "LARGE" }
    ]
    readonly property int maximumPanelWidth: shadowOutputWidth > 0
        ? Math.max(1, shadowOutputWidth - 16) : 640
    readonly property int modelWidth: widthForLayoutTick(sizeTick)
    function widthForLayoutTick(tick) {
        for (let i = 1; i < sizeStops.length; ++i) {
            const lo = sizeStops[i - 1], hi = sizeStops[i];
            if (tick <= hi.tick)
                return Math.round(lo.width + (hi.width - lo.width)
                    * (Math.max(lo.tick, tick) - lo.tick) / (hi.tick - lo.tick));
        }
        return sizeStops[sizeStops.length - 1].width;
    }
    property int panelWidth: Math.min(modelWidth, maximumPanelWidth)
    readonly property int restingChassisLeft: shadowOutputWidth > 0
        ? Math.max(0, Math.min(panelLeftMargin, shadowOutputWidth - panelWidth - 8))
        : panelLeftMargin
    // Reserve the full surface once at the start of opening. The deck can
    // still shift visually, but the compositor need not resize each frame.
    readonly property int chassisLeft: Math.max(
        recorderSurfaceReserved ? recorderChassisLeft : restingChassisLeft,
        contextTraySurfaceReserved ? contextTrayTargetLeft : restingChassisLeft)
    readonly property int visualChassisLeft: Math.max(
        recorderSurfaceReserved ? Math.round(restingChassisLeft + (recorderChassisLeft - restingChassisLeft) * recorderSlide)
                                 : restingChassisLeft,
        contextTraySurfaceReserved ? Math.round(restingChassisLeft
            + (contextTrayTargetLeft - restingChassisLeft) * contextTrayMotion.progress) : restingChassisLeft)
    readonly property int framePaintLeft: visualChassisLeft - deckSurfaceOrigin
    readonly property bool resizeWidthAvailable: maximumPanelWidth > sizeStops[0].width
    function validSizeTick(tick) {
        return Number.isInteger(tick) && tick >= 0 && tick <= 100;
    }
    function requestSizeTick(tick) {
        if (!menuOpen || layoutDimensionLocked
                || (deckFrame.managedManagementOpen && !deckFrame.managedManagementOwnerActive)
                || !resizeWidthAvailable
                || !validSizeTick(tick) || tick === sizeTick)
            return false;
        resizeTouched = true;
        layoutRecoveryArmed = false;
        sizeTick = tick;
        if (resizePreferencesStarted)
            sizeSaveTimer.restart();
        return true;
    }
    Component.onCompleted: if (menuOpen) {
        if (resizePreferencesEnabled) { resizePreferencesStarted = true; layoutRecoveryArmed = true; }
        Qt.callLater(recoverDockedLayout);
        favoritePreferencesStarted = true;
    }
    Timer {
        id: sizeSaveTimer
        interval: 350
        onTriggered: sizePreference.setText(JSON.stringify({version: 1, tick: deck.sizeTick}) + "\n")
    }
    FileView {
        id: sizePreference
        path: deck.resizePreferencesStarted ? Quickshell.dataDir + "/hi-fi-deck-size.json" : ""
        watchChanges: false
        atomicWrites: true
        printErrors: false
        onLoaded: {
            if (deck.resizeTouched)
                return;
            const value = text();
            if (!value || value.length > 120)
                return;
            try {
                const saved = JSON.parse(value);
                if (saved && Object.keys(saved).sort().join(",") === "tick,version"
                        && saved.version === 1 && deck.validSizeTick(saved.tick))
                    deck.sizeTick = saved.tick;
            } catch (_) {}
        }
        onSaveFailed: console.warn("Hi-Fi deck size was not saved")
    }
    readonly property int extraScreenGap: 4
    property int panelHeight: 850 + extraScreenGap
    readonly property int managedHeaderHeight: 56
    readonly property int housingCornerCut: 15
    // Placement refers to the original chassis, not the transparent cast-shadow inset.
    property int panelTopMargin: 9
    property int panelLeftMargin: 200
    property int contentInset: 14
    property int sectionSpacing: 10
    // MPD remains the default. MPRIS is opt-in and targets one explicitly
    // selected external player; it is not a loaded YouTube playlist.
    property string transportMode: "mpd"
    property var dedicatedSetupOwner: null
    // Trial only: the legacy path remains available during qualification.
    // Runtime default. Legacy fixtures may explicitly select the old route.
    property bool splitHifiPlayers: true
    readonly property bool favoritesView: catalogSource === "favorites"
    readonly property bool splitRadioView: splitHifiPlayers && (catalogSource === "radio-browser" || favoritesView)
    readonly property bool libraryFavoritesView: catalogSource === "library-favorites"
    readonly property bool splitLibraryView: splitHifiPlayers && (catalogSource === "local-mpd" || libraryFavoritesView)
    property var pendingManagedSearch: null
    property bool pendingManagedLaunch: false
    property string libraryDirectoryRoot: ""
    readonly property bool libraryFoldersOpen: libraryFolders.opened
    readonly property var libraryFolderRows: libraryFolders.rows
    readonly property int libraryFolderIndex: libraryFolders.index
    function highlightLibraryFolder(i) { return libraryFolders.highlight(i); }
    function openLibraryFolderRow() { return libraryFolders.activate(); }
    function backLibraryFolder() { return libraryFolders.back(); }
    function toggleLibraryFolders() {
        if (libraryFolders.opened) { libraryFolders.opened = false; return; }
        deckQueueOpen = false;
        if (!libraryDirectoryRoot)
            libraryDirectoryRoot = libraryFolderState?.activeFolder
                || hifiSetup.folder || dedicatedSetupOwner?.savedFolder || "";
        libraryFolders.open(libraryDirectoryRoot);
        controlKeys.forceActiveFocus(Qt.OtherFocusReason);
    }
    MediaDeckLibraryFolders {
        id: libraryFolders
        onChooseRoot: hifiSetup.chooseFolder()
        onBrowseTracks: path => {
            opened = false;
            browserControls.queryText = "";
            browseIndex = 0;
            navigationZone = 1;
            if (path !== deck.libraryFolderState?.activeFolder) {
                if (deck.switchLibraryFolder(path)) return;
                hifiSetup.folder = path;
            }
            deck.searchLibrary();
        }
    }

    property string queuedLibraryFolder: ""
    property string requestedLibraryFolder: ""
    property double libraryFolderRequestDeadline: 0
    readonly property var libraryFolderState: ownedMpd.snapshot?.libraryFolder ?? null
    onLibraryFolderStateChanged: {
        if (!requestedLibraryFolder || libraryFolderState?.requestedFolder !== requestedLibraryFolder)
            return;
        if (libraryFolderState.state === "ready") {
            requestedLibraryFolder = "";
            if (splitLibraryView) {
                browserControls.queryText = "";
                browseIndex = 0;
                navigationZone = 1;
                browserStatus = "LIBRARY / NEW FOLDER READY";
            }
        } else if (libraryFolderState.state === "failed") {
            requestedLibraryFolder = "";
            if (splitLibraryView) browserStatus = "FOLDER INDEX FAILED / PREVIOUS LIBRARY KEPT";
        }
    }

    function switchLibraryFolder(folder) {
        if (!splitLibraryView || !menuOpen || !managedLibrary.ready) return false;
        if (bayCassetteAdmission?.target.which === "A") {
            browserStatus = "TAPE A INSERTION IN PROGRESS";
            return true;
        }
        if (libraryPlayerNeedsUpdate) {
            libraryUpgradeFolder = folder;
            browserStatus = "LIBRARY UPDATE NEEDED // EJECT WHEN IDLE";
            return true;
        }
        queuedLibraryFolder = folder;
        requestedLibraryFolder = folder;
        libraryFolderRequestDeadline = Date.now() + 7000;
        browserStatus = "LIBRARY / INDEXING NEW FOLDER";
        return true;
    }
    Timer {
        interval: 140
        repeat: true
        running: deck.queuedLibraryFolder !== ""
        onTriggered: {
            if (!deck.menuOpen || !deck.splitLibraryView || deck.transportMode !== "mpd"
                    || Date.now() >= deck.libraryFolderRequestDeadline) {
                deck.queuedLibraryFolder = "";
                deck.requestedLibraryFolder = "";
                if (deck.splitLibraryView) deck.browserStatus = "FOLDER NOT SWITCHED / TRY AGAIN";
            } else if (ownedMpd.changeLibraryFolder(deck.queuedLibraryFolder)) {
                deck.queuedLibraryFolder = "";
            }
        }
    }
    Connections {
        target: ownedMpd
        function onLibraryFolderRequestFinished(accepted, reason) {
            if (accepted || !deck.requestedLibraryFolder || deck.queuedLibraryFolder) return;
            const folder = deck.requestedLibraryFolder;
            deck.requestedLibraryFolder = "";
            if (!deck.splitLibraryView) return;
            if (reason === "UNKNOWN_OPERATION" || reason === "UNSUPPORTED") {
                deck.libraryUpgradeFolder = folder;
                deck.browserStatus = "LIBRARY UPDATE NEEDED // EJECT WHEN IDLE";
            } else {
                deck.browserStatus = "FOLDER NOT SWITCHED / " + (reason || "TRY AGAIN");
            }
        }
    }

    onCatalogSourceChanged: {
        libraryFolders.opened = false;
        pendingManagedSearch = null;
        if (weatherBrowserVisible) deckQueueOpen = false;
    }
    PersistentHifiPlayer {
        id: managedLibrary
        role: "library"
        observing: deck.splitHifiPlayers && (deck.menuOpen || libraryDeckOut.observeWhileHidden || speakerAuxReady)
        output: hifiSetup.output || deck.dedicatedSetupOwner?.suggestedOutput || null
        musicFolder: hifiSetup.folder || deck.dedicatedSetupOwner?.savedFolder || ""
        onLibrarySpeakerStartResolved: (ready, detail) => {
            if (deck.splitLibraryView) deck.browserStatus = ready
                ? "LIBRARY PX-6 READY / PATCH DECK OUT TO RECEIVER"
                : "LIBRARY PX-6 NOT STARTED / " + detail + " / CHECK CHOSEN PX-6 SPEAKER";
        }
    }
    readonly property var libraryProgramCord: receiverApolloSongLinks.find(c =>
        c?.initialSocket === "receiver:send-1" && c.secondInitialSocket === "px6:lib-in") ?? null
    MediaDeckLibraryDeckOut {
        id: libraryDeckOut
        librarySpeaker: managedLibrary.librarySpeakerReady
        libraryProgram: deck.libraryProgramCord
        open: deck.menuOpen && deck.splitHifiPlayers
        libraryPeer: managedLibrary.ready ? managedLibrary.peer : ""
        mayAttach: open && deck.splitLibraryView && deck.transportMode === "mpd"
            && hifiLibraryCord.sourceAttached
    }
    readonly property var radioProgramCord: receiverApolloSongLinks.find(c =>
        c?.initialSocket === "receiver:send-2" && c.secondInitialSocket === "px6:rad-in") ?? null
    MediaDeckRadioDeckOut {
        id: radioDeckOut
        program: deck.radioProgramCord
        deckOutAttached: hifiLibraryCord.sourceAttached
        radioSelected: deck.splitRadioView && deck.transportMode === "mpd"
        libraryInUse: !!libraryDeckOut.socket
        open: deck.menuOpen && deck.splitHifiPlayers
        libraryPeer: managedRadio.radioDeckOutReady ? managedRadio.peer : ""
    }
    readonly property var deckOutLeaseOwner: libraryDeckOut.socket ? libraryDeckOut
        : radioDeckOut.socket || (splitRadioView && managedRadio.radioDeckOutReady) ? radioDeckOut : libraryDeckOut
    Connections {
        target: patchSockets
        function onReservationsChanged() {
            for (const owner of [libraryDeckOut,radioDeckOut]) {
                if (owner.socket && patchSockets.reservations[hifiLibraryCord.secondId] !== owner.socket)
                    owner.clear();
            }
        }
    }
    PersistentHifiPlayer {
        id: managedRadio
        role: "radio"
        observing: deck.splitHifiPlayers && (deck.menuOpen || radioDeckOut.observeWhileHidden || !!radioDeckOut.socket)
        output: managedLibrary.output
    }
    Timer {
        running: !!deck.pendingManagedSearch
        repeat: true
        interval: 110
        onTriggered: {
            const request = deck.pendingManagedSearch;
            if (!request) return;
            const manager = deck.splitRadioView ? managedRadio : managedLibrary;
            if (!deck.menuOpen || deck.transportMode !== "mpd" || request.source !== deck.catalogSource
                    || (request.favoriteId ? deck.browserLoadCandidate?.id !== request.favoriteId
                                           : request.query !== browserControls.queryText)) {
                deck.pendingManagedSearch = null;
            } else if (request.favoriteId && Date.now() >= request.favoriteDeadline) {
                deck.pendingManagedSearch = null;
                deck.browserStatus = "CAN'T VERIFY RADIO FOR FAVORITE LOAD / TRY AGAIN";
            } else if (manager.ready && !deck.headless.activeRequest
                       && (!request.favoriteId || deck.headless.ownerStamp(deck.headless.snapshot))) {
                deck.pendingManagedSearch = null;
                if (request.favoriteId) deck.enterHighlighted();
                else deck.searchLibrary();
            } else if (!manager.ready && manager.canStart && !manager.starting && !deck.pendingManagedLaunch) {
                deck.pendingManagedLaunch = manager.run(true);
            } else if (!manager.ready && !manager.starting
                    && (!manager.canStart || (deck.pendingManagedLaunch && manager.state === "unavailable"))) {
                deck.pendingManagedSearch = null;
                deck.browserStatus = manager.message || "SELECT OUTPUT AND LIBRARY FOLDER";
            }
        }
    }
    readonly property bool inDeckDedicated: !!dedicatedSetupOwner?.dedicatedRequested
    readonly property bool dedicatedConfigured: inDeckDedicated || manualDedicated
    readonly property bool requestedGuardedRadio: dedicatedSetupOwner?.guardedRadioRequested === true
    readonly property bool verifiedGuardedRadio: dedicatedSetupOwner?.guardedRadioReady === true
    // The legacy environment test explicitly opted both Radio and the builtin Preset in.
    // A user changing the Radio preference does not move the Preset or its active route.
    readonly property bool requestedGuardedPreset: dedicatedSetupOwner?.guardedPresetRequested ?? requestedGuardedRadio
    function requestsGuardedSource(source) {
        return source === "radio-browser" || source === "favorites" ? requestedGuardedRadio
            : source === "direct-stream" && requestedGuardedPreset;
    }
    readonly property bool guardedRadioGainReady: {
        const snap = ownedMpd.snapshot;
        const staged = !!ownedMpd.loaded?.stageId;
        const loaded = staged ? snap?.playing : ownedMpd.loaded;
        const session = snap?.session;
        const kind=loaded?.ref?.source;
        return verifiedGuardedRadio && !!session?.observed && !!session.ownedByController
            && (session.state === "play" || session.state === "pause")
            && String(session.current?.queueId || "") === String(loaded?.queueId || "--")
            && (staged ? snap?.playingRadioHealth : snap?.radioHealth)?.state === "streaming"
            && (kind === "radio-browser" || (requestedGuardedPreset && kind === "direct-stream" && loaded.ref.id === radioStreamUrl));
    }
    readonly property var headless: splitRadioView ? splitRadioMpd : splitLibraryView ? ownedMpd
        : (catalogSource === "local-mpd" && dedicatedConfigured
        || requestsGuardedSource(catalogSource))
        ? ownedMpd : sharedMpd
    property string loadedMpdRoute: ""
    property bool sharedRadioRecoveryProbed: false
    readonly property bool mayProbeSharedRadio: !splitHifiPlayers && menuOpen && transportMode === "mpd"
        && !loadedMpdRoute && !pendingLoadController && playbackController === ownedMpd
        && ownedMpd.permittedRoute && !ownedMpd.errorText && !ownedMpd.loaded
        && ownedMpd.snapshot?.session?.observed === true
        && (ownedMpd.snapshot.session.state === "stop" || ownedMpd.snapshot.session.state === "unloaded")
        && sharedMpd.permittedRoute


    Timer {
        interval: 150
        running: deck.mayProbeSharedRadio && !deck.sharedRadioRecoveryProbed && !sharedMpd.activeRequest
        onTriggered: {
            deck.sharedRadioRecoveryProbed = true
            sharedMpd.refresh()
        }
    }

    function recoverSharedRadio() {
        if (!mayProbeSharedRadio || !sharedRadioRecoveryProbed || sharedMpd.errorText) return false;
        const now = Date.now();
        if (ownedMpd.lastRouteObservationAt <= 0 || sharedMpd.lastRouteObservationAt <= 0
                || now - ownedMpd.lastRouteObservationAt > 3000 || now - sharedMpd.lastRouteObservationAt > 3000
                || now < ownedMpd.lastRouteObservationAt || now < sharedMpd.lastRouteObservationAt) return false;
        const shared = sharedMpd.snapshot;
        const proof = shared?.sharedDeckRadioPlayback;
        const session = shared?.session;
        if (!proof || proof.ref?.source !== "radio-browser" || session?.observed !== true
                || session.ownedByController !== true || !["play","pause"].includes(session.state)
                || !matchesLoadRef(shared.loaded?.ref, proof.ref)
                || !/^[0-9]+$/.test(String(proof.queueId ?? ""))
                || String(proof.queueId) !== String(shared.loaded?.queueId)
                || String(proof.queueId) !== String(session.current?.queueId)) return false;
        loadedMpdRoute = "shared";
        return true;
    }
    // A saved preference is not an active route. Preserve established custody,
    // but never make an unopened dedicated player block a first shared cue.
    readonly property var playbackController: splitRadioView ? splitRadioMpd : splitLibraryView ? ownedMpd
        : loadedMpdRoute === "shared" ? sharedMpd
        : (loadedMpdRoute === "owned" || (dedicatedConfigured && ownedMpd.permittedRoute)) ? ownedMpd : sharedMpd
    // The physical tape belongs to the Library path, not whichever controls
    // the user is looking at. Keep the owner live rather than caching a tape:
    // an actual unload, replacement, or eject must still update the bay.
    readonly property var cassetteOwner: splitHifiPlayers ? ownedMpd
        : loadedMpdRoute === "shared" ? sharedMpd
        : (loadedMpdRoute === "owned" || (dedicatedConfigured && ownedMpd.permittedRoute)) ? ownedMpd : sharedMpd
    // Browsing another mode stops observing this route; do not animate from
    // an old status snapshot once its controller is no longer being polled.
    readonly property var cassetteView: CassetteState.project(
        cassetteOwner.loaded, cassetteOwner.snapshot?.session,
        menuOpen && transportMode === "mpd" && playbackController === cassetteOwner
            && cassetteOwner.permittedRoute && cassetteOwner.errorText === "",
        cassetteOwner.routeKey)
    // A local MP3 bay exists even before a cassette is queued. Loaded radio
    // and other media retain their original alternate-source display.
    readonly property bool mechanicalCassetteBay: transportMode === "mpd"
        && (!!cassetteView || (!playbackController.loaded
            && (catalogSource === "local-mpd" || libraryFavoritesView)))
    property var pendingLoadController: null
    property var pendingLoadRef: null
    property string pendingLoadRouteKey: ""
    property string loadGuardStatus: ""
    property double lastLoadGuardProbeAt: 0
    property string lastLoadGuardProbeKey: ""

    function matchesLoadRef(actual, expected) {
        if (!actual || !expected || actual.source !== expected.source) return false;
        if (actual.id === expected.id) return true;
        const uuid = /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;
        return actual.source === "radio-browser" && uuid.test(actual.id) && uuid.test(expected.id)
            && actual.id.toLowerCase() === expected.id.toLowerCase();
    }
    onDedicatedConfiguredChanged: {
        if (!dedicatedConfigured && loadedMpdRoute === "owned")
            loadedMpdRoute = ""
    }

    function queueFromBrowser(controller, ref, favorite) {
        loadGuardStatus = "";
        if (pendingLoadController || !controller || !ref || ref.source === "youtube"
                || (controller === ownedMpd && ref.source !== "local-mpd"
                    && !(verifiedGuardedRadio && requestsGuardedSource(ref.source)
                        && (ref.source !== "direct-stream" || ref.id === radioStreamUrl))))
            return false;
        if (controller !== playbackController) {
            const route = playbackController;
            const current = route.snapshot?.session;
            const now = Date.now();
            const age = now - route.lastRouteObservationAt;
            if (!route.permittedRoute || route.errorText || !current?.observed
                    || age < 0 || age > 3000) {
                const key = route.routeKey;
                if (route.permittedRoute && (key !== lastLoadGuardProbeKey || now - lastLoadGuardProbeAt >= 2400)) {
                    lastLoadGuardProbeAt = now;
                    lastLoadGuardProbeKey = key;
                    route.refresh(); // Read-only; no implicit retry or Stop.
                }
                loadGuardStatus = "CAN'T VERIFY CURRENT PLAYBACK / TRY LOAD AGAIN";
                return false;
            }
            if (current.state === "play" || current.state === "pause") {
                loadGuardStatus = "STOP CURRENT PLAYBACK BEFORE LOADING ANOTHER SOURCE";
                return false;
            }
            if (current.state !== "stop" && current.state !== "unloaded") {
                loadGuardStatus = "CAN'T VERIFY CURRENT PLAYBACK / TRY LOAD AGAIN";
                return false;
            }
        }
        const started = ref.source === "direct-stream" ? controller.loadRadio(ref.id) : controller.loadMedia(ref, favorite);
        if (!started) return false;
        pendingLoadController=controller;
        pendingLoadRef=ref;
        pendingLoadRouteKey=controller.routeKey;
        return true;
    }

    function finishBrowserLoad(controller, acknowledged) {
        if (pendingLoadController !== controller) return;
        const expected = pendingLoadRef;
        const exactRoute = controller.permittedRoute && controller.routeKey === pendingLoadRouteKey;
        pendingLoadController = null;
        pendingLoadRef = null;
        pendingLoadRouteKey = "";
        const queuedStation = pendingStationQueuePlay;
        const matchingStation = controller === splitRadioMpd && queuedStation?.phase === "loading"
            && matchesLoadRef(queuedStation.ref, expected);
        if (!acknowledged) {
            if (matchingStation) {
                pendingStationQueuePlay = null;
                browserStatus = "STATION COULD NOT LOAD";
            }
            return; // The bridge reports the failed command.
        }
        const accepted = controller.loaded; // Published by the verified bridge before its receipt signal.
        const stage = (controller === splitRadioMpd || controller === ownedMpd) && expected?.source === "radio-browser";
        const validIdentity = stage
            ? accepted?.queueId === null && /^[0-9a-f]{32}$/.test(String(accepted.stageId || ""))
            : /^[0-9]+$/.test(String(accepted?.queueId ?? "")) && !accepted?.stageId;
        if (!exactRoute || !validIdentity || !matchesLoadRef(acknowledged, expected)
                || !matchesLoadRef(accepted?.ref, expected)) {
            if (matchingStation) pendingStationQueuePlay = null;
            browserStatus = "LOAD RECEIPT NOT VERIFIED / RESELECT AND LOAD";
            return;
        }
        if (controller !== splitRadioMpd && !splitLibraryView)
            loadedMpdRoute = controller === ownedMpd ? "owned" : "shared";
        if (matchingStation && stationQueueMode && queuedStation.selection === deckQueueSelection) {
            pendingStationQueuePlay = Object.assign({}, queuedStation, {phase: "loaded", stageId: accepted.stageId});
            return;
        }
        browserStatus = "LOADED / PRESS PLAY";
    }
    readonly property bool manualDedicated: Quickshell.env("POST_APOLLO_HIFI_DECK_OWNED") === "1"
    readonly property bool moldedTransportControls: transportMode === "mpd" || transportMode === "mpris"
    property string catalogSource: "local-mpd"
    property bool favoritePreferencesStarted: false
    property bool favoriteStoreReady: false
    property string favoriteStoreStatus: ""
    property var favoriteStations: []
    property var pendingFavoriteWrite: null
    property string pendingFavoriteStatus: ""
    readonly property string favoriteCandidateId: {
        if (transportMode !== "mpd" || deckQueueOpen || hifiOutputOpen || libraryFoldersOpen
                || (!favoritesView && catalogSource !== "radio-browser")) return "";
        const ref = highlightedItem?.ref;
        return ref?.source === "radio-browser" && ref?.kind === "station" && validFavoriteId(ref.id)
            ? ref.id : "";
    }
    readonly property bool favoriteCandidateSaved: favoriteCandidateId !== ""
        && favoriteStationIds.has(favoriteCandidateId)
    readonly property var favoriteStationIds: new Set(favoriteStations.map(row => row.ref.id))
    readonly property bool canToggleRadioFavorite: menuOpen && favoriteStoreReady
        && !pendingFavoriteWrite && favoriteCandidateId !== ""

    function validFavoriteId(id) {
        return typeof id === "string" && /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/.test(id);
    }

    function favoriteRow(id, title, artist) {
        if (!validFavoriteId(id) || typeof title !== "string" || typeof artist !== "string") return null;
        const name = title.replace(/[\x00-\x1f\x7f]/g, " ").trim().slice(0, 100);
        if (!name) return null;
        return {ref: {source: "radio-browser", kind: "station", id: id}, title: name,
            artist: artist.replace(/[\x00-\x1f\x7f]/g, " ").trim().slice(0, 40), live: true};
    }

    function acceptFavoriteFile(text) {
        try {
            if (text.length > 90000) throw new Error("Favorite file too large");
            const file = JSON.parse(text);
            if (file.version !== 1 || !Array.isArray(file.stations) || file.stations.length > 100)
                throw new Error("Favorite file invalid");
            const seen = new Set();
            const rows = [];
            for (const record of file.stations) {
                const row = favoriteRow(record?.id, record?.title, record?.artist);
                if (!row || seen.has(row.ref.id)) throw new Error("Favorite record invalid");
                rows.push(row);
                seen.add(row.ref.id);
            }
            favoriteStations = rows;
            favoriteStoreReady = true;
            favoriteStoreStatus = "";
        } catch (_) {
            favoriteStoreStatus = "FAVORITES FILE UNREADABLE";
            favoriteStoreReady = false;
        }
    }

    function toggleRadioFavorite(stationId) {
        if (!canToggleRadioFavorite || stationId !== favoriteCandidateId) return false;
        const saved = favoriteCandidateSaved;
        const item = highlightedItem;
        const row = favoriteRow(stationId, item?.title, item?.artist || "");
        if (!row) return false;
        if (!saved && favoriteStations.length >= 100) {
            browserStatus = "FAVORITES FULL / REMOVE A STATION FIRST";
            return false;
        }
        const next = saved ? favoriteStations.filter(entry => entry.ref.id !== stationId)
            : favoriteStations.concat([row]);
        pendingFavoriteWrite = next;
        pendingFavoriteStatus = saved ? "STATION REMOVED FROM FAVORITES" : "STATION SAVED TO FAVORITES";
        const stations = next.map(entry => ({id: entry.ref.id, title: entry.title, artist: entry.artist}));
        favoriteFile.setText(JSON.stringify({version: 1, stations: stations}) + "\n");
        return true;
    }

    FileView {
        id: favoriteFile
        path: deck.favoritePreferencesStarted ? Quickshell.dataDir + "/hi-fi-radio-favorites.json" : ""
        preload: deck.favoritePreferencesStarted
        watchChanges: false
        atomicWrites: true
        printErrors: false
        onLoaded: deck.acceptFavoriteFile(text())
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) deck.favoriteStoreReady = true;
            else deck.favoriteStoreStatus = "FAVORITES FILE UNREADABLE";
        }
        onSaved: {
            if (!deck.pendingFavoriteWrite) return;
            deck.favoriteStations = deck.pendingFavoriteWrite;
            deck.pendingFavoriteWrite = null;
            deck.browserStatus = deck.pendingFavoriteStatus;
            deck.pendingFavoriteStatus = "";
        }
        onSaveFailed: {
            deck.pendingFavoriteWrite = null;
            deck.pendingFavoriteStatus = "";
            deck.browserStatus = "COULD NOT SAVE FAVORITE";
        }
    }
    MediaDeckLibraryFavorites {
        id: libraryFavoriteStore
        active: deck.favoritePreferencesStarted
        onSaved: removed => deck.browserStatus = removed ? "SONG REMOVED FROM FAVORITES" : "SONG SAVED TO FAVORITES"
        onFailure: reason => deck.browserStatus = reason
    }
    readonly property bool libraryFavoriteContext: transportMode === "mpd" && splitLibraryView
        && !deckQueueOpen && !hifiOutputOpen && !libraryFoldersOpen
    readonly property var libraryFavoriteCandidate: !libraryFavoriteContext ? null
        : libraryFavoritesView ? highlightedItem
        : libraryFavoriteStore.fromHighlight(highlightedItem, libraryFolderState?.activeFolder)
    readonly property bool libraryFavoriteSaved: !!libraryFavoriteCandidate
        && libraryFavoriteStore.tracks.some(row => row.path === libraryFavoriteCandidate.path)
    readonly property bool canToggleLibraryFavorite: menuOpen && !!libraryFavoriteCandidate
        && libraryFavoriteStore.ready && !libraryFavoriteStore.pending

    function toggleLibraryFavorite(path) {
        return canToggleLibraryFavorite && libraryFavoriteCandidate.path === path
            && libraryFavoriteStore.toggle(libraryFavoriteCandidate);
    }

    property var pendingLibraryFavoritePlay: null
    readonly property string libraryFavoritePlayTicket: libraryFavoritesView && splitHifiPlayers
            && !!highlightedItem?.path && !pendingLibraryFavoritePlay && !deckQueueOpen && !hifiOutputOpen
        ? highlightedItem.path : ""

    function playHighlightedLibraryFavorite() {
        const entry = libraryFavoriteCandidate;
        if (!entry || !libraryFavoritePlayTicket) return false;
        pendingLibraryFavoritePlay = {folder:entry.folder, path:entry.path, deadline:Date.now()+25000};
        browserStatus = "LIBRARY FAVORITES / OPENING SAVED FOLDER";
        return true;
    }

    Timer {
        interval: 150
        repeat: true
        running: !!deck.pendingLibraryFavoritePlay && !deck.pendingLibraryFavoritePlay.playSent
        onTriggered: {
            const action = deck.pendingLibraryFavoritePlay;
            if (!action) return;
            if (!deck.menuOpen || !deck.libraryFavoritesView || deck.transportMode !== "mpd"
                    || deck.hifiOutputOpen || deck.deckQueueOpen || deck.highlightedItem?.path !== action.path
                    || Date.now() >= action.deadline) {
                deck.pendingLibraryFavoritePlay = null;
                if (deck.libraryFavoritesView) deck.browserStatus = "FAVORITE PLAY CANCELED";
                return;
            }
            if (!managedLibrary.ready) {
                if (action.folderSent) {
                    deck.pendingLibraryFavoritePlay = null;
                    deck.browserStatus = "LIBRARY PLAYER CHANGED / PRESS PLAY AGAIN";
                    return;
                }
                if (!managedLibrary.starting && managedLibrary.musicFolder !== action.folder) hifiSetup.folder = action.folder;
                if (managedLibrary.canStart && !managedLibrary.starting && !action.startSent
                        && managedLibrary.run(true))
                    deck.pendingLibraryFavoritePlay = Object.assign({}, action, {startSent:true});
                return;
            }
            if (ownedMpd.activeRequest) return;
            if (!action.folderSent) {
                if (ownedMpd.changeLibraryFolder(action.folder))
                    deck.pendingLibraryFavoritePlay = Object.assign({}, action, {
                        folderSent:true, route:ownedMpd.routeKey});
                return;
            }
            if (action.route !== ownedMpd.routeKey) {
                deck.pendingLibraryFavoritePlay = null;
                deck.browserStatus = "LIBRARY PLAYER CHANGED / PRESS PLAY AGAIN";
                return;
            }
            const state = deck.libraryFolderState;
            if (state?.requestedFolder !== action.folder) return;
            if (state.state === "failed") {
                deck.pendingLibraryFavoritePlay = null;
                deck.browserStatus = "FAVORITE FOLDER UNAVAILABLE / PLAYBACK UNCHANGED";
            } else if (state.state === "ready" && state.activeFolder === action.folder
                    && ownedMpd.playLibraryFavorite(action.folder, action.path)) {
                deck.pendingLibraryFavoritePlay = Object.assign({}, action, {playSent:true});
            }
        }
    }

    Connections {
        target: ownedMpd
        function onLibraryFavoritePlayFinished(accepted, reason) {
            const action = deck.pendingLibraryFavoritePlay;
            if (!action?.playSent) return;
            deck.pendingLibraryFavoritePlay = null;
            if (accepted) hifiSetup.folder = action.folder;
            if (deck.libraryFavoritesView)
                deck.browserStatus = accepted ? "LIBRARY FAVORITE PLAYING" : "FAVORITE NOT PLAYED / " + (reason || "TRY AGAIN");
        }
        function onLibraryFolderRequestFinished(accepted, reason) {
            if (!accepted && deck.pendingLibraryFavoritePlay?.folderSent) {
                deck.pendingLibraryFavoritePlay = null;
                if (deck.libraryFavoritesView) deck.browserStatus = "FAVORITE FOLDER NOT OPENED / " + (reason || "TRY AGAIN");
            }
        }
    }

    property int browseIndex: 0
    property int navigationZone: 1 // SOURCE / RESULTS / NOW
    property string browserStatus: "SEARCH LIBRARY, RADIO OR YOUTUBE"
    readonly property var browseItems:
        favoritesView ? favoriteStations
        : libraryFavoritesView ? libraryFavoriteStore.tracks
        : headless.browse && headless.browse.source === catalogSource
          && Array.isArray(headless.browse.items) ? headless.browse.items : []
    readonly property string nextBrowseCursor:
        headless.browse && headless.browse.source === catalogSource
        ? String(headless.browse.nextCursor || "") : ""
    readonly property var highlightedItem:
        browseIndex >= 0 && browseIndex < browseItems.length
        ? browseItems[browseIndex] : null
    readonly property var tuningGroups: {
        const length = Math.max(1, Math.ceil(browseItems.length / 5));
        const labels = [];
        for (let i = 0; i < length; ++i)
            labels.push(String(1 + i * 5));
        return labels;
    }
    readonly property int tuningGroup: Math.floor(Math.max(0, browseIndex) / 5)
    onBrowseItemsChanged: {
        if (browseIndex >= browseItems.length)
            browseIndex = Math.max(0, browseItems.length - 1);
    }

    function highlightRow(index) {
        if (index < 0 || index >= browseItems.length)
            return false;
        browseIndex = index;
        navigationZone = 1;
        return true;
    }

    function tuneToGroup(index) {
        return highlightRow(Math.min(browseItems.length - 1, Math.max(0, index * 5)));
    }

    function toggleCatalogSource() {
        deckQueueOpen = false;
        const previous = catalogSource;
        passiveLibraryReturn = previous === "weather-radio";
        catalogSource = catalogSource === "local-mpd" ? (splitHifiPlayers ? "library-favorites" : "radio-browser")
            : libraryFavoritesView ? "radio-browser"
            : catalogSource === "radio-browser" ? "youtube"
            : catalogSource === "youtube" ? "favorites"
            : favoritesView ? "weather-radio" : "local-mpd";
        navigationZone = (favoritesView || libraryFavoritesView) ? 1 : 0;
        browseIndex = 0;
        browserStatus = catalogSource === "youtube"
            ? "YOUTUBE CATALOG / REQUIRES API KEY / NO PLAYBACK"
            : libraryFavoritesView ? (libraryFavoriteStore.tracks.length
                ? "LIBRARY FAVORITES / PRESS PLAY" : "STAR A SONG IN LIBRARY TO SAVE IT")
            : catalogSource === "radio-browser"
              ? "RADIO / A LOADS / PLAY SEPARATELY"
              : favoritesView
                ? (favoriteStations.length ? "FAVORITES / LOAD THEN PLAY" : "STAR A STATION IN RADIO TO SAVE IT")
                : weatherBrowserVisible ? "WEATHER RADIO / SEPARATE PLAYER" : "LOCAL MPD LIBRARY";
        if (!splitHifiPlayers && catalogSource === "local-mpd" && !passiveLibraryReturn) hifiSetup.activateLibrary();
        if (!splitHifiPlayers && requestsGuardedSource(catalogSource) && !verifiedGuardedRadio)
            browserStatus = "START THE INDEPENDENT LIBRARY PLAYER FOR GUARDED RADIO";
    }

    // The selected catalog can be blocked while a different playback
    // route is still valid. This is presentation only: never switch or
    // adopt a route to make a search succeed.
    readonly property string browserRouteUnavailable: {
        if (weatherBrowserVisible || favoritesView || headless.permittedRoute) return "";
        const source = catalogSource === "radio-browser" ? "RADIO"
            : catalogSource === "direct-stream" ? "DIRECT STREAM"
            : catalogSource === "local-mpd" ? "LIBRARY" : "YOUTUBE";
        if (catalogSource!=="local-mpd" && !hifiInternetReady) {
            browserStatus="HI-FI INTERNET OFF / RAISE ANTENNA";
            return;
        }
        if (splitRadioView || splitLibraryView) {
            const player = splitRadioView ? managedRadio : managedLibrary;
            return source + " / " + (player.starting ? "PLAYER STARTING" : player.message || "SEARCH TO START PLAYER");
        }
        if (headless === ownedMpd) {
            const failure = String(dedicatedSetupOwner?.failure || "").trim();
            const instruction = dedicatedSetupOwner?.phase === "starting"
                ? "LOCAL PLAYER STARTING"
                : source === "LIBRARY" ? "START PLAYER IN LIBRARY"
                : "OPEN LIBRARY TO START PLAYER";
            return source + " UNAVAILABLE / " + (failure || instruction);
        }
        return source + " UNAVAILABLE / CONTROLLER NOT READY";
    }

    function searchLibrary() {
        if (libraryFolders.opened || weatherBrowserVisible || favoritesView || libraryFavoritesView || !menuOpen || transportMode !== "mpd") return;
        if (splitLibraryView && hifiEjectStatus === "PLAYER EJECTED // SEARCH LIBRARY") hifiEjectStatus = "";
        if (splitRadioView || splitLibraryView) {
            const player = splitRadioView ? managedRadio : managedLibrary;
            if (!player.ready) {
                pendingManagedLaunch = player.starting;
                pendingManagedSearch = {source:catalogSource,query:browserControls.queryText};
                return;
            }
        }
        if (browserRouteUnavailable) return;
        if (!splitHifiPlayers && catalogSource === "local-mpd") {
            passiveLibraryReturn = false;
            hifiSetup.activateLibrary();
        }
        const query = browserControls.queryText;
        if (!query.trim() && catalogSource === "youtube") {
            browserStatus = "ENTER A SEARCH QUERY";
            return;
        }
        if (headless.searchMedia(catalogSource, query)) {
            browseIndex = 0;
            navigationZone = 1;
            browserStatus = catalogSource === "radio-browser"
                ? "RADIO / A LOADS / PLAY SEPARATELY"
                : catalogSource === "local-mpd" && !query.trim()
                  ? "LIBRARY / BROWSE INDEXED TRACKS" : "SEARCH REQUESTED / " + catalogSource.toUpperCase();
        } else {
            browserStatus = headless.activeRequest || headless.busy
                ? "SEARCH UNAVAILABLE / CONTROLLER BUSY"
                : query.length > 256 ? "SEARCH UNAVAILABLE / QUERY TOO LONG"
                : "SEARCH UNAVAILABLE";
        }
    }

    function nextRadioPage() {
        if (catalogSource === "radio-browser" && browserRouteUnavailable) return;
        if (catalogSource !== "radio-browser" || !nextBrowseCursor) {
            browserStatus = "NO NEXT RADIO PAGE";
            return;
        }
        if (headless.searchMedia("radio-browser", browserControls.queryText, nextBrowseCursor)) {
            browseIndex = 0;
            browserStatus = "RADIO / NEXT PAGE REQUESTED";
        } else {
            browserStatus = "RADIO / NEXT PAGE UNAVAILABLE";
        }
    }

    function selectHighlighted() {
        if (libraryFolders.opened) { libraryFolders.activate(); return; }
        const item = highlightedItem;
        if (!item || !item.ref) {
            browserStatus = "NO RESULT TO SELECT";
            return;
        }
        if (libraryFavoritesView) {
            navigationZone = 1;
            browserStatus = "LIBRARY FAVORITE SELECTED / PRESS PLAY";
            return;
        }
        if (favoritesView) {
            navigationZone = 1;
            browserStatus = "FAVORITE SELECTED / PRESS LOAD THEN PLAY";
            return;
        }
        if (opticalTrackCandidate === item && item.ref.source==="local-mpd") {
            setOutSelectedOpticalCatalog();
            return;
        }
        if (headless.selectMedia(item.ref))
            browserStatus = item.ref.source === "radio-browser"
                ? "STATION SELECTED / A LOADS HIGHLIGHT"
                : "SELECT REQUESTED / NOT LOADED";
        else
            browserStatus = "SELECT UNAVAILABLE";
    }

    function isLoadableBrowserRef(ref) {
        if (!ref) return false;
        if (favoritesView)
            return ref.source === "radio-browser" && ref.kind === "station"
                && ref.id === favoriteCandidateId;
        return ref.source === catalogSource
            && (ref.source === "local-mpd" || ref.source === "direct-stream" || ref.source === "radio-browser");
    }

    // Results can confirm the staged item in this catalog, or its current
    // highlight. Source and Now never silently cue an unseen item.
    readonly property var browserLoadCandidate: navigationZone !== 1 ? null
        : !favoritesView && isLoadableBrowserRef(headless.selection) ? headless.selection
        : isLoadableBrowserRef(highlightedItem?.ref) ? highlightedItem.ref : null

    // A chooses the row the user can see, not the previous X selection.
    // An exact LOAD already carries that selection in one ticketed request;
    // issuing a separate SELECT first could race the browser or owner.
    readonly property var highlightedLoadCandidate: navigationZone === 1
        && isLoadableBrowserRef(highlightedItem?.ref) ? highlightedItem.ref : null

    function selectAndLoadHighlighted() {
        return enterHighlighted(highlightedLoadCandidate);
    }

    function enterHighlighted(exactRef) {
        const ref = exactRef === undefined ? browserLoadCandidate : exactRef;
        if (!ref || !menuOpen || transportMode !== "mpd" || headless.busy || pendingLoadController
                || (libraryUpdateRunning && headless === ownedMpd))
            return false;
        if (favoritesView && splitRadioView
                && (!managedRadio.ready || !headless.ownerStamp(headless.snapshot))) {
            if (pendingManagedSearch) return false;
            pendingManagedLaunch = managedRadio.starting;
            pendingManagedSearch = {source: catalogSource, favoriteId: ref.id,
                favoriteDeadline: Date.now() + 15000};
            browserStatus = "FAVORITES / STARTING RADIO FOR LOAD";
            return true;
        }
        if (queueFromBrowser(headless, ref, favoritesView)) {
            browserStatus = "LOAD REQUESTED / PLAY SEPARATELY";
            return true;
        }
        browserStatus = loadGuardStatus || "LOAD UNAVAILABLE";
        return false;
    }

    // Retained only for an already-staged legacy direct stream.
    readonly property string radioStreamUrl:
        "https://ice5.somafm.com/groovesalad-128-mp3"

    // Screen ink shares the ordinary Post Apollo hash glow. Keep the
    // texture source separate from the shadow, and retire it when hidden.
    component HiFiScreenText: Item {
        id: screenLabel

        property alias text: ink.text
        property alias color: ink.color
        property alias font: ink.font
        property alias elide: ink.elide
        property alias wrapMode: ink.wrapMode
        property alias maximumLineCount: ink.maximumLineCount
        property alias horizontalAlignment: ink.horizontalAlignment
        readonly property int effectiveHorizontalAlignment: ink.effectiveHorizontalAlignment
        property alias verticalAlignment: ink.verticalAlignment
        property bool glowInViewport: true

        implicitWidth: ink.implicitWidth
        implicitHeight: ink.implicitHeight

        GohuText {
            id: ink
            anchors.fill: parent
        }

        Loader {
            anchors.fill: parent
            active: screenLabel.visible && screenLabel.glowInViewport && ink.text.length > 0
            sourceComponent: TextHashGlow {
                objectName: "mediaDeckScreenTextHashGlow"
                safeSource: ink
                foregroundColor: ink.color
            }
        }
    }

    // Version the visible gesture context without changing either media
    // route. SEARCH can intentionally move the highlight; the bridge pins
    // the separate selection key only for item/transport actions.
    function deferredGestureContext(controller) {
        if (!menuOpen || !visible || transportMode !== "mpd" || !controller.permittedRoute
                || (libraryUpdateRunning && controller === ownedMpd))
            return "";
        const browsing = headless === controller;
        const playingOwner = playbackController === controller;
        if (!browsing && !playingOwner) return "";
        const active = playingOwner ? null : playbackController.snapshot?.session;
        const otherRouteIdle = playingOwner || (!!active?.observed
            && (active.state === "stop" || active.state === "unloaded"));
        return JSON.stringify([catalogSource, loadedMpdRoute, browsing, playingOwner,
            playbackController.routeKey, otherRouteIdle, requestsGuardedSource(catalogSource), verifiedGuardedRadio]);
    }

    function deferredSelectionContext(controller) {
        const highlight = headless === controller ? highlightedItem?.ref : null;
        return JSON.stringify([navigationZone, highlight?.source || "", highlight?.id || "",
            controller.selection?.source || "", controller.selection?.id || ""]);
    }

    readonly property string deferredBrowserStatus:
        pendingLoadController?.deferredMessage || playbackController?.deferredMessage
            || headless?.deferredMessage || ""

    HeadlessMediaController {
        id: ownedMpd
        deckInternetScoped: true
        deckInternetReady: deck.hifiInternetReady
        property double lastRouteObservationAt: -1
        onSnapshotChanged: if (pendingAction === "snapshot" || !snapshot)
            lastRouteObservationAt = snapshot?.session?.observed === true ? Date.now() : -1
        intentContext: deck.deferredGestureContext(ownedMpd)
        intentSelectionContext: deck.deferredSelectionContext(ownedMpd)
        ownedHifiRoute: true
        requireOwnedPeer: deck.splitHifiPlayers || deck.inDeckDedicated
        ownedHifiPeer: deck.splitHifiPlayers ? managedLibrary.peer
            : deck.inDeckDedicated ? (deck.dedicatedSetupOwner.peer || "") : ""
        routeReady: deck.splitHifiPlayers ? managedLibrary.ready
            : deck.dedicatedConfigured && (!deck.inDeckDedicated || deck.dedicatedSetupOwner.ready)
        polling: deck.menuOpen && deck.transportMode === "mpd" && routeReady && deck.playbackController === ownedMpd
        onLoadFinished: ref => deck.finishBrowserLoad(ownedMpd,ref)
        onLibraryCassetteEjectFinished: (accepted, reason) => deck.finishCassetteAudioEject(accepted,reason)
        onRouteKeyChanged: if (deck.cassetteEjectPlan?.proof.mode === "owned-cue") {
            deck.cassetteEjectPlan = null;
            deck.loadGuardStatus = "TAPE A OWNER CHANGED / EJECT NOT CONFIRMED";
        }
        onActiveRequestChanged: {
            const read = activeRequest;
            if (read && read.action !== "snapshot" && !(read.action === "queue" && read.quiet === true))
                deck.queueAddLastReadyLook = "";
        }
        onDeckQueueAddFinished: (accepted, reason) => {
            deck.browserStatus = accepted ? "TRACK ADDED TO QUEUE" : "QUEUE ADD FAILED / " + reason;
        }
        onDeckQueueRemoveFinished: (accepted, reason) => {
            deck.browserStatus = accepted ? "TRACK REMOVED FROM QUEUE" : "QUEUE REMOVE FAILED / " + reason;
        }
    }

    HeadlessMediaController {
        id: splitRadioMpd
        deckInternetScoped: true
        deckInternetReady: deck.hifiInternetReady
        ownedDeckRadioRoute: true
        requireOwnedPeer: true
        ownedHifiPeer: managedRadio.peer
        routeReady: managedRadio.ready
        intentContext: deck.deferredGestureContext(splitRadioMpd)
        intentSelectionContext: deck.deferredSelectionContext(splitRadioMpd)
        polling: deck.splitRadioView && deck.menuOpen && deck.transportMode === "mpd" && routeReady
        onLoadFinished: ref => deck.finishBrowserLoad(splitRadioMpd, ref)
    }

    HeadlessMediaController {
        id: sharedMpd
        deckInternetScoped: true
        deckInternetReady: deck.hifiInternetReady
        property double lastRouteObservationAt: -1
        onSnapshotChanged: {
            if (pendingAction === "snapshot" || !snapshot) {
                lastRouteObservationAt = snapshot?.session?.observed === true ? Date.now() : -1
                if (snapshot) Qt.callLater(deck.recoverSharedRadio)
            }
        }
        intentContext: deck.deferredGestureContext(sharedMpd)
        intentSelectionContext: deck.deferredSelectionContext(sharedMpd)
        routeReady: !deck.dedicatedSetupOwner || deck.dedicatedSetupOwner.preferenceReady
        polling: deck.menuOpen && deck.transportMode === "mpd" && routeReady && deck.playbackController === sharedMpd
        onLoadFinished: ref => deck.finishBrowserLoad(sharedMpd,ref)
    }

    MprisPlaybackAdapter {
        id: mediaAdapter
    }

    // B4 owner-mediated observation seam: references to the EXISTING objects.
    // ApolloHubLiveBridge reads snapshots and selected identity only. This
    // does not create a controller, select a player or change polling.
    readonly property var hubMediaController: playbackController
    readonly property string hubSelectedMprisBusName: mediaAdapter.selectedBusName

    readonly property var empressStream: externalStreamGain.item

    MediaDeckTakeCapture {
        id: sideRecorderCapture
        seatedVoiceOGraphBlank: deck.px7VoiceRecordClaim
        onVoiceOGraphRecorded: (blank, receipt) => deck.finishPx7VoiceRecording(blank,receipt)
        onCapturedVoiceOGraphBlankChanged: if (!capturedVoiceOGraphBlank) deck.commitPx7VoiceRecording()
        objectName: "mediaDeckTakeCapture"
        specialMediaConflict: deck.px7SpecialMediaConflict
        seatedMiniDiscBlank: px7MiniDisc.ready ? px7MiniDisc.blank : null
        exampleDiscSeated: !!Px7DiscStack.exampleFor(deck.px7TopSeat?.kind)
        onMiniDiscRecorded: (blank,receipt) => deck.px7MiniDiscPendingFill={blank,receipt}
        onCapturedMiniDiscBlankChanged: if (!capturedMiniDiscBlank) deck.commitPx7MiniDiscRecording()
        panelOpen: (deck.menuOpen || deck.px7Detached) && deck.rightSidePanelOpen
        takeListingAllowed: deck.rightSidePanelCanOpen || deck.px7Detached
        readonly property var replayOwner: rightSidePanel.item?.transport
        replayMeterTake: panelOpen && replayOwner?.playing && !replayOwner.scrubbing ? String(replayOwner.take) : ""
        replayMeterPosition: replayOwner?.takePosition ?? 0
        domeWaveformEnabled: panelOpen && !!deck.px7TopMenu?.topHardwareReady && !deck.px7TapeRackView
        exactDomeReplay: domeWaveformEnabled ? (replayOwner?.exactWavePlayback ?? "") : ""
        recordSource: ["mic", "hi-fi", "px6"][deck.recorderInputPosition]
        patchTicket: {
            const source = patchSockets.audioSourceFor("px7:patch-1");
            return source?.epoch ? JSON.stringify([source.wire,source.port,source.epoch]) : "";
        }
        sourceSerial: {
            if (deck.transportMode === "mpris") {
                const gain = deck.empressStream;
                return gain?.audio?.muted === false ? String(gain.chosen?.properties?.["object.serial"] || "") : "";
            }
            return deck.transportMode === "mpd" && ownedGain.muteTarget?.audio?.muted === false
                ? ownedGain.muteTarget.serial : "";
        }
    }
    readonly property string empressAudioStatus: empressStream?.statusText || "SELECT AN EMPRESS PLAYER"

    onMenuOpenChanged: {
        if (!menuOpen) {
            pendingNativeDockMap = "";
            sharedRadioRecoveryProbed = false;
            deckQueueOpen = false;
            libraryFolders.opened = false;
            if (!px6Detached) sideMixerOpen = false;
            if (!px7Detached) rightSidePanelOpen = false;
            if (!opticalDetached) opticalOpen = false;
        }
        else {
            favoritePreferencesStarted = true;
            portableMediaOrder.request();
        }
        layoutRecoveryArmed = menuOpen && resizePreferencesEnabled;
        if (layoutRecoveryArmed) {
            resizePreferencesStarted = true;
            Qt.callLater(recoverDockedLayout);
        }
        if (menuOpen && transportMode === "mpd")
            playbackController.refresh();
    }

    function runTransport(action) {
        if (opticalEjectStage || opticalAudioIntent || (opticalOpen && opticalBlankDisc)) return;
        if (opticalTakePort.media) {
            if (opticalTakePort.canRun(action)) opticalTakePort.invoke(action);
            return;
        }
        if (tinyVideo.selected) { tinyVideo.run(action); return; }
        if (opticalTransportFocus) {
            if (!opticalTransport.run(action)) browserStatus = opticalTransport.status;
            return;
        }
        if (libraryUpdateRunning && playbackController === ownedMpd) return;
        if (action === "play" && tapeAPlaybackBlocked) {
            loadGuardStatus = "CLOSE TAPE A TO PLAY";
            return;
        }
        if (action === "play" && tapeAOwnsLibraryPlay) {
            const ticket = tapeAPlayTicket;
            if (!ticket || !ownedMpd.playLibraryCassette(ticket.tape.folder,ticket.owner))
                browserStatus = "TAPE A NOT PLAYED / VERIFY LIBRARY FOLDER AND OWNER";
            return;
        }
        if (deckQueueOpen && action === "play") {
            if (stationQueueMode) playQueuedStation();
            else if (deckQueueCanPlay) playbackController.playDeckQueueRow(deckQueueSelected);
            return;
        }
        if (pendingStationQueuePlay && action === "stop") pendingStationQueuePlay = null;
        if (libraryFavoritesView && action === "play") {
            playHighlightedLibraryFavorite();
            return;
        }
        if (pendingLibraryFavoritePlay && action === "stop" && !pendingLibraryFavoritePlay.playSent)
            pendingLibraryFavoritePlay = null;
        if (weatherBrowserVisible) return; // Weather never falls through to Hi-Fi or Empress.
        if (transportMode === "mpris") {
            if (!mediaAdapter.run(action))
                console.log("MediaDeck: MPRIS command unavailable", action);
            return;
        }
        if (pendingLoadController || !playbackController.transport(action))
            console.log("MediaDeck: controller command unavailable", action);
    }

    property real displayHeightShare: 0.27
    property real cassetteHeightShare: 0.21

    property var selectedOutput: null
    screen: selectedOutput

    // Budget only room actually available around the chassis, in output
    // logical coordinates. Changing the surface's extent does not move or
    // resize the molded hardware or its original rectangular input region.
    readonly property int baseChassisHeight: {
        const preferred = panelHeight + managedHeaderHeight;
        if (deckUsableHeight <= 0) return preferred;
        const singleHeadBudget = Math.ceil(jackHeadHeight * JackDimensions.normalScale - jackOverlap);
        // Preserve the requested proportions on large outputs. Compact
        // outputs borrow only the clearance they need below the case.
        return Math.min(preferred, Math.max(480, deckUsableHeight - effectivePanelTop - singleHeadBudget));
    }
    // One original collar viewBox, rotated onto the side wall at its native size.
    readonly property int receiverSocketCount: 7
    readonly property int receiverInputSocketCount: receiverSocketCount - 3
    // Chassis identities are presentation only: receiver IDs and all
    // HI-FI source tokens stay stable across layouts and older patches.
    readonly property string deckModelName: "PX-0"
    readonly property string receiverModelName: "PX-10"
    readonly property int receiverSocketNativeWidth: JackDimensions.collarDepth
    readonly property int receiverSocketNativeHeight: JackDimensions.collarSpan
    readonly property int receiverSocketEndClearance: 4
    readonly property int receiverSocketDownshift: 3
    readonly property int receiverSocketMinGap: 2
    readonly property int receiverSocketTargetGap: 7
    readonly property int receiverSocketBankContent: receiverSocketCount * receiverSocketNativeHeight
        + (receiverSocketCount - 1) * receiverSocketMinGap
    readonly property int receiverSocketBankHeight: 2 * receiverSocketEndClearance
        + receiverSocketBankContent
    readonly property int receiverInteriorRoom: Math.max(0, Math.floor(Math.min(
        (panelHeight - 2 * contentInset - 2 * sectionSpacing - extraScreenGap) * 0.23,
        // The Receiver may fold into the existing chassis, but not over the
        // transport/gain rows or the compact display and cassette faces.
        baseChassisHeight - managedHeaderHeight - 2 * contentInset - 3 * sectionSpacing
            - extraScreenGap - controlSection.minimumControlHeight - 140)))
    readonly property int receiverBasePreferredHeight: Math.max(
        2 * receiverSocketEndClearance + receiverSocketBankContent, Math.round(
        (panelHeight - 2 * contentInset - 2 * sectionSpacing - extraScreenGap) * cassetteHeightShare))
    readonly property int receiverPreferredHeight: Math.max(receiverSocketBankHeight, receiverBasePreferredHeight)
    // Preserve the existing deck and the underbody jack on displays with room.
    // Shorter outputs can use some interior space without extending beyond the output.
    readonly property int receiverGrowthRoom: Math.max(0,
        deckUsableHeight - effectivePanelTop - baseChassisHeight - reservedJackDepth)
    property bool receiverBayOpen: true
    property bool receiverDetached: false
    property bool receiverNativeRequested: false
    property int receiverNativeWidth: 0
    property int receiverNativeHeight: 0
    property real receiverNativeSocketScale: 1
    readonly property var receiverNativeOwner: receiverDetached ? receiverNativeHost.item : null
    readonly property bool receiverHardwareReady: receiverDetached
        ? receiverNativeOwner?.visible === true && receiverNativeOwner.hasExactOriginOn(screen)
        : menuOpen && receiverReveal >= .995
    readonly property real receiverHardwareHeight: receiverDetached ? receiverNativeHeight : receiverBayOpenHeight
    function receiverOutputPoint(item,x,y) {
        if (receiverDetached) {
            const host=receiverNativeOwner;
            if (!host?.hasExactOriginOn(screen)) return null;
            const p=CordGeometry.mountedPoint(item,host.accessoryHost,x,y);
            return p ? host.pointOnOutput(p,screen) : null;
        }
        const p=CordGeometry.mountedPoint(item,deck.contentItem,x,y);
        return p ? Qt.point(p.x+margins.left,p.y+dragScreenTop) : null;
    }
    function closeDetachedModule(which) {
        if (which==="receiver" && receiverDetached) {
            receiverDetached=false;
            receiverBayOpen=false;
        } else if (which==="tray" && contextTrayDetached) {
            contextTrayDetached=false;
            contextTrayManualOpen=false;
            deckFrame.managedChrome.item?.closeContextMenus();
        } else if (which==="px6" && px6Detached) {
            px6Detached=false;
            sideMixerOpen=false;
        } else if (which==="px7" && px7Detached) {
            px7Detached=false;
            rightSidePanelOpen=false;
        } else if (which==="optical" && opticalDetached) {
            opticalDetached=false;
            opticalOpen=false;
        } else if (which==="px1" && px1Detached) {
            px1Detached=false;
            keyboardPreviewOpen=false;
        } else if (which==="px2" && px2Detached) {
            px2Detached=false;
            px2Open=false;
        } else return false;
        return true;
    }
    function toggleNativeReceiver() {
        if (!pxNativeDetachAvailable || !menuOpen || plugDragLayer.owner || pendingNativeDockMap
                || !receiverMotion.ready || receiverSection.width<=0 || receiverSection.height<=0) return false;
        if (receiverDetached) { receiverDetached=false; return true; }
        receiverNativeWidth=Math.round(receiverSection.width);
        receiverNativeHeight=Math.round(receiverSection.height);
        receiverNativeSocketScale=sharedJackScale;
        receiverNativeRequested=true;
        if (receiverNativeHost.status===Loader.Error) return false;
        beginNativeDetach("receiver");
        return true;
    }
    function toggleReceiverBay() {
        if (!menuOpen || receiverPreferredHeight <= 0) return false;
        receiverBayOpen = !receiverBayOpen;
        return true;
    }
    readonly property int receiverBaseOpenHeight: Math.min(receiverBasePreferredHeight,
        Math.max(48, receiverGrowthRoom - sectionSpacing + receiverInteriorRoom))
    // Grow the new bank only into unused output height. Otherwise fit the
    // collars to the old bay so transport controls are never pushed out.
    readonly property int receiverBayOpenHeight: Math.min(receiverPreferredHeight,
        Math.max(receiverBaseOpenHeight, receiverGrowthRoom - sectionSpacing))
    MediaDeckPhysicalSlide {
        id: receiverMotion
        open: deck.receiverBayOpen
        animate: deck.menuOpen && deck.receiverBayOpenHeight > 0
    }
    readonly property real receiverReveal: receiverMotion.progress
    readonly property bool receiverSurfaceReserved: receiverBayOpen || receiverReveal > 0
    // Use the same integer frame budget in the housing and the channel bay.
    // On wide outputs the entire bay grows outside the media budget, so
    // independent rounding must not resize the screen and cassette by 1px.
    readonly property int receiverOuterGrowth: Math.round(
        (fullyOpenReceiverChassisHeight - baseChassisHeight) * receiverReveal)
    readonly property int receiverInteriorSpend: Math.round(Math.max(0,
        receiverBayOpenHeight + (receiverBayOpenHeight > 0 ? sectionSpacing : 0)
        - (fullyOpenReceiverChassisHeight - baseChassisHeight)) * receiverReveal)
    readonly property int receiverBayHeight: Math.max(0,
        receiverOuterGrowth + receiverInteriorSpend - receiverBayGap)
    readonly property int receiverBayGap: receiverBayOpenHeight > 0
        ? Math.round(sectionSpacing * receiverReveal) : 0
    readonly property int fullyOpenReceiverChassisHeight: baseChassisHeight
        + (receiverBayOpenHeight > 0 ? Math.min(receiverBayOpenHeight + sectionSpacing, receiverGrowthRoom) : 0)
    // Allocate the compact ceiling once at the endpoint. Applying min()
    // after interpolation makes the shell sit still until mid-slide.
    readonly property int chassisHeight: baseChassisHeight
        + receiverOuterGrowth
    readonly property int reservedReceiverChassisHeight: receiverSurfaceReserved
        ? fullyOpenReceiverChassisHeight : baseChassisHeight
    readonly property int shadowOutputWidth: selectedOutput?.width ?? deckFrame.Screen.width
    readonly property int shadowOutputHeight: selectedOutput?.height ?? deckFrame.Screen.height
    // The layer surface is placed below the top dock. Its layout cannot
    // spend the dock's reserved pixels a second time on lower hardware.
    readonly property real deckUsableHeight: Math.max(0,
        shadowOutputHeight - Math.max(0, desktopTopReservation))
    readonly property int castLeft: Math.max(0, Math.min(18, chassisLeft))
    readonly property int closeTopTabDepth: 10
    readonly property int effectivePanelTop: Math.max(panelTopMargin, closeTopTabDepth)
    readonly property int castTop: Math.max(closeTopTabDepth, Math.min(14, panelTopMargin))
    readonly property int castRight: Math.max(0, Math.min(10, shadowOutputWidth - chassisLeft - panelWidth))
    readonly property int bottomClearance: Math.max(0, deckUsableHeight - effectivePanelTop - chassisHeight)
    readonly property int castBottom: Math.min(21, bottomClearance)
    readonly property int jackHeadHeight: JackDimensions.barrelLength
    readonly property int jackOverlap: 2
    readonly property int speakerFullHeight: 42
    readonly property int speakerMinimumHeight: 26
    readonly property int speakerModuleWidth: Math.max(30, Math.min(38, Math.round(
        (pairedSideWidth >= 116 ? pairedSideWidth : preferredSidecarWidth) * 0.13)))
    readonly property real speakerScreenBottom: shadowOutputHeight > 0
        ? Math.min(implicitHeight, shadowOutputHeight - dragScreenTop) : implicitHeight
    // Size all three housings together. On a short display the Hi-Fi
    // transport is the lowest mount; never stretch only that speaker.
    readonly property real speakerModuleHeight: Math.max(0, Math.min(speakerFullHeight,
        speakerScreenBottom - 2, Math.max(speakerMinimumHeight,
            speakerScreenBottom - hifiSpeaker.mountY - 2)))
    readonly property int straightTailGap: 8
    readonly property real spaceBelowBase: deckUsableHeight - effectivePanelTop - baseChassisHeight
    readonly property real tailHeightLimit: (spaceBelowBase + jackOverlap - straightTailGap - 1)
        / (2 * jackHeadHeight + 7)
    // When only the mounted head fits, don't jump back to the large scale
    // used on unconstrained displays and unnecessarily hide that head.
    readonly property real singleJackHeightLimit: (spaceBelowBase + jackOverlap) / jackHeadHeight
    // One head scale, shared with the outboard ends and drag previews.
    readonly property real baseJackScale: Math.max(.24, Math.min(JackDimensions.normalScale,
        sideMixerCanOpen ? Math.max(.24, (mixerJackPitch - 2) / JackDimensions.barrelSpan) : JackDimensions.normalScale,
        tailHeightLimit >= .34 ? tailHeightLimit : Math.max(0, singleJackHeightLimit)))
    // Size once for the whole output. If a compact Receiver needs smaller
    // rings, narrow the shared scale before painting any local or remote jack.
    readonly property real sharedJackScale: {
        const estimatedDepth = JackDimensions.occupiedDepth(baseJackScale, jackOverlap, straightTailGap, spaceBelowBase);
        const growth = Math.max(0, spaceBelowBase - estimatedDepth);
        const maxBankHeight = Math.min(receiverPreferredHeight,
            Math.max(48, growth - sectionSpacing + receiverInteriorRoom));
        return Math.min(baseJackScale,
            Math.max(0, maxBankHeight - 2 * receiverSocketEndClearance) / receiverSocketBankContent);
    }
    readonly property real paintedJackHeight: jackHeadHeight * sharedJackScale
    readonly property int jackBelowChassis: Math.ceil(paintedJackHeight - jackOverlap)
    readonly property int tailBelowChassis: Math.ceil(2 * paintedJackHeight + straightTailGap
        + 7 * sharedJackScale - jackOverlap)
    readonly property int reservedJackDepth: spaceBelowBase >= tailBelowChassis ? tailBelowChassis : jackBelowChassis
    readonly property bool hifiTailFits: jackHousing.visible && bottomClearance >= tailBelowChassis
    readonly property int jackCordLength: Math.floor(Math.max(0, Math.min(24,
        (bottomClearance - jackBelowChassis) / sharedJackScale)))
    function receiverSurfaceBottomFor(chassis) {
        const clearance = Math.max(0, deckUsableHeight - effectivePanelTop - chassis);
        const sidecarSpeakerOverhang = Math.max(0, speakerFullHeight - contentInset + 1);
        // Keep speakers visible without reserving space outside the display.
        return Math.max(Math.min(Math.max(21, sidecarSpeakerOverhang, speakerFullHeight), clearance),
            clearance >= tailBelowChassis
            ? tailBelowChassis : clearance < jackBelowChassis ? 0
            : jackBelowChassis + Math.min(Math.ceil(24 * sharedJackScale), clearance - jackBelowChassis));
    }

    // Both sidecars use the same chassis when there is space for the pair.
    property bool mixerShiftLatched: false
    property bool mixerPhysicalShiftArmed: false
    onMixerShiftLatchedChanged: if (!mixerShiftLatched) mixerPhysicalShiftArmed = false
    // Display-only setup retained across a sidecar close and reopen.
    property int mixerMeterRangeFloor: -42
    property int mixerMeterBrightness: 100
    // Deck-owned drafts survive reopening the sidecar and never apply audio.
    readonly property alias px6RouteDraft: mixerRouteDraft
    MediaDeckPx6RouteDraft {
        id: mixerRouteDraft
        cueMonitor: cueMonitorRoute
        onCueSettingsEdited: cueMonitorRoute.stop()
    }
    MediaDeckCueRoute {
        id: cueMonitorRoute
        inventoryOpen: !!mixerRouteDraft.cuePickerOpen
        pairSeated: cueMonitorLink.endpointA?.socketKey === sourcePort
            && cueMonitorLink.endpointB?.socketKey === monitorPort
            && patchSockets.reservations[cueMonitorLink.secondId] === monitorPort
    }
    MediaDeckApolloSongAnalog {
        id: cueMonitorLink
        objectName: "mediaDeckCueMonitorLink"
        sourceScreen: deck.screen
        registry: patchSockets
        hardwareScale: deck.sharedJackScale
        cordId: "stock-px6-cue-monitor"
        factoryHangsStraight: true
        initialSocket: cueMonitorRoute.sourcePort
        homeRow: patchSockets.current(initialSocket)
        homePainted: homeRow?.visible ?? false
        initialB: {
            const seat = patchSockets.current(cueMonitorRoute.monitorPort);
            return seat?.visible ? Qt.point(seat.point.x, seat.point.y + 55 * hardwareScale) : null;
        }
        firstAccessibilityLabel: "PX-6 CUE Out plug"
        secondAccessibilityLabel: "CUE Monitor In plug"
        cordsVisible: deck.cordsVisible
        routeOccluder: deck.externalCordChassis
        routeOccluderCorner: deck.externalCordChassisCorner
        acceptsTarget: (head, key) => head === firstId ? key === cueMonitorRoute.sourcePort
                                                       : key === cueMonitorRoute.monitorPort
        onCapturedChanged: if (captured) cueMonitorRoute.stop()
        onCableHeadReleased: (head, socket, launcherPickup, _evidence) => {
            if (launcherPickup || !cueMonitorLink.endpointA?.fitted || !cueMonitorLink.endpointB?.fitted) return;
            cueMonitorRoute.acceptedDrop(head, socket, cueMonitorLink, mixerRouteDraft);
        }
    }
    // The ordinary Select press still has no assigned action.
    signal mixerSelectActivated()
    // Scope is only the PX-6 FX bank. The mixer has no DSP stage yet.
    property bool mixerFxBypassed: false
    // Presets belong to the deck, not the asynchronously unloaded PX-6 face.
    // No audio backend currently consumes them.
    property var mixerEqPresets: ({})
    // Native hosts are created only after a detach request.
    property bool pxNativeDetachAvailable: false
    property bool px6Detached: false
    property bool px7Detached: false
    property bool px6NativeHostRequested: false
    property bool px7NativeHostRequested: false
    property bool opticalDetached: false
    property bool opticalNativeHostRequested: false
    readonly property Item px6NativeHardware: px6Detached ? px6NativeHost.item?.accessoryHost ?? null : null
    readonly property Item px7NativeHardware: px7Detached ? px7NativeHost.item?.accessoryHost ?? null : null
    readonly property Item opticalNativeHardware: opticalDetached ? opticalNativeHost.item?.accessoryHost ?? null : null
    readonly property real recorderCaseOrigin: rightSidePanel.x + (rightSidePanel.item?.chassisOffset || 0)

    function nativeAccessory(frameItem) {
        if (!frameItem) return null;
        for (const host of [px6NativeHost.item, px7NativeHost.item, opticalNativeHost.item, contextNativeHost.item]) {
            if (!host?.visible) continue;
            if (CordGeometry.mountedPoint(frameItem, host.accessoryHost, 0, 0)) return host;
        }
        return null;
    }
    function accessoryRect(item,node,enabled) {
        const p = enabled ? CordGeometry.mountedPoint(item,node,0,0) : null;
        return p ? Qt.rect(p.x,p.y,item.width,item.height) : Qt.rect(0,0,0,0);
    }

    // The same hardware can be mounted in the dock or in its own native
    // surface. A painted native point without verified geometry is not a target.
    function outputSocketPoint(item, x, y) {
        if (!item) return null;
        const host = nativeAccessory(item);
        if (host) return host.pointOnOutput(CordGeometry.mountedPoint(item,host.accessoryHost,x,y), deck.screen);
        const point = CordGeometry.mountedPoint(item, deck.contentItem, x, y);
        return point ? Qt.point(point.x + margins.left, point.y + dragScreenTop) : null;
    }
    // Seated art uses the physical host's transform, not the global
    // tree poll. Optical and external widgets keep their existing behavior.
    function nativeCordSeat(item, x, y) {
        const host = nativeAccessory(item);
        if (!host || (host !== px6NativeHost.item && host !== px7NativeHost.item)) return null;
        const point = CordGeometry.mountedPoint(item,host.accessoryHost,x,y);
        return point ? {host:host.accessoryHost,point} : null;
    }
    function nativeAnalogCordSeat(collar) {
        return collar ? nativeCordSeat(collar,collar.contactCenter.x,collar.contactCenter.y) : null;
    }
    // Keep the complete connector inside its window's transparent accessory
    // band; this is constant for a model/scale, never dependent on occupancy.
    readonly property int nativeCordUpperBand: Math.ceil(Math.max(
        JackDimensions.barrelLength * sharedJackScale, 62 * baseJackScale)) + 33
    readonly property int nativeCordLowerBand: Math.ceil(JackDimensions.barrelLength * sharedJackScale) + 33

    function px6SocketPublished() {
        return !px6Detached || px6NativeHost.item?.hasExactOriginOn(deck.screen) === true;
    }
    function px7SocketPublished() {
        return !px7Detached || px7NativeHost.item?.hasExactOriginOn(deck.screen) === true;
    }

    property string pendingNativeDockMap: ""
    onScreenChanged: pendingNativeDockMap = ""
    Timer {
        interval: 2400
        running: !!deck.pendingNativeDockMap
        onTriggered: deck.pendingNativeDockMap = ""
    }
    function beginNativeDetach(which) {
        if (pendingNativeDockMap) return;
        if (Quickshell.env("SWAYSOCK")) pendingNativeDockMap = which;
        else finishNativeDetach(which, true);
    }
    function finishNativeDetach(which, positioned) {
        if (pendingNativeDockMap && pendingNativeDockMap !== which) return;
        if (positioned && menuOpen) {
            if (which === "px6") px6Detached = true;
            else if (which === "px7") px7Detached = true;
            else if (which === "optical") opticalDetached = true;
            else if (which === "tray") contextTrayDetached = true;
            else if (which === "receiver" && receiverMotion.ready) receiverDetached = true;
            else if (which === "px1" && keyboardShowing && px1NativeHost.item
                     && px1NativeHost.item.visible) px1Detached = true;
            else if (which === "px2" && px2Showing && px2NativeHost.item
                     && px2NativeHost.item.visible) px2Detached = true;
        }
        // Keep the native surface mapped across the state change.
        if (pendingNativeDockMap === which) pendingNativeDockMap = "";
    }
    function toggleNativeOpticalDetach() {
        if (!pxNativeDetachAvailable || !opticalCanOpen || plugDragLayer.owner) return;
        if (opticalDetached) { opticalDetached = false; return; }
        opticalOpen = true;
        opticalNativeHostRequested = true;
        if (opticalNativeHost.status !== Loader.Error) beginNativeDetach("optical");
    }
    function toggleNativeSidecarDetach(recorder) {
        if (!pxNativeDetachAvailable || !menuOpen || plugDragLayer.owner) return;
        if (recorder) {
            if (px7Detached) { px7Detached = false; return; }
            if (!rightSidePanelCanOpen) return;
            rightSidePanelOpen = true;
            px7NativeHostRequested = true;
            if (px7NativeHost.status === Loader.Error) return;
            beginNativeDetach("px7");
        } else {
            if (px6Detached) { px6Detached = false; return; }
            if (!sideMixerCanOpen) return;
            sideMixerOpen = true;
            px6NativeHostRequested = true;
            if (px6NativeHost.status === Loader.Error) return;
            beginNativeDetach("px6");
        }
    }
    onPxNativeDetachAvailableChanged: if (!pxNativeDetachAvailable) {
        pendingNativeDockMap = "";
        contextTrayDetached = false;
        receiverDetached = false;
        px6Detached = false;
        px7Detached = false;
        opticalDetached = false;
        px1Detached = false;
        px2Detached = false;
    }
    onOpticalOpenChanged: {
        if (opticalOpen) {
            if (opticalPortPose === null) opticalPortPose = opticalPortCandidate ?? false;
        } else {
            opticalDetached = false;
            if (pendingNativeDockMap === "optical") pendingNativeDockMap = "";
            if (opticalMotion.progress === 0) opticalPortPose = null;
        }
    }
    onSideMixerOpenChanged: if (!sideMixerOpen) {
        px6Detached = false;
        if (pendingNativeDockMap === "px6") pendingNativeDockMap = "";
    }
    property bool sideMixerOpen: false
    MediaDeckPhysicalSlide {
        id: mixerMotion
        open: deck.sideMixerOpen
        animate: deck.menuOpen && deck.sideMixerCanOpen
    }
    readonly property real mixerSlide: mixerMotion.progress
    readonly property bool mixerSurfaceReserved: sideMixerCanOpen && (sideMixerOpen || mixerSlide > 0)
    readonly property bool mixerControlsReady: mixerMotion.ready && (menuOpen || px6Detached)
    readonly property int mixerTuckedEdge: 10
    readonly property int mixerRevealWidth: sideMixerCanOpen
        ? Math.round(mixerTuckedEdge + (sideMixerWidth - mixerTuckedEdge) * mixerSlide) : 0
    readonly property int mixerRevealGap: mixerConnectedRail.effectiveGap
    property bool rightSidePanelOpen: false
    // Reveal one physical rail in both directions; the covered face is clipped.
    MediaDeckPhysicalSlide {
        id: recorderMotion
        open: deck.rightSidePanelOpen
        animate: deck.menuOpen && deck.rightSidePanelCanOpen
    }
    readonly property real recorderSlide: recorderMotion.progress
    readonly property bool recorderSurfaceReserved: rightSidePanelCanOpen
        && (rightSidePanelOpen || recorderSlide > 0)
    readonly property bool recorderControlsReady: recorderMotion.ready && (menuOpen || px7Detached)
    readonly property bool recorderParkedControls: menuOpen && rightSidePanelCanOpen
        && !rightSidePanelOpen && recorderSlide <= 0 && !px7Detached
    readonly property bool recorderEdgeControls: recorderControlsReady || recorderParkedControls
    readonly property int recorderTuckedEdge: Math.min(10, Math.max(0, restingChassisLeft - 2))
    readonly property int recorderRevealWidth: rightSidePanelCanOpen
        ? Math.round(recorderTuckedEdge + (rightSidePanelWidth - recorderTuckedEdge) * recorderSlide) : 0
    readonly property int recorderRevealGap: recorderConnectedRail.effectiveGap
    property bool recorderMemoLatch: false
    // Mode intent only: there is no published live microphone endpoint yet.
    property bool recorderLiveMode: false
    property bool recorderTakeBrowserOpen: false
    property bool recorderInputPickerOpen: false
    readonly property bool recorderOrbFeature: Quickshell.env("POST_APOLLO_PX7_ORB_PREVIEW") === "1"
    property bool recorderOrbOutputRequested: false
    property bool recorderOrbInputRequested: false
    property bool recorderOrbInputForce: false
    function requestRecorderOrbInput(force = false) {
        recorderOutputPickerOpen=false;
        recorderInputPickerOpen=false;
        recorderOrbOutputRequested=false;
        recorderOrbInputForce=force;
        recorderOrbInputRequested=true;
        recorderTakeBrowserOpen=true;
    }
    onRecorderTakeBrowserOpenChanged: if (!recorderTakeBrowserOpen) {
        recorderOrbInputRequested=false;
        recorderOrbOutputRequested=false;
    }
    property bool recorderOutputPickerOpen: false
    property string recorderOutputDeviceId: ""
    readonly property bool receiverReplayPatchArmed: Quickshell.env("POST_APOLLO_RECEIVER_PATCH") === "1"
    MediaDeckReceiverReplayPatch {
        id: receiverReplayPatch
        objectName: "mediaDeckReceiverReplayPatch"
        armed: deck.receiverReplayPatchArmed
        replay: rightSidePanel.item?.transport ?? null
        recorderInput: deck.px6ChannelSurface?.exactRecorderInput ?? null
        transportPanelClosed: !deck.menuOpen && !rightSidePanel.item
        recorderCableClosed: recorderApolloCord.directPair && !recorderApolloCord.captured
            && plugDragLayer.grab?.housing !== mixerHangingSpeaker
    }
    // Keep these choices while the recorder face incubates or closes.
    property int recorderMixerGain: 100
    property bool recorderMixerMuted: false
    function toggleRecorderOutputPicker() {
        if ((!menuOpen && !px7Detached) || !rightSidePanelOpen || !rightSidePanel.item?.transport) return false;
        if (recorderOrbFeature) {
            recorderInputPickerOpen=false;
            recorderOutputPickerOpen=false;
            recorderOrbInputRequested=false;
            recorderOrbOutputRequested=true;
            recorderTakeBrowserOpen=true;
            return true;
        }
        recorderTakeBrowserOpen = false;
        recorderInputPickerOpen = false;
        recorderOutputPickerOpen = !recorderOutputPickerOpen;
        return true;
    }
    function chooseRecorderOutput(id) {
        const owner = rightSidePanel.item?.transport;
        const orb = px7TopMenu;
        if ((!recorderOutputPickerOpen && !orb?.activeOutputMenu?.enabled) || !owner) return false;
        const cableSocket = recorderApolloCord.endpointB.socketKey;
        const routedFit = receiverReplayPatch.slot >= 0
            && cableSocket === "receiver:in-" + (receiverReplayPatch.slot + 1)
            && patchSockets.reservations[recorderApolloCord.secondId] === cableSocket;
        if (id === receiverReplayPatch.unplugChoice) {
            if (!receiverReplayPatch.unplug()) return false;
            if (routedFit) recorderApolloCord.releaseKnownSeat(recorderApolloCord.secondId, cableSocket);
            if (orb?.orbOutputMode) orb.targetOrbFace(orb.orbMediaFace);
            else recorderOutputPickerOpen = false;
            return true;
        }
        if (owner.canSelectPlaybackOutput(id) !== true || !receiverReplayPatch.useNormalOutput()) return false;
        if (routedFit) recorderApolloCord.releaseKnownSeat(recorderApolloCord.secondId, cableSocket);
        recorderOutputDeviceId = id;
        if (orb?.orbOutputMode) orb.targetOrbFace(orb.orbMediaFace);
        else recorderOutputPickerOpen = false;
        return true;
    }
    property int recorderInputPosition: 0
    readonly property int recorderTransportHeight: 104
    readonly property int recorderModeKeyOverhang: 8
    readonly property int recorderMemoTopStart: sidecarHardwareInset + 46 + 7 + 30 + 4
    readonly property real usbReceptacleWidth: Math.max(15, 33 * baseJackScale)
    readonly property real usbReceptacleHeight: Math.max(3.6, 8.1 * baseJackScale)
    readonly property real recorderMemoTopRightLimit: rightSidePanelWidth - 9 - Math.max(13, 27 * baseJackScale)
    readonly property int recorderMemoTopSpace: Math.floor(recorderMemoTopRightLimit) - recorderMemoTopStart
    // Use the freed top rail, starting just after the original Replay jack.
    readonly property real recorderTopPatchLimit: recorderTopMemoKey.caseLeft + rightSidePanelWidth - 5
    readonly property real recorderTopPatchGap: Math.max(1.5, Math.min(7,
        (recorderTopPatchLimit - recorderTopJack.x - 3 * recorderTopJack.width - usbReceptacleWidth) / 3))
    readonly property real recorderTopPatchStart: recorderTopJack.x + recorderTopJack.width + recorderTopPatchGap
    readonly property bool recorderMemoTopHasClearance: recorderMemoTopSpace >= 20
    readonly property int recorderRockerOverhang: 24
    readonly property color recorderPlatterLight: "#635b70"
    readonly property color recorderPlatterMid: "#5e566a"
    readonly property color recorderPlatterShade: "#554d62"
    readonly property color recorderPlatterLip: "#938a9e"
    readonly property color recorderSkipCapLight: "#9c8da5"
    readonly property color recorderSkipCapShade: "#5b4e65"
    readonly property int sideMixerGap: 6
    // Reflowing the internal controls must not resize the two external
    // instruments or move them over neighboring patch mouths.
    readonly property real sidecarChassisHeight: Math.max(0, deckSections.sectionHeightBudget
        - Math.round(deckSections.sectionHeightBudget * displayHeightShare)
        - Math.round(deckSections.sectionHeightBudget * cassetteHeightShare))
    readonly property real sidecarRestTop: deckFrame.y + deckFrame.height
        - deck.contentInset - sidecarChassisHeight
    readonly property int sidecarHardwareInset: 16
    readonly property int sideMixerShadowLeft: 4
    readonly property int sidecarPad: sideMixerGap + sideMixerShadowLeft
    readonly property int recorderPad: sidecarPad + Math.max(recorderModeKeyOverhang, recorderRockerOverhang)
    readonly property int preferredSidecarWidth: Math.round(sidecarChassisHeight * 420 / 605)
    readonly property int pairedSideWidth: Math.max(0, Math.min(preferredSidecarWidth, controlSection.width,
        Math.floor((shadowOutputWidth - panelWidth - recorderRockerOverhang) / 2) - sidecarPad,
        shadowOutputWidth - restingChassisLeft - panelWidth - sidecarPad))
    readonly property int mixerRightRoom: Math.max(0,
        shadowOutputWidth - chassisLeft - panelWidth - sidecarPad)
    readonly property int sideRockerHeight: 36
    readonly property int sideRockerMaxOutset: 17
    readonly property int sideRockerUnderlap: 2
    readonly property int mixerTabOverhang: Math.min(sideRockerMaxOutset, Math.max(0, mixerRightRoom - 116))
    readonly property int sideMixerWidth: Math.max(0, Math.min(
        pairedSideWidth >= 116 ? pairedSideWidth : Math.min(preferredSidecarWidth, controlSection.width),
        mixerRightRoom - mixerTabOverhang))
    readonly property bool sideMixerCanOpen: menuOpen && mixerKeyOverhang > 0 && sideMixerWidth >= 116
    readonly property int sideKeyOverhang: Math.min(9, restingChassisLeft)
    readonly property int mixerKeyOverhang: shadowOutputWidth > 0
        ? Math.max(0, Math.min(9, shadowOutputWidth - chassisLeft - panelWidth)) : 9
    readonly property int recorderChassisLeft: {
        if (shadowOutputWidth <= 0) return restingChassisLeft;
        if (pairedSideWidth >= 116)
            return Math.max(restingChassisLeft, pairedSideWidth + recorderPad);
        return Math.max(restingChassisLeft, Math.min(shadowOutputWidth - panelWidth - 8,
            preferredSidecarWidth + recorderPad));
    }
    readonly property int rightSidePanelWidth: pairedSideWidth >= 116 ? pairedSideWidth
        : Math.max(0, Math.min(preferredSidecarWidth, controlSection.width, recorderChassisLeft - recorderPad))
    readonly property bool rightSidePanelCanOpen: menuOpen && sideKeyOverhang > 0 && rightSidePanelWidth >= 116
    readonly property int receiverRightRoom: shadowOutputWidth > 0
        ? Math.max(0, shadowOutputWidth - chassisLeft - panelWidth) : 52
    readonly property int receiverSocketEdgeRoom: Math.min(10, receiverRightRoom)
    readonly property int receiverSendOverhang: receiverSurfaceReserved && receiverBayOpenHeight >= 32
        ? Math.min(52, receiverRightRoom) : 0
    readonly property int receiverSocketOverhang: receiverSurfaceReserved && receiverBayOpenHeight >= 32
        ? receiverSocketEdgeRoom : 0
    // A separate bay above the Receiver's patch mouths and the PX-6.
    property bool opticalOpen: false
    readonly property int opticalCableClearance: Math.ceil(47 * sharedJackScale) + 8
    readonly property int opticalCoreWidth: Math.min(sideMixerWidth,
        Math.max(0,receiverRightRoom - sideMixerGap - opticalCableClearance))
    readonly property real opticalUsbHeadWidth: Math.max(usbReceptacleWidth,33*baseJackScale)
    readonly property real opticalTrsHeadWidth: JackDimensions.barrelSpan*sharedJackScale
    readonly property int opticalWidth: OpticalPorts.responsiveWidth(opticalCoreWidth,
        Math.max(0,receiverRightRoom-OpticalPorts.dockGap-opticalCableClearance),
        opticalUsbHeadWidth,opticalTrsHeadWidth)
    // Register Optical to the display and cassette. When the folded Receiver
    // brings PX-6 up, move the same dock up before giving any height away.
    readonly property real opticalRestTop: deckFrame.y + deckSections.y + displaySection.y
        - Math.round(contentInset * JackDimensions.normalScale / Math.max(.4, baseJackScale))
    readonly property real opticalRestBottom: deckFrame.y + deckSections.y + cassetteSection.y
        + cassetteSection.height - contentInset
    readonly property real opticalBottom: Math.min(opticalRestBottom,
        sidecarRestTop - Math.ceil(47 * sharedJackScale) - 8)
    // Match the shared sidecar case without pushing its lower edge into
    // the PX-6 patch space. On short displays use only safe upper room,
    // keeping the protruding USB hardware inside the output.
    readonly property real opticalLegacyTop: opticalRestTop - Math.min(
        Math.max(0, opticalRestTop - Math.max(5,usbReceptacleHeight*1.20) - 1),
        Math.max(0, sidecarChassisHeight - (opticalBottom - opticalRestTop)))
    // Keep the existing working device usable when an output cannot carry
    // the expanded dock. Media never participates in the layout decision.
    readonly property var opticalPortCandidate: OpticalPorts.fit(opticalWidth,opticalBottom,
        opticalLegacyTop,Math.max(usbReceptacleHeight+1,OpticalPorts.hdmiOverhead-dragScreenTop),
        receiverRightRoom,opticalCableClearance,opticalOpenerHeight,opticalCoreWidth)
    // Null is tucked/unselected; false locks the small-output face until
    // tucked. If expanded clearance is lost, retract on the last pose
    // rather than moving live connectors to another wall mid-gesture.
    property var opticalPortPose: null
    readonly property var opticalPortPlan: opticalPortPose === false ? null
        : opticalPortPose ?? opticalPortCandidate
    readonly property bool opticalFixedPorts: opticalPortPlan !== null
    onOpticalPortCandidateChanged: {
        if (!opticalOpen || !opticalPortPose) return;
        if (opticalPortCandidate) opticalPortPose = opticalPortCandidate;
        else opticalOpen = false;
    }
    readonly property int opticalDockGap: opticalFixedPorts ? OpticalPorts.dockGap : sideMixerGap
    readonly property real opticalTop: opticalPortPlan?.top ?? opticalLegacyTop
    readonly property int opticalHeight: opticalPortPlan?.height
        ?? Math.max(0,Math.floor(Math.min(sidecarChassisHeight,opticalBottom-opticalTop)))
    readonly property var opticalPortCoordinates: OpticalPorts.coordinates(
        opticalWidth,opticalHeight,opticalOpenerHeight,opticalUsbC.width,opticalFixedPorts)
    readonly property var opticalFlatBottom: OpticalPorts.flatBottom(opticalWidth,opticalUsbHeadWidth,opticalTrsHeadWidth)
    readonly property real opticalMouthWidthLimit: opticalFlatBottom.openingWidth
    readonly property real opticalDockOpenerCenterY: opticalTop + opticalHeight / 2
    readonly property bool opticalCanOpen: menuOpen && mixerKeyOverhang >= 5
        && opticalWidth >= 148 && opticalHeight >= 144
    // The physical disc keeps this ruler through PX-7, hand-off and Optical.
    // Only a chassis that can actually open can constrain its fitted size.
    readonly property real physicalDiscFullDiameter: opticalWidth >= 148 && opticalHeight >= 144
        ? opticalSpindle.fullDiameter : opticalSpindle.referenceFullDiameter
    readonly property int opticalTuckedEdge: mixerTuckedEdge
    readonly property int opticalRevealGap: Math.round(opticalDockGap * opticalMotion.progress)
    readonly property int opticalRevealCableRoom: Math.round(opticalCableClearance * opticalMotion.progress)
    readonly property int opticalSurfaceRoom: !opticalCanOpen ? 0 : opticalOpen || opticalMotion.progress > 0
        ? opticalDockGap + opticalWidth + opticalCableClearance : opticalTuckedEdge + mixerKeyOverhang
    onOpticalCanOpenChanged: if (!opticalCanOpen && !opticalDetached) opticalOpen = false
    function toggleOpticalBay() {
        if (opticalDetached) return closeDetachedModule("optical");
        if (!opticalCanOpen) return false;
        opticalOpen = !opticalOpen;
        return true;
    }
    MediaDeckPhysicalSlide {
        id: opticalMotion
        open: deck.opticalOpen
        animate: deck.opticalCanOpen
        onProgressChanged: if (progress === 0 && !deck.opticalOpen) deck.opticalPortPose = null
    }
    readonly property int surfaceRight: Math.max(opticalSurfaceRoom, castRight, mixerKeyOverhang, receiverSocketOverhang, receiverSendOverhang, sideMixerCanOpen
        ? (mixerSurfaceReserved ? sideMixerWidth + sidecarPad : mixerTuckedEdge + sideMixerShadowLeft)
            + mixerTabOverhang : 0)
    onRightSidePanelCanOpenChanged: if (!rightSidePanelCanOpen && !px7Detached) rightSidePanelOpen = false
    onRightSidePanelOpenChanged: if (!rightSidePanelOpen) {
        if (pendingNativeDockMap === "px7") pendingNativeDockMap = "";
        px7Detached = false;
        recorderLiveMode = false;
        recorderTakeBrowserOpen = false;
        recorderInputPickerOpen = false;
        recorderOutputPickerOpen = false;
    }
    function toggleRightSidePanel() {
        if (px7Detached) return closeDetachedModule("px7");
        if (!rightSidePanelCanOpen) return false;
        rightSidePanelOpen = !rightSidePanelOpen;
        return true;
    }
    // The context tray is Optical's left-hand counterpart. Reserve this
    // transparent room without changing the absolute Hi-Fi chassis origin.
    readonly property int contextTrayGlassSideMargin: 8
    readonly property int contextTrayMargin: 4
    // Use the same measured chassis format for every deck size. PX-7's
    // width is decided from resting geometry, unlike PX-6's right room
    // which itself can depend on how far an opening tray pushes the deck.
    // A very small output gets just enough width for the control pad and
    // SIZE rail, rather than growing to the full width of the main screen.
    readonly property int contextTrayMinimumWidth: 191
    readonly property int contextTrayNominalWidth: Math.max(contextTrayMinimumWidth,
        rightSidePanelWidth > 0 ? rightSidePanelWidth : preferredSidecarWidth)
    // Existing matched format remains the default. A local explicit override
    // belongs only to the tray; it does not change Hi-Fi's saved size format.
    property var contextTraySessionSize: null
    readonly property int contextTraySizeTick: contextTraySessionSize?.tick ?? 50
    readonly property int contextTrayAccessoryReach: Math.max(sideKeyOverhang, contextTrayAntennaWidth)
        + contextTrayMargin + sideMixerGap
    readonly property int contextTrayMaximumOuterWidth: shadowOutputWidth > 0
        ? Math.max(contextTrayMinimumWidth, shadowOutputWidth - panelWidth
            - contextTrayRequiredRight - contextTrayAccessoryReach) : 4096
    readonly property int contextTrayPreferredWidth: contextTraySessionSize
        ? Math.max(contextTrayMinimumWidth, Math.min(contextTraySessionSize.width, contextTrayMaximumOuterWidth))
        : contextTrayNominalWidth
    readonly property real contextTrayPreferredHeight: contextTraySessionSize?.height ?? sidecarChassisHeight
    readonly property real contextTrayHardwareClearance: sidecarRestTop - Math.ceil(47 * sharedJackScale) - 8
    readonly property real contextTrayOuterTop: Math.max(castTop,
        Math.min(opticalTop, contextTrayHardwareClearance - contextTrayPreferredHeight))
    readonly property real contextTrayOuterHeight: Math.max(0,
        Math.min(contextTrayPreferredHeight, contextTrayHardwareClearance - contextTrayOuterTop))
    readonly property bool contextTrayOwnSizeAvailable: layoutReady && !layoutDimensionLocked
        && !layoutPositionLocked && !pendingNativeDockMap && contextTrayMotion.ready && contextTrayOutside
        && contextTrayHardwareClearance - castTop >= 330 && contextTrayMaximumOuterWidth > contextTrayMinimumWidth
    function requestContextTraySize(tick) {
        if (!contextTrayOwnSizeAvailable || !validSizeTick(tick) || tick === contextTraySizeTick) return false;
        // Midpoint restores the hardware-matched chassis. Request geometry
        // is bounded before committing so the tray cannot force in-deck fallback.
        if (tick === 50) {
            contextTraySessionSize = null;
            return true;
        }
        const factor = .825 + .0035 * tick;
        const originWidth = contextTraySessionSize?.originWidth ?? contextTrayNominalWidth;
        const originHeight = contextTraySessionSize?.originHeight ?? sidecarChassisHeight;
        const requestedWidth = Math.round(originWidth * factor);
        const requestedHeight = Math.round(originHeight * factor);
        const width = Math.max(contextTrayMinimumWidth, Math.min(requestedWidth, contextTrayMaximumOuterWidth));
        const height = Math.max(330, Math.min(requestedHeight, contextTrayHardwareClearance - castTop));
        if (width === contextTrayWidth && height === contextTrayOuterHeight) return false;
        layoutRecoveryArmed = false;
        contextTraySessionSize = Object.freeze({tick,width,height,originWidth,originHeight});
        return true;
    }
    readonly property int contextTrayAntennaWidth: 88
    readonly property int contextTrayAntennaHeight: 141
    readonly property int contextTrayReservation: contextTrayPreferredWidth + contextTrayAccessoryReach
    readonly property int contextTrayRequiredRight: Math.round(Math.max(0,
        baseChassisHeight - managedHeaderHeight - 2 * contentInset - 2 * sectionSpacing - extraScreenGap)
        * (1 - displayHeightShare - cassetteHeightShare) * 420 / 605) + sidecarPad
        + Math.max(17, Math.ceil(47 * JackDimensions.normalScale) + 8)
    readonly property int contextTrayTargetLeft: Math.max(restingChassisLeft, contextTrayReservation)
    readonly property bool contextTrayOutside: shadowOutputWidth <= 0
        || contextTrayTargetLeft + panelWidth + contextTrayRequiredRight <= shadowOutputWidth
    readonly property bool contextTraySurfaceReserved: contextTrayOutside
        && (contextTrayMenuOpen || contextTrayMotion.progress > 0)
    readonly property int contextTrayLeftEnvelope: contextTrayOutside
        ? contextTraySurfaceReserved && !rightSidePanelCanOpen
            ? contextTrayReservation : Math.min(restingChassisLeft, contextTrayReservation)
        : 0
    readonly property real contextTrayWidth: contextTrayOutside ? contextTrayPreferredWidth
        : Math.max(0, Math.min(contextTrayPreferredWidth, panelWidth - 2 * contentInset))
    // Like the other modules, a little of the actual molded case stays
    // exposed at rest. Its full-size interior is never scaled by the reveal.
    readonly property int contextTrayTuckedEdge: Math.min(mixerTuckedEdge,
        Math.max(0, restingChassisLeft - sideKeyOverhang))
    readonly property real contextTraySwitchEdge: contextTrayOutside
        ? contextTray.x : deckFrame.x - contextTrayTuckedEdge
    readonly property int contextTrayGuideGap: contextTrayOutside ? Math.round(sideMixerGap * contextTrayMotion.progress) : 0
    property bool contextTrayManualOpen: false
    property bool contextTrayCompassOpen: false
    readonly property var contextTrayCompassTools: ["source","tesseract","prism","soul"]
    property int contextTrayCompassIndex: -1
    function toggleContextTrayCompass() {
        if (!menuOpen || !contextTrayMotion.ready) return;
        if (!contextTrayCompassOpen) contextTrayCompassIndex = -1;
        contextTrayCompassOpen = !contextTrayCompassOpen;
    }
    function contextTrayCompassMove(horizontal,vertical) {
        if (!contextTrayCompassOpen || (!horizontal && !vertical)) return;
        contextTrayCompassIndex = Math.abs(horizontal) > Math.abs(vertical)
            ? (horizontal < 0 ? 1 : 3) : (vertical < 0 ? 0 : 2);
    }
    function contextTrayCompassConfirm() {
        if (!contextTrayCompassOpen || contextTrayCompassIndex < 0) return;
        chooseContextTrayRoot(contextTrayCompassTools[contextTrayCompassIndex]);
    }
    function chooseContextTrayRoot(tool) {
        if (!menuOpen || !contextTrayMotion.ready) return;
        contextTrayCompassOpen = false;
        if (tool === "source") cycleContextTraySource();
        else {
            const next = contextTraySources.indexOf(tool.toUpperCase());
            if (next >= 3) setContextTraySource(next);
        }
    }
    readonly property var contextTraySources: ["HI-FI", "HDMI", "USB-C", "SOUL", "TESSERACT", "PRISM", "OPTICAL", "VISUALIZER"]
    readonly property bool contextTrayVisualizer: contextTraySource === "VISUALIZER"
    readonly property var contextTrayWavSelection: {
        const port = rightSidePanel.item?.transport;
        // No latest-take fallback or eject, playback, overlay or recording side effect.
        const ref = port?.browserSelection || port?.selectedTake || "";
        const identity = sideRecorderCapture.savedTakeIdentities?.[ref] || "";
        if (!ref || !identity || String(port.take) !== ref || port.recording || port.captureBusy
                || port.trashBusy || port.playing || port.replayPaused || port.scrubbing
                || port.pendingPlayTake || !port.savedTakes.includes(ref)) return null;
        return Object.freeze({ref,identity,caption:port.takeCaption(ref)});
    }
    MediaDeckTrayTakeVisualizer {
        id: trayVisualizer
        presented: (deck.menuOpen || deck.contextTrayDetached) && contextTrayMotion.ready && deck.contextTrayVisualizer
            && !deck.contextTrayCompassOpen
        takeFolder: sideRecorderCapture.takesDirectory
        selectedTake: deck.contextTrayWavSelection
    }
    readonly property bool contextTrayOpticalOnly: contextTraySource === "OPTICAL"
    property vector3d contextTraySoloGrade: Qt.vector3d(0,0,0)
    property vector3d contextTrayLinkedGrade: Qt.vector3d(0,0,0)
    property int contextTrayDisplayPosition: 0 // 0: Linked, 1: Solo. Detent 2 is physically present, inactive.
    readonly property bool contextTrayHasPictureInput: contextTraySource === "HI-FI"
        || contextTrayOpticalOnly || contextTrayHdmiLinked
    readonly property string contextTrayDisplayRelationship: contextTrayDisplayPosition === 1 ? "SOLO" : "LINKED"
    readonly property bool contextTrayDisplaySolo: contextTrayHasPictureInput && contextTrayDisplayPosition === 1
    property bool contextTrayGradeBypass: false
    readonly property vector3d contextTrayActiveGrade: contextTrayGradeBypass ? Qt.vector3d(0,0,0)
        : contextTrayHasPictureInput ? (contextTrayDisplaySolo ? contextTraySoloGrade : contextTrayLinkedGrade)
        : Qt.vector3d(0,0,0)
    function setTrayPictureGrade(channel,value) {
        if (!trayPictureFaders.canAdjust
                || channel<0 || channel>2 || !Number.isFinite(value)) return;
        const old = contextTrayActiveGrade;
        const level = Math.max(-100,Math.min(100,value));
        const next = Qt.vector3d(channel===0 ? level : old.x,channel===1 ? level : old.y,channel===2 ? level : old.z);
        if (contextTrayDisplaySolo) contextTraySoloGrade = next;
        else if (contextTrayHasPictureInput) contextTrayLinkedGrade = next;
    }
    readonly property bool contextTrayCanPresentVideo: contextTrayOutside && contextTrayMotion.ready
        && !contextTrayDetached && !contextTrayDetachQueued && !contextTrayCompassOpen
        && !(deckFrame.managedChrome.item?.contextualMenuOpen ?? false)
    property int contextTraySourceIndex: 0
    property int contextTrayLastSignalIndex: 0
    readonly property string contextTraySource: contextTraySources[contextTraySourceIndex]
    readonly property bool contextTrayUsbStatusReady: contextTraySource === "USB-C"
        && !!trayOpticalUsbLink && opticalUsbExposed && (trayUsbExposed || trayUsbBottomExposed)
    readonly property string contextTrayUsbStatus: contextTrayUsbStatusReady ? opticalUsbTransportStatus() : ""
    function opticalUsbTransportStatus() {
        if (opticalEjectStage || opticalTransport.ejecting) return "EJECTING";
        if (opticalBlankDisc) return "BLANK DISC";
        if (tinyVideo.selected) {
            const status = tinyVideo.playing ? "PLAYING" : tinyVideo.paused ? "PAUSED" : "SEATED";
            const duration = tinyVideo.scrubDuration;
            const position = tinyVideo.scrubPosition;
            const clock = tinyVideo.scrubTicket && Number.isFinite(duration) && duration > 0
                && Number.isFinite(position)
                ? "\n" + opticalUsbTime(Math.max(0,Math.min(position,duration))) + " / " + opticalUsbTime(duration) : "";
            return "DVD / " + status + clock;
        }
        const media = opticalTakePort.media;
        const ticket = opticalTakePort.ticket;
        if (media && ticket?.[1] === (media.shelfSource?.uri ?? media.ref) && ticket?.[2] === media.identity)
            return (media.shelfSource ? "CD" : "MINI CD") + " / " + opticalUsbState(opticalTakePort.state);
        const seat = opticalTransport.seat;
        if (seat && opticalMpd.opticalLoadedMatches(seat))
            return "LIBRARY DISC / " + opticalUsbState(opticalTransport.activeSeat ? opticalMpd.playbackState : "stop");
        if (seat) return "DISC / NOT AVAILABLE";
        if (opticalTransport.pending || opticalTakePort.busy || opticalAudioIntent) return "CHECKING DISC";
        if (opticalCartridgePacket) return opticalCartridgePacket.blank ? "BLANK SOURCE" : "CARTRIDGE SOURCE";
        return "NO DISC";
    }
    function opticalUsbState(state) {
        return state === "play" ? "PLAYING" : state === "pause" ? "PAUSED" : "SEATED";
    }
    function opticalUsbTime(milliseconds) {
        const seconds = Math.floor(milliseconds / 1000);
        return Math.floor(seconds / 60) + ":" + String(seconds % 60).padStart(2,"0");
    }
    readonly property bool contextTrayHdmiSelected: contextTraySource === "HDMI"
    onContextTrayHdmiSelectedChanged: if (contextTrayHdmiSelected) trayAudio.choosing = false
    readonly property bool contextTrayHdmiLinked: contextTrayHdmiSelected && digitalCordBank.opticalHdmiLinked
    readonly property bool contextTrayNoSignal: (contextTraySource === "USB-C" && !contextTrayUsbStatusReady)
        || (contextTrayHdmiSelected && !contextTrayHdmiLinked)
    // Report the selected physical detent even when the source does not
    // support a picture grade, or the selected cable has no signal yet.
    function contextTraySignalReadout() {
        let status="";
        if (contextTrayOpticalOnly) {
            status=contextTrayDetached ? "DOCK TRAY" : tinyVideo.feedback
                || (tinyVideo.selected ? (tinyVideo.playing ? "PLAYING" : tinyVideo.paused ? "PAUSED" : "PRESS PLAY")
                    : opticalUsbTransportStatus());
        } else if (contextTrayUsbStatusReady) {
            status="PX//9 / "+contextTrayUsbStatus;
        } else if (contextTrayNoSignal) {
            status="NO SIGNAL";
        } else if (contextTrayHdmiLinked) {
            status=tinyVideo.feedback || (tinyVideo.selected
                ? (tinyVideo.playing ? "PX-9 PLAYING" : tinyVideo.paused ? "PX-9 PAUSED" : "PX-9 READY")
                : "PX-9 HAS NO VIDEO");
        } else if (contextTraySource==="HI-FI") {
            status=contextTrayDetached ? "DOCK TRAY" : "DISPLAY READY";
        } else return "";
        const lines=status.split("\n");
        return contextTraySource+" / "+lines[0]+" // "+contextTrayDisplayRelationship
            +(lines.length>1 ? "\n"+lines.slice(1).join("\n") : "");
    }
    function setContextTraySource(index) {
        const chrome = deckFrame.managedChrome.item;
        if (!menuOpen || !contextTrayMotion.ready || !chrome || index < 0 || index >= contextTraySources.length)
            return;
        contextTrayManualOpen = true;
        chrome.closeContextMenus();
        contextTraySourceIndex = index;
        if (index < 3 || contextTrayOpticalOnly || contextTrayVisualizer) contextTrayLastSignalIndex = index;
        else chrome.openTrayTool(contextTraySource.toLowerCase());
    }
    function cycleContextTraySource() {
        setContextTraySource((contextTraySourceIndex + 1) % contextTraySources.length);
    }
    property bool contextTrayDetached: false
    property bool contextTrayNativeRequested: false
    property bool contextTrayDetachQueued: false
    property bool contextSoulShortcutQueued: false
    property int contextDetachedWidth: 0
    property int contextDetachedHeight: 0
    readonly property var contextNativeOwner: contextTrayDetached ? contextNativeHost.item : null
    readonly property real contextTrayShellWidth: contextTrayDetached ? contextDetachedWidth : contextTrayWidth
    readonly property real contextTrayShellHeight: contextTrayDetached ? contextDetachedHeight : contextTray.height
    readonly property bool contextTrayMenuOpen: contextTrayDetached || (menuOpen
        && (contextTrayManualOpen || (deckFrame.managedChrome.item?.contextualMenuOpen ?? false)))
    readonly property bool contextTrayDetachAvailable: menuOpen && pxNativeDetachAvailable
        && contextTrayOutside && !!nativeDockGuideFit(sideMixerGap,contextTray.height)
    // One left-edge lane: tray opener, mast, three sidecar openers, picture bypass.
    readonly property int contextTrayCornerCut: 9
    readonly property int contextSwitchInset: contextTrayCornerCut + 4
    readonly property int contextSwitchGap: 5
    readonly property int contextSwitchBypassHeight: sideRockerHeight
    readonly property real contextSwitchBypassWall: contextNativeOwner ? contextNativeOwner.leftBand : contextTraySwitchEdge
    readonly property int contextSwitchBypassOutset: Math.max(0,Math.floor(
        Math.min(sideRockerMaxOutset,contextSwitchBypassWall)))
    // Prefer more mast travel at compact sizes without dropping the
    // four physical caps below their original 22 px interaction floor.
    readonly property int contextSwitchAntennaMinimum: Math.max(38,
        Math.min(76, Math.floor(contextTrayShellHeight) - 2 * contextSwitchInset
            - 5 * contextSwitchGap - contextSwitchBypassHeight - 4 * 22))
    readonly property int moduleOpenerHeight: 42
    readonly property real contextSwitchScale: Math.max(0, Math.min(1,
        (contextTrayShellHeight - 2 * contextSwitchInset - 5 * contextSwitchGap
          - contextSwitchBypassHeight - contextSwitchAntennaMinimum) / (moduleOpenerHeight + 3 * 42)))
    readonly property int contextSwitchCtlHeight: Math.floor(moduleOpenerHeight * contextSwitchScale)
    readonly property int contextSwitchCapHeight: Math.floor(42 * contextSwitchScale)
    readonly property bool contextSwitchRailFits: contextSwitchCtlHeight >= 16 && contextSwitchCapHeight >= 22
    readonly property real contextSwitchHostTop: contextNativeOwner ? contextNativeOwner.faceTop : contextTray.y
    readonly property int contextSwitchBayBottom: Math.floor(contextTrayShellHeight - contextSwitchInset)
    readonly property int contextSwitchBypassTop: contextSwitchBayBottom - contextSwitchBypassHeight
    readonly property int contextSwitchModulesHeight: 3 * contextSwitchCapHeight + 2 * contextSwitchGap
    readonly property int contextSwitchModulesTop: contextSwitchBypassTop - contextSwitchGap - contextSwitchModulesHeight
    readonly property int contextSwitchAntennaTop: contextSwitchInset + contextSwitchCtlHeight + contextSwitchGap
    readonly property int contextSwitchAntennaRoom: Math.max(0, contextSwitchModulesTop - contextSwitchGap - contextSwitchAntennaTop)
    function contextSwitchY(index) {
        return contextSwitchHostTop + contextSwitchModulesTop
            + index * (contextSwitchCapHeight + contextSwitchGap);
    }
    readonly property bool pairDockedModuleOpeners: !contextTrayDetached && !opticalDetached
        && opticalCanOpen && contextSwitchRailFits && sideKeyOverhang >= 5
    readonly property int pairedModuleOpenerOutset: Math.min(sideKeyOverhang,mixerKeyOverhang)
    readonly property int contextTrayOpenerOutset: pairDockedModuleOpeners
        ? pairedModuleOpenerOutset : sideKeyOverhang
    readonly property int opticalOpenerOutset: pairDockedModuleOpeners
        ? pairedModuleOpenerOutset : mixerKeyOverhang
    readonly property int opticalOpenerHeight: pairDockedModuleOpeners ? contextSwitchCtlHeight : moduleOpenerHeight
    readonly property int contextTrayOpenerY: Math.max(contextSwitchHostTop + contextSwitchInset,
        Math.min(contextSwitchHostTop + contextSwitchModulesTop - contextSwitchCtlHeight - contextSwitchGap,
            Math.floor(contextWifiAntenna.y + contextWifiAntenna.referenceGripTop.y - contextSwitchCtlHeight - 3)))
    // Mount directly against the case, not against the antenna grip.
    // The same four-pixel underlap as the other side keys is hidden by the face.
    readonly property real contextTrayOpenerWall: contextNativeOwner
        ? contextNativeOwner.leftBand : contextTray.width > 0 ? contextTray.x : deckFrame.x
    readonly property int contextTrayOpenerExposed: Math.max(0,Math.min(
        Math.max(7,contextTrayOpenerOutset),Math.floor(contextTrayOpenerWall)))
    readonly property real contextTrayOpenerAlignedX: contextTrayOpenerWall - contextTrayOpenerExposed
    readonly property bool contextTrayAudioPickerOpen: trayAudio.choosing || tinyVideo.hdmiMonitorChoosing
    readonly property bool contextTrayCanBack: contextTrayAudioPickerOpen || !!deckFrame.managedChrome.item?.contextualMenuOpen
    function contextTrayBack() {
        if (!menuOpen || !contextTrayMotion.ready) return;
        if (tinyVideo.hdmiMonitorChoosing) { tinyVideo.hdmiMonitorChoosing = false; return; }
        if (trayAudio.choosing) { trayAudio.choosing = false; return; }
        if (contextTrayCompassOpen) { contextTrayCompassOpen = false; return; }
        if (!contextTrayCanBack) return;
        const chrome = deckFrame.managedChrome.item;
        deckFrame.dismissMenus();
        if (!chrome?.contextualMenuOpen && contextTraySourceIndex >= 3)
            setContextTraySource(contextTrayLastSignalIndex);
    }
    function toggleContextSoulShortcut() {
        if (!menuOpen) return;
        if (contextTrayMotion.ready) {
            setContextTraySource(contextTraySource === "SOUL" ? contextTrayLastSignalIndex : 3);
            return;
        }
        contextTrayManualOpen = true;
        contextSoulShortcutQueued = true;
    }
    function toggleContextTray() {
        if (contextTrayDetached) return closeDetachedModule("tray");
        if (!menuOpen) return;
        if (contextTrayManualOpen || deckFrame.managedChrome.item?.contextualMenuOpen) {
            deckFrame.managedChrome.item?.closeContextMenus();
            contextTrayManualOpen = false;
        }
        else contextTrayManualOpen = true;
    }
    function toggleNativeContextTray() {
        if (contextTrayDetached) {
            if (menuOpen) contextTrayDetached = false;
            return;
        }
        if (!contextTrayDetachAvailable || plugDragLayer.owner) return;
        contextTrayManualOpen = true;
        if (!contextTrayMotion.ready) { contextTrayDetachQueued = true; return; }
        contextDetachedWidth = Math.round(contextTray.width);
        contextDetachedHeight = Math.round(contextTray.height);
        contextTrayNativeRequested = true;
        if (contextNativeHost.status !== Loader.Error) beginNativeDetach("tray");
    }
    onContextTrayDetachAvailableChanged: if (!contextTrayDetachAvailable) {
        contextTrayDetachQueued = false;
        if (pendingNativeDockMap === "tray") pendingNativeDockMap = "";
    }
    onContextTrayMenuOpenChanged: {
        if (contextTrayMenuOpen) return;
        contextTrayCompassOpen = false;
        if (pendingNativeDockMap === "tray") pendingNativeDockMap = "";
    }
    Connections {
        target: deck
        function onMenuOpenChanged() {
            if (deck.menuOpen) return;
            if (!deck.contextTrayDetached) deck.contextTrayManualOpen = false;
            deck.contextTrayDetachQueued = false;
            deck.contextSoulShortcutQueued = false;
        }
    }
    MediaDeckPhysicalSlide {
        id: contextTrayMotion
        open: deck.contextTrayMenuOpen
        animate: deck.menuOpen && deck.contextTrayWidth > 0
        onReadyChanged: if (ready) {
            if (deck.contextSoulShortcutQueued) {
                deck.contextSoulShortcutQueued = false;
                Qt.callLater(() => deck.setContextTraySource(3));
            } else if (deck.contextTraySourceIndex >= 3 && !deck.contextTrayVisualizer) {
                Qt.callLater(() => deck.setContextTraySource(deck.contextTraySourceIndex));
            }
            if (deck.contextTrayDetachQueued) {
                deck.contextTrayDetachQueued = false;
                deck.toggleNativeContextTray();
            }
        }
    }
    readonly property int surfaceLeft: Math.max(castLeft, sideKeyOverhang, contextTrayLeftEnvelope,
        Math.min(chassisLeft, receiverSocketOverhang),
        rightSidePanelCanOpen ? Math.min(chassisLeft,
            recorderSurfaceReserved ? rightSidePanelWidth + recorderPad
                : recorderTuckedEdge + recorderRockerOverhang + sideMixerShadowLeft) : 0)

    onSideMixerCanOpenChanged: if (!sideMixerCanOpen && !px6Detached) sideMixerOpen = false

    function toggleSideMixer() {
        if (px6Detached) return closeDetachedModule("px6");
        if (!sideMixerCanOpen) return false;
        sideMixerOpen = !sideMixerOpen;
        return true;
    }

    visible: menuOpen
    // Keep the compositor anchor in place while PX-7 pushes the deck.
    // Only the scene moves; the left gutter remains click-through.
    readonly property int normalDeckSurfaceOrigin: rightSidePanelCanOpen
        ? Math.max(0, restingChassisLeft - Math.max(castLeft, sideKeyOverhang,
            receiverSocketOverhang, rightSidePanelWidth + recorderPad, contextTrayLeftEnvelope))
        : chassisLeft - surfaceLeft
    readonly property int deckSurfaceOrigin: Math.min(Math.max(0, normalDeckSurfaceOrigin - recorderConnectedRail.extraRoom),
        keyboardShowing && !px1Detached ? Math.floor(keyboardLeftOnOutput - px1OutwardPaintRoom) : normalDeckSurfaceOrigin,
        px2Showing && !px2Detached ? Math.floor(px2LeftOnOutput) : normalDeckSurfaceOrigin)
    // Do not treat the transparent, preallocated pixels as hardware room.
    readonly property int hardwarePaintRight: panelWidth + chassisLeft - deckSurfaceOrigin + surfaceRight
    readonly property real normalSurfaceWidth: hardwarePaintRight + mixerConnectedRail.extraRoom + Math.max(0,
        rightSidePanelCanOpen ? recorderChassisLeft - chassisLeft : 0,
        contextTrayOutside ? contextTrayTargetLeft - chassisLeft : 0)
    // Sample the default full-open dock geometry, rather than growing the
    // keys with the visible crops of the two sliding chassis.
    property bool keyboardPreviewOpen: false
    readonly property real keyboardDeckSeat: rightSidePanelCanOpen ? recorderChassisLeft : restingChassisLeft
    readonly property int keyboardRightRoom: Math.max(0, shadowOutputWidth - keyboardDeckSeat - panelWidth - sidecarPad)
    readonly property int keyboardMixerWidth: Math.min(
        pairedSideWidth >= 116 ? pairedSideWidth : Math.min(preferredSidecarWidth, controlSection.width),
        keyboardRightRoom - Math.min(17, Math.max(0, keyboardRightRoom - 116)))
    readonly property real keyboardPlanLeft: Math.max(0, keyboardDeckSeat
        - (rightSidePanelCanOpen ? rightSidePanelWidth + sideMixerGap : 0))
    readonly property real keyboardPlanRight: keyboardDeckSeat + panelWidth
        + (keyboardMixerWidth >= 116 ? keyboardMixerWidth + sideMixerGap : 0)
    readonly property real baselineSurfaceHeight: reservedReceiverChassisHeight + castTop
        + receiverSurfaceBottomFor(reservedReceiverChassisHeight)
    // Keep main's real loose tape reservation, even when KEYS is tucked.
    readonly property real normalSurfaceHeight: Math.max(baselineSurfaceHeight,
        opticalSignalMount.visible && !opticalDetached
            ? Math.ceil(opticalSignalMount.y+opticalSignalMount.height
                + Math.max(opticalLineOut.height,opticalUsbC.height)+1) : 0,
        recorderFullTapeRoom ? Math.ceil(px7Cassette.y + px7Cassette.height) : 0,
        px7MiniDisc.ready ? Math.ceil(px7MiniDisc.y+px7MiniDisc.height+1) : 0)
    // Hold the historic closed-Receiver instrument scale through the slide.
    // Only its physical seam, not its reserved animation surface, moves the seat.
    readonly property real keyboardAspect: InstrumentShape.deckWidth / InstrumentShape.caseDepth
    readonly property real keyboardSpan: keyboardPlanRight - keyboardPlanLeft
    readonly property real keyboardNormalTop: chassisHeight + castTop + 1
    readonly property real keyboardClosedTop: baseChassisHeight + castTop + 1
    readonly property real keyboardFullyOpenTop: fullyOpenReceiverChassisHeight + castTop + 1
    readonly property real keyboardUsableBottom: shadowOutputHeight - dragScreenTop - 4
    // Keep the lower instrument dock fixed while a cartridge is prepared,
    // seated, moved into the magazine, or ejected. The legal exit envelope
    // belongs to the bay, not to the current cartridge receipt.
    readonly property real keyboardEjectClearTop: rightSidePanelCanOpen ? Math.max(
        keyboardNormalTop + Math.ceil(speakerModuleHeight) + 12,
        recorderCassetteExitBottom > 0 ? Math.ceil(recorderCassetteExitBottom) + 8 : 0,
        px7MiniDisc.ready ? Math.ceil(px7MiniDisc.y + px7MiniDisc.height) + 8 : 0)
        : keyboardNormalTop
    // Same future mount, whether the upper sidecars happen to be open today.
    // PX-1 begins under PX-7 and may extend inward. Its lever clearance is
    // reserved separately from the PX-2 body under the mixer.
    property bool px1Detached: false
    property bool px2Detached: false
    property bool px1NativeRequested: false
    property real px1NativeWidth: 0
    property real px1NativeHeight: 0
    property real px2NativeWidth: 0
    property real px2NativeHeight: 0
    property bool px2NativeRequested: false
    readonly property var px1NativeOwner: px1Detached ? px1NativeHost.item : null
    readonly property var px2NativeOwner: px2Detached ? px2NativeHost.item : null
    function toggleLowerNativeDetach(which) {
        if (!pxNativeDetachAvailable || !menuOpen || plugDragLayer.owner || pendingNativeDockMap) return;
        if (which === "px1") {
            if (px1Detached) { px1Detached = false; return; }
            if (!keyboardShowing || !keyboardPreview.item || keyboardPreview.item.heldNote) return;
            px1NativeWidth = keyboardInstrumentWidth;
            px1NativeHeight = keyboardInstrumentHeight;
            px1NativeRequested = true;
            if (px1NativeHost.status !== Loader.Error) beginNativeDetach(which);
        } else if (which === "px2") {
            if (px2Detached) { px2Detached = false; return; }
            if (!px2Showing) return;
            px2NativeWidth = px2PanelWidth;
            px2NativeHeight = px2PanelHeight;
            px2NativeRequested = true;
            if (px2NativeHost.status !== Loader.Error) beginNativeDetach(which);
        }
    }
    property bool px2Open: false
    // Keep PX-1's usable scale. PX-2 gets the same case, not its own tiny preset.
    readonly property real keyboardLegacyLane: Math.max(0, keyboardDeckSeat + panelWidth - 30
        - keyboardPlanLeft - 13) * InstrumentShape.deckWidth / (InstrumentShape.caseWidth + 8)
    readonly property real keyboardFitSpan: keyboardLegacyLane >= 400 ? keyboardLegacyLane : keyboardSpan
    readonly property real keyboardClosedEjectTop: rightSidePanelCanOpen ? Math.max(
        keyboardClosedTop + Math.ceil(speakerModuleHeight) + 12,
        recorderCassetteExitWidth > 0 ? Math.ceil(px7Cassette.y - receiverOuterGrowth + 20
            + recorderCassetteExitWidth * px7Cassette.sourceBounds.height
                / Math.max(1, px7Cassette.sourceBounds.width)) + 8 : 0)
        : keyboardClosedTop
    readonly property real keyboardSeatWidth: Math.min(keyboardFitSpan,
        Math.max(0, (keyboardUsableBottom - keyboardClosedEjectTop - keyboardTab.height) * keyboardAspect))
    // 400 px is the original direct-seat threshold. Smaller closed layouts
    // historically fit alongside the cartridge lane, not below it.
    readonly property bool keyboardDirectSeat: keyboardSeatWidth >= 400
    readonly property real keyboardReservedExitWidth: rightSidePanelCanOpen
        ? Math.ceil(Math.max(rightSidePanelWidth * .9, recorderCassetteExitRight)) + 6 : 0
    readonly property real keyboardPreferredBedWidth: keyboardDirectSeat ? keyboardSeatWidth : Math.min(
        Math.max(0, keyboardFitSpan - keyboardReservedExitWidth),
        Math.max(0, (keyboardUsableBottom - keyboardClosedTop - keyboardTab.height) * keyboardAspect))
    // Apply the unavoidable screen/chassis limit once. Do not charge the
    // full disc-eject envelope a second time just because Receiver opens.
    readonly property real keyboardInstrumentWidth: ConnectedRail.pairBedWidth(
        Math.max(1, Math.min(keyboardPreferredBedWidth,
            Math.max(1, (keyboardUsableBottom - keyboardFullyOpenTop - keyboardTab.height) * keyboardAspect))),
        400,preferredInstrumentCenter,shadowOutputWidth,
        instrumentGap,instrumentOutputPadding,InstrumentShape.leverWidth/InstrumentShape.deckWidth,keyboardDirectSeat)
    readonly property real keyboardLastSeatTop: keyboardUsableBottom - keyboardTab.height - keyboardInstrumentHeight
    readonly property real keyboardTop: Math.max(keyboardNormalTop, Math.min(
        keyboardDirectSeat ? keyboardEjectClearTop : keyboardNormalTop, keyboardLastSeatTop))
    readonly property real keyboardInstrumentHeight: keyboardInstrumentWidth / keyboardAspect
    readonly property real keyboardPaintedCaseWidth: keyboardInstrumentWidth * InstrumentShape.caseWidth / InstrumentShape.deckWidth
    readonly property real keyboardPaintedWithLever: keyboardInstrumentWidth * InstrumentShape.leverWidth / InstrumentShape.deckWidth
    readonly property real px2PanelWidth: keyboardPaintedCaseWidth
    readonly property real px2PanelHeight: keyboardInstrumentHeight
    readonly property real px2PaintedWithLever: keyboardPaintedWithLever
    readonly property real px2Top: keyboardTop
    readonly property real instrumentGap: 16
    readonly property real preferredInstrumentCenter: (keyboardPlanLeft + keyboardPlanRight) / 2
    readonly property real instrumentCenter: ConnectedRail.pairCenter(preferredInstrumentCenter,
        shadowOutputWidth,instrumentGap,instrumentOutputPadding,keyboardPaintedWithLever)
    readonly property real idealPx1Left: instrumentCenter - instrumentGap / 2 - keyboardPaintedWithLever
    readonly property real idealPx2Left: instrumentCenter + instrumentGap / 2
    readonly property real instrumentOutputPadding: 4
    readonly property real keyboardLeftOnOutput: idealPx1Left
    readonly property real px2LeftOnOutput: idealPx2Left
    readonly property real keyboardHomeInstrumentLeft: keyboardLeftOnOutput - deckSurfaceOrigin
    readonly property real keyboardInstrumentLeft: keyboardHomeInstrumentLeft
        - (!px1Detached && keyboardShowing ? px1RailGrip.side : 0)
    readonly property real px2HomePanelLeft: px2LeftOnOutput - deckSurfaceOrigin
    readonly property real px2PanelLeft: px2HomePanelLeft
        + (!px2Detached && px2Showing ? px2RailGrip.side : 0)
    readonly property real px1OutwardPaintRoom: Math.max(0,Math.min(112,keyboardLeftOnOutput-instrumentOutputPadding,
        keyboardDirectSeat ? Infinity : keyboardLeftOnOutput-(keyboardPlanLeft+keyboardReservedExitWidth)))
    readonly property real px1ConnectedSideLimit: ConnectedRail.outwardLimit(keyboardLeftOnOutput,
        keyboardHomeInstrumentLeft, keyboardPaintedWithLever, shadowOutputWidth, instrumentOutputPadding, -1, 112)
    readonly property real px2ConnectedSideLimit: ConnectedRail.outwardLimit(px2LeftOnOutput,
        px2HomePanelLeft, px2PaintedWithLever, shadowOutputWidth, instrumentOutputPadding, 1, 112)

    // A tight preferred seat no longer tucks either instrument or disables its opener.
    readonly property bool keyboardPreviewFits: menuOpen
    readonly property bool px2BodyFits: menuOpen
    readonly property bool keyboardShowing: px1Detached || (menuOpen && keyboardPreviewOpen)
    readonly property bool px2Showing: px2Detached || (menuOpen && px2Open)
    function toggleLowerInstrument(which) {
        if (!menuOpen) return;
        if (which === "px1") keyboardPreviewOpen = !keyboardPreviewOpen;
        else if (which === "px2") px2Open = !px2Open;
    }
    onPx2OpenChanged: if (!px2Open) {
        px2Detached = false;
        if (pendingNativeDockMap === "px2") pendingNativeDockMap = "";
    }
    onPx2BodyFitsChanged: if (!px2BodyFits && !px2Detached) px2Open = false
    onKeyboardPreviewFitsChanged: if (!keyboardPreviewFits && !px1Detached) keyboardPreviewOpen = false
    onKeyboardPreviewOpenChanged: if (!keyboardPreviewOpen) {
        px1Detached = false;
        if (pendingNativeDockMap === "px1") pendingNativeDockMap = "";
    }
    readonly property real px1HomeDockY: keyboardTop + keyboardTab.height
    readonly property real px2HomeDockY: px2Top + px2Tab.height
    readonly property real lowerKeyboardRight: keyboardHomeInstrumentLeft + keyboardPaintedWithLever
    readonly property bool lowerRailLanesOverlap: keyboardHomeInstrumentLeft < px2HomePanelLeft + px2PaintedWithLever + 2
        && lowerKeyboardRight + 2 > px2HomePanelLeft
    function lowerRailTravelLimit(home, height, peerHome, reservePeer) {
        // An upper, overlapping rail must stop before the other module's
        // home seat, even if that lower module is currently tucked/extended.
        const peerStop = reservePeer && lowerRailLanesOverlap && home < peerHome
            ? peerHome - 22 : keyboardUsableBottom;
        return Math.max(0, Math.min(160, Math.floor(Math.min(keyboardUsableBottom,peerStop) - home - height)));
    }
    readonly property real px1DockY: px1HomeDockY + (!px1Detached && keyboardShowing ? px1RailGrip.travel : 0)
    readonly property real px2DockY: px2HomeDockY + (!px2Detached && px2Showing ? px2RailGrip.travel : 0)
    implicitWidth: Math.max(normalSurfaceWidth, px2Showing && !px2Detached ? Math.ceil(px2PanelLeft + px2PaintedWithLever) : 0,
        keyboardShowing && !px1Detached ? Math.ceil(keyboardInstrumentLeft + keyboardPaintedWithLever) : 0)
    implicitHeight: Math.max(normalSurfaceHeight, px2BodyFits ? px2DockY
        + (px2Showing ? px2PanelHeight : 0) : 0, keyboardPreviewFits ? px1DockY
        + (keyboardShowing ? keyboardInstrumentHeight : 0) : 0)
    mask: Region {
        x: deck.framePaintLeft
        y: deck.castTop
        width: deck.menuOpen ? deckFrame.width : 0
        height: deck.menuOpen ? deckFrame.height : 0

        // The gap is actual open space. Passive rail paint is not a handle.
        Region {
            x: deck.framePaintLeft
            y: deckFrame.y + housing.apertureTop
            width: housing.width
            height: housing.apertureDepth
            intersection: Intersection.Subtract
        }

        Region {
            x: mixerConnectedRail.x; y: mixerConnectedRail.y
            width: mixerConnectedRail.enabled ? mixerConnectedRail.width : 0
            height: mixerConnectedRail.height
            intersection: Intersection.Combine
        }
        Region {
            x: recorderConnectedRail.x; y: recorderConnectedRail.y
            width: recorderConnectedRail.enabled ? recorderConnectedRail.width : 0
            height: recorderConnectedRail.height
            intersection: Intersection.Combine
        }

        Region {
            // The body already owns the rest of the existing Close cap.
            readonly property var chrome: deckFrame.managedChrome.item
            readonly property rect cap: chrome?.closeTopHit ?? Qt.rect(0,0,0,0)
            readonly property point origin: chrome?.closeTopHostPoint ?? Qt.point(0,0)
            x: Math.floor(origin.x); y: Math.floor(origin.y)
            width: deck.menuOpen ? Math.ceil(cap.width) : 0
            height: deck.menuOpen ? Math.ceil(cap.height) : 0
            intersection: Intersection.Combine
        }

        Region {
            x: px2Tab.x; y: px2Tab.y
            width: px2Tab.enabled ? px2Tab.width : 0
            height: px2Tab.height
            intersection: Intersection.Combine
        }
        Region {
            x: px2Panel.x; y: px2Panel.y
            width: deck.px2Showing && !deck.px2Detached ? px2Panel.width : 0
            height: px2Panel.height
            intersection: Intersection.Combine
        }
        Region {
            x: px2LeverInput.x; y: px2LeverInput.y
            width: px2LeverInput.enabled && !deck.px2Detached ? px2LeverInput.width : 0
            height: px2LeverInput.height
            intersection: Intersection.Combine
        }

        Region {
            x: keyboardTab.x; y: keyboardTab.y
            width: keyboardTab.enabled ? keyboardTab.width : 0
            height: keyboardTab.height
            intersection: Intersection.Combine
        }
        Region {
            x: deck.keyboardInstrumentLeft; y: deck.px1DockY
            width: deck.keyboardShowing && !deck.px1Detached
                ? deck.keyboardInstrumentWidth + (keyboardPreview.item?.chassisExtension ?? 0) : 0
            height: deck.keyboardInstrumentHeight
            intersection: Intersection.Combine
        }
        Region {
            x: px1RailGrip.x; y: px1RailGrip.y
            width: px1RailGrip.enabled ? px1RailGrip.width : 0
            height: px1RailGrip.height
            intersection: Intersection.Combine
        }
        Region {
            x: px2RailGrip.x; y: px2RailGrip.y
            width: px2RailGrip.enabled ? px2RailGrip.width : 0
            height: px2RailGrip.height
            intersection: Intersection.Combine
        }
        Region {
            x: keyboardLeverInput.x; y: keyboardLeverInput.y
            width: keyboardLeverInput.enabled && !deck.px1Detached ? keyboardLeverInput.width : 0
            height: keyboardLeverInput.height
            intersection: Intersection.Combine
        }
        Region {
            x: contextTrayOpener.x; y: contextTrayOpener.y
            width: !deck.contextTrayDetached && contextTrayOpener.enabled ? deck.contextTrayOpenerExposed : 0
            height: contextTrayOpener.height
            intersection: Intersection.Combine
        }
        Region {
            x: trayDisplaySelector.x; y: trayDisplaySelector.y
            width: !deck.contextTrayDetached && trayDisplaySelector.enabled ? trayDisplaySelector.width : 0
            height: trayDisplaySelector.height
            intersection: Intersection.Combine
        }
        Region {
            x: trayPictureBypass.x; y: trayPictureBypass.y
            width: !deck.contextTrayDetached && trayPictureBypass.enabled ? deck.contextSwitchBypassOutset : 0
            height: trayPictureBypass.height
            intersection: Intersection.Combine
        }
        Region {
            x: contextTray.x; y: contextTray.y
            width: contextNativeHost.item?.nativeDockTracking ? contextTray.width : 0
            height: contextNativeHost.item?.nativeDockTracking ? contextTray.height : 0
            intersection: Intersection.Combine
        }
        Region {
            x: Math.floor(contextWifiAntenna.x); y: Math.floor(contextWifiAntenna.y)
            width: !deck.contextTrayDetached && contextWifiAntenna.controlsReady
                ? Math.ceil(contextWifiAntenna.width) : 0
            height: Math.ceil(contextWifiAntenna.height)
            intersection: Intersection.Combine
        }
        MediaDeckChamferInputRegion {
            face: Qt.rect(contextTray.x, contextTray.y, contextTrayChassis.width, contextTrayChassis.height)
            exposed: Qt.rect(contextTray.x, contextTray.y, contextTray.width, contextTray.height)
            corner: contextTrayChassis.cut
            present: contextTray.visible && contextTrayChassis.parent === contextTray
        }
        ContextNavHit { index: 0 }
        ContextNavHit { index: 1 }
        ContextNavHit { index: 2 }
        ContextNavHit { index: 3 }
        ContextNavHit { index: 4 }
        ContextNavHit { index: 5 }
        ContextNavHit { index: 6 }
        Region {
            x: contextTray.x + contextSourceKey.x
            y: contextTray.y + contextSourceKey.y
            width: !deck.contextTrayDetached && contextSourceKey.interactive ? contextSourceKey.width : 0
            height: !deck.contextTrayDetached && contextSourceKey.interactive ? contextSourceKey.height : 0
            intersection: Intersection.Combine
        }
        ContextRoundActionHit { index: 0 }
        ContextRoundActionHit { index: 1 }
        ContextRoundActionHit { index: 2 }
        Region {
            readonly property rect menu: deckFrame.managedChrome.item?.contextualMenuInputRect ?? Qt.rect(0,0,0,0)
            x: contextTray.x + contextTrayGlass.x + contextTrayGlass.contentItem.x + menu.x
            y: contextTray.y + contextTrayGlass.y + contextTrayGlass.contentItem.y + menu.y
            width: !deck.contextTrayDetached && contextTrayMotion.ready ? Math.max(0, Math.min(menu.width, contextTray.width - contextTrayGlass.x - contextTrayGlass.contentItem.x - menu.x)) : 0
            height: !deck.contextTrayDetached && contextTrayMotion.ready ? Math.max(0, Math.min(menu.height, contextTray.height - contextTrayGlass.y - contextTrayGlass.contentItem.y - menu.y)) : 0
            intersection: Intersection.Combine
        }
        Region {
            x: opticalKey.x; y: opticalKey.y
            width: opticalKey.enabled && !opticalKey.carried ? opticalKey.width : 0
            height: opticalKey.height
            intersection: Intersection.Combine
        }
        MediaDeckChamferInputRegion {
            face: Qt.rect(opticalReveal.x + opticalBoard.x, opticalReveal.y + opticalHousing.y,
                opticalHousing.width, opticalHousing.height)
            exposed: Qt.rect(opticalReveal.x, opticalReveal.y, opticalReveal.width, opticalReveal.height)
            corner: opticalMetal.cornerCut
            present: opticalReveal.visible && opticalHousing.parent === opticalBoard
        }
        Region {
            x: opticalSourceCartridge.x; y: opticalSourceCartridge.y
            width: opticalSourceCartridge.visible && !!opticalSourceCartridge.actionablePacket ? opticalSourceCartridge.width : 0
            height: opticalSourceCartridge.height
            intersection: Intersection.Combine
        }
        Region {
            x:opticalSourceCartridge.x + (opticalSourceCartridge.width-opticalSourceCartridge.stagedWidth)/2
            y:opticalSourceCartridge.y + opticalSourceCartridge.height
            width:opticalSourceCartridge.visible && !!deck.opticalCartridgeStaged ? opticalSourceCartridge.stagedWidth : 0
            height:opticalSourceCartridge.stagedHeight
            intersection:Intersection.Combine
        }
        // An empty dock must not intercept the native nameplate below.
        // Restore the passive return surface only during a real native move.
        Region {
            x: opticalReveal.x; y: opticalReveal.y + deck.usbReceptacleHeight
            width: opticalMotion.ready && opticalNativeHost.item?.nativeDockTracking
                ? deck.opticalWidth : 0
            height: deck.opticalHeight
            intersection: Intersection.Combine
        }
        // Only the rendered hardware head joins the shell input region.
        Region {
            x: rightSidePanelKey.x
            y: rightSidePanelKey.y
            width: !deck.contextTrayDetached && deck.rightSidePanelCanOpen ? deck.sideKeyOverhang : 0
            height: deck.rightSidePanelCanOpen ? rightSidePanelKey.height : 0
            intersection: Intersection.Combine
        }
        Region {
            x: recorderTab.x + recorderTab.thumbLeft - 1
            y: recorderTab.y
            width: !deck.px7Detached && recorderTab.enabled ? recorderTab.thumbWidth + 2 : 0
            height: recorderTab.height
            intersection: Intersection.Combine
        }
        Region {
            x: recorderTab.x
            y: recorderTab.y + recorderTab.height - 7
            width: !deck.px7Detached && recorderTab.enabled ? recorderTab.width : 0
            height: 10
            intersection: Intersection.Combine
        }
        SpeakerInputMask {
            module: mixerHangingSpeaker
            activeHere: !deck.px6Detached
        }
        SpeakerInputMask { module: recorderHangingSpeaker; activeHere: !deck.px7Detached }
        SpeakerInputMask { module: hifiSpeaker }
        MixerUpperKeyMask { key: mixerUpperEdgeKey }
        MixerUpperKeyMask { key: mixerLowerEdgeKey }
        Region {
            x: Math.ceil(mixerModeTab.x + 2)
            y: Math.floor(mixerModeTab.y)
            width: !deck.px6Detached && mixerModeTab.enabled ? Math.floor(mixerModeTab.width - 2) : 0
            height: mixerModeTab.height
            intersection: Intersection.Combine
        }
        RecorderRockerMask { lower: false }
        RecorderRockerMask { lower: true }
        Region {
            x: px7CassetteMouth.x; y: px7CassetteMouth.y
            width: deck.recorderControlsReady && !deck.px7Detached
                && px7CassetteMouth.visible && (deck.px7MouthCanFeed || deck.px7MouthCanEject) ? px7CassetteMouth.width : 0
            height: px7CassetteMouth.height
            intersection: Intersection.Combine
        }
        Region {
            x: recorderTopMemoKey.x
            y: recorderTopMemoKey.y
            width: !deck.px7Detached && recorderTopMemoKey.available ? recorderTopMemoKey.width : 0
            height: recorderTopMemoKey.height
            intersection: Intersection.Combine
        }
        Region {
            x: recorderLiveModeKey.x
            y: recorderLiveModeKey.y
            width: !deck.px7Detached && recorderLiveModeKey.available ? deck.recorderModeKeyOverhang : 0
            height: recorderLiveModeKey.height
            intersection: Intersection.Combine
        }
        // Thin bands bound the projected cap, not the glass circumference.
        // Outside the cap the original underlying layer receives input.
        Px7UpperCapHitBand { from: .015; to: .15 }
        Px7UpperCapHitBand { from: .15; to: .30 }
        Px7UpperCapHitBand { from: .30; to: .50 }
        Px7UpperCapHitBand { from: .50; to: .70 }
        Px7UpperCapHitBand { from: .70; to: .85 }
        Px7UpperCapHitBand { from: .85; to: .985 }
        MediaDeckChamferInputRegion {
            face: Qt.rect(rightSidePanel.x + (rightSidePanel.item?.chassisOffset ?? 0),
                rightSidePanel.y, deck.rightSidePanelWidth, rightSidePanel.height)
            exposed: Qt.rect(rightSidePanel.x, rightSidePanel.y, rightSidePanel.width, rightSidePanel.height)
            present: deck.menuOpen && rightSidePanel.active && !!rightSidePanel.item && !deck.px7Detached
        }
        Region {
            x: rightSidePanel.x
            y: rightSidePanel.y + 10
            width: deck.recorderControlsReady && px7NativeHost.item?.nativeDockTracking ? rightSidePanel.width : 0
            height: deck.rightSidePanelOpen ? rightSidePanel.height - 20 : 0
            intersection: Intersection.Combine
        }
        Region {
            x: rightSidePanel.x + 10
            y: rightSidePanel.y
            width: deck.recorderControlsReady && px7NativeHost.item?.nativeDockTracking ? rightSidePanel.width - 20 : 0
            height: deck.rightSidePanelOpen ? rightSidePanel.height : 0
            intersection: Intersection.Combine
        }
        Region {
            x: sideMixerKey.x
            y: sideMixerKey.y
            width: !deck.contextTrayDetached && sideMixerKey.enabled ? deck.sideKeyOverhang : 0
            height: sideMixerKey.enabled ? sideMixerKey.height : 0
            intersection: Intersection.Combine
        }
        Region {
            x: receiverBayKey.x
            y: receiverBayKey.y
            width: !deck.contextTrayDetached && receiverBayKey.enabled ? deck.sideKeyOverhang : 0
            height: receiverBayKey.enabled ? receiverBayKey.height : 0
            intersection: Intersection.Combine
        }
        MediaDeckChamferInputRegion {
            face: Qt.rect(sideMixerReveal.x + sideMixerReveal.width - deck.sideMixerWidth,
                sideMixerReveal.y, deck.sideMixerWidth, sideMixerReveal.height)
            exposed: Qt.rect(sideMixerReveal.x, sideMixerReveal.y, sideMixerReveal.width, sideMixerReveal.height)
            present: deck.menuOpen && sideMixerReveal.active && !!sideMixerReveal.item && !deck.px6Detached
        }
        Region {
            x: sideMixerReveal.x
            y: sideMixerReveal.y + 10
            width: deck.mixerControlsReady && px6NativeHost.item?.nativeDockTracking ? sideMixerReveal.width : 0
            height: deck.mixerControlsReady ? sideMixerReveal.height - 20 : 0
            intersection: Intersection.Combine
        }
        Region {
            x: sideMixerReveal.x + 10
            y: sideMixerReveal.y
            width: deck.mixerControlsReady && px6NativeHost.item?.nativeDockTracking ? sideMixerReveal.width - 20 : 0
            height: deck.mixerControlsReady ? sideMixerReveal.height : 0
            intersection: Intersection.Combine
        }
    }
    component Px7UpperCapHitBand: Region {
        required property real from
        required property real to
        readonly property rect cap: deck.px7TopMenu?.counterLidCapRect ?? Qt.rect(0,0,0,0)
        readonly property real inner: Math.max(Math.abs(from-.5),Math.abs(to-.5))
        readonly property real half: Math.sqrt(Math.max(0,.25-inner*inner))
        x: Math.ceil(cap.x+cap.width*(.5-half))
        y: Math.ceil(cap.y+cap.height*from)
        width: cap.width > 0 ? Math.floor(2*half*cap.width) : 0
        height: cap.height > 0 ? Math.floor(cap.y+cap.height*to)-y+1 : 0
        intersection: Intersection.Combine
    }

    component MixerUpperKeyMask: Region {
        required property Item key
        x: Math.floor(key.x)
        y: Math.floor(key.y)
        width: !deck.px6Detached && key.visible && key.enabled ? Math.ceil(key.width) : 0
        height: key.visible && key.enabled ? Math.ceil(key.height) : 0
        intersection: Intersection.Combine
    }
    component RecorderRockerMask: Region {
        required property bool lower
        x: recorderRocker.x
        y: recorderRocker.y + (lower ? Math.ceil(recorderRocker.height / 2) + 9 : 2)
        width: !deck.px7Detached && recorderRocker.seekAvailable ? recorderRocker.width - 11 : 0
        height: Math.max(0, Math.floor(recorderRocker.height / 2) - 11)
        intersection: Intersection.Combine
    }
    color: "transparent"
    exclusiveZone: 0

    WlrLayershell.layer: WlrLayer.Overlay
    // OnDemand is local to this Hi-Fi surface; external-owner handoff and
    // standalone Shift remain subject to actual SwayFX acceptance.
    WlrLayershell.keyboardFocus: menuOpen
        ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Ask the owning dock to close. Never assign to the bound menuOpen
    // property here: that severs the binding and breaks subsequent opens.
    Shortcut {
        sequence: "Esc"
        context: Qt.WindowShortcut
        enabled: deck.menuOpen
        onActivated: {
            if (deck.recorderOutputPickerOpen) { deck.recorderOutputPickerOpen = false; return; }
            if (deck.recorderInputPickerOpen) { deck.recorderInputPickerOpen = false; return; }
            if (deck.px7TopMenu?.orbSettingsMode) { deck.px7TopMenu.closeMenu(); return; }
            if (deck.recorderTakeBrowserOpen) { deck.recorderTakeBrowserOpen = false; return; }
            if (!deck.dismissHifiScreenOrMenus()) deck.closeRequested();
        }
    }

    Shortcut {
        sequence: "Alt+O"
        context: Qt.WindowShortcut
        enabled: deck.hifiOutputShortcutAvailable
        onActivated: deck.toggleHifiOutput()
    }

    anchors {
        top: true
        left: true
        right: false
        bottom: false
    }

    margins {
        top: effectivePanelTop - castTop
        left: deckSurfaceOrigin
        right: 0
        bottom: 0
    }

    // One distance field around the molded hull. Adjacent faces share the same
    // weight and feather radius at each vertex, so the top and side cannot split.
    Loader {
        id: castShadow
        objectName: "mediaDeckCastShadow"
        // Cache one full-reveal texture regardless of what the layer
        // currently reserves. It must not repaint when Receiver or PX-7
        // starts/ends a slide or moves the case within the reserved layer.
        readonly property int stableLeft: Math.max(0, Math.min(18, deck.restingChassisLeft))
        readonly property int stableRight: Math.max(0, Math.min(10,
            deck.shadowOutputWidth - deck.restingChassisLeft - deck.panelWidth))
        x: deck.framePaintLeft - stableLeft
        width: deck.panelWidth + stableLeft + stableRight
        // The cast only reaches this far. Extra space reserved by live
        // plugs cannot add *shadow* pixels, so don't let their layout resize
        // this texture and mark it dirty near the end of a panel slide.
        readonly property int featherReach: 20
        readonly property real clearBelow: Math.max(0, deck.deckUsableHeight - deck.effectivePanelTop
            - deck.fullyOpenReceiverChassisHeight)
        height: deck.fullyOpenReceiverChassisHeight + deck.castTop + Math.min(featherReach, clearBelow)
        // The painted shadow follows the current case, not the layer size.
        transform: Scale {
            origin.y: deckFrame.y
            yScale: deck.fullyOpenReceiverChassisHeight > 0
                ? deckFrame.height / deck.fullyOpenReceiverChassisHeight : 1
        }
        active: deck.menuOpen && (deck.castLeft || deck.castTop || deck.castRight || deck.castBottom)
        sourceComponent: Canvas {
            id: cast
            objectName: "mediaDeckContinuousCast"
            anchors.fill: parent
            readonly property color ink: deck.housingMaterial.recess
            // The cast moves with the deck. Use its stable local offset so
            // the surface translation cannot invalidate this expensive paint.
            readonly property rect frame: Qt.rect(castShadow.stableLeft, deckFrame.y,
                deckFrame.width, deck.fullyOpenReceiverChassisHeight)
            readonly property real corner: housing.cut
            readonly property real cornerRise: housing.topRise
            onInkChanged: requestPaint()
            onFrameChanged: requestPaint()
            onCornerChanged: requestPaint()
            onCornerRiseChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onAvailableChanged: if (available) requestPaint()
            onPaint: {
                const w = width, h = height;
                const f = frame;
                if (w <= 0 || h <= 0 || f.width <= 0 || f.height <= 0) return;
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, w, h);
                const left = f.x, right = left + f.width, top = f.y, bottom = top + f.height;
                const c = corner, rise = cornerRise;
                const upperFeather = Math.min(12, Math.max(2, top - 1));
                // x, y, contact alpha, feather radius. Clockwise from the top
                // left shoulder; the right side is narrower, the base heavier.
                const hull = [
                    [left+c, top, .24, upperFeather], [right-c, top, .24, upperFeather],
                    [right, top+rise, .39, 9], [right, bottom-c, .55, 9],
                    [right-c, bottom, .67, castShadow.featherReach], [left+c, bottom, .71, castShadow.featherReach],
                    [left, bottom-c, .61, 17], [left, top+rise, .43, 15]
                ];
                const edges = hull.map((a, i) => {
                    const b = hull[(i + 1) % hull.length];
                    const dx = b[0] - a[0], dy = b[1] - a[1];
                    return [a, b, dx, dy, 1 / Math.max(1, dx*dx + dy*dy)];
                });
                const colors = Array.from({length: 256}, (_, a) => Qt.rgba(ink.r, ink.g, ink.b, a/255));
                function draw(start, end, row, alpha) {
                    if (alpha === 0) return;
                    ctx.fillStyle = colors[alpha];
                    ctx.fillRect(start, row, end-start, 1);
                }
                // Nothing contributes beyond the widest feather. Along
                // the straight rails, the adjacent edge is provably the only
                // one within reach; keep the full nearest-segment math around
                // the chamfers so the contact alpha stays pixel-identical.
                const reach = Math.max(...hull.map(vertex => vertex[3]));
                const firstColumn = Math.max(0, Math.floor(left - reach));
                const lastColumn = Math.min(w, Math.ceil(right + reach));
                const firstRow = Math.max(0, Math.floor(top - reach));
                const lastRow = Math.min(h, Math.ceil(bottom + reach));
                for (let j = firstRow; j < lastRow; ++j) {
                    const y = j + .5;
                    const straightSide = y >= top + rise + reach && y <= bottom - c - reach;
                    const straightTop = y < top && f.height > 2 * reach;
                    const straightBottom = y >= bottom && f.height > 2 * reach;
                    let inset = -1;
                    if (y >= top && y < bottom) {
                        inset = y < top+rise ? c*(1-(y-top)/Math.max(1, rise))
                              : y > bottom-c ? c-(bottom-y) : 0;
                    }
                    let start = firstColumn, last = 0;
                    for (let i = firstColumn; i < lastColumn; ++i) {
                        const x = i + .5;
                        // The hull paints its own interior. Skip it here.
                        if (inset >= 0 && x >= left+inset && x <= right-inset) {
                            draw(start, i, j, last);
                            i = Math.floor(right-inset-.5);
                            start = i+1;
                            last = 0;
                            continue;
                        }
                        let closest = Infinity, alpha = 0, radius = 1;
                        const straightSpan = x >= left + c + reach && x <= right - c - reach;
                        const rail = straightSide ? (x < left ? 6 : 2)
                            : straightSpan && straightTop ? 0 : straightSpan && straightBottom ? 4 : -1;
                        for (let edge = rail >= 0 ? rail : 0, limit = rail >= 0 ? rail + 1 : edges.length;
                                edge < limit; ++edge) {
                            const e = edges[edge];
                            const a = e[0], b = e[1];
                            const vx = x-a[0], vy = y-a[1];
                            const t = Math.max(0, Math.min(1, (vx*e[2] + vy*e[3])*e[4]));
                            const dx = vx-t*e[2], dy = vy-t*e[3];
                            const d2 = dx*dx + dy*dy;
                            if (d2 >= closest) continue;
                            closest = d2;
                            alpha = a[2] + t*(b[2]-a[2]);
                            radius = a[3] + t*(b[3]-a[3]);
                        }
                        const t = Math.max(0, 1 - Math.sqrt(closest)/radius);
                        const next = Math.round(255 * alpha * t*t*(3-2*t));
                        if (next !== last) {
                            draw(start, i, j, last);
                            start = i;
                            last = next;
                        }
                    }
                    draw(start, lastColumn, j, last);
                }
            }
        }
    }

    // Both decks use the same plug asset, surface grain and twin cable molding.
    readonly property color cordRubberEdge: "#16051F"
    readonly property color cordRubberLight: "#432354"
    readonly property real cordStrandWidth: 3
    component HiFiJackFixedCollar: MediaDeckJackSocket {
        objectName: "mediaDeckFixedJackCollar"
        width: parent.width
        height: JackDimensions.collarDepth * portScale
        horizontal: true
    }

    // Screen-space parking lets a loose end remain pickable outside the
    // window that owns its socket. Fixed collars still live on their cases.
    property var widgetPatchSockets: []
    property var apolloPatchSocket: null
    property var weatherPatchSocket: null
    property var appControlPatchSocket: null
    readonly property alias patchRegistry: patchSockets
    // Collar home positions and seated plugs are independent. Only exposed
    // holes can accept a drop; closing one does not discard a parked end.
    MediaDeckVisualPatchRegistry {
        id: patchSockets
    }
    QtObject {
        id: patchGeometry
        property var candidate: []
        onCandidateChanged: patchSockets.publishGeometry(candidate)
    }
    Binding {
        target: patchGeometry
        property: "candidate"
        value: deck.visiblePatchSockets()
        // Publish one coherent snapshot after the layout's child anchors
        // settle, rather than re-solving every attached cord between writes.
        // The final frame invalidates the same anchors as the slide. Wait
        // through its layout pass too; only publish ordered, real changes.
        delayed: true
    }
    function patchSocketId(housing) {
        if (housing === jackHousing) return "hifi:deck-out";
        if (housing === hifiSpeaker) return "hifi:speaker-aux";
        if (housing === recorderTopJack) return "px7:replay-out";
        if (housing === mixerTopJack) return "px6:system-monitor";
        if (housing === recorderHangingSpeaker) return "px7:speaker-out";
        if (housing === mixerHangingSpeaker) return "px6:speaker-out";
        const named = {"mediaDeckPx6TopInputPlug_4":"px6:rec-in", "mediaDeckPx6TopInputPlug_3":"px6:lib-in",
            "mediaDeckPx6TopInputPlug_2":"px6:rad-in","mediaDeckPx6TopInputPlug_1":"px6:wx-in",
            "mediaDeckPx6TopInputPlug_0":"px6:emp-control"};
        return named[housing.objectName] || housing.socketId || "deck:" + housing.objectName;
    }
    function patchSocketRole(housing, grip) {
        const id = patchSocketId(housing);
        if (id.endsWith(":system-monitor") || id.endsWith("-control")
                || housing.objectName === "mediaDeckReceiverSendPlug_emp") return "control";
        return grip.speaker || housing === jackHousing || housing === recorderTopJack
            || !!grip.sideRotation ? "out" : "in";
    }
    function patchSocketExposed(grip) {
        const mount = grip.housing;
        if (!mount.visible) return false;
        if (mount === recorderTopJack || mount === recorderHangingSpeaker)
            return deck.recorderControlsReady && deck.px7SocketPublished();
        if (mount === mixerTopJack || mount === mixerHangingSpeaker || mixerSourcePlugItems.includes(mount))
            return deck.mixerControlsReady && deck.px6SocketPublished();
        return grip.hardwareInputAvailable || grip.remotePark;
    }
    function patchSocketPainted(grip) {
        const mount = grip.housing;
        if (!mount.visible) return false;
        if (mount === mixerTopJack || mount === mixerHangingSpeaker || mixerSourcePlugItems.includes(mount))
            return deck.px6Detached ? deck.px6SocketPublished()
                : mount.x + mount.width / 2 > deckFrame.x + deckFrame.width;
        if (mount === recorderTopJack || mount === recorderHangingSpeaker)
            return deck.px7Detached ? deck.px7SocketPublished()
                : mount.x + mount.width / 2 < deckFrame.x;
        return true;
    }
    function localRetreatPoint(point) {
        const lip = nearestCableSeam(Qt.point(point.x - margins.left, point.y - dragScreenTop));
        return {point: Qt.point(lip.x + margins.left + lip.nx * 6, lip.y + dragScreenTop + lip.ny * 6),
            axis: Qt.point(-lip.nx, -lip.ny)};
    }
    function analogSocketFrame(collar, point) {
        return collar ? CordGeometry.mountedSocketFrame(collar,point,
            (socket,x,y) => deck.outputSocketPoint(socket,x,y)) : null;
    }
    function paintedJackLip(collar) {
        return analogSocketFrame(collar,collar?.contactCenter)?.point ?? null;
    }
    // Current docked art contact, independent of the batched fit rows.
    // It is never consulted for occupancy, pickup or routing.
    function seatedPaintDelta(collar, witnessedLip) {
        if (!menuOpen || !collar?.visible || nativeAccessory(collar)) return null;
        const point=paintedJackLip(collar);
        return point && (point.x!==witnessedLip.x || point.y!==witnessedLip.y)
            ? Qt.point(point.x-witnessedLip.x,point.y-witnessedLip.y) : null;
    }
    function visiblePatchSockets() {
        if (!deck.menuOpen || !deck.screen) return [];
        const rows = jackGestures().filter(grip => grip.housing !== hifiSpeaker)
            .map(grip => {
                const home = grip.housing.objectName;
                const visible = deck.patchSocketExposed(grip);
                const axis = patchSockets.normal(grip.homeAngle);
                const isSidecarCollar = home === mixerTopJack.objectName || home === recorderTopJack.objectName
                    || mixerSourcePlugItems.includes(grip.housing);
                const lip = grip.housing === jackHousing ? deck.paintedJackLip(hifiDeckOutCollar)
                    : isSidecarCollar && grip.fixedCollar ? deck.paintedJackLip(grip.fixedCollar)
                    // Horizontal collar art ends about six scaled pixels
                    // along its outward axis; overlap its antialiased edge.
                    : Qt.point(grip.homeSeat.x + axis.x * 5.4 * grip.paintScale,
                               grip.homeSeat.y + axis.y * 5.4 * grip.paintScale);
                const retreat = (grip.housing === mixerHangingSpeaker && px6Detached)
                    || (grip.housing === recorderHangingSpeaker && px7Detached)
                    ? null : deck.localRetreatPoint(grip.homeSeat);
                return {id: deck.patchSocketId(grip.housing), home, point: grip.homeSeat,
                    jointPoint: lip, speakerLip: paintedJackLip(grip.fixedCollar),
                    seatedBodyDepth: grip.housing === jackHousing ? dockedSidecarBodyDepth(sharedJackScale, false)
                        : grip.housing === recorderTopJack ? dockedSidecarBodyDepth(sharedJackScale, px7Detached) : 0,
                    angle: grip.homeAngle, visible, painted: deck.patchSocketPainted(grip),
                    retreatPoint: retreat?.point, retreatAxis: retreat?.axis,
                    role: deck.patchSocketRole(grip.housing, grip),
                    occupant: deck.unpluggedJacks[home] ? "" : home};
            });
        if (hifiLibraryCord.homeRow) rows.push(Object.assign({}, hifiLibraryCord.homeRow, {
            occupant: hifiLibraryCord.endpointA.socketKey === hifiLibraryCord.initialSocket
                ? hifiLibraryCord.firstId : ""
        }));
        for (const weather of [false,true]) {
            const row = externalApolloSongSocket(weather);
            if (row) rows.push(Object.assign({}, row,
                {occupant: (weather ? wxApolloSongHomeOccupied : sysApolloSongHomeOccupied) ? row.home : ""}));
        }
        if (recorderApolloCord.homeRow) rows.push(Object.assign({},recorderApolloCord.homeRow, {
            occupant: recorderApolloCord.endpointA.socketKey === recorderApolloCord.initialSocket
                ? recorderApolloCord.firstId : ""
        }));
        if (recorderApolloCord.secondHomeRow) rows.push(Object.assign({},recorderApolloCord.secondHomeRow, {
            occupant: recorderApolloCord.endpointB.socketKey === recorderApolloCord.secondInitialSocket
                ? recorderApolloCord.secondId : ""
        }));
        for (const link of receiverApolloSongLinks) {
            if (link?.homeRow) rows.push(Object.assign({}, link.homeRow, {
                occupant: link.endpointA.socketKey === link.initialSocket ? link.firstId : ""
            }));
            if (link?.secondHomeRow) rows.push(Object.assign({}, link.secondHomeRow, {
                occupant: link.endpointB.socketKey === link.secondInitialSocket ? link.secondId : ""
            }));
        }
        for (let i = 0; i < receiverInputSocketCount; ++i) {
            const pose=receiverSocketBank.socketPose(i);
            const point=pose?.point;
            const lip=pose?.lip;
            const painted=!!point && !!lip && receiverSocketBank.socketPainted(i);
            const retreat=point && !receiverDetached ? deck.localRetreatPoint(point) : null;
            rows.push({id: "receiver:in-" + (i + 1), point:point ?? Qt.point(-1,-1),
                launcherOwner: receiverDetached ? null : deck.internalCordLauncherOwner,
                jointPoint:lip, angle:pose?.angle ?? -90, visible:receiverHardwareReady && painted, painted, role:"in",
                retreatPoint:retreat?.point, retreatAxis:retreat?.axis,
                occupant: receiverReplayPatch.requiresSocket && receiverReplayPatch.slot === i
                    ? recorderApolloCord.secondId : deckOutLeaseOwner.socket === "receiver:in-" + (i + 1)
                        ? hifiFreePlug.objectName : ""});
        }
        for (let i = 0; i < receiverSocketCount; ++i)
            rows.push(receiverLeftSocketBank.patchRow(i));
        if (hifiSpeakerAux.visible) {
            const home = hifiSpeaker.objectName;
            rows.push({id: "hifi:speaker-aux", role: "out", home,
                audioSignal: managedLibrary.speakerAuxReady ? "stereo" : "", audioDestination: "px6:patch-in",
                audioEpoch: managedLibrary.speakerAuxReady ? managedLibrary.audioEpoch : "",
                // An offset compact mount belongs to the home speaker itself.
                // A different straight-seated speaker must clear the controls.
                speakerClear: hifiSpeaker.canAcceptStraightSpeaker,
                point: Qt.point(margins.left + hifiSpeakerAux.x + hifiSpeakerAux.width / 2,
                    dragScreenTop + hifiSpeakerAux.y + hifiSpeakerAux.height / 2),
                jointPoint: Qt.point(margins.left + hifiSpeakerAux.x + hifiSpeakerAux.width / 2,
                    dragScreenTop + hifiSpeakerAux.y + hifiSpeakerAux.height * .9),
                speakerLip: paintedJackLip(hifiSpeakerAux), angle: 0, visible: true, occupant: unpluggedJacks[home] ? "" : home});
        }
        for (const socket of [recorderTopPatchOne, recorderTopPatchTwo]) {
            if (!socket.visible && !px7Detached) continue;
            const frame = analogSocketFrame(socket,socket.acquisitionPoint);
            const actual = frame?.point;
            rows.push({id: socket.patchId, role: socket === recorderTopPatchOne ? "in" : "unassigned", angle: frame?.angle ?? 0,
                audioSignal: socket === recorderTopPatchOne ? "stereo" : "",
                point: actual ?? Qt.point(-1,-1), jointPoint: paintedJackLip(socket),
                nativeHeadSeat: nativeAnalogCordSeat(socket),
                paintedJointOwner: deck, paintedJointItem: socket,
                seatedBodyDepth: dockedSidecarBodyDepth(sharedJackScale, px7Detached),
                visible: !!actual && socket.visible && recorderControlsReady, occupant: ""});
        }
        for (const socket of [mixerAuxOut, mixerCueOut, mixerMixOut, mixerCueMonitorIn]) {
            const cueOut = socket === mixerCueOut;
            // A covered factory home still owns its seated plug. Publish its
            // identity without a contact or drop target until the collar is painted.
            if (!socket.visible && !px6Detached && !(cueOut && sideMixerCanOpen)) continue;
            const frame = socket.visible ? analogSocketFrame(socket,socket.acquisitionPoint) : null;
            const actual = frame?.point;
            const monitorIn = socket === mixerCueMonitorIn;
            rows.push({id: socket.patchId, role: monitorIn ? "in" : "out", angle: frame?.angle ?? 0,
                home: cueOut ? cueMonitorLink.firstId : "",
                acceptedCable: cueOut ? cueMonitorLink.firstId : monitorIn ? cueMonitorLink.secondId : "",
                audioSignal: socket === mixerMixOut || cueOut || monitorIn ? "stereo" : "",
                audioEpoch: socket === mixerMixOut ? deck.px6ChannelSurface?.audioOutputEpoch(socket.patchId) || "" : "",
                point: actual ?? Qt.point(-1,-1),
                jointPoint: actual ? paintedJackLip(socket) : null, speakerLip: actual ? paintedJackLip(socket) : null,
                nativeHeadSeat: actual ? nativeAnalogCordSeat(socket) : null,
                paintedJointOwner: deck, paintedJointItem: socket,
                flushPaintedShoulder: true,
                visible: !!actual && socket.visible && mixerControlsReady && (!monitorIn || !!cueMonitorRoute.available),
                speakerClear: !cueOut && !monitorIn && socket !== mixerMixOut && socket.speakerClear, occupant: ""});
        }
        if (trayPatchIn) {
            const frame = analogSocketFrame(trayPatchIn,trayPatchIn.acquisitionPoint);
            const actual = frame?.point;
            rows.push({id:"tray:audio-in",role:"in",angle:frame?.angle ?? 0,audioSignal:"stereo",
                point:actual ?? Qt.point(-1,-1), jointPoint:paintedJackLip(trayPatchIn),
                paintedJointOwner:deck, paintedJointItem:trayPatchIn,
                visible:!!actual && trayPatchIn.visible && trayAudio.presented,
                painted:!!actual && trayPatchIn.visible, occupant:""});
        }
        if (mixerPatchIn) {
            const frame = analogSocketFrame(mixerPatchIn,mixerPatchIn.acquisitionPoint);
            const actual = frame?.point;
            rows.push({id:mixerPatchIn.patchId,role:"in",angle:frame?.angle ?? 0,audioSignal:"stereo",
                point: actual ?? Qt.point(-1,-1), jointPoint:paintedJackLip(mixerPatchIn),
                flushPaintedShoulder: true,
                nativeHeadSeat:nativeAnalogCordSeat(mixerPatchIn),
                paintedJointOwner: deck, paintedJointItem: mixerPatchIn,
                visible:!!actual && mixerPatchIn.visible && mixerControlsReady,
                painted:!!actual && mixerPatchIn.visible, occupant:""});
        }
        // Internal sockets carry a paint-only provider for exact fitted
        // cords. The provider survives closed row disposal; it is not a
        // hidden registry row or an invitation to snap into the launcher.
        if (opticalCanOpen || opticalDetached) {
            const frame = analogSocketFrame(opticalLineOut,opticalLineOut.acquisitionPoint);
            const p = frame?.point;
            const painted = !!p && opticalLineOut.visible;
            rows.push({id:"optical:line-out",role:"out",angle:frame?.angle ?? 0,visible:painted,painted,
                audioSignal:"stereo",audioEpoch:managedOptical.audioEpoch,
                home:"",occupant:"",speakerClear:false,point:p ?? Qt.point(-1,-1),
                jointPoint:paintedJackLip(opticalLineOut),
                retreatPoint: p && !opticalDetached
                    ? Qt.point(margins.left + deckFrame.x + deckFrame.width - 4,p.y) : null,
                retreatAxis:Qt.point(1,0)});
        }
        const ownedRows = rows.map(row => Object.assign({}, row, {coverProvider: deck}));
        if (apolloPatchSocket) ownedRows.push(apolloPatchSocket);
        if (weatherPatchSocket) ownedRows.push(weatherPatchSocket);
        if (appControlPatchSocket) ownedRows.push(appControlPatchSocket);
        for (const socket of widgetPatchSockets) ownedRows.push(socket);
        return ownedRows;
    }
    property var unpluggedJacks: ({})
    property var floatingJacks: ({})
    function jackGestures() {
        return [recorderHangingSpeaker.hitArea, mixerHangingSpeaker.hitArea, hifiSpeaker.hitArea]
            .filter(item => !!item);
    }
    function externalApolloSongSocket(weather) {
        const mount = weather ? weatherRadioJack : mixerTopJack;
        const collar = weather ? weatherRadioJack?.externalCollar : mixerSystemCollar;
        return px6VisualSocket(mount, collar, weather ? "in" : "control");
    }
    // Shared measured shoulder settle for docked sidecar mounts. No fit,
    // preview, or native-window pose depends on this painted inset.
    function dockedSidecarBodyDepth(scale, detached) {
        return detached ? 0 : Math.max(0, Math.min(1.125, (scale - .70) * 11.25));
    }
    function px6VisualSocket(mount, collar, role) {
        if (!mount || !collar) return null;
        const actual = outputSocketPoint(mount, mount.width / 2, mount.height);
        const frame=analogSocketFrame(collar,collar.contactCenter);
        const point = actual ?? Qt.point(-1,-1);
        const painted = (menuOpen || px6Detached) && !!actual && mount.visible
            && (px6Detached || mount.x + mount.width / 2 > deckFrame.x + deckFrame.width);
        const seam = menuOpen && !painted && !px6Detached ? mixerSeamPoint(mount.y + mount.height) : null;
        return {id: patchSocketId(mount), home: mount.objectName,
            launcherOwner: px6Detached ? null : deck.internalCordLauncherOwner,
            point, jointPoint: frame?.point, angle: frame?.angle ?? 180, painted,
            nativeHeadSeat: nativeAnalogCordSeat(collar),
            paintedJointOwner: deck, paintedJointItem: collar,
            // Only the six factory sockets across the docked PX-6 top.
            // Settle the rubber shoulder into the collar; logical contact
            // and the pin-visible grasp position stay at the exact lip.
            // Preserve the silver band when compact scaling leaves only a pixel.
            seatedBodyDepth: dockedSidecarBodyDepth(mount.scaleFactor, px6Detached),
            coveredContact: seam ? {point: Qt.point(margins.left + seam.x, dragScreenTop + seam.y),
                axis: Qt.point(1,0)} : null,
            visible: painted && mixerControlsReady, role};
    }
    function jackGestureFor(name) {
        return name ? jackGestures().find(gesture => gesture.housing.objectName === name) ?? null : null;
    }
    function setJackUnplugged(name, loose, floating) {
        const next = Object.assign({}, unpluggedJacks);
        const positions = Object.assign({}, floatingJacks);
        if (loose) next[name] = true;
        else {
            delete next[name];
            jackGestureFor(name)?.lifecycle.clearParking();
        }
        if (loose && floating) positions[name] = floating;
        else delete positions[name];
        unpluggedJacks = next;
        floatingJacks = positions;
    }
    function plugFittedPose(grip, candidate) {
        if (!grip) return null;
        const dock = candidate ?? patchSockets.liveFit(grip.housing.objectName);
        if (!dock?.visible) return null;
        return patchSockets.fittingPose(dock, grip.speaker ? grip.housing.width : 30 * grip.paintScale,
            grip.speaker ? grip.housing.height : (deck.jackHeadHeight + grip.cordLength) * grip.paintScale,
            grip.paintScale, grip.speaker);
    }
    function plugParkedPose(grip) {
        if (!grip || grip.speaker || patchSockets.hasFit(grip.housing.objectName)) return null;
        const name = grip.housing.objectName;
        const parked = grip.lifecycle.parkedOn(name, deck.screen);
        if (!parked || !floatingJacks[name]) return null;
        const original = grip.lifecycle.bounds(parked.tip, parked.angle, 30 * grip.paintScale,
            (deck.jackHeadHeight + grip.cordLength) * grip.paintScale);
        const at = floatingJacks[name];
        return {width: original.width, height: original.height, angle: parked.angle,
            tip: Qt.point(parked.tip.x + at.x - original.x, parked.tip.y + at.y - original.y)};
    }
    function floatingHere(name) {
        const state = jackGestureFor(name)?.lifecycle.parkedPose;
        return !!floatingJacks[name] && (!state || state.screen === deck.screen);
    }
    function plugRestingPosition(name) {
        const pose = plugFittedPose(jackGestureFor(name));
        if (pose) return Qt.point(pose.x, pose.y);
        // A temporary absence of geometry is not an invitation to return
        // to the last free parking spot.
        return patchSockets.hasFit(name) || !floatingHere(name) ? null
            : floatingJacks[name];
    }
    function plugEndpointVisible(name, originalVisible) {
        return plugDragLayer.grab?.housing.objectName === name
            || (patchSockets.hasFit(name) ? !!patchSockets.liveFit(name)
                : originalVisible || floatingHere(name));
    }
    function floatingHeadPresented(name) {
        const actual = jackGestureFor(name);
        return !!actual && CordGeometry.cordHeadPresented(cordsVisible,
            actual.speaker, plugDragLayer.owner?.housing.objectName === name);
    }
    function parkedPlugCanReceiveInput(name) {
        return patchSockets.hasFit(name) ? patchSockets.fitted(name)?.visible === true
            : floatingHere(name);
    }
    function jackParkingOffset(housing) {
        const point = housing ? plugRestingPosition(housing.objectName) : null;
        return point ? Qt.point(point.x - (deck.margins.left + housing.x),
                                point.y - (deck.dragScreenTop + housing.y)) : Qt.point(0, 0);
    }
    function parkPlug(gesture, position, offset, release) {
        const mount = gesture.housing;
        const origin = Qt.point(deck.margins.left + mount.x, deck.dragScreenTop + mount.y);
        const pose = release && !gesture.speaker
            ? gesture.lifecycle.bounds(release.tip, release.angle,
                30 * gesture.paintScale, (deck.jackHeadHeight + gesture.cordLength) * gesture.paintScale) : null;
        let x = pose?.x ?? (origin.x + offset.x), y = pose?.y ?? (origin.y + offset.y);
        const width = pose?.width ?? mount.width, height = pose?.height ?? mount.height;
        x = Math.max(8, Math.min(deck.screen.width - width - 8, x));
        y = Math.max(8, Math.min(deck.screen.height - height - 8, y));
        if (pose) gesture.lifecycle.park(Object.assign({}, release, {
            tip: Qt.point(release.tip.x + x - pose.x, release.tip.y + y - pose.y)
        }));
        return Qt.point(x, y);
    }

    component JackPlugDragArea: MediaDeckJackPullArea {
        id: jackGesture
        required property Item housing
        property Item fixedCollar: null
        property bool flipped: false
        property bool speaker: false
        property real sideRotation: 0
        property real paintScale: 1
        property int cordLength: 0
        property point mountAtPress
        property point tipAtPress
        property var sharedGrip: null
        MediaDeckCordGrip { id: localGrip }
        readonly property var lifecycle: sharedGrip ?? localGrip
        property bool canPark: false
        property bool hardwareInputAvailable: enabled
        property bool floating: false
        readonly property bool remotePark: !!deck.floatingJacks[housing.objectName]
        readonly property point parking: floating ? deck.jackParkingOffset(housing) : Qt.point(0, 0)
        readonly property int homeAngle: sideRotation || (flipped ? 180 : 0)
        readonly property var nativeInputHost: floating ? null
            : housing === mixerHangingSpeaker && deck.px6NativeHardware ? px6NativeHost.item
            : housing === recorderHangingSpeaker && deck.px7NativeHardware ? px7NativeHost.item : null
        readonly property point visualHomeTip: patchSockets.tipAt(
            nativeInputHost ? deck.outputSocketPoint(housing, 0, 0) ?? Qt.point(-1,-1)
                : Qt.point(deck.margins.left + housing.x, deck.dragScreenTop + housing.y),
            housing.width, housing.height, homeAngle)
        readonly property point homeSeat: nativeInputHost ? deck.outputSocketPoint(housing,
            sideRotation ? 5 * paintScale : housing.width / 2,
            sideRotation ? housing.height / 2 : flipped ? housing.height : 0) ?? Qt.point(-1,-1)
            : Qt.point(deck.margins.left + housing.x + (sideRotation ? 5 * paintScale : housing.width / 2),
                deck.dragScreenTop + housing.y + (sideRotation ? housing.height / 2 : flipped ? housing.height : 0))
        readonly property string fittingKind: speaker ? "speaker" : "cable"
        readonly property real neckDepth: (deck.jackHeadHeight - 1) * paintScale
        readonly property bool parked: canPark && deck.unpluggedJacks[housing.objectName] === true
        readonly property var currentDock: patchSockets.fitted(housing.objectName)


        function deckPosition(p) {
            const point = nativeInputHost ? nativeInputHost.pointOnOutput(p, deck.screen) : p;
            return (floating || nativeInputHost) && point
                ? Qt.point(point.x - deck.margins.left, point.y - deck.dragScreenTop) : point;
        }
        function platedSidecarHome(socket) {
            return socket && fixedCollar && !speaker && (housing === mixerTopJack
                || housing === recorderTopJack || deck.mixerSourcePlugItems.includes(housing)) ? visualHomeTip : null;
        }
        function nearHome(p) {
            if (!p) return false;
            const x = homeSeat.x - deck.margins.left;
            const y = homeSeat.y - deck.dragScreenTop;
            const capX = x + (sideRotation ? 22 * paintScale : 0);
            const capY = y + (sideRotation ? 0 : (flipped ? -1 : 1) * 21 * paintScale);
            return Math.min(Math.hypot(p.x - x, p.y - y), Math.hypot(p.x - capX, p.y - capY)) <= 12;
        }

        pointerSpace: floating ? fullScreenPlugPreview.contentItem
            : nativeInputHost ? nativeInputHost.accessoryHost : plugDragLayer
        pickupMinY: sideRotation !== 0 ? 0 : 6
        pickupAllowed: plugDragLayer.owner === null
        onPullArmed: {
            // The source owns input; the preview is ready before leaving it.
            mountAtPress = Qt.point(housing.x + parking.x, housing.y + parking.y);
            plugDragLayer.offset = Qt.point(0, 0);
            const dock = floating && currentDock?.visible ? currentDock : null;
            const loose = floating ? deck.plugParkedPose(jackGesture) : null;
            tipAtPress = dock ? patchSockets.fittedSeat(dock, paintScale, speaker)
                : loose?.tip ?? Qt.point(homeSeat.x + parking.x, homeSeat.y + parking.y);
            if (!lifecycle.begin({key: housing.objectName, screen: deck.screen, origin: pullOrigin,
                    tip: tipAtPress, angle: dock?.angle ?? loose?.angle ?? homeAngle}, patchSockets)) return;
            plugDragLayer.owner = jackGesture;
        }
        onPullMoved: delta => {
            if (!lifecycle.active || lifecycle.context.screen !== deck.screen) return;
            const dx = mountAtPress.x + delta.x - housing.x;
            const dy = mountAtPress.y + delta.y - housing.y;
            // Preview the magnet only; moving away resumes raw pointer motion.
            const p = deckPosition(Qt.point(pullOrigin.x + delta.x, pullOrigin.y + delta.y));
            if (!p) return;
            const homeRow = patchSockets.current(deck.patchSocketId(housing));
            const homeBlocked = !!homeRow && !!patchSockets.reservedBy(homeRow.id)
                && patchSockets.reservedBy(homeRow.id) !== housing.objectName;
            const pointer = Qt.point(p.x + deck.margins.left, p.y + deck.dragScreenTop);
            const rigidTip = Qt.point(tipAtPress.x + delta.x, tipAtPress.y + delta.y);
            const state = lifecycle.sample(delta, pointer, {
                depth: neckDepth, rigidTip: speaker ? rigidTip : null,
                home: homeRow, kind: fittingKind, canFit: canPark
            });
            const approachAngle = state.angle, contact = state.contact;
            const atHome = !homeBlocked
                && (Math.hypot(dx, dy) <= 12 || nearHome(p) || (homeRow?.visible
                    && patchSockets.proximity(homeRow, contact, contact) <= 12));
            const candidate = patchSockets.grabCandidate(housing.objectName, contact, 14, fittingKind, canPark && !atHome);
            const seatedSocket = candidate ?? (canPark && atHome ? homeRow : null);
            const physicalHome = platedSidecarHome(seatedSocket);
            lifecycle.aim({point: pointer, rigidTip: speaker ? rigidTip : null, depth: neckDepth,
                candidate, angle: approachAngle, seatedAngle: seatedSocket?.angle,
                seatTip: candidate ? patchSockets.fittedSeat(candidate, paintScale, speaker)
                    : seatedSocket ? (physicalHome || (speaker && housing === hifiSpeaker ? homeSeat : seatedSocket.point)) : null});
            plugDragLayer.offset = canPark && atHome ? Qt.point(0, 0) : Qt.point(dx, dy);
        }
        onPullEnded: (position, dropped) => {
            if (plugDragLayer.owner !== jackGesture) return;
            const offset = plugDragLayer.offset;
            const release = lifecycle.finish(housing.objectName, deck.screen, dropped);
            const target = release?.candidate;
            plugDragLayer.owner = null;
            if (!release || !canPark) return;
            const local = deckPosition(position);
            if (!local) return;
            const name = housing.objectName;
            const occupant = patchSockets.reservedBy(deck.patchSocketId(housing));
            const seated = !target && (!occupant || occupant === name)
                && (Math.hypot(offset.x, offset.y) <= 12 || nearHome(local));
            const fitted = target && patchSockets.attach(name,target.id,fittingKind);
            if (!fitted) patchSockets.detach(name);
            deck.setJackUnplugged(name,!seated,seated ? null : deck.parkPlug(jackGesture,local,offset,release));
            if (housing === mixerHangingSpeaker && !seated) receiverReplayPatch.unplugRecorderInput();
        }
    }

    Item {
        id: plugDragLayer
        objectName: "mediaDeckJackPullPreview"
        anchors.fill: parent
        enabled: false
        property JackPlugDragArea owner: null
        readonly property JackPlugDragArea grab: owner?.pulled ? owner : null
        property point offset: Qt.point(0, 0)
        readonly property var magnet: owner?.lifecycle.candidate ?? null
        readonly property point aimTip: owner?.lifecycle.tip ?? Qt.point(0, 0)
        readonly property real paintAngle: owner?.lifecycle.angle ?? 0
        readonly property var preview: fullScreenPlugPreview
    }

    // A mounted speaker has no visible male shaft. Leave just a small
    // dark shoulder at the real metal edge, then its housing neck. The
    // overlay is clipped on the outward side even before release.
    component FittedSpeakerShoulder: Item {
        objectName: "mediaDeckFittedSpeakerShoulder"
        width: Math.min(13, parent.width * 0.42)
        x: (parent.width - width) / 2
        y: 0
        height: 2.5
        z: -1
        clip: true
        Rectangle {
            anchors.fill: parent
            radius: .7
            color: "#685c6c"
            border.color: "#493d4d"
            border.width: .5
        }
    }

    // Match the visible neck and grille without capturing adjacent controls.
    component SpeakerInputMask: Region {
        required property Item module
        property bool activeHere: true
        intersection: Intersection.Combine
        x: module.x + 2
        y: module.y + 7
        width: activeHere && module.hitArea.enabled ? Math.max(0, module.width - 4) : 0
        height: Math.max(0, module.height - 9)
        Region {
            x: module.x + Math.ceil(module.width * 0.17)
            y: module.y
            width: activeHere && module.hitArea.enabled ? Math.floor(module.width * 0.66) : 0
            height: 7
            intersection: Intersection.Combine
        }
    }

    component FloatingPlugInputRegion: Region {
        required property int slot
        readonly property string name: fullScreenPlugPreview.parkedNames[slot] ?? ""
        readonly property var original: name ? deck.jackGestureFor(name) : null
        readonly property point position: deck.plugRestingPosition(name) ?? Qt.point(0,0)
        readonly property var pose: deck.plugFittedPose(original) ?? deck.plugParkedPose(original)
        readonly property bool exposed: !!original && deck.parkedPlugCanReceiveInput(name)
        readonly property bool acceptsInput: exposed && deck.menuOpen && deck.floatingHeadPresented(name)
        x: Math.floor(position.x)
        y: Math.floor(position.y)
        width: !acceptsInput ? 0 : pose ? Math.ceil(pose.width)
            : Math.ceil(original.sideRotation || original.speaker ? original.housing.width : 30 * original.paintScale)
        height: !acceptsInput ? 0 : pose ? Math.ceil(pose.height) : Math.ceil(original.housing.height)
        intersection: Intersection.Combine
    }

    MediaDeckOpticalTakePort {
        id: opticalTakePort
        peer: managedOptical.peer
        onSeatResolved: (disc, accepted) => deck.finishOpticalDiscDrop(disc,accepted)
        onEjectResolved: (disc, accepted) => deck.finishOpticalEject(disc,accepted)
    }
    function hasOpticalTakeOrigin(disc) {
        return !!disc?.ref && !!disc?.identity && !!disc.artwork
            && (ejectedTakeDisc.windows.some(source => source.disc === disc) || ejectedOpticalDisc.disc === disc)
            && opticalSpindle.fitsPortableDiameter(disc.diameter);
    }
    function canSeatOpticalTake(disc) {
        return hasOpticalTakeOrigin(disc) && managedOptical.ready
            && !opticalTakePort.media && !opticalTakePort.busy && !tinyVideo.media
            && !opticalTransport.seat && !opticalTransport.pending && !opticalTransport.ejecting
            && opticalMpd.snapshot?.opticalTakeReady === true;
    }
    // Only a completed release can create this request. An unavailable
    // service is not a reason to claim the source or start another route.
    property var opticalAudioIntent: null
    function canOfferOpticalAudio(disc) {
        if (!disc || (!menuOpen && !opticalDetached) || !opticalOpen || !opticalMotion.ready || opticalBlankDisc
                || opticalEjectStage || tinyVideo.media || tinyVideo.starting
                || opticalTakePort.media || opticalTakePort.busy || opticalTransport.seat
                || opticalTransport.pending || opticalTransport.ejecting
                || managedOptical.state === "existing-unverified") return false;
        return disc.shelfSource ? shelfCatalogDiscValid(disc)
            : disc.kind === "take" ? hasOpticalTakeOrigin(disc)
            : disc.kind === "library" && (disc.queueId
                ? canSeatOpticalLibrary(disc) && opticalMpd.opticalLoadedMatches(disc)
                : sameOpticalCatalogCandidate(disc) || shelfCatalogDiscValid(disc));
    }
    readonly property bool seatedPlayReadyCue: {
        if (!menuOpen || (opticalOpen && opticalBlankDisc) || opticalAudioIntent
                || opticalEjectStage || opticalDiscPickup.landing || opticalDiscPickup.awaitingSeat
                || opticalTransport.pending || opticalTransport.ejecting)
            return false;
        if (opticalTakePort.media) return opticalTakePort.state === "stop" && opticalTakePort.canRun("play");
        if (tinyVideo.selected) return !tinyVideo.paused && tinyVideo.canRun("play");
        if (weatherBrowserVisible || transportMode !== "mpd")
            return false;
        if (opticalTransportFocus) {
            // The catalog transport reserves its command slot even for snapshots.
            // A read-only poll must not interrupt the exact verified seat's lamp.
            const observing = opticalMpd.activeRequest?.action === "snapshot" && !opticalMpd.busy
                && !opticalMpd.queuedIntent;
            return opticalMpd.snapshot?.session?.observed === true
                && ["stop","unloaded"].includes(opticalMpd.playbackState)
                && (opticalTransport.canRun("play") || (observing && opticalMpd.opticalLoadedMatches(opticalTransport.seat)));
        }
        // Tape A is a playable local cue only when its artwork is driven by
        // the same bound owner and the selected item still has a queue ticket.
        // A folder-only cartridge in another bay cannot satisfy this proof.
        const bay = loadedMp3Cassette.item;
        const player = playbackController;
        return !!bay?.visible && !bay.lidOpen && bay.lidClosed && !!bay.media
            && !tapeAPlaybackBlocked && !cassetteEjectPlan && !pendingLoadController
            && !deckQueueOpen && !libraryFavoritesView && !libraryUpdateRunning
            && player === cassetteOwner && player.permittedRoute && !player.errorText
            && !player.busy && !player.queuedIntent
            && (!player.activeRequest || player.activeRequest.action === "snapshot")
            && player.snapshot?.session?.observed === true
            && ["stop","unloaded"].includes(player.playbackState)
            && player.playTarget(player.snapshot)?.source === "local-mpd";
    }
    function opticalAudioReady(disc) {
        if (disc.shelfSource) return shelfCatalogDiscValid(disc) && managedOptical.ready
            && opticalMpd.snapshot?.opticalTakeReady === true;
        if (disc.kind === "take") return canSeatOpticalTake(disc);
        return canSeatOpticalLibrary(disc) && (!disc.queueId || opticalMpd.opticalLoadedMatches(disc));
    }
    function commitOpticalAudioDrop(disc, source) {
        if (!opticalAudioReady(disc)) return false;
        if (disc.kind === "take" || disc.shelfSource) {
            if (!source || source.disc !== disc || !opticalTakePort.invoke("seat",disc)) return false;
            opticalDiscPickup.awaitingSeat = true;
            return true;
        }
        // arm custody before seatTrack flips pending/canSeat; those
        // synchronous bindings must not drop the exact portable source.
        const prior=opticalDiscPickup.awaitingSeat;
        if (source) {
            if (source.disc!==disc || opticalTransferOrigin!==source) return false;
            awaitingParkedLibrary=disc;
            opticalDiscPickup.awaitingSeat=true;
        }
        if (!opticalTransport.seatTrack(disc.ref,disc.title,disc.queueId ?? "",disc.coverPng ?? "",disc.shelfSource ?? null)) {
            if (source) {
                awaitingParkedLibrary=null;
                opticalDiscPickup.awaitingSeat=prior;
            }
            return false;
        }
        if (!source) opticalDiscPickup.awaitingSeat=false;
        return true;
    }
    function requestOpticalAudioDrop(disc, source, verifiedShelf=false) {
        if (opticalAudioIntent || shelfCdAdmission || !canOfferOpticalAudio(disc)) return false;
        if (disc.shelfSource && !verifiedShelf) {
            if (!source || source.disc!==disc) return false;
            shelfCdAdmission={disc,source};
            opticalDiscPickup.awaitingSeat=true;
            shelfCdRecheck.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/shelf_media_source.py"),
                "cd-recheck",disc.shelfSource.path,disc.shelfSource.folder,disc.shelfSource.identity]);
            return true;
        }
        if (commitOpticalAudioDrop(disc,source)) return true;
        if (disc.queueId) return false; // never replace a parked lease with a new owner
        opticalAudioIntent = {disc,source,folder:managedOptical.musicFolder,
            peer:managedOptical.peer,started:false,ticks:0};
        opticalDiscPickup.pendingMedia = disc;
        opticalDiscPickup.awaitingSeat = true;
        opticalTransport.notice = "PREPARING OPTICAL / NO AUTOPLAY";
        serviceOpticalAudioDrop();
        return true;
    }
    function cancelOpticalAudioDrop(message) {
        const intent = opticalAudioIntent;
        if (!intent) return;
        opticalAudioIntent = null;
        opticalDiscPickup.pendingMedia = null;
        finishOpticalDiscDrop(intent.disc,false);
        opticalTransport.notice = message;
    }
    function serviceOpticalAudioDrop() {
        const intent = opticalAudioIntent;
        if (!intent) return;
        if ((intent.source && (opticalTransferOrigin !== intent.source || intent.source.disc !== intent.disc))
                || (!intent.disc.shelfSource && intent.disc.kind !== "take" && intent.folder !== managedOptical.musicFolder)
                || !canOfferOpticalAudio(intent.disc)
                || (intent.peer && managedOptical.peer !== intent.peer)) {
            cancelOpticalAudioDrop("DISC RETURNED / OPTICAL SOURCE CHANGED");
            return;
        }
        if (!intent.peer && managedOptical.ready) intent.peer = managedOptical.peer;
        if (++intent.ticks > 110) {
            cancelOpticalAudioDrop("DISC RETURNED / OPTICAL NOT READY");
            return;
        }
        if (commitOpticalAudioDrop(intent.disc,intent.source)) {
            opticalAudioIntent = null;
            opticalDiscPickup.pendingMedia = null;
            return;
        }
        if (!intent.started && !managedOptical.ready && managedOptical.canStart) {
            intent.started = managedOptical.run(true);
            if (intent.started) opticalOwnerProbed = true;
        } else if (intent.started && !managedOptical.starting && !managedOptical.ready) {
            cancelOpticalAudioDrop("DISC RETURNED / OPTICAL COULD NOT PREPARE");
        }
    }
    Timer {
        interval: 120; repeat: true
        running: !!deck.opticalAudioIntent
        onTriggered: deck.serviceOpticalAudioDrop()
    }
    // Mechanical custody only: this receipt has no playback or file owner.
    property var opticalBlankDisc: null
    function canSeatOpticalBlankDisc(disc) {
        return MediaFormats.isBlankDiscKind(disc?.kind) && disc.identity === "stock:" + disc.kind
            && disc.ref === "" && disc.number === 0 && !!disc.artwork
            && (ejectedTakeDisc.windows.some(source => source.disc === disc) || ejectedOpticalDisc.disc === disc)
            && !opticalBlankDisc && !tinyVideo.media && !tinyVideo.starting
            && !opticalTakePort.media && !opticalTakePort.busy && !opticalTransport.seat
            && !opticalTransport.pending && !opticalTransport.ejecting
            && (disc.kind === "voice-o-graph" ? opticalSpindle.fitsVoicePostcard(disc.diameter)
                : opticalSpindle.fitsPortableDiameter(disc.diameter));
    }
    property var awaitingParkedLibrary: null
    property var opticalTransferOrigin: null
    property var opticalEjectStage: null
    readonly property var parkedOpticalReceipt: ejectedTakeDisc.latestOpticalEject ?? ejectedOpticalDisc.disc
    property var shelfMediaPortOwner: null
    readonly property var shelfTopPacket: shelfMediaPortOwner?.topMediaPacket ?? null
    function shelfCatalogDiscValid(disc) {
        const file=disc?.shelfSource;
        return !!file?.uri && shelfFileRefValid(disc) && ownsShelfLooseDisc(disc)
            && opticalSpindle.fitsPortableDiameter(disc.diameter);
    }
    function shelfFileRefValid(disc) {
        return disc?.ref?.id===disc?.shelfSource?.name
            && disc.shelfSource.path===disc.shelfSource.folder+"/"+disc.shelfSource.name
            && ownedMpd.isOpticalTrack(disc.ref);
    }
    function ownsShelfLooseDisc(disc) {
        return ejectedTakeDisc.windows.some(surface=>surface.disc===disc && surface.parkedOutput===screen)
            || ejectedOpticalDisc.disc===disc && ejectedOpticalDisc.parkedOutput===screen;
    }
    function setOutShelfCd(file, port) {
        const d=physicalDiscFullDiameter;
        if (!file || !/\.mp3$/i.test(file.name) || !/^[0-9]+(?::[0-9]+){4}$/.test(file.identity)
                || !port?.visible || port.screen!==screen || shelfTopPacket || opticalTransport.seat?.shelfSource?.identity===file.identity
                || opticalTakePort.media?.shelfSource?.identity===file.identity
                || ejectedTakeDisc.outOfStack.some(disc=>disc.shelfSource?.identity===file.identity)
                || !Number.isFinite(d)) return false;
        const exact=Object.freeze({kind:"library",name:file.name,title:file.name,caption:file.name,
            ref:Object.freeze({source:"local-mpd",kind:"track",id:file.name}),folder:file.folder,
            shelfSource:Object.freeze(file),identity:file.identity,
            artwork:Qt.resolvedUrl("../assets/media/mp3-apollo-disc.svg"),diameter:d,coverPng:file.coverPng||""});
        return ejectedTakeDisc.issueShelfMedia(exact,port,ShelfTop.ejectPosition(port,d,d));
    }
    function setOutShelfFile(file, port) {
        if (file?.kind!=="shelf-file" || typeof file.uri!=="string" || !file.uri.startsWith("file:///")
                || !/^[0-9]+(?::[0-9]+){4}$/.test(file.identity ?? "")
                || !Number.isSafeInteger(file.bytes) || file.bytes<0 || !port?.visible || port.screen!==screen
                || shelfTopPacket) return "SELECT AN EXACT FILE / CLEAR THE SHELF SLOT";
        const ext=MediaFormats.extension(file.name);
        const format=MediaFormats.formatFor(file.name);
        const art=MediaFormats.artworkName(format) || (ext==="aea" ? "atrac1-apollo-minidisc" : "");
        // Format artwork is a recognized drawing, never an admission credential.
        // Declared diameter is frozen when the new passive carrier is issued.
        const preferredDiameter=format==="opus" ? physicalDiscFullDiameter*152.4/120
            : format==="wav" || format==="aac" || ext==="aea" || !art
                ? physicalDiscFullDiameter*2/3 : physicalDiscFullDiameter;
        // This is a newly issued file carrier, not a disc already in flight.
        // Fit the available slot without requiring that a device can read it.
        const d=Math.min(preferredDiameter,port.aperture,port.point.y-18);
        const home=d>=32 ? ShelfTop.ejectPosition(port,d,d) : null;
        if (!home) return "MAKE ROOM ABOVE THE SHELF SLOT TO SET OUT THIS FILE";
        const exact=Object.freeze({kind:"shelf-file",name:file.name,caption:file.name,
            extension:ext, fileSizeBytes:file.bytes, shelfFile:Object.freeze(file),
            identity:file.identity, diameter:d, artwork:art ? Qt.resolvedUrl("../assets/media/"+art+".svg") : ""});
        return ejectedTakeDisc.issueShelfMedia(exact,port,home)
            ? "FILE SET OUT / ORIGINAL UNCHANGED" : "MOVE THE EXISTING LOOSE MEDIA CLEAR OF THE MOUTH";
    }
    function setOutShelfCassette(proof, port) {
        if (!proof || !/^[0-9]+:[0-9]+$/.test(proof.identity ?? "") || !port?.visible
                || port.screen!==screen || shelfTopPacket) return "FOLDER OR SHELF SLOT NOT AVAILABLE";
        if (px7LooseTape.token || px7LooseTape.transferring || px7LooseTape.receiving)
            return "PUT AWAY THE LOOSE CASSETTE FIRST";
        // A newly issued Shelf tape should fit both Tape A and the real
        // speaker-limited PX-7 mouth. An existing receipt is never resized.
        const tapeAScale=loadedMp3Cassette.item?.fitScale
            ?? Math.min(loadedMp3Cassette.width/280,loadedMp3Cassette.height/165);
        const commonScale=(recorderTapeRightLimit-recorderTapeMinimumLeft)/PhysicalCassette.front.width;
        const scale=commonScale>0 ? Math.min(tapeAScale,commonScale) : tapeAScale;
        const preview=PhysicalCassette.preview(proof.folder,scale);
        const home=preview ? ShelfTop.ejectPosition(port,preview.width,preview.height) : null;
        if (!home) return "MAKE ROOM ABOVE THE SHELF SLOT FOR A FULL CASSETTE";
        const tape=PhysicalCassette.issue(proof.folder,scale,proof.identity,proof.desktopIdentity ?? "");
        return tape && px7LooseTape.park(tape,Qt.point(home.x,home.y),Qt.point(home.x,port.point.y),port.point.y)
            ? "CASSETTE SET OUT / DRAG TO AN OPEN BAY" : "CASSETTE COULD NOT BE SET OUT";
    }
    function returnShelfMedia(packet,port,position) {
        const exact=packet?.media;
        if (packet!==shelfTopPacket || !port?.visible || port.screen!==screen || !position || !exact) return false;
        if (packet.kind==="tape")
            return px7LooseTape.park(exact,Qt.point(position.x,position.y),Qt.point(position.x,port.point.y-exact.height*.15));
        if (packet.kind==="cd") return ejectedTakeDisc.issueShelfMedia(exact,port,position);
        return false;
    }
    property var shelfCdAdmission: null
    Process {
        id:shelfCdRecheck
        stdout:StdioCollector {id:shelfCdChecked}
        onExited: code => {
            const exact=deck.shelfCdAdmission;
            deck.shelfCdAdmission=null;
            if (!exact) return;
            let result=null;
            try {if (code===0) result=JSON.parse(shelfCdChecked.text);} catch (_) {}
            if (result?.identity !== exact.disc.shelfSource.identity || exact.source.disc!==exact.disc
                    || deck.opticalTransferOrigin!==exact.source
                    || !deck.requestOpticalAudioDrop(exact.disc,exact.source,true)) {
                deck.finishOpticalDiscDrop(exact.disc,false);
                opticalTransport.notice="DISC RETURNED / SHELF MP3 CHANGED OR OPTICAL BUSY";
            }
        }
    }
    function setOutShelfDvd(request) {
        if (!request || typeof request.finish !== "function") return false;
        if (shelfDvdInspect.running || !ejectedOpticalDisc.empty || tinyVideo.media?.path === request.path
                || ejectedTakeDisc.outOfStack.some(disc=>disc.video?.path===request.path)) {
            request.finish(false,"AN OPTICAL DISC IS ALREADY OUT OR THIS DVD IS SEATED");
            return false;
        }
        if (!screen || request.output !== screen) {
            request.finish(false,"SHELF AND OPTICAL MUST SHARE AN OUTPUT");
            return false;
        }
        if (!/^\//.test(request.path) || !Number.isSafeInteger(request.bytes) || request.bytes < 12
                || !/^-?[0-9]+(\.[0-9]{1,9})?$/.test(request.modifiedExact ?? "")
                || !Array.isArray(request.identity) || request.identity.length!==2
                || !Array.isArray(request.folderIdentity) || request.folderIdentity.length!==2
                || !request.identity.concat(request.folderIdentity).every(value=>/^[0-9]+$/.test(value))
                || !request.stillSelected?.() || !Number.isFinite(request.edge+request.top)) {
            request.finish(false,"LOCAL MP4 UNAVAILABLE"); return false;
        }
        shelfDvdInspect.request = request;
        shelfDvdInspect.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/hifi_choose_video.py"),
            "--inspect-shelf-exact",request.path,request.folder,String(request.bytes),request.modifiedExact,
            String(request.identity[0]),String(request.identity[1]),
            String(request.folderIdentity[0]),String(request.folderIdentity[1])]);
        return true;
    }
    Process {
        id: shelfDvdInspect
        property var request: null
        stdout: StdioCollector { id: shelfDvdBytes }
        onExited: code => {
            const request = shelfDvdInspect.request;
            shelfDvdInspect.request = null;
            if (!request) return;
            let media = null;
            if (code === 0) { try { media = JSON.parse(shelfDvdBytes.text); } catch (_) {} }
            if (!request.stillSelected?.() || !tinyVideo.valid(media) || media.path !== request.path) {
                request.finish(false,"LOCAL MP4 UNAVAILABLE OR CHANGED"); return;
            }
            if (!ejectedOpticalDisc.empty || !screen || screen !== request.output || tinyVideo.media?.path === media.path
                    || ejectedTakeDisc.outOfStack.some(disc=>disc.video?.path===media.path)) {
                request.finish(false,"CLEAR THE OPTICAL DISC AREA"); return;
            }
            const d = physicalDiscFullDiameter;
            if (!Number.isFinite(d) || d < 32 || d+8 > screen.width || d+8 > screen.height) {
                request.finish(false,"NOT ENOUGH ROOM TO SET OUT A DVD"); return;
            }
            const spaceAboveShelf = request.top >= d + 16;
            if (!spaceAboveShelf && request.edge < d + 16) {
                request.finish(false,"MAKE ROOM BESIDE SHELF TO SET OUT DVD"); return;
            }
            const x = Math.max(4, Math.min(screen.width-d-4,
                spaceAboveShelf ? request.edge+18 : request.edge-d-12));
            const y = Math.max(4, Math.min(screen.height-d-4,
                spaceAboveShelf ? request.top-d-12 : request.top+20));
            const placed = ejectedOpticalDisc.launchOptical(Object.freeze({kind:"dvd",
                name:media.name, fileSizeBytes:media.fileSizeBytes, coverPng:media.coverPng, video:Object.freeze(media)}),
                {output:screen, diameter:d, fromX:x, toX:x, y:y});
            request.finish(placed,placed ? "DRAG DVD TO OPTICAL" : "DVD COULD NOT BE SET OUT");
        }
    }
    function resetOpticalDiscPreview() {
        if (opticalTransferOrigin) opticalTransferOrigin.inDiscTransfer = false;
        opticalTransferOrigin = null;
        opticalDiscPickup.externalHover = false;
        opticalDiscPickup.externalMedia = null;
    }
    function finishOpticalDiscDrop(disc, accepted) {
        if (accepted) {
            opticalTransferOrigin?.retireExact(disc);
            if (issuedOpticalCatalogDisc===disc) issuedOpticalCatalogDisc=null;
        }
        resetOpticalDiscPreview();
        opticalDiscPickup.awaitingSeat = false;
    }
    function canDropOpticalDisc(disc) {
        if (opticalBlankDisc) return false;
        if (MediaFormats.isBlankDiscKind(disc?.kind)) return canSeatOpticalBlankDisc(disc);
        if (disc?.kind === "take" || disc?.kind === "library") return canOfferOpticalAudio(disc);
        return disc?.kind === "dvd" && tinyVideo.deckOpen && !tinyVideo.media && !tinyVideo.starting
            && tinyVideo.valid(disc.video);
    }
    function opticalPointOnOutput(x, y) {
        if (!screen || !opticalHousing) return null;
        const native = opticalNativeHost.item;
        if (opticalDetached) {
            if (!native?.hasExactOriginOn(screen)) return null;
            return native.pointOnOutput(opticalHousing.mapToItem(native.accessoryHost,x,y),screen);
        }
        const p = opticalHousing.mapToItem(contentItem,x,y);
        return Qt.point(margins.left+p.x,dragScreenTop+p.y);
    }
    readonly property bool opticalCartridgeReady: menuOpen && opticalOpen && opticalMotion.ready
        && !opticalDetached && opticalSourceCartridge.openingWidth >= 32 && !!screen
    property var opticalCartridgePacket: null // inserted bare CD or DataPlay
    property var opticalCartridgeStaged: null
    property var opticalCartridgeInserting: null
    property var opticalCassetteMagazine: Object.freeze([])
    property int opticalCassetteIndex: 0
    readonly property int opticalCassetteLimit: 8
    readonly property var opticalCassetteSelected: opticalCassetteMagazine[opticalCassetteIndex] ?? null
    readonly property var opticalCartridgeDisplayed: opticalCartridgePacket ?? opticalCassetteSelected
    readonly property string opticalCartridgeActionLabel: opticalCartridgeStaged
        ? (opticalCartridgeInserting ? "LOADING " : "MIDDLE TO LOAD / RIGHT TO EJECT // ") + opticalCartridgeStaged.label
        : opticalCartridgePacket ? opticalCartridgePacket.label + " / RIGHT TO EJECT"
        : opticalCassetteSelected ? (opticalCassetteIndex+1)+"/"+opticalCassetteMagazine.length+" "+opticalCassetteSelected.label
            + (opticalCassetteMagazine.length>1 ? " / LEFT NEXT" : " / RIGHT EJECT") : ""
    function opticalCanStageCartridge(width,height) {
        const p=opticalCartridgeMouth();
        return p && !opticalCartridgeStaged && !opticalCartridgePacket && !opticalCartridgeInserting
            && Number.isFinite(height) && height>0 && opticalSourceCartridge.acceptsWidth(width)
            && p.x-width/2>=0 && p.x+width/2<=screen.width
            && p.y+opticalSourceCartridge.height+7+height<=screen.height;
    }
    function stageOpticalCartridge(packet) {
        if (!packet?.media || (packet.kind === "tape" && ![1,3].includes(packet.feedTurns))
                || !opticalCanStageCartridge(opticalSourceCartridge.feedWidth(packet),
                                             opticalSourceCartridge.feedHeight(packet))) return false;
        if (packet.kind==="tape" && (opticalCassetteMagazine.length>=opticalCassetteLimit
                || opticalCassetteMagazine.some(t=>t.media.id===packet.media.id || t.media.folder===packet.media.folder))) return false;
        opticalCartridgeStaged=Object.freeze(packet);
        return true;
    }
    function insertOpticalCartridge(exact) {
        if (!opticalCartridgeReady || opticalCartridgePacket || opticalCartridgeInserting || exact!==opticalCartridgeStaged)
            return false;
        if (exact.kind==="tape") {
            if (opticalCassetteMagazine.length>=opticalCassetteLimit || opticalInsertProof.running) return false;
            opticalInsertProof.packet=exact;
            opticalInsertProof.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/hifi_choose_directory.py"),
                "--verify-existing-identity",exact.media.folder]);
        } else startOpticalCartridgeInsertion(exact);
        return true;
    }
    function startOpticalCartridgeInsertion(exact) {
        if (!opticalCartridgeReady || opticalCartridgePacket || opticalCartridgeInserting || exact!==opticalCartridgeStaged)
            return;
        opticalCartridgeInserting=exact;
        opticalInsertMotion.restart();
    }
    function cycleOpticalCassette(exact) {
        if (!opticalCartridgeStaged && !opticalCartridgePacket && exact===opticalCassetteSelected
                && opticalCassetteMagazine.length>1)
            opticalCassetteIndex=(opticalCassetteIndex+1)%opticalCassetteMagazine.length;
    }
    Process {
        id:opticalInsertProof
        property var packet:null
        stdout:StdioCollector { id:opticalVerifiedFolder }
        onExited: code => {
            const exact=packet;
            packet=null;
            if (exact!==deck.opticalCartridgeStaged) return;
            let proof=null;
            try { if (code===0) proof=JSON.parse(opticalVerifiedFolder.text); } catch (_) {}
            if (proof?.version===1 && proof.folder===exact.media.folder && proof.identity===exact.folderIdentity)
                deck.startOpticalCartridgeInsertion(exact);
            else opticalTakePort.notice="CASSETTE FOLDER UNAVAILABLE / NOT LOADED";
        }
    }
    Timer {
        id:opticalInsertMotion
        interval:180
        onTriggered: {
            const exact=deck.opticalCartridgeInserting;
            if (exact && exact===deck.opticalCartridgeStaged && deck.opticalCartridgeReady
                    && !deck.opticalCartridgePacket) {
                if (exact.kind==="tape") {
                    deck.opticalCassetteIndex=deck.opticalCassetteMagazine.length;
                    deck.opticalCassetteMagazine=Object.freeze(deck.opticalCassetteMagazine.concat([exact]));
                } else deck.opticalCartridgePacket=exact;
                deck.opticalCartridgeStaged=null;
            }
            deck.opticalCartridgeInserting=null;
        }
    }
    property var opticalCartridgeCdHover: null
    readonly property var opticalCartridgeDisc: opticalCartridgePacket?.kind === "cd"
        ? opticalCartridgePacket.media : null
    onOpticalCartridgeReadyChanged: if (!opticalCartridgeReady) {
        opticalCartridgeCdHover=null;
        if (bayCassettePreview?.which==="OPTICAL") retireCassettePreview();
    }
    function opticalCartridgeMouth() {
        if (!opticalCartridgeReady) return null;
        const p = opticalSourceCartridge.mouthCenter;
        return Qt.point(p.x + margins.left,p.y + dragScreenTop);
    }
    function opticalCartridgeCdLabel(disc) {
        if (!disc || !disc.identity || !disc.artwork) return "";
        if (["mini-cdr","data-cdr"].includes(disc.kind) && !disc.ref && disc.number===0
                && disc.identity==="stock:"+disc.kind)
            return disc.kind==="mini-cdr" ? "BLANK MINI CD-R" : "BLANK DATA CD-R";
        if (disc.kind==="take" && disc.ref && sideRecorderCapture.savedTakes.includes(disc.ref)
                && sideRecorderCapture.savedTakeIdentities?.[disc.ref]===disc.identity)
            return disc.caption || "RECORDED MINI CD";
        return "";
    }
    function opticalCartridgeCdCandidate(source,disc,pointer) {
        const mouth=opticalCartridgeMouth();
        if (!mouth || opticalCartridgePacket || opticalCartridgeStaged || bayCassetteAdmission?.target?.which==="OPTICAL"
                || source.disc!==disc || source.parkedOutput!==screen || pointer.x<0 || pointer.y<0) return null;
        const d=source.parkedRect.width, offset=source.discGrabOffset;
        const label=opticalCartridgeCdLabel(disc);
        if (!label || Math.abs(d-disc.diameter)>.01 || !opticalSourceCartridge.aligns(
                pointer.x-offset.x,pointer.y-offset.y,d,mouth.x,mouth.y)) return null;
        return {kind:"cd",media:disc,diameter:d,label,blank:!disc.ref};
    }
    function offerOpticalCartridgeCd(source,disc,pointer,release) {
        const candidate=opticalCartridgeCdCandidate(source,disc,pointer);
        opticalCartridgeCdHover=candidate && !release ? {source,packet:candidate} : null;
        if (!candidate) return false;
        // The exact release geometry is authoritative; a tight throat can
        // be reached between motion samples. Never trust a stale hover.
        if (release && !source.retireExact(disc)) return false;
        // Lower intake is an independent read-only source. It never
        // prepares, cues, seats, plays, or changes the top spindle/player.
        if (opticalTransferOrigin===source && opticalDiscPickup.externalHover
                && !opticalDiscPickup.landing && !opticalDiscPickup.awaitingSeat && !opticalAudioIntent)
            resetOpticalDiscPreview();
        if (release) opticalCartridgePacket=Object.freeze(candidate);
        return true;
    }
    function ejectOpticalCartridge(exact) {
        const mouth=opticalCartridgeMouth();
        const staged=!!exact && exact===opticalCartridgeStaged;
        const selected=!!exact && !opticalCartridgeStaged && !opticalCartridgePacket && exact===opticalCassetteSelected;
        if (!mouth || !exact || opticalCartridgeInserting || (!staged && !selected && exact!==opticalCartridgePacket)) return false;
        const out=Qt.point(mouth.x,mouth.y+opticalSourceCartridge.height+7);
        if (exact.kind==="cd") {
            if (!ejectedTakeDisc.returnCartridge(exact,opticalDiscPileMouth())) return false;
        } else if (exact.kind==="tape") {
            const tape=exact.media;
            const turn=opticalSourceCartridge.feedTurns(exact);
            const w=opticalSourceCartridge.feedWidth(exact);
            const from=Qt.point(out.x-w/2, turn ? out.y-7
                : staged ? mouth.y+opticalSourceCartridge.height-tape.height*.22 : mouth.y-tape.height+5);
            const to=Qt.point(from.x,out.y);
            if (!px7LooseTape.park(tape,to,from,-1,turn)) return false;
        } else if (exact.kind==="dataplay") {
            if (!px7MiniDisc.returnOptical(exact.media,mouth,out.y,staged ? mouth.y+opticalSourceCartridge.height-exact.media.height*.22 : undefined)) return false;
        } else return false;
        if (staged) opticalCartridgeStaged=null;
        else if (selected) {
            opticalCassetteMagazine=Object.freeze(opticalCassetteMagazine.filter(item=>item!==exact));
            opticalCassetteIndex=Math.max(0,Math.min(opticalCassetteIndex,opticalCassetteMagazine.length-1));
        } else opticalCartridgePacket=null;
        return true;
    }
    function updateOpticalDiscHover(source, disc, pointer, release) {
        if (opticalDiscPickup.landing || opticalDiscPickup.awaitingSeat || opticalEjectStage) return;
        const wasCaptured = opticalDiscPickup.externalHover && opticalDiscPickup.externalMedia === disc
            && opticalTransferOrigin === source;
        if (!disc || source.disc !== disc || (!menuOpen && !opticalDetached) || !opticalOpen || !opticalMotion.ready || source.parkedOutput !== screen) {
            resetOpticalDiscPreview();
            return;
        }
        const well = opticalPointOnOutput(opticalDiscPickup.well.x,opticalDiscPickup.well.y);
        const center = OpticalDropGeometry.carriedCenter(pointer,source.discGrabOffset,source.parkedRect,screen);
        // Match the hole of the carried disc, not the pixel the user grabbed.
        // Keep the original physical admission radius and preview hysteresis.
        const radius = MediaFormats.isBlankDiscKind(disc.kind)
            ? Math.max(7,opticalSpindle.centerPinDiameter) + (wasCaptured ? 4 : 0)
            : opticalDiscPickup.snapRadius + (wasCaptured ? 4 : 0);
        const aligned = OpticalDropGeometry.withinSpindle(well,center,radius);
        if (!aligned || !canDropOpticalDisc(disc)) {
            resetOpticalDiscPreview();
            if (release && aligned)
                opticalTakePort.notice = disc.kind==="shelf-file" ? "VERIFY THIS FILE AS AN OPTICAL DISC FIRST"
                    : "OPTICAL NOT READY OR ALREADY OCCUPIED";
            return;
        }
        opticalTransferOrigin = source;
        opticalDiscPickup.externalMedia = disc;
        source.inDiscTransfer = true;
        if (release) {
            opticalDiscPickup.externalHover = false;
            if (!opticalDiscPickup.beginLanding(disc)) resetOpticalDiscPreview();
        } else opticalDiscPickup.externalHover = true;
    }
    // Physical pickup addresses the visible seat, not the transport currently
    // selected by the deck's multipurpose Eject key.
    readonly property var opticalMountedReceipt: opticalBlankDisc ?? opticalTakePort.media
        ?? (tinyVideo.selected ? tinyVideo.media : opticalTransport.seat)
    property var opticalLiftSurface: null
    readonly property bool opticalLiftWanted: !!opticalMountedReceipt && (menuOpen || opticalDetached) && opticalOpen && opticalMotion.ready
    onOpticalLiftWantedChanged: {
        if (opticalLiftWanted) ejectedTakeDisc.prepareOpticalLift();
        else ejectedTakeDisc.releaseOpticalSpare();
    }
    function opticalMountedGrip(source) {
        const receipt = opticalMountedReceipt;
        if ((!menuOpen && !opticalDetached) || !receipt || opticalEjectStage || !opticalOpen || !opticalMotion.ready
                || opticalDiscPickup.landing || source!==opticalLiftSurface || !source?.empty)
            return null;
        const face = opticalSpindle.seatedDiscRect;
        // Explicitly observe the real mounted transform. mapToItem alone
        // does not make a binding react to moving ancestor geometry.
        const tracked = opticalReveal.x + opticalReveal.y + opticalBoard.x + opticalHousing.x
            + opticalHousing.y + margins.left + dragScreenTop;
        if (!Number.isFinite(tracked) || !face.width) return null;
        if (opticalDetached) {
            const native = opticalNativeHost.item;
            if (!native?.hasExactOriginOn(screen)) return null;
            // Screen coordinates come from the same verified native face.
            const observed = native.pointOnOutput(Qt.point(0,0),screen);
            if (!observed || !Number.isFinite(observed.x+observed.y)) return null;
        }
        const topLeft = opticalPointOnOutput(opticalSpindle.x+face.x,opticalSpindle.y+face.y);
        if (!topLeft || !Number.isFinite(topLeft.x+topLeft.y) || !screen
                || topLeft.x >= screen.width || topLeft.y >= screen.height
                || topLeft.x+face.width <= 0 || topLeft.y+face.height <= 0) return null;
        return {ticket:"optical-mounted", receipt:receipt, output:screen,
            rect:Qt.rect(topLeft.x,topLeft.y,face.width,face.height)};
    }
    function mountedWheelStep(event) {
        const raw = event.pixelDelta.y !== 0 ? event.pixelDelta.y*3 : event.angleDelta.y;
        return Number.isFinite(raw) ? Math.max(-7500,Math.min(7500,raw*2500/120)) : 0;
    }
    function wheelMountedDvd(source, exact, event) {
        const ticket = opticalSpindle.scrubTicket;
        const step = mountedWheelStep(event);
        if (!exact || source !== opticalLiftSurface
                || exact.receipt !== opticalMountedReceipt
                || exact.output !== screen || opticalEjectStage || opticalDiscPickup.landing
                || !turnExposedDisc(exact.receipt,event)) return false;
        // Rotation does not grant playback or seek permission.
        if (ticket && step && opticalSpindle.scrubDuration && exact.receipt === tinyVideo.media)
            tinyVideo.seekOwnedDvd(ticket,
                (opticalSpindle.scrubPosition+step)/opticalSpindle.scrubDuration);
        return true;
    }
    function wheelSeatedPx7(menu,receipt,event) {
        if (!menu || menu !== px7TopMenu || !receipt || px7TopHover || px7TopLanding
                || px7TapeRackView || !menu.glassSettled
                || receipt !== (px7TopSeat ?? (menu.lidRaised ? menu.visibleTopReceipt : null))
                || !turnExposedDisc(receipt,event)) return false;
        if (!menu.lidRaised && receipt === px7TopSeat && receipt.kind === "take")
            menu.takePort?.seekMountedTakeByWheel(receipt,mountedWheelStep(event));
        return true;
    }
    function wheelMountedPx7(source, exact, event) {
        return source === px7TopLiftSurface && !!exact && source.mounted === exact
            && px7TopReady && wheelSeatedPx7(px7TopMenu,exact.receipt,event);
    }
    function opticalMountedScrubCutout() {
        const rect = opticalSpindle.scrubRect;
        const observed = opticalReveal.x + opticalReveal.y + opticalBoard.x
            + opticalHousing.x + opticalHousing.y + margins.left + dragScreenTop;
        if (!rect.width || !Number.isFinite(observed)) return Qt.rect(0,0,0,0);
        const origin = opticalPointOnOutput(opticalSpindle.x+rect.x,opticalSpindle.y+rect.y);
        return origin ? Qt.rect(Math.floor(origin.x),Math.floor(origin.y),
            Math.ceil(rect.width)+1,Math.ceil(rect.height)+1) : Qt.rect(0,0,0,0);
    }
    function rejectOpticalEject() {
        const lift=opticalEjectStage?.liftSource;
        opticalEjectStage = null;
        lift?.refuseLift();
        ejectedTakeDisc.releaseOpticalSpare();
    }
    function beginOpticalEject(lift = false, liftSource = null) {
        if (!opticalOpen || !opticalMotion.ready) {
            opticalTakePort.notice = "OPEN OPTICAL TO EJECT THIS DISC";
            return false;
        }
        const face = opticalSpindle.seatedDiscRect;
        const origin = opticalPointOnOutput(opticalDiscPickup.well.x,opticalDiscPickup.well.y);
        const edge = opticalPointOnOutput(opticalHousing.width,opticalDiscPickup.well.y);
        const current = opticalMountedReceipt;
        if (opticalEjectStage || !current || !origin || !edge || !face?.width || (lift && (liftSource!==opticalLiftSurface || !liftSource?.empty))) {
            opticalTakePort.notice = "CLEAR THE OPTICAL DISC DROP AREA TO EJECT";
            return false;
        }
        const d = face.width;
        const toX = edge.x + 6, y = origin.y-d/2;
        const mouth=lift ? null : opticalDiscPileMouth();
        if (!lift && (!mouth || !ejectedTakeDisc.canParkOpticalEject(mouth,d))) {
            opticalTakePort.notice = "CLEAR ROOM BELOW OPTICAL TO EJECT";
            return false;
        }
        const disc = opticalBlankDisc || opticalTakePort.media ? current
            : tinyVideo.selected ? Object.freeze({kind:"dvd", name:current.name,
                fileSizeBytes:current.fileSizeBytes, coverPng:current.coverPng, video:current})
            : Object.freeze({kind:"library", name:current.ref.id, title:current.title,
                ref:current.ref, route:current.route, epoch:current.epoch, queueId:current.queueId, coverPng:current.coverPng, shelfSource:current.shelfSource,
                folder:managedOptical.musicFolder});
        opticalEjectStage = {current, disc, lift, liftSource, mouth, position:{output:screen, diameter:d,
            fromX:origin.x-d/2,toX,y}, expires:Date.now()+650};
        if (MediaFormats.isBlankDiscKind(disc.kind)) {
            finishOpticalEject(current,true);
            return true;
        }
        if (disc.kind === "dvd") {
            tinyVideo.dismiss();
            finishOpticalEject(current,true);
            return true;
        }
        if (disc.kind === "library" && !disc.shelfSource && opticalMpd.activeRequest
                && (lift || opticalMpd.activeRequest.action === "snapshot")) {
            opticalEjectAfterObservation.start();
            return true;
        }
        return runOpticalEject();
    }
    function runOpticalEject() {
        const exact = opticalEjectStage;
        if (!exact) return false;
        const privateFile = exact.disc.kind === "take" || !!exact.disc.shelfSource && opticalTakePort.media === exact.current;
        const stillSeated = privateFile ? opticalTakePort.media : opticalTransport.seat;
        const sameOwner = privateFile || (opticalMpd.routeKey === exact.current.route
            && opticalMpd.ownerStamp(opticalMpd.snapshot)?.epoch === exact.current.epoch);
        if (sameOwner && stillSeated === exact.current && screen === exact.position.output
                && (privateFile ? opticalTakePort.invoke("eject") : opticalTransport.eject()))
            return true;
        rejectOpticalEject();
        return false;
    }
    Timer {
        id: opticalEjectAfterObservation
        interval: 24; repeat: true
        onTriggered: {
            const exact = deck.opticalEjectStage;
            if (!exact || Date.now() > exact.expires) {
                stop();
                deck.rejectOpticalEject();
                opticalTransport.notice = "OPTICAL STATUS STILL PENDING / PRESS EJECT AGAIN";
            } else if (!opticalMpd.activeRequest) {
                stop();
                deck.runOpticalEject();
            }
        }
    }
    function finishOpticalEject(current, accepted) {
        const exact = opticalEjectStage;
        opticalEjectStage = null;
        if (!accepted || !exact || exact.current !== current) {
            exact?.liftSource?.refuseLift();
            ejectedTakeDisc.releaseOpticalSpare();
            return;
        }
        const placed = exact.lift ? exact.liftSource.resolveLift(exact.disc,exact.position)
            : exact.position.output === screen && ejectedTakeDisc.parkOpticalEject(
                exact.disc,exact.mouth,exact.position.diameter);
        if (!placed) opticalTakePort.notice = "OPTICAL DISC COULD NOT PARK ON THIS OUTPUT";
        else if (exact.disc === opticalBlankDisc) opticalBlankDisc = null;
        else if (exact.disc.kind === "take") opticalMpd.refresh();
        if (exact.lift && !exact.liftSource.heldMount && placed)
            ejectedTakeDisc.finishOpticalLift(exact.liftSource);
    }

    function opticalDiscPileMouth() {
        // Top spindle eject and lower CD eject land in the same pile, but
        // neither motion can acquire or replace the physical lift grab.
        return opticalPointOnOutput(opticalHousing.width/2,opticalHousing.height+8);
    }

    property var px7TopMenu: null
    property var px7SeatedDiscs: Object.freeze([])
    readonly property var px7TopSeat: Px7DiscStack.top(px7SeatedDiscs)
    property var px7VoiceRecordedDisc: null
    readonly property bool px7SpecialMediaConflict: px7VoiceDiscMode && px7MiniDisc.hasCart
    property var px7MiniDiscPendingFill: null
    function commitPx7MiniDiscRecording() {
        const pending=px7MiniDiscPendingFill;
        px7MiniDiscPendingFill=null;
        if (!pending || px7SpecialMediaConflict || pending.blank!==px7MiniDisc.blank)
            return false;
        return px7MiniDisc.recordingFinished(pending.blank,pending.receipt);
    }

    readonly property real px7VoiceDiameter: physicalDiscFullDiameter * (152.4 / 120)
    readonly property bool px7VoiceExactSeatFits: !!px7TopMenu?.voiceFits
        && !!px7TopSeat && Math.abs(px7TopSeat.diameter-px7VoiceDiameter)<.6
    readonly property var px7VoiceSeatedBlank: Px7Voice.blank(px7TopSeat)
    readonly property bool px7VoiceDiscMode: !!px7VoiceSeatedBlank || px7TopSeat===px7VoiceRecordedDisc
        && !!px7VoiceRecordedDisc
    readonly property var px7VoiceRecordClaim: (menuOpen || px7Detached) && recorderControlsReady
        && rightSidePanelOpen && recorderTakeBrowserOpen && !px7TapeRackView
        && px7VoiceExactSeatFits && !px7SpecialMediaConflict && !px7VoiceRecordedDisc && !px7TopLanding && !px7TopHover
        && !px7TopMenu?.closeStackPending && !px7TopMenu?.tapeRackTurning ? px7VoiceSeatedBlank : null
    property var px7VoicePendingFill: null
    function finishPx7VoiceRecording(blank,proof) {
        const exact=px7VoiceRecordClaim;
        if (!exact || blank!==exact || exact.disc!==px7TopSeat || px7VoiceRecordedDisc) return false;
        const filled=Px7Voice.fill(exact,blank,proof);
        if (!filled) return false;
        // The port still owns its captured blank during the saved event.
        // Let it finish first so a legitimate fill never looks like an eject.
        px7VoicePendingFill={exact,filled};
        return true;
    }
    function commitPx7VoiceRecording() {
        const pending=px7VoicePendingFill;
        px7VoicePendingFill=null;
        if (!pending || pending.exact!==px7VoiceRecordClaim || pending.exact.disc!==px7TopSeat
                || px7VoiceRecordedDisc) return false;
        const filledStack=Px7DiscStack.replaceTopExact(px7SeatedDiscs,pending.exact.disc,pending.filled);
        if (!filledStack) return false;
        px7VoiceRecordedDisc=pending.filled;
        px7SeatedDiscs=filledStack;
        return true;
    }

    readonly property bool px7TopEmpty: !px7TopSeat && !px7TopMenu?.visibleTopReceipt
    property var px7TopLiftSurface: null
    property var px7TopHover: null
    property var px7TopLanding: null
    property real px7TopDepth: 0
    readonly property bool px7TopReady: (menuOpen || px7Detached) && recorderTakeBrowserOpen && recorderControlsReady
        && !!px7TopMenu?.topHardwareReady && !!screen
    onPx7TopReadyChanged: {
        if (px7TopReady) ejectedTakeDisc.prepareTopLift();
        else cancelPx7TopPreview();
    }

    function px7TopPointFor(item,x,y,forTape) {
        if ((forTape ? !px7PlaylistSelection : !px7TopReady) || !item || !screen) return null;
        if (px7Detached) {
            const host = px7NativeHost.item;
            return host?.hasExactOriginOn(screen)
                ? host.pointOnOutput(item.mapToItem(host.accessoryHost,x,y),screen) : null;
        }
        const tracked = rightSidePanel.x+rightSidePanel.y+margins.left+dragScreenTop;
        if (!Number.isFinite(tracked)) return null;
        const p = item.mapToItem(contentItem,x,y);
        return Qt.point(p.x+margins.left,p.y+dragScreenTop);
    }
    function px7TopPoint() {
        const menu=px7TopMenu;
        return menu ? px7TopPointFor(menu,menu.width/2,menu.discCenterY) : null;
    }
    function px7TopLidCutout() {
        const cap=px7TopMenu?.topLidCap;
        const a=cap ? px7TopPointFor(cap,0,0) : null;
        const b=cap ? px7TopPointFor(cap,cap.width,cap.height) : null;
        return a && b ? Qt.rect(Math.floor(Math.min(a.x,b.x)),Math.floor(Math.min(a.y,b.y)),
            Math.ceil(Math.abs(a.x-b.x))+1,Math.ceil(Math.abs(a.y-b.y))+1) : Qt.rect(0,0,0,0);
    }
    function px7TopIdle() {
        const port = px7TopMenu?.takePort;
        return !!port && !port.recording && !port.captureBusy && !port.trashBusy && !port.scrubbing
            && !port.playing && !port.replayPaused && !port.pendingPlayTake && !port.voicePlayPending
            && !px7MiniDisc.playing && !px7MiniDisc.paused && !px7MiniDisc.pending;
    }
    function px7TopFits(receipt) {
        const menu = px7TopMenu, d = receipt?.diameter;
        if (!menu || !Number.isFinite(d) || d < 32 || d > Math.min(menu.width,menu.height)-8+.01) return false;
        if (receipt.kind === "voice-o-graph-opus")
            return receipt === px7VoiceRecordedDisc && Px7Voice.isFilled(receipt)
                && Math.abs(d-px7VoiceDiameter)<.6;
        const example = Px7DiscStack.exampleFor(receipt.kind);
        if (example) return Px7DiscStack.fitsExample(receipt,menu.fullDiameter,menu.exampleArt(example));
        if (receipt.kind === "voice-o-graph" && px7VoiceRecordedDisc) return false;
        if (receipt.kind === "take") return !!Px7DiscStack.wavForTop(receipt,menu.takePort.savedTakes,
            menu.takePort.recordPort?.savedTakeIdentities);
        return MediaFormats.isBlankDiscKind(receipt.kind)
            && receipt.identity === "stock:"+receipt.kind && !receipt.ref && receipt.number === 0;
    }
    function px7TopMountedGrip(source) {
        if (source !== px7TopLiftSurface || !px7TopReady || px7TopEmpty || px7TopLanding || !px7TopIdle()) return null;
        const exact = px7TopSeat ?? px7TopMenu?.visibleTopReceipt;
        // A file can go stale while seated. It cannot play, but its bare
        // disc can still be lifted rather than concealing the stack forever.
        if ((!px7TopSeat && !px7TopFits(exact))
                || !Number.isFinite(exact?.diameter) || !ejectedTakeDisc.freeForTopLift(source,exact)) return null;
        const pin=px7TopPoint(), d=exact.diameter;
        if (!pin || pin.x - d/2 < 0 || pin.y - d/2 < 0
                || pin.x+d/2 > screen.width || pin.y+d/2 > screen.height) return null;
        return {ticket:exact.identity,receipt:exact,rect:Qt.rect(pin.x-d/2,pin.y-d/2,d,d)};
    }
    function liftPx7Top(source,ticket,receipt) {
        const current=px7TopMountedGrip(source);
        if (!current || ticket !== current.ticket || receipt !== current.receipt) return false;
        const rest=px7TopSeat ? Px7DiscStack.popExact(px7SeatedDiscs,receipt) : px7SeatedDiscs;
        if (!rest || !source.resolveLift(receipt,{output:screen,diameter:receipt.diameter})) return false;
        px7SeatedDiscs=rest;
        px7TopMenu.takePort.browserSelection="";
        return true;
    }
    function cancelPx7TopPreview() {
        px7TopSettle.stop();
        const exact=px7TopLanding ?? px7TopHover;
        px7TopHover=null;
        px7TopLanding=null;
        if (exact?.source && exact.source.disc === exact.disc) exact.source.inDiscTransfer=false;
    }
    function seatPx7Top() {
        const exact=px7TopLanding;
        if (!exact || !px7TopReady || !px7TopIdle() || exact.stack !== px7SeatedDiscs
                || exact.output !== screen || !exact.source?.inDiscTransfer || exact.source.disc !== exact.disc
                || !px7TopFits(exact.disc)) { cancelPx7TopPreview(); return; }
        const stack=Px7DiscStack.append(px7SeatedDiscs,exact.disc);
        if (!stack || !exact.source.retireExact(exact.disc)) { cancelPx7TopPreview(); return; }
        px7TopMenu.takePort.browserSelection="";
        px7SeatedDiscs=stack;
        px7TopLanding=null;
    }
    function sharedPortableDiscDrop(source,disc,pointer,released) {
        if (px7TopLanding) return;
        const d=disc?.diameter, o=source.discGrabOffset;
        const voice=disc?.kind==="voice-o-graph" && disc.identity==="stock:voice-o-graph"
            && !disc.ref && !px7VoiceRecordedDisc || disc?.kind==="voice-o-graph-opus"
            && disc===px7VoiceRecordedDisc && Px7Voice.isFilled(disc);
        const pose=voice && pointer.x>=0 && pointer.y>=0 ? Qt.rect(pointer.x-o.x,pointer.y-o.y,d,d) : null;
        if (shelfMediaPortOwner?.offerTopVoice(source,voice?disc:null,pose,released)) {
            if (px7TopHover?.source===source) cancelPx7TopPreview();
            if (opticalTransferOrigin===source) resetOpticalDiscPreview();
            return;
        }
        if (offerOpticalCartridgeCd(source,disc,pointer,released)) {
            if (px7PlaylistHover?.source === source) px7PlaylistHover=null;
            if (px7TopHover?.source === source) cancelPx7TopPreview();
            return;
        }
        if (px7PlaylistDrop(source,disc,pointer,released)) {
            if (px7TopHover?.source === source) cancelPx7TopPreview();
            if (opticalTransferOrigin === source && opticalDiscPickup.externalHover
                    && !opticalDiscPickup.landing && !opticalDiscPickup.awaitingSeat && !opticalAudioIntent)
                resetOpticalDiscPreview();
            return;
        }
        const pin=px7TopPoint();
        const held=px7TopHover?.source === source && px7TopHover?.disc === disc;
        const gate=held ? 18 : 14;
        const carriedCenter=OpticalDropGeometry.carriedCenter(pointer,o,source.parkedRect,screen);
        if (pin && disc && source.disc === disc && source.parkedOutput === screen
                && px7TopIdle() && px7TopFits(disc)
                && !px7SeatedDiscs.some(seated => seated.identity === disc.identity)
                && OpticalDropGeometry.withinSpindle(pin,carriedCenter,gate)
                && (!released || (held && px7TopHover.stack === px7SeatedDiscs))) {
            resetOpticalDiscPreview();
            if (px7TopHover && !held) cancelPx7TopPreview();
            const receipt={source,disc,output:screen,stack:px7SeatedDiscs};
            source.inDiscTransfer=true;
            px7TopHover=released ? null : receipt;
            if (released) {
                px7TopDepth=0;
                px7TopLanding=receipt;
                px7TopSettle.restart();
            }
            return;
        }
        if (held) cancelPx7TopPreview();
        updateOpticalDiscHover(source,disc,pointer,released);
    }
    NumberAnimation {
        id: px7TopSettle
        target: deck; property: "px7TopDepth"; from: 0; to: 1
        duration: 180; easing.type: Easing.InOutCubic
        onFinished: deck.seatPx7Top()
    }
    MediaDeckDesktopMediaBridge { id: desktopMediaStore }
    MediaDeckDesktopMediaOwner {
        id: desktopMedia
        store:desktopMediaStore
        workingMode:deck.mediaWorkingMode
        looseTakes:ejectedTakeDisc.liveLoose
        looseTape:px7LooseTape.token
        prepareResume:(row,output,pointer,pose)=>ejectedTakeDisc.prepareDesktopResume(row,output,pointer,pose)
    }
    Scope {
        id: ejectedTakeDisc
        property var windows: []
        property string notice: ""
        readonly property int limit: 16
        readonly property var liveLoose: windows.map(surface => surface.disc)
            .concat([ejectedOpticalDisc.disc]).filter(disc=>!!disc)
        readonly property var outOfStack: liveLoose
            .concat([opticalTakePort.media,deck.opticalBlankDisc,deck.opticalCartridgeDisc])
            .filter(disc=>!!disc).concat(desktopMedia.readyRows.filter(row=>row.receipt.kind==="take")
                .map(row=>({kind:"take",ref:row.receipt.uri,identity:row.receipt.identity})))
        readonly property var parkedStock: outOfStack.filter(disc => !disc.ref).map(disc => disc.identity)
        function matches(disc, kind, ref, identity) {
            if (kind==="voice-o-graph" || kind==="voice-o-graph-opus")
                return disc?.identity===Px7Voice.stockId;
            return disc?.kind === kind && (kind !== "take" || (disc.ref === ref && disc.identity === identity));
        }
        function prepareDesktopResume(row,output,pointer,pose) {
            const chassis=deck.externalCordChassis;
            if (output!==deck.screen || !deck.menuOpen || pointer.x<chassis.x
                    || pointer.x>=chassis.x+chassis.width || pointer.y<chassis.y
                    || pointer.y>=chassis.y+chassis.height) return null;
            const ref=row.receipt.uri, identity=row.receipt.identity, d=row.size;
            if (windows.length>=limit || d>output.width || d>output.height
                    || liveLoose.concat(deck.px7SeatedDiscs,
                        [opticalTakePort.media,deck.opticalBlankDisc,deck.opticalCartridgeDisc])
                        .some(disc=>matches(disc,"take",ref,identity))) return {blocked:true};
            const surface=px7LooseDiscSurface.createObject(ejectedTakeDisc);
            if (!surface) return {blocked:true};
            windows=windows.concat([surface]);
            const receipt=Object.freeze({kind:"take",ref,identity,diameter:d,
                number:deck.px7TopMenu?.discNumber(ref) ?? 0,
                caption:deck.px7TopMenu?.caption(ref) || sideRecorderCapture.replayOwner?.takeCaption(ref) || "Saved take",
                artwork:Qt.resolvedUrl("../assets/media/wav-apollo-disc.svg")});
            const position=Qt.point(Math.max(0,Math.min(output.width-d,pose.x)),
                Math.max(0,Math.min(output.height-d,pose.y)));
            return {finish:confirmed=>{
                if (confirmed) surface.resumeDesktopTake(receipt,position,output);
                else clearWindow(surface);
            }};
        }
        function freeForTopLift(source,exact) {
            return source.empty && !outOfStack.some(disc => matches(disc,exact.kind,exact.ref,exact.identity));
        }
        function prepareTopLift() {
            if (!deck.px7TopReady || deck.px7TopLiftSurface || windows.length >= limit) return;
            const spare=px7LooseDiscSurface.createObject(ejectedTakeDisc);
            if (!spare) return;
            windows=windows.concat([spare]);
            deck.px7TopLiftSurface=spare;
        }
        function finishTopLift(surface) {
            if (deck.px7TopLiftSurface !== surface || !surface.disc) return;
            // The lifted object keeps its own surface and receipt. Only the
            // now-free input responsibility moves to another empty surface.
            deck.px7TopLiftSurface=null;
            prepareTopLift();
        }
        function prepareOpticalLift() {
            if (!deck.opticalLiftWanted || deck.opticalLiftSurface || windows.length >= limit) return;
            const spare=px7LooseDiscSurface.createObject(ejectedTakeDisc);
            if (!spare) return;
            windows=windows.concat([spare]);
            deck.opticalLiftSurface=spare;
        }
        function releaseOpticalSpare() {
            const spare=deck.opticalLiftSurface;
            if (deck.opticalLiftWanted || !spare || spare.disc || spare.heldMount
                    || deck.opticalEjectStage?.liftSource===spare) return;
            deck.opticalLiftSurface=null;
            clearWindow(spare);
        }
        function finishOpticalLift(surface) {
            if (deck.opticalLiftSurface!==surface) return;
            if (!surface.disc) { releaseOpticalSpare(); return; }
            // Retain the existing window, exact receipt and painted position.
            // Only the empty spindle-grip responsibility changes hands.
            surface.opticalAutoEject=true;
            deck.opticalLiftSurface=null;
            prepareOpticalLift();
        }
        function clearWindow(surface) {
            if (!surface || surface === deck.px7TopLiftSurface || surface === deck.opticalLiftSurface || surface.disc
                    || surface.inDiscTransfer || !windows.includes(surface)) return;
            windows = windows.filter(candidate => candidate !== surface);
            surface.destroy();
            prepareTopLift();
            prepareOpticalLift();
        }
        function inSamePile(surface, kind, mouth) {
            return surface.ejectPile===kind && surface.parkedOutput===deck.screen
                && Math.hypot(surface.ejectPileMouth.x-mouth.x,surface.ejectPileMouth.y-mouth.y)<=1;
        }
        function pileTop(kind,mouth) {
            for (let i=windows.length-1;i>=0;--i) {
                const surface=windows[i];
                if (surface.disc && inSamePile(surface,kind,mouth)) return surface;
            }
            return null;
        }
        function planDiscPile(surface, kind, mouth, diameter) {
            if (!mouth) return null;
            const geometry=surface ?? ejectedOpticalDisc;
            const top=pileTop(kind,mouth);
            const r=top?.parkedRect;
            const maxDisc=Math.max(diameter,deck.physicalDiscFullDiameter*(152.4/120));
            const reserve=geometry.planFall(mouth,maxDisc);
            // The first smaller disc should leave room to center a later
            // six-inch disc at the same pile, when the output permits it.
            const center=r ? Qt.point(r.x+r.width/2,r.y+r.height/2)
                : reserve && reserve.rect.y>=mouth.y && Math.abs(reserve.rect.x+maxDisc/2-mouth.x)<=.75
                    ? Qt.point(mouth.x,reserve.rect.y+maxDisc/2) : null;
            const plan=geometry.planFall(mouth,diameter,center);
            if (!plan || plan.rect.y<mouth.y || Math.abs(plan.rect.x+diameter/2-mouth.x)>.75) return null;
            const blocked=windows.concat([ejectedOpticalDisc]).some(other => {
                if (other===surface || !other.disc || other.parkedOutput!==deck.screen
                        || inSamePile(other,kind,mouth)) return false;
                const r=other.parkedRect, p=plan.rect;
                return p.x<r.x+r.width+4 && p.x+p.width+4>r.x
                    && p.y<r.y+r.height+4 && p.y+p.height+4>r.y;
            });
            return blocked ? null : {center, rect:plan.rect};
        }
        function bindPile(surface, kind, mouth) {
            surface.ejectPileMouth=mouth;
            surface.ejectPile=kind;
        }
        function ejectTopExact(receipt,exitPoint) {
            const rest=Px7DiscStack.popExact(deck.px7SeatedDiscs,receipt);
            if (!rest || !deck.px7TopIdle() || !exitPoint || windows.length >= limit) return false;
            const surface=px7LooseDiscSurface.createObject(ejectedTakeDisc);
            if (!surface) return false;
            const plan=planDiscPile(surface,"px7",exitPoint,receipt.diameter);
            if (!plan || !surface.launchRecorderReceipt(receipt,exitPoint,plan.center)) {
                surface.destroy();
                notice="CLEAR DESKTOP ROOM FOR ANOTHER DISC";
                return false;
            }
            bindPile(surface,"px7",exitPoint);
            windows=windows.concat([surface]);
            deck.px7SeatedDiscs=rest;
            deck.px7TopMenu.takePort.browserSelection="";
            return true;
        }
        function issueShelfMedia(receipt,port,position) {
            if (!receipt || !position || windows.length>=limit || port.screen!==deck.screen
                    || windows.some(surface=>surface.disc?.identity===receipt.identity)) return false;
            const d=receipt.diameter;
            const occupied=windows.concat([ejectedOpticalDisc]).filter(w=>w.disc && w.parkedOutput===deck.screen);
            if (occupied.some(w=>position.x<w.parkedRect.x+w.parkedRect.width && position.x+d>w.parkedRect.x
                    && position.y<w.parkedRect.y+w.parkedRect.height && position.y+d>w.parkedRect.y)) return false;
            const surface=px7LooseDiscSurface.createObject(ejectedTakeDisc);
            if (!surface) return false;
            if (!surface.launchUpward(receipt,port.point,position,d)) {surface.destroy();return false;}
            windows=windows.concat([surface]);
            return true;
        }
        function issueCatalog(receipt,exitPoint) {
            if (!receipt || receipt.kind!=="library" || !exitPoint || windows.length>=limit) return false;
            const surface=px7LooseDiscSurface.createObject(ejectedTakeDisc);
            if (!surface) return false;
            const plan=surface.planFall(exitPoint,receipt.diameter);
            const occupied=windows.concat([ejectedOpticalDisc])
                .filter(w=>w.disc && w.parkedOutput===deck.screen).map(w=>w.parkedRect);
            if (!plan || occupied.some(r=>plan.rect.x<r.x+r.width && plan.rect.x+plan.rect.width>r.x
                    && plan.rect.y<r.y+r.height && plan.rect.y+plan.rect.height>r.y)
                    || !surface.returnCartridgeDisc(receipt,exitPoint,receipt.diameter,true)) {
                surface.destroy();
                return false;
            }
            windows=windows.concat([surface]);
            return true;
        }
        readonly property var latestOpticalEject: {
            for (let i=windows.length-1;i>=0;--i) {
                const s=windows[i];
                if (s.opticalAutoEject && s.disc) return s.disc;
            }
            return null;
        }
        function canParkOpticalEject(mouth,diameter) {
            return windows.length<limit && !!planDiscPile(null,"optical",mouth,diameter);
        }
        function parkOpticalEject(disc,mouth,diameter) {
            if (!disc || !mouth || windows.length>=limit || windows.some(w=>w.disc===disc)) return false;
            const surface=px7LooseDiscSurface.createObject(ejectedTakeDisc);
            if (!surface) return false;
            const plan=planDiscPile(surface,"optical",mouth,diameter);
            if (!plan || !surface.returnCartridgeDisc(disc,mouth,diameter,true,plan.center)) {
                surface.destroy();
                return false;
            }
            surface.opticalAutoEject=true;
            bindPile(surface,"optical",mouth);
            windows=windows.concat([surface]);
            return true;
        }
        function returnCartridge(exact,mouth) {
            if (exact!==deck.opticalCartridgePacket || !parkOpticalEject(exact.media,mouth,exact.diameter)) {
                notice="CLEAR ROOM BELOW THE OPTICAL CARTRIDGE";
                return false;
            }
            return true;
        }
        function launch(kind, ref, artwork, number, caption, exitPoint, diameter, identity) {
            return parkFrontExact(Object.freeze({kind,ref,artwork,number,caption,diameter,identity}),exitPoint);
        }
        function parkFrontExact(receipt,exitPoint) {
            notice = "";
            if (!Object.isFrozen(receipt) || !deck.px7TopFits(receipt)) return false;
            if (outOfStack.concat(deck.px7SeatedDiscs).some(
                    disc => matches(disc,receipt.kind,receipt.ref,receipt.identity))) {
                notice = "DISC ALREADY OUT OR SEATED";
                return false;
            }
            if (windows.length >= limit || !exitPoint) {
                notice = "CLEAR DESKTOP ROOM FOR ANOTHER DISC";
                return false;
            }
            const surface = px7LooseDiscSurface.createObject(ejectedTakeDisc);
            if (!surface) return false;
            const plan=planDiscPile(surface,"px7",exitPoint,receipt.diameter);
            if (!plan || !surface.launchRecorderReceipt(receipt,exitPoint,plan.center)) {
                surface.destroy();
                notice = "CLEAR DESKTOP ROOM FOR ANOTHER DISC";
                return false;
            }
            bindPile(surface,"px7",exitPoint);
            windows = windows.concat([surface]);
            return true;
        }
    }
    // Layer-shell has no raise within Overlay. On Sway a quiet layer
    // re-entry restores ordering after the deck maps over older portable
    // surfaces. Pulse only real same-output loose objects; never touch the
    // deck layer, a mounted receiver, or an active Wayland pointer capture.
    Timer {
        id: portableMediaOrder
        interval: restoring ? 32 : 80
        property bool restoring: false
        property var targets: []
        function surfaces() {
            // Oldest first so the newest disc at a pile mouth stays on top.
            return [ejectedOpticalDisc].concat(ejectedTakeDisc?.windows ?? [], [px7LooseTape]);
        }
        function request() {
            if (!restoring && deck.menuOpen && deck.screen
                    && surfaces().some(surface => surface && surface.portableOrderEligible))
                restart();
        }
        onTriggered: {
            const all = surfaces().filter(surface => !!surface && surface.screen === deck.screen);
            if ((restoring ? targets.concat(all) : all)
                    .some(surface => surface && surface.portableGrabActive)) {
                // An existing pointer keeps its surface and implicit grab.
                restart();
                return;
            }
            if (restoring) {
                for (const surface of targets)
                    if (surface) surface.portableOrderPulse = false;
                targets = [];
                restoring = false;
                return;
            }
            if (!deck.menuOpen || !deck.screen) return;
            targets = all.filter(surface => surface.portableOrderEligible);
            if (!targets.length) return;
            restoring = true;
            for (const surface of targets) surface.portableOrderPulse = true;
            start();
        }
    }
    Component {
        id: px7LooseDiscSurface
        MediaDeckEjectedTakeDisc {
            id: portable
            output: deck.screen
            workingMode:deck.mediaWorkingMode
            desktopSaveEnabled:desktopMedia.canSave("take",portable,disc)
            onDesktopSaveRequested: exact=>desktopMedia.request("take",portable,exact)
            property bool opticalAutoEject: false
            pilePickable: !ejectPile || ejectedTakeDisc.pileTop(ejectPile,ejectPileMouth)===portable
            readonly property bool topLiftOwner: deck.px7TopLiftSurface === portable
            readonly property bool opticalLiftOwner: deck.opticalLiftSurface===portable
            mounted: disc ? null : opticalLiftOwner ? deck.opticalMountedGrip(portable)
                : topLiftOwner ? deck.px7TopMountedGrip(portable) : null
            mountedGripName: opticalLiftOwner ? "Pull the seated Optical disc off the spindle" : "Lift the exposed PX-7 disc"
            mountedWheel: opticalLiftOwner ? (exact,event) => deck.wheelMountedDvd(portable,exact,event)
                : topLiftOwner ? (exact,event) => deck.wheelMountedPx7(portable,exact,event) : null
            mountedOccluders: {
                const under=mounted?.rect;
                if ((!topLiftOwner && !opticalLiftOwner) || !under) return [];
                return ejectedTakeDisc.windows.concat([ejectedOpticalDisc]).filter(peer => {
                    if (peer===portable || peer.parkedOutput!==output) return false;
                    const r=peer.looseInputRect;
                    return r.width>0 && r.height>0 && r.x<under.x+under.width && r.x+r.width>under.x
                        && r.y<under.y+under.height && r.y+r.height>under.y;
                });
            }
            mountedCutout: opticalLiftOwner ? deck.opticalMountedScrubCutout()
                : topLiftOwner ? deck.px7TopLidCutout() : Qt.rect(0,0,0,0)
            onStartLift: ticket => {
                if (opticalLiftOwner) {
                    const press=heldMount, now=deck.opticalMountedGrip(portable);
                    if (ticket!=="optical-mounted" || !press || !now || press.receipt!==now.receipt
                            || press.output!==now.output || !deck.beginOpticalEject(true,portable)) refuseLift();
                } else if (!deck.liftPx7Top(portable,ticket,heldMount?.receipt)) refuseLift();
            }
            onLiftParked: {
                if (opticalLiftOwner) ejectedTakeDisc.finishOpticalLift(portable);
                else ejectedTakeDisc.finishTopLift(portable);
            }
            onDiscMoved: (disc,pointer) => deck.sharedPortableDiscDrop(portable,disc,pointer,false)
            onDiscReleased: (disc,pointer) => deck.sharedPortableDiscDrop(portable,disc,pointer,true)
            // The exact accepted source retires; other parked discs keep
            // their positions, artwork, and independent grab regions.
            onDiscChanged: if (!disc) Qt.callLater(() => ejectedTakeDisc.clearWindow(portable))
        }
    }
    MediaDeckEjectedTakeDisc {
        id: ejectedOpticalDisc
        workingMode:deck.mediaWorkingMode
        objectName: "mediaDeckEjectedOpticalDisc"
        output: deck.screen
        desktopSaveEnabled:desktopMedia.canSave("take",ejectedOpticalDisc,disc)
        onDesktopSaveRequested: exact=>desktopMedia.request("take",ejectedOpticalDisc,exact)
        // Prime the output before Shelf or Optical produces a loose DVD.
        // An empty disc mask stays click-through while this surface is warm.
        screen: parkedOutput ?? output
        visible: !!screen && (!!disc || shelfDvdInspect.running || (deck.menuOpen && deck.opticalOpen))
        onDiscMoved: (disc,pointer) => deck.sharedPortableDiscDrop(ejectedOpticalDisc,disc,pointer,false)
        onDiscReleased: (disc,pointer) => deck.sharedPortableDiscDrop(ejectedOpticalDisc,disc,pointer,true)
    }

    function recorderDiscExit(face) {
        if (!screen || !face || !recorderControlsReady) return null;
        const native = px7NativeHost.item;
        if (px7Detached) {
            if (!native?.hasExactOriginOn(screen)) return null;
            return native.pointOnOutput(face.mapToItem(native.accessoryHost,
                face.width / 2, face.height - 1), screen);
        }
        const p = face.mapToItem(contentItem, face.width / 2, face.height - 1);
        return Qt.point(margins.left + p.x, dragScreenTop + p.y);
    }

    function recorderDiscMouth(face,receipt) {
        const socket=px7MiniDisc.portOnOutput;
        if (receipt && receipt.kind!=="voice-o-graph" && receipt.kind!=="voice-o-graph-opus"
                && px7MiniDisc.ready && socket.width>0 && Number.isFinite(socket.x+socket.y))
            return Qt.point(socket.x+socket.width/2,socket.y);
        return recorderDiscExit(face);
    }

    // The initiating deck owns the pointer grab. This surface only paints
    // the preview; its empty input region never blocks the rest of the UI.
    PanelWindow {
        id: fullScreenPlugPreview
        objectName: "mediaDeckFullScreenPlugPreview"
        screen: deck.screen
        readonly property var parkedNames: Object.keys(deck.floatingJacks)
        visible: !!deck.screen && (plugDragLayer.owner !== null || (deck.menuOpen && parkedNames.length > 0))
        anchors { top: true; left: true; bottom: true; right: true }
        color: "transparent"
        focusable: false
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {
            FloatingPlugInputRegion { slot: 0 }
            FloatingPlugInputRegion { slot: 1 }
            FloatingPlugInputRegion { slot: 2 }
            FloatingPlugInputRegion { slot: 3 }
            FloatingPlugInputRegion { slot: 4 }
            FloatingPlugInputRegion { slot: 5 }
            FloatingPlugInputRegion { slot: 6 }
            FloatingPlugInputRegion { slot: 7 }
            FloatingPlugInputRegion { slot: 8 }
            FloatingPlugInputRegion { slot: 9 }
            FloatingPlugInputRegion { slot: 10 }
            FloatingPlugInputRegion { slot: 11 }
            FloatingPlugInputRegion { slot: 12 }
            FloatingPlugInputRegion { slot: 13 }
            FloatingPlugInputRegion { slot: 14 }
            FloatingPlugInputRegion { slot: 15 }
            FloatingPlugInputRegion { slot: 16 }
            FloatingPlugInputRegion { slot: 17 }
            FloatingPlugInputRegion { slot: 18 }
            FloatingPlugInputRegion { slot: 19 }
            FloatingPlugInputRegion { slot: 20 }
            FloatingPlugInputRegion { slot: 21 }
            FloatingPlugInputRegion { slot: 22 }
        }
        Repeater {
            model: fullScreenPlugPreview.parkedNames
            delegate: JackPlugDragArea {
                required property string modelData
                readonly property var original: deck.jackGestureFor(modelData)
                readonly property point position: deck.plugRestingPosition(modelData) ?? Qt.point(-1,-1)
                readonly property var pose: deck.plugFittedPose(original)
                readonly property var loosePose: deck.plugParkedPose(original)
                sharedGrip: original?.lifecycle ?? null
                housing: original?.housing ?? mixerHangingSpeaker
                objectName: "mediaDeckFloatingPlugGrip_" + modelData
                x: position.x
                y: position.y
                width: pose?.width ?? loosePose?.width ?? (sideRotation || speaker ? housing.width : 30 * paintScale)
                height: pose?.height ?? loosePose?.height ?? housing.height
                floating: true
                canPark: true
                speaker: original?.speaker ?? false
                flipped: original?.flipped ?? false
                sideRotation: original?.sideRotation ?? 0
                paintScale: original?.paintScale ?? 1
                cordLength: original?.cordLength ?? 0
                visible: deck.menuOpen && deck.floatingHeadPresented(modelData)
                    && deck.plugEndpointVisible(modelData,false)
                enabled: !!original && visible && deck.parkedPlugCanReceiveInput(modelData)
                pickerAvailable: original?.pickerAvailable ?? false
                onPickOutput: original?.pickOutput()
                Accessible.name: (pose ? "Patched " : "Loose ") + modelData
                // Center on the exact rotated pose, not on a rounded child
                // pixel inside the already-fractional fitted rectangle.
                MediaDeckDetachableSpeakerHousing {
                    x: (parent.width - width) / 2
                    y: (parent.height - height) / 2
                    width: parent.housing.width
                    height: parent.housing.height
                    rotation: parent.pose?.angle ?? 0
                    visible: parent.speaker && !parent.pulled
                    fittedNeck: !!parent.pose
                    held: parent.pressed
                    hovered: parent.containsMouse
                    FittedSpeakerShoulder { visible: parent.fittedNeck }
                    MediaDeckJackContactPin {
                        anchors.horizontalCenter: parent.horizontalCenter
                        scale: deck.sharedJackScale
                        shoulderY: 7
                        visible: !parent.parent.pose
                    }
                }
            }
        }
        Loader {
            id: movingPlugAssembly
            active: !!plugDragLayer.grab && deck.menuOpen
            readonly property var grab: plugDragLayer.grab
            readonly property var pose: plugDragLayer.magnet
                ? deck.plugFittedPose(grab, plugDragLayer.magnet) : null
            x: pose?.x ?? (deck.margins.left + (grab?.housing.x ?? 0) + plugDragLayer.offset.x)
            y: pose?.y ?? (deck.dragScreenTop + (grab?.housing.y ?? 0) + plugDragLayer.offset.y)
            objectName: "mediaDeckPulledAssembly"
            width: pose?.width ?? (grab?.housing.width ?? 0)
            height: pose?.height ?? (grab?.housing.height ?? 0)
            sourceComponent: Item {
                readonly property var hand: plugDragLayer.grab
                readonly property bool speaker: hand?.speaker === true
                // Rotate around the actual contact tip, not the cap center.
                // This pivot stays at the held contact and doesn't sweep over
                // the collar when the preview changes direction.
                Item {
                    id: paint
                    width: speaker ? hand.housing.width : 30
                    height: speaker ? hand.housing.height : deck.jackHeadHeight + (hand?.cordLength ?? 0)
                    x: plugDragLayer.aimTip.x - movingPlugAssembly.x - width / 2
                    y: plugDragLayer.aimTip.y - movingPlugAssembly.y
                    transform: [
                        Scale {
                            origin.x: paint.width / 2
                            origin.y: 0
                            xScale: paint.parent.speaker ? 1 : paint.parent.hand?.paintScale ?? 1
                            yScale: xScale
                        },
                        Rotation {
                            origin.x: paint.width / 2
                            origin.y: 0
                            // Contact fixes both the tip and the axis for
                            // the barrel and continuous cord before release.
                            angle: plugDragLayer.paintAngle
                        }
                    ]
                    MediaDeckJackContactPin {
                        objectName: paint.parent.speaker ? "mediaDeckPulledSpeakerContactPin" : "mediaDeckPulledJackContactPin"
                        anchors.horizontalCenter: parent.horizontalCenter
                        scale: paint.parent.speaker ? deck.sharedJackScale : 1
                        shoulderY: paint.parent.speaker ? 7 : 0
                        visible: !movingPlugAssembly.pose
                    }
                    MediaDeckDetachableSpeakerHousing {
                        objectName: "mediaDeckPulledSpeaker"
                        anchors.fill: parent
                        visible: paint.parent.speaker
                        fittedNeck: !!movingPlugAssembly.pose
                        held: true
                        FittedSpeakerShoulder { visible: parent.fittedNeck }
                    }

                }
            }
        }
    }

    // The output launcher is the plug, not the decorative dangling cord.
    // Short displays get less cable; Alt+O opens the menu if the plug won't fit.
    Item {
        id: jackHousing
        objectName: "mediaDeckUnderbodyJack"
        x: deckFrame.x + housing.cut + 7
        y: deckFrame.y + deckFrame.height - deck.jackOverlap
        width: JackDimensions.barrelSpan * deck.sharedJackScale
        height: (deck.jackHeadHeight + deck.jackCordLength) * deck.sharedJackScale
        visible: deck.menuOpen && deck.bottomClearance >= deck.jackBelowChassis
        Item {
            width: 30
            height: deck.jackHeadHeight + deck.jackCordLength
            transformOrigin: Item.TopLeft
            scale: deck.sharedJackScale
            HiFiJackFixedCollar { id: hifiDeckOutCollar }
        }
    }

    readonly property Item hifiSpeakerAux: hifiSpeaker.fixedSocket

    // Exactly the same body and jack as PX-6/PX-7; only the mounting
    // coordinates differ. The auxiliary jack still mirrors Deck Out and
    // carries no audio until the Hi-Fi speaker is assigned a route.
    SidecarSpeakerModule {
        id: hifiSpeaker
        objectName: "mediaDeckHiFiSpeaker"
        z: -0.2
        readonly property real socketInset: jackHousing.x - deckFrame.x + jackHousing.width / 2
        readonly property real auxCenter: deckFrame.x + deckFrame.width - socketInset
        readonly property real centeredX: auxCenter - width / 2
        readonly property real collarMount: jackHousing.y - 1
        readonly property real controlTop: deckFrame.y + deckSections.y
            + controlSection.y + controlSection.topInset + controlKeys.y
        readonly property real transportBottom: controlTop + transportGrid.y + transportGrid.height
        readonly property real gainTop: controlTop + ownedGain.y
        readonly property real gainRight: deckFrame.x + deckSections.x + controlSection.x
            + controlSection.leftInset + controlKeys.x + ownedGain.x + ownedGain.width
        readonly property bool rightPocket: (ownedGain.visible || externalStreamGain.visible)
            && y < gainTop + ownedGain.height && y + height > gainTop && centeredX < gainRight
        readonly property real rightLimit: deck.mixerControlsReady && mixerHangingSpeaker.visible
            ? mixerHangingSpeaker.x - 2 : deck.hardwarePaintRight - 2
        readonly property bool canAcceptStraightSpeaker: !rightPocket
            && y <= hifiSpeakerAux.y + hifiSpeakerAux.paintedBottomLip
            && hifiSpeakerAux.y + hifiSpeakerAux.paintedBottomLip + height <= deck.speakerScreenBottom

        mountY: Math.max(collarMount, transportGrid.visible ? transportBottom + 2 : collarMount)
        // Unlike the sidecars, lifting the body would cover the transport.
        y: mountY
        x: rightPocket ? gainRight + 2 : centeredX
        visible: deck.menuOpen && height >= 21 && y + height + 1 <= deck.speakerScreenBottom
            && x + width <= rightLimit
        socketName: "mediaDeckHiFiSpeakerAux"
        socketMount: deck.contentItem
        socketX: auxCenter - x
        socketY: jackHousing.y - y
        shadowName: "mediaDeckHiFiSpeakerContactShadow"
        dragAvailable: visible
        hitName: "mediaDeckHiFiSpeakerDrag"
        glowName: "mediaDeckHiFiSpeakerHoverBleed"
        pickerLabel: managedLibrary.speakerAuxReady
            ? "Hi-Fi speaker AUX; patch to PX-6 PATCH IN with a different selected speaker"
            : "Removable Hi-Fi speaker; AUX requires Library Speaker + AUX mode"
        Accessible.role: Accessible.Graphic
        Accessible.name: "Hi-Fi speaker with unpatched auxiliary socket"

        Rectangle {
            objectName: "mediaDeckHiFiSpeakerMount"
            readonly property real run: parent.width / 2 - hifiSpeaker.socketX
            readonly property real drop: 12 - y
            z: -1
            width: 11
            x: hifiSpeaker.socketX - width / 2
            y: hifiSpeaker.socketY + 2
            height: Math.hypot(run, drop)
            transformOrigin: Item.Top
            rotation: -Math.atan2(run, drop) * 180 / Math.PI
            visible: !hifiSpeaker.hitArea.pulled && !hifiSpeaker.hitArea.remotePark
                && (hifiSpeaker.y > hifiSpeaker.collarMount + 1 || hifiSpeaker.rightPocket)
            color: "#4d3e52"
            border.color: "#1d1422"
            border.width: 1
            radius: 2
        }
    }

    readonly property alias deckOutCord: hifiLibraryCord
    MediaDeckApolloSongLibrary {
        id: hifiLibraryCord
        sourceScreen: deck.screen
        registry: patchSockets
        hardwareScale: deck.sharedJackScale
        deckOpen: deck.menuOpen
        dockFace: deck.closedCordLauncherFace
        audioOwner: deck.deckOutLeaseOwner
        firstOutputPicker: deck.jackOutputUsable
        onPickFirstOutput: deck.toggleHifiOutput()
        cordsVisible: deck.cordsVisible
        homePainted: jackHousing.visible
        homeRow: ({
            id:initialSocket, home:firstId, role:"out", angle:deck.analogSocketFrame(hifiDeckOutCollar,hifiDeckOutCollar.contactCenter)?.angle ?? 0, visible:jackHousing.visible,
            point:Qt.point(deck.margins.left + jackHousing.x + jackHousing.width / 2,
                deck.dragScreenTop + jackHousing.y),
            jointPoint:deck.paintedJackLip(hifiDeckOutCollar),
            seatedBodyDepth:deck.dockedSidecarBodyDepth(deck.sharedJackScale, false),
            launcherOwner:deck.internalCordLauncherOwner, closedLauncherRect:dockSide(false)
        })
        initialB: deck.hifiTailFits ? Qt.point(deck.margins.left + hifiFreePlug.x + hifiFreePlug.width / 2,
            deck.dragScreenTop + hifiFreePlug.y + hifiFreePlug.height) : null
        routeOccluder: deck.externalCordChassis
        routeOccluderCorner: deck.externalCordChassisCorner
    }
    // In-deck geometry only; the shared cord draws and moves the head.
    Item {
        id: hifiFreePlug
        objectName: "mediaDeckUnderbodyFreePlug"
        readonly property real factor: deck.sharedJackScale
        width: 30 * factor
        height: deck.jackHeadHeight * factor
        x: jackHousing.x + (jackHousing.width - width) / 2
        y: jackHousing.y + deck.paintedJackHeight + deck.straightTailGap
        visible: false
    }

    Loader {
        id: jackEntranceLight
        objectName: "mediaDeckJackMuteEntranceLight"
        x: jackHousing.x + (jackHousing.width - width) / 2
        y: jackHousing.y - 3
        z: 1 // Let the seam's spill touch the chassis rather than hide beneath it.
        width: 24
        height: 10
        // Show mute readback, or playback with verified unmuted audio.
        readonly property var streamAudio: deck.transportMode === "mpris" ? deck.empressStream?.audio
            : deck.transportMode === "mpd" ? ownedGain.muteTarget?.audio : null
        readonly property bool streamPlaying: deck.transportMode === "mpris"
            ? mediaAdapter.activePlayer?.isPlaying === true
            : deck.transportMode === "mpd" && (deck.weatherBrowserVisible
                ? deck.weatherRadioStatus?.state === "play"
                : deck.playbackController.playbackState === "play")
        readonly property color streamLamp: streamAudio?.muted === true ? Colors.red
            : streamAudio?.muted === false && streamPlaying ? Colors.green : "transparent"
        active: jackHousing.visible && hifiLibraryCord.sourceAttached && !hifiLibraryCord.endpointA.pulled
            && streamLamp.a > 0
        visible: active
        sourceComponent: MediaDeckSocketSeamLight {
            objectName: "mediaDeckJackMuteEntrancePaint"
            lamp: jackEntranceLight.streamLamp
        }
    }

    // Shorter than the deck cast: this lower panel sits closer to the
    // desktop. The shadow is outside the input mask and above no controls.
    // Keep the original dock stacking slot on return. Reparenting a cast
    // directly into the deck would append it above the guides and faces.
    Item { id: dockedSidecarCasts }
    DeckSideCast {
        objectName: "mediaDeckSideMixerCast"
        modulePanel: sideMixerReveal
        movingHost: deck.px6Detached ? px6NativeHost.item : null
        mixerRail: true
        active: deck.sideMixerCanOpen || deck.px6Detached
    }
    DeckSideCast {
        objectName: "mediaDeckRightPanelCast"
        modulePanel: rightSidePanel
        movingHost: deck.px7Detached ? px7NativeHost.item : null
        recorderRail: true
        active: deck.rightSidePanelCanOpen || deck.px7Detached
    }
    component DeckSideCast: Loader {
        id: sideCast
        required property Item modulePanel
        property var movingHost: null
        readonly property bool carried: !!movingHost?.shadowHost
        parent: carried ? movingHost.shadowHost : dockedSidecarCasts
        property bool recorderRail: false
        property bool mixerRail: false
        readonly property real seamFeather: Math.min(deck.sideMixerShadowLeft,
            mixerRail ? deck.mixerRevealGap : deck.recorderRevealGap)
        x: carried ? movingHost.leftBand - deck.sideMixerShadowLeft
            : modulePanel.x - (mixerRail ? seamFeather : deck.sideMixerShadowLeft)
        readonly property int topLift: 5
        y: (carried ? movingHost.faceTop : modulePanel.y) - topLift
        readonly property real paintWidth: (mixerRail ? deck.sideMixerWidth
            : recorderRail ? deck.rightSidePanelWidth : modulePanel.width) + deck.sideMixerShadowLeft * 2
        width: carried ? paintWidth : modulePanel.width + deck.sideMixerShadowLeft
            + (recorderRail || mixerRail ? seamFeather : deck.sideMixerShadowLeft)
        height: (carried ? movingHost.panelHeight : modulePanel.height) + topLift + 10
        clip: !carried && (recorderRail || mixerRail)

        sourceComponent: Item {
            Canvas {
                objectName: "mediaDeckSideMixerCastInk"
                anchors { top: parent.top; bottom: parent.bottom }
                x: sideCast.mixerRail && !sideCast.carried ? sideCast.width - width : 0
                width: sideCast.paintWidth
                readonly property color ink: deck.housingMaterial.recess
                onInkChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onAvailableChanged: if (available) requestPaint()

                NumberAnimation on opacity {
                    from: 0; to: 1
                    duration: 170
                    easing.type: Easing.OutCubic
                }

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    if (width <= 20 || height <= 20) return;
                    const left = deck.sideMixerShadowLeft, right = width - left;
                    for (let band = 4; band > 0; --band) {
                        const x0 = left - band, x1 = right + band;
                        const y0 = 4 - band, y1 = height - 4 + band;
                        const cut = 10 + band * 0.4;
                        ctx.beginPath();
                        ctx.moveTo(x0 + cut, y0);
                        ctx.lineTo(x1 - cut, y0);
                        ctx.lineTo(x1, y0 + cut);
                        ctx.lineTo(x1, y1 - cut);
                        ctx.lineTo(x1 - cut, y1);
                        ctx.lineTo(x0 + cut, y1);
                        ctx.lineTo(x0, y1 - cut);
                        ctx.lineTo(x0, y0 + cut);
                        ctx.closePath();
                        const falloff = ctx.createLinearGradient(0, y0, 0, y1);
                        // Close contact shadow at the shoulder, without a wide halo.
                        falloff.addColorStop(0, Qt.alpha(ink, .024 + (4-band)*.032));
                        falloff.addColorStop(.025, Qt.alpha(ink, .085 + (4-band)*.055));
                        falloff.addColorStop(.14, Qt.alpha(ink, .027));
                        falloff.addColorStop(.68, Qt.alpha(ink, .05 + (4-band)*.026));
                        falloff.addColorStop(1, Qt.alpha(ink, .085 + (4-band)*.065));
                        ctx.fillStyle = falloff;
                        ctx.fill();
                    }
                }
            }
        }
    }

    // Optical rails stay in the Hi-Fi under-face dock slot. The opener,
    // not the guide hardware, travels with the detached case.
    Item { id: opticalDockGuides }
    // One physical profile: this same dimensions object paints each module's
    // paired guides and determines whether that chassis can be accepted.
    readonly property var nativeDockGuideProfile: ({inset: 29, main: 20, gap: 7, companion: 8, contact: 4})
    function nativeDockGuideFit(revealGap, height) {
        const p = nativeDockGuideProfile;
        return revealGap > 0 && height >= 2 * (p.inset + p.main + p.gap + p.companion) + 4 ? p : null;
    }
    // Paired noninteractive slide guides, with their ends buried under both shells.
    Repeater {
        model: 16
        delegate: MediaDeckDockArm {
            id: recorderSlideLink
            required property int index
            readonly property bool contextSide: index >= 12
            z: contextSide ? deckFrame.z - .3 : 0
            readonly property bool opticalSide: index >= 8 && !contextSide
            readonly property bool mixerSide: index >= 4 && !opticalSide && !contextSide
            readonly property bool extendsRight: mixerSide || opticalSide
            readonly property Item panel: contextSide ? contextTray : opticalSide ? opticalReveal : mixerSide ? sideMixerReveal : rightSidePanel
            parent: opticalSide ? opticalDockGuides : deck.contentItem
            gap: contextSide ? deck.contextTrayGuideGap : opticalSide ? deck.opticalRevealGap
                : mixerSide ? deck.mixerRevealGap : deck.recorderRevealGap
            readonly property real bodyTop: opticalSide ? panel.y + deck.usbReceptacleHeight : panel.y
            readonly property real bodyHeight: opticalSide ? deck.opticalHeight : panel.height
            readonly property bool lower: index % 4 >= 2
            companion: index % 2 === 1
            readonly property int mainThickness: deck.nativeDockGuideProfile.main
            readonly property int mainInset: deck.nativeDockGuideProfile.inset
            objectName: (contextSide ? "mediaDeckContext" : opticalSide ? "mediaDeckOptical" : mixerSide ? "mediaDeckPx6" : "mediaDeckPx7")
                + (lower ? "LowerSlideLink" : "UpperSlideLink") + (companion ? "Companion" : "")
            readonly property int companionThickness: deck.nativeDockGuideProfile.companion
            readonly property int pairGap: deck.nativeDockGuideProfile.gap
            readonly property int edgeInset: companion ? mainInset + mainThickness + pairGap : mainInset
            horizontal: true
            thickness: companion ? companionThickness : mainThickness
            readonly property real railLeft: (extendsRight ? panel.x - gap : panel.x + panel.width) - seatOverlap
            readonly property real railY: bodyTop + (!lower ? edgeInset : bodyHeight - edgeInset - thickness)
            dockPoint: Qt.point(extendsRight ? railLeft : railLeft + gap + seatOverlap * 2, railY)
            modulePoint: Qt.point(extendsRight ? railLeft + gap + seatOverlap * 2 : railLeft, railY)
            // The gap closes over the hardware. It never joins the input mask.
            visible: ((opticalSide || contextSide) ? panel.visible : panel.status === Loader.Ready)
                && !!deck.nativeDockGuideFit(gap, bodyHeight)
        }
    }

    // Two small auxiliary caps straddle the screen's midpoint on the far wall.
    MixerUpperEdgeKey {
        id: mixerUpperEdgeKey
        parent: deck.px6NativeHardware ? mixerHardwareOrigin : deck.contentItem
        objectName: "mediaDeckPx6UpperEdgeKey"
        controlLabel: "CUE"
        verticalDirection: -1
    }
    MixerUpperEdgeKey {
        id: mixerLowerEdgeKey
        parent: deck.px6NativeHardware ? mixerHardwareOrigin : deck.contentItem
        objectName: "mediaDeckPx6LowerEdgeKey"
        controlLabel: "AUX"
        verticalDirection: 1
    }

    component MixerUpperEdgeKey: MouseArea {
        id: key
        required property int verticalDirection
        required property string controlLabel
        readonly property string route: controlLabel.toLowerCase()
        readonly property var screenMenu: sideMixerReveal.item?.routeMenu ?? null
        readonly property bool latched: screenMenu?.routeFamily === route
        readonly property bool capInset: pressed || latched
        readonly property bool heldInk: enabled && capInset
        readonly property real overhang: Math.min(12, deck.mixerTabOverhang)
        readonly property real screenCenter: sideMixerReveal.item?.screenCenterY ?? 55
        x: sideMixerReveal.x + sideMixerReveal.width
        y: Math.round(sideMixerReveal.y + screenCenter + verticalDirection * 19 - height / 2)
        width: overhang
        height: 24
        // Like the PX-7 mode key, let the chassis paint over the buried heel.
        z: -0.5
        visible: (deck.sideMixerCanOpen || deck.px6Detached) && sideMixerReveal.status === Loader.Ready && overhang >= 6
        enabled: visible && deck.mixerControlsReady && screenMenu?.ready === true
        hoverEnabled: enabled
        acceptedButtons: Qt.LeftButton
        function activate() {
            if (enabled) screenMenu.toggleRoute(route);
        }
        onClicked: activate()
        Accessible.role: Accessible.CheckBox
        Accessible.name: controlLabel + " setup page"
        Accessible.description: "Opens settings only; does not activate an audio route."
        Accessible.checked: latched
        Accessible.onPressAction: activate()
        transform: Scale { origin.x: key.width / 2; xScale: -1 }
        Rectangle {
            id: cap
            objectName: "mediaDeckPx6AuxEdgeCap"
            // The cap extends under the shell, but the pointer area does not.
            width: key.width + 3
            height: key.height
            x: key.capInset ? Math.min(3, key.overhang) : 0
            radius: 3
            color: deck.recorderPlatterMid
            border.color: key.heldInk ? Qt.tint(deck.sideKeyMoldedRim, Qt.alpha(Colors.magenta, .78))
                                      : deck.sideKeyMoldedRim
            gradient: Gradient {
                GradientStop { position: 0; color: key.heldInk ? deck.heldOpenerYellow(deck.recorderPlatterLight, .90) : deck.recorderPlatterLight }
                GradientStop { position: 0.55; color: key.heldInk ? deck.heldOpenerYellow(deck.recorderPlatterMid, .88) : deck.recorderPlatterMid }
                GradientStop { position: 1; color: key.heldInk ? deck.heldOpenerYellow(deck.recorderPlatterShade, .82) : deck.recorderPlatterShade }
            }
            ExternalContactShadow {
                corner: 3
                offsetX: 0.65
                offsetY: 1.6
                opacity: 0.58
            }
            ExternalHoverBleed {
                corner: cap.radius
                pressedPaint: key.heldInk
                fillFace: !key.heldInk
                opacity: key.heldInk ? .42 : 1
                visible: key.enabled && (key.containsMouse || key.heldInk)
            }
            SidecarOpenerFaceShadow {
                seamX: key.overhang - cap.x
                corner: cap.radius
            }
            Behavior on x { NumberAnimation { duration: 75; easing.type: Easing.OutCubic } }
            Rectangle {
                objectName: "mediaDeckPx6AuxEdgeNotch"
                x: 2
                y: 4
                width: 1
                height: cap.height - 8
                radius: 0.5
                color: !key.enabled ? deck.recorderPlatterLip : key.heldInk ? Colors.magenta
                    : key.containsMouse ? deck.externalHoverOrange : Colors.cyan
                opacity: key.enabled ? 0.95 : 0.4
                HeldOpenerNotchGlow { visible: key.heldInk }
            }
        }
    }

    // The wall notch and hit area stay registered. The cap rocks in
    // depth, with the near facet swapping as the hinge crosses neutral.
    MediaDeckEdgeRocker {
        id: mixerModeTab
        parent: deck.px6NativeHardware ? mixerHardwareOrigin : deck.contentItem
        objectName: "mediaDeckPx6LowerSideTab"
        x: sideMixerReveal.x + sideMixerReveal.width - 2
        y: Math.round(sideMixerReveal.y + sideMixerReveal.height - deck.recorderTransportHeight + 26.5)
        width: deck.mixerTabOverhang + deck.sideRockerUnderlap
        height: deck.sideRockerHeight
        visible: (deck.sideMixerCanOpen || deck.px6Detached) && sideMixerReveal.status === Loader.Ready
            && deck.mixerTabOverhang >= 6
        enabled: visible && (deck.mixerControlsReady
            || (!deck.sideMixerOpen && deck.mixerSlide <= 0))
        bypassed: deck.mixerFxBypassed
        checked: !bypassed
        artNamePrefix: "mediaDeckPx6Fx"
        hoverInk: deck.externalHoverOrange
        pressInk: Colors.magenta
        Accessible.name: "PX-6 Effects"
        Accessible.description: bypassed ? "FX controls bypassed; settings retained" : "FX controls enabled (no processor assigned)"
        onEnabledChanged: if (!enabled && activeFocus) controlKeys.forceActiveFocus(Qt.OtherFocusReason)
        onBypassRequested: next => deck.mixerFxBypassed = next
    }

    function nativeSidecarDockRect(x, y, width, height) {
        return screen && width > 0 && height > 0
            ? Qt.rect(screen.x + margins.left + x, screen.y + dragScreenTop + y, width, height)
            : Qt.rect(0, 0, 0, 0);
    }
    readonly property var sidecarDockOccluders: !menuOpen ? [] : [
        nativeSidecarDockRect(deckFrame.x, deckFrame.y, deckFrame.width, deckFrame.height),
        ...(mixerControlsReady ? [nativeSidecarDockRect(sideMixerReveal.x, sideMixerReveal.y,
             sideMixerReveal.width, sideMixerReveal.height)] : []),
        ...(recorderControlsReady ? [nativeSidecarDockRect(rightSidePanel.x, rightSidePanel.y,
             rightSidePanel.width, rightSidePanel.height)] : []),
        ...(opticalMotion.ready && opticalReveal.visible
             ? [nativeSidecarDockRect(opticalReveal.x, opticalReveal.y + usbReceptacleHeight, opticalWidth, opticalHeight)] : [])
    ]

    // Sway can return pointer focus to the overlay dock rather than the
    // xdg window beneath it. Passive and scoped to the same etched grip.
    component NativeSidecarDockReturn: Item {
        required property var nativeHost
        readonly property rect gripBox: nativeHost?.dockGrip ?? nativeHost?.moveGrip ?? Qt.rect(0, 0, 0, 0)
        visible: nativeHost?.nativeDockTracking ?? false
        x: gripBox.x - 16
        readonly property int verticalReach: nativeHost?.dockReturnVerticalReach ?? 16
        y: Math.max(0, gripBox.y - verticalReach)
        width: gripBox.width + 32
        height: nativeHost?.dockGuideCapture ? gripBox.y + gripBox.height + verticalReach - y
            : gripBox.height + 32
        HoverHandler {
            blocking: false
            onHoveredChanged: if (hovered) parent.nativeHost?.notifyDockPointerReturn()
        }
    }

    MediaDeckPxNativePortTracking { hosts: [px6NativeHost.item, px7NativeHost.item, opticalNativeHost.item,
        contextNativeHost.item, px1NativeHost.item, px2NativeHost.item, receiverNativeHost.item] }

    component LowerPanelPortWindow: MediaDeckPxNativePortWindow {
        id: lower
        required property string dockId
        required property bool owned
        required property bool lowerShowing
        required property bool lowerFits
        required property rect dockLocal
        required property rect grip
        bareChassis: true
        screen: deck.screen
        moveGrip: grip
        dockGuideCapture: { return {inset: 8, main: 7, gap: 3, companion: 3, contact: 4}; }
        dockOccluders: deck.sidecarDockOccluders
        dockSeat: deck.menuOpen && lowerFits && dockLocal.width === panelWidth && dockLocal.height === panelHeight
            ? deck.nativeSidecarDockRect(dockLocal.x,dockLocal.y,panelWidth,panelHeight) : Qt.rect(0,0,0,0)
        stagedDockMap: deck.pendingNativeDockMap === dockId
        visible: lowerShowing && (owned || (deck.menuOpen && stagedDockMap))
        onStagedMapFinished: positioned => deck.finishNativeDetach(dockId,positioned)
        closeReturnsToDock: owned
        onTuckRequested: deck.closeDetachedModule(dockId)
        onDockRequested: if (dockId === "px1") deck.px1Detached = false; else deck.px2Detached = false;
    }
    Loader {
        id: px1NativeHost
        active: deck.pxNativeDetachAvailable && deck.px1NativeRequested
        onStatusChanged: if (status === Loader.Error) {
            deck.px1Detached = false;
            if (deck.pendingNativeDockMap === "px1") deck.pendingNativeDockMap = "";
        }
        sourceComponent: LowerPanelPortWindow {
            id: nativeKeyboard
            moduleName: "PX-1 Keyboard"
            dockId: "px1"
            owned: deck.px1Detached
            lowerShowing: deck.keyboardShowing
            lowerFits: deck.keyboardPreviewFits
            panelWidth: Math.ceil(deck.px1NativeWidth + (keyboardPreview.item?.chassisExtension ?? 0))
            panelHeight: Math.ceil(deck.px1NativeHeight)
            rightBand: Math.max(0, Math.ceil((keyboardPreview.item?.sideTabOverhang ?? 0)
                - (keyboardPreview.item?.chassisExtension ?? 0)))
            dockLocal: Qt.rect(deck.keyboardInstrumentLeft, deck.px1DockY,
                Math.ceil(deck.keyboardInstrumentWidth + (keyboardPreview.item?.chassisExtension ?? 0)),
                Math.ceil(deck.keyboardInstrumentHeight))
            grip: keyboardPreview.item?.nativeMoveGrip ?? Qt.rect(0,0,0,0)
            Binding { target: nativeKeyboard.faceHost; property: "clip"; value: false }
            extraInput: owned && keyboardLeverInput.enabled
                ? [Qt.rect(keyboardLeverInput.x,keyboardLeverInput.y,keyboardLeverInput.width,keyboardLeverInput.height)] : []
        }
    }
    Loader {
        id: px2NativeHost
        active: deck.pxNativeDetachAvailable && deck.px2NativeRequested
        onStatusChanged: if (status === Loader.Error) {
            deck.px2Detached = false;
            if (deck.pendingNativeDockMap === "px2") deck.pendingNativeDockMap = "";
        }
        sourceComponent: LowerPanelPortWindow {
            id: nativePx2
            moduleName: "PX-2 Controls"
            dockId: "px2"
            owned: deck.px2Detached
            lowerShowing: deck.px2Showing
            lowerFits: deck.px2BodyFits
            panelWidth: Math.ceil(deck.px2NativeWidth)
            panelHeight: Math.ceil(deck.px2NativeHeight)
            dockLocal: Qt.rect(deck.px2PanelLeft, deck.px2DockY,
                Math.ceil(deck.px2PanelWidth), Math.ceil(deck.px2PanelHeight))
            grip: px2Panel.nativeMoveGrip
            rightBand: Math.max(0, Math.ceil(px2Panel.sideTabOverhang))
            Binding { target: nativePx2.faceHost; property: "clip"; value: false }
            extraInput: owned && px2LeverInput.enabled
                ? [Qt.rect(px2LeverInput.x,px2LeverInput.y,px2LeverInput.width,px2LeverInput.height)] : []
        }
    }

    Loader {
        id: receiverNativeHost
        active: deck.pxNativeDetachAvailable && deck.receiverNativeRequested
        onStatusChanged: if (status === Loader.Error) {
            deck.receiverDetached = false;
            if (deck.pendingNativeDockMap === "receiver") deck.pendingNativeDockMap = "";
        }
        sourceComponent: MediaDeckPxNativePortWindow {
            moduleName: deck.receiverModelName + " Receiver"
            bareChassis: true
            leftBand: Math.ceil(deck.receiverSocketNativeWidth * deck.receiverNativeSocketScale) + 3
            rightBand: Math.ceil(6 + 40 * deck.receiverNativeSocketScale) + 3
            panelWidth: deck.receiverNativeWidth
            panelHeight: deck.receiverNativeHeight
            screen: deck.screen
            moveGrip: Qt.rect(leftBand + 5,faceTop + 1,
                Math.min(112,panelWidth-5),Math.min(22,panelHeight))
            dockSeat: {
                if (!deck.menuOpen || !receiverMotion.ready || receiverSection.width<panelWidth
                        || receiverSection.height<panelHeight) return Qt.rect(0,0,0,0);
                const at=receiverSection.mapToItem(deck.contentItem,0,0);
                return deck.nativeSidecarDockRect(at.x,at.y,panelWidth,panelHeight);
            }
            stagedDockMap: deck.pendingNativeDockMap === "receiver"
            visible: deck.receiverDetached || (deck.menuOpen && stagedDockMap && receiverMotion.ready)
            closeReturnsToDock: deck.receiverDetached
            onTuckRequested: deck.closeDetachedModule("receiver")
            onStagedMapFinished: positioned => deck.finishNativeDetach("receiver",positioned)
            onDockRequested: if (deck.menuOpen && receiverMotion.ready) deck.receiverDetached=false
        }
    }

    Loader {
        id: contextNativeHost
        active: deck.pxNativeDetachAvailable && deck.contextTrayNativeRequested
        onStatusChanged: if (status === Loader.Error) {
            deck.contextTrayDetached = false;
            if (deck.pendingNativeDockMap === "tray") deck.pendingNativeDockMap = "";
        }
        sourceComponent: MediaDeckPxNativePortWindow {
            moduleName: "Hi-Fi Context Tray"
            bareChassis: true
            upperBand: trayDisplaySelector.height
            lowerBand: Math.ceil(Math.max(trayPatchIn.height,contextTrayHdmiBottom.height,
                contextTrayUsbCBottom.height,trayEthernet.height)) + 3
            leftBand: Math.max(deck.sideKeyOverhang + 4, deck.contextTrayAntennaWidth + 2)
            rightBand: deck.sideMixerGap + 4
            dockGuideCapture: deck.nativeDockGuideFit(deck.contextTrayGuideGap, deck.contextDetachedHeight)
            dockOccluders: deck.sidecarDockOccluders.concat(
                [deck.nativeSidecarDockRect(contextTray.x,contextTray.y,contextTray.width,contextTray.height)])
            moveGrip: Qt.rect(leftBand + contextTrayTitle.x, faceTop + contextTrayTitle.y,
                contextTrayTitle.width, contextTrayTitle.height)
            initialPlacementRegion: moveGrip
            extraInput: [contextTrayOpener,rightSidePanelKey,sideMixerKey,receiverBayKey,
                         contextWifiAntenna,trayPictureBypass,trayDisplaySelector].map(
                item => item.enabled && item.parent === shadowHost
                    && (item !== contextWifiAntenna || item.controlsReady)
                    ? Qt.rect(item.x,item.y,(item === contextWifiAntenna || item === trayDisplaySelector) ? item.width
                        : item === contextTrayOpener ? deck.contextTrayOpenerExposed
                        : item === trayPictureBypass ? deck.contextSwitchBypassOutset : deck.sideKeyOverhang,item.height)
                    : Qt.rect(0,0,0,0))
            dockSeat: deck.contextTrayDetachAvailable && contextTrayMotion.ready
                && deck.contextDetachedHeight <= contextTray.height + 1
                ? deck.nativeSidecarDockRect(contextTray.x, contextTray.y,
                    deck.contextDetachedWidth, deck.contextDetachedHeight) : Qt.rect(0,0,0,0)
            panelWidth: deck.contextDetachedWidth
            panelHeight: deck.contextDetachedHeight
            screen: deck.screen
            stagedDockMap: deck.pendingNativeDockMap === "tray"
            visible: (deck.contextTrayDetached || (deck.menuOpen && stagedDockMap)) && contextTrayMotion.ready
            closeReturnsToDock: deck.contextTrayDetached
            onTuckRequested: deck.closeDetachedModule("tray")
            onStagedMapFinished: positioned => deck.finishNativeDetach("tray", positioned)
            onDockRequested: deck.contextTrayDetached = false
        }
    }

    Loader {
        id: px6NativeHost
        active: deck.pxNativeDetachAvailable && deck.px6NativeHostRequested
        onStatusChanged: if (status === Loader.Error) {
            deck.px6Detached = false;
            if (deck.pendingNativeDockMap === "px6") deck.pendingNativeDockMap = "";
        }
        sourceComponent: MediaDeckPxNativePortWindow {
            moduleName: "PX-6"
            bareChassis: true
            dockGuideCapture: deck.nativeDockGuideFit(deck.mixerRevealGap, deck.sidecarChassisHeight)
            dockOccluders: deck.sidecarDockOccluders
            upperBand: Math.max(deck.nativeCordUpperBand, Math.ceil(deck.usbReceptacleHeight) + 2)
            lowerBand: Math.max(deck.nativeCordLowerBand, Math.ceil(deck.speakerModuleHeight) + 2)
            leftBand: deck.sideMixerShadowLeft
            rightBand: Math.max(deck.sideMixerShadowLeft, deck.mixerTabOverhang + 2)
            extraInput: [
                deck.accessoryRect(mixerUpperEdgeKey,accessoryHost,mixerUpperEdgeKey.enabled),
                deck.accessoryRect(mixerLowerEdgeKey,accessoryHost,mixerLowerEdgeKey.enabled),
                deck.accessoryRect(mixerModeTab,accessoryHost,mixerModeTab.enabled)
            ]
            accessoryInput: mixerHangingSpeaker.hitArea.enabled
                ? Qt.rect(mixerHangingSpeaker.x - deck.mixerChassisOrigin + leftBand + 2,
                    faceTop + panelHeight + 6, mixerHangingSpeaker.width - 4,
                    mixerHangingSpeaker.height - 8) : Qt.rect(0,0,0,0)
            accessoryThroat: mixerHangingSpeaker.hitArea.enabled
                ? Qt.rect(mixerHangingSpeaker.x - deck.mixerChassisOrigin + leftBand + Math.ceil(mixerHangingSpeaker.width * .17),
                    faceTop + panelHeight, Math.floor(mixerHangingSpeaker.width * .66), 7) : Qt.rect(0,0,0,0)
            moveGrip: {
                const g = sideMixerReveal.item?.nativeMoveGrip;
                return g ? Qt.rect(g.x + leftBand,g.y + faceTop,g.width,g.height) : Qt.rect(0,0,0,0);
            }
            dockSeat: deck.menuOpen && deck.screen && deck.mixerControlsReady
                ? Qt.rect(deck.screen.x + deck.margins.left + deck.mixerChassisOrigin,
                          deck.screen.y + deck.dragScreenTop + sideMixerReveal.y,
                          deck.sideMixerWidth, deck.sidecarChassisHeight)
                : Qt.rect(0, 0, 0, 0)
            panelWidth: deck.sideMixerWidth
            panelHeight: deck.sidecarChassisHeight
            screen: deck.screen
            stagedDockMap: deck.pendingNativeDockMap === "px6"
            visible: (deck.px6Detached || (deck.menuOpen && stagedDockMap)) && deck.mixerControlsReady
            closeReturnsToDock: deck.px6Detached
            onTuckRequested: deck.closeDetachedModule("px6")
            onStagedMapFinished: positioned => deck.finishNativeDetach("px6", positioned)
            onDockRequested: deck.px6Detached = false
        }
    }

    Loader {
        id: px7NativeHost
        active: deck.pxNativeDetachAvailable && deck.px7NativeHostRequested
        onStatusChanged: if (status === Loader.Error) {
            deck.px7Detached = false;
            if (deck.pendingNativeDockMap === "px7") deck.pendingNativeDockMap = "";
        }
        sourceComponent: MediaDeckPxNativePortWindow {
            moduleName: "PX-7"
            bareChassis: true
            dockGuideCapture: deck.nativeDockGuideFit(deck.recorderRevealGap, deck.sidecarChassisHeight)
            dockOccluders: deck.sidecarDockOccluders
            upperBand: Math.max(28,deck.nativeCordUpperBand)
            lowerBand: Math.max(deck.nativeCordLowerBand, Math.ceil(deck.speakerModuleHeight) + 2)
            leftBand: Math.ceil(Math.max(deck.recorderRockerOverhang,deck.recorderModeKeyOverhang)) + 2
            rightBand: deck.sideMixerShadowLeft
            moveGrip: {
                const g = rightSidePanel.item?.nativeMoveGrip;
                return g ? Qt.rect(g.x + leftBand,g.y + faceTop,g.width,g.height) : Qt.rect(0,0,0,0);
            }
            accessoryInput: recorderHangingSpeaker.hitArea.enabled
                ? Qt.rect(recorderHangingSpeaker.x - deck.recorderCaseOrigin + leftBand + 2,
                    faceTop + panelHeight + 6, recorderHangingSpeaker.width - 4,
                    recorderHangingSpeaker.height - 8) : Qt.rect(0,0,0,0)
            accessoryThroat: recorderHangingSpeaker.hitArea.enabled
                ? Qt.rect(recorderHangingSpeaker.x - deck.recorderCaseOrigin + leftBand + Math.ceil(recorderHangingSpeaker.width * .17),
                    faceTop + panelHeight, Math.floor(recorderHangingSpeaker.width * .66), 7) : Qt.rect(0,0,0,0)
            extraInput: {
                const tab = deck.accessoryRect(recorderTab,accessoryHost,recorderTab.enabled);
                const rocker = deck.accessoryRect(recorderRocker,accessoryHost,deck.recorderControlsReady);
                const cassette = deck.accessoryRect(px7Cassette,accessoryHost,px7Cassette.visible && px7Cassette.accessReady);
                const grip = px7Cassette.grip;
                return [
                    Qt.rect(tab.x+recorderTab.thumbLeft-1,tab.y,tab.width>0?recorderTab.thumbWidth+2:0,tab.height),
                    Qt.rect(tab.x,tab.y+tab.height-7,tab.width,10),
                    deck.accessoryRect(recorderTopMemoKey,accessoryHost,recorderTopMemoKey.available),
                    deck.accessoryRect(recorderLiveModeKey,accessoryHost,recorderLiveModeKey.available),
                    Qt.rect(rocker.x,rocker.y+2,Math.max(0,rocker.width-11),recorderRocker.laneHeight),
                    Qt.rect(rocker.x,rocker.y+recorderRocker.lowerStart,Math.max(0,rocker.width-11),recorderRocker.laneHeight),
                    Qt.rect(cassette.x+grip.x,cassette.y+grip.y,
                        cassette.width > 0 ? grip.width : 0,cassette.width > 0 ? grip.height : 0)
                ];
            }
            dockSeat: deck.menuOpen && deck.screen && deck.recorderControlsReady
                ? Qt.rect(deck.screen.x + deck.margins.left + rightSidePanel.x,
                          deck.screen.y + deck.dragScreenTop + rightSidePanel.y,
                          deck.rightSidePanelWidth, deck.sidecarChassisHeight)
                : Qt.rect(0, 0, 0, 0)
            panelWidth: deck.rightSidePanelWidth
            panelHeight: deck.sidecarChassisHeight
            screen: deck.screen
            stagedDockMap: deck.pendingNativeDockMap === "px7"
            visible: (deck.px7Detached || (deck.menuOpen && stagedDockMap)) && deck.recorderControlsReady
            closeReturnsToDock: deck.px7Detached
            onTuckRequested: deck.closeDetachedModule("px7")
            onStagedMapFinished: positioned => deck.finishNativeDetach("px7", positioned)
            onDockRequested: deck.px7Detached = false
        }
    }

    Loader {
        id: opticalNativeHost
        active: deck.pxNativeDetachAvailable && deck.opticalNativeHostRequested
        onStatusChanged: if (status === Loader.Error) {
            deck.opticalDetached = false;
            if (deck.pendingNativeDockMap === "optical") deck.pendingNativeDockMap = "";
        }
        sourceComponent: MediaDeckPxNativePortWindow {
            moduleName: "Optical"
            bareChassis: true
            dockGuideCapture: deck.nativeDockGuideFit(deck.opticalRevealGap, deck.opticalHeight)
            dockOccluders: deck.sidecarDockOccluders
            upperBand: Math.max(Math.ceil(opticalEthernet.height)+2,
                deck.opticalFixedPorts ? OpticalPorts.hdmiOverhead : Math.ceil(deck.usbReceptacleHeight) + 2)
            lowerBand: Math.ceil(Math.max(JackDimensions.collarDepth * deck.sharedJackScale,deck.usbReceptacleHeight)) + 2
            leftBand: Math.max(deck.opticalDockGap + 4, Math.ceil(JackDimensions.collarSpan * deck.sharedJackScale / 2) + 4)
            rightBand: Math.max(deck.mixerKeyOverhang, Math.ceil(6 * deck.sharedJackScale) + 2,
                deck.opticalFixedPorts ? Math.ceil(3 + JackDimensions.collarSpan*deck.sharedJackScale/2) + 2 : 0,
                Math.ceil(opticalSpindle.x + opticalSpindle.spindleCenter.x
                    + opticalSpindle.fullDiameter * .635 - deck.opticalWidth) + 2)
            extraInput: [deck.accessoryRect(opticalKey,shadowHost,opticalKey.carried && opticalKey.enabled)]
            moveGrip: {
                const g = opticalHousing.nativeMoveGrip;
                return Qt.rect(g.x + leftBand,g.y + faceTop,g.width,g.height);
            }
            dockSeat: deck.menuOpen && deck.screen && opticalMotion.ready && opticalReveal.visible
                ? Qt.rect(deck.screen.x + deck.margins.left + opticalReveal.x + opticalBoard.x,
                          deck.screen.y + deck.dragScreenTop + opticalReveal.y + deck.usbReceptacleHeight,
                          deck.opticalWidth, deck.opticalHeight)
                : Qt.rect(0, 0, 0, 0)
            panelWidth: deck.opticalWidth
            panelHeight: deck.opticalHeight
            screen: deck.screen
            stagedDockMap: deck.pendingNativeDockMap === "optical"
            visible: (deck.opticalDetached || (deck.menuOpen && stagedDockMap)) && opticalMotion.ready
            closeReturnsToDock: deck.opticalDetached
            onTuckRequested: deck.closeDetachedModule("optical")
            onStagedMapFinished: positioned => deck.finishNativeDetach("optical", positioned)
            onDockRequested: deck.opticalDetached = false
        }
    }

    // The mixer slides right from behind the lower bay. It does not create
    // an audio owner or change the route simply by being opened.
    Loader {
        id: sideMixerReveal
        objectName: "mediaDeckSideMixerPanel"
        width: deck.mixerRevealWidth
        height: deck.sidecarChassisHeight
        x: deckFrame.x + deckFrame.width + deck.mixerRevealGap
        y: deck.sidecarRestTop
        clip: true
        active: deck.sideMixerCanOpen || deck.px6Detached
        sourceComponent: Item {
            id: mixerFaceDock
            anchors.fill: parent
            readonly property real screenCenterY: mixerFacePanel.px6ScreenCenterY
            readonly property real screenCenterX: mixerFacePanel.px6ScreenCenterX
            readonly property var channelSurface: mixerFacePanel.channelSurface
            readonly property var routeMenu: mixerFacePanel.px6RouteMenu
            readonly property rect nativeMoveGrip: mixerFacePanel.nativeMoveGrip
            NativeSidecarDockReturn { nativeHost: px6NativeHost.item }
            DeckSidePanelFace {
                id: mixerFacePanel
                objectName: "mediaDeckSideMixerChassis"
                parent: deck.pxNativeDetachAvailable && deck.px6Detached && px6NativeHost.item
                    ? px6NativeHost.item.faceHost : mixerFaceDock
                x: parent === mixerFaceDock ? parent.width - width : 0
                width: deck.sideMixerWidth
                height: parent.height
                heading: "PX//6"
                rightFacing: true
            }
        }
    }

    Loader {
        id: rightSidePanel
        objectName: "mediaDeckRightSidePanel"
        x: deckFrame.x - width - deck.recorderRevealGap
        y: deck.sidecarRestTop
        width: deck.recorderRevealWidth
        height: deck.sidecarChassisHeight
        clip: true
        active: deck.rightSidePanelCanOpen || deck.px7Detached
        sourceComponent: Item {
            id: recorderFaceDock
            anchors.fill: parent
            readonly property real chassisOffset: recorderFace.x
            readonly property real screenCenterX: recorderFace.recorderScreenCenterX
            readonly property var transport: recorderFace.takeTransport
            readonly property rect nativeMoveGrip: recorderFace.nativeMoveGrip
            NativeSidecarDockReturn { nativeHost: px7NativeHost.item }
            DeckSidePanelFace {
                id: recorderFace
                objectName: "mediaDeckRightPanelChassis"
                parent: deck.pxNativeDetachAvailable && deck.px7Detached && px7NativeHost.item
                    ? px7NativeHost.item.faceHost : recorderFaceDock
                width: deck.rightSidePanelWidth
                enabled: deck.recorderControlsReady
                height: parent.height
                heading: "PX//7"
                showsTransport: true
            }
        }
    }

    // Both grips use the existing native nameplate's unobstructed area.
    // Pulling either rail changes the same physical gap used by the
    // displayed body, socket mounts, media, and native dock-return seat.
    MediaDeckConnectedSideGrip {
        id: mixerConnectedRail
        objectName: "mediaDeckPx6ConnectedRailGrip"
        moduleName: "PX-6"
        stockGap: deck.sideMixerGap
        slideProgress: deck.mixerSlide
        surfaceReserved: deck.mixerSurfaceReserved
        outputRoom: deck.shadowOutputWidth - deck.visualChassisLeft - deck.panelWidth - deck.surfaceRight
        readonly property rect nameplate: sideMixerReveal.item?.nativeMoveGrip ?? Qt.rect(0,0,0,0)
        x: deck.mixerChassisOrigin + nameplate.x
        y: sideMixerReveal.y + nameplate.y
        width: nameplate.width
        height: nameplate.height
        z: deckFrame.z + .2
        visible: deck.menuOpen && deck.mixerControlsReady && !deck.px6Detached && extraRoom > 0 && width > 0 && height > 0
        enabled: visible && !plugDragLayer.owner
    }
    MediaDeckConnectedSideGrip {
        id: recorderConnectedRail
        objectName: "mediaDeckPx7ConnectedRailGrip"
        moduleName: "PX-7"
        sideDirection: -1
        stockGap: deck.sideMixerGap
        slideProgress: deck.recorderSlide
        surfaceReserved: deck.recorderSurfaceReserved
        outputRoom: Math.min(deck.restingChassisLeft,deck.recorderChassisLeft)
            - deck.rightSidePanelWidth - deck.recorderPad
        readonly property rect nameplate: rightSidePanel.item?.nativeMoveGrip ?? Qt.rect(0,0,0,0)
        x: deck.recorderCaseOrigin + nameplate.x
        y: rightSidePanel.y + nameplate.y
        width: nameplate.width
        height: nameplate.height
        z: deckFrame.z + .2
        visible: deck.menuOpen && deck.recorderControlsReady && !deck.px7Detached && extraRoom > 0 && width > 0 && height > 0
        enabled: visible && !plugDragLayer.owner
    }

    // Docked hardware clips at the Hi-Fi edge. Moving the real mount keeps
    // its painted collar and routing identity in the same optical position.
    Item {
        id: mixerHardwareClip
        x: deckFrame.x + deckFrame.width
        width: Math.max(0, deck.hardwarePaintRight + mixerConnectedRail.extraRoom - x)
        height: deck.height
        clip: true
        z: 1

    }
    Item {
        id: mixerHardwareOrigin
        parent: deck.px6NativeHardware ?? mixerHardwareClip
        x: deck.px6NativeHardware ? px6NativeHost.item.leftBand - deck.mixerChassisOrigin : -parent.x
        y: deck.px6NativeHardware ? px6NativeHost.item.faceTop - sideMixerReveal.y : 0
    }
    Item {
        id: mixerUnderbodyOrigin
        parent: deck.px6NativeHardware ?? deck.contentItem
        x: deck.px6NativeHardware ? px6NativeHost.item.leftBand - deck.mixerChassisOrigin : 0
        y: deck.px6NativeHardware ? px6NativeHost.item.faceTop - sideMixerReveal.y : 0
    }
    Item {
        id: recorderHardwareClip
        width: Math.max(0, deckFrame.x)
        height: deck.height
        clip: true
        z: 1
    }
    Item {
        id: recorderHardwareOrigin
        parent: deck.px7NativeHardware ?? recorderHardwareClip
        x: deck.px7NativeHardware ? px7NativeHost.item.leftBand - deck.recorderCaseOrigin : 0
        y: deck.px7NativeHardware ? px7NativeHost.item.faceTop - rightSidePanel.y : 0
    }
    Item {
        id: recorderUnderbodyOrigin
        parent: deck.px7NativeHardware ?? deck.contentItem
        x: deck.px7NativeHardware ? px7NativeHost.item.leftBand - deck.recorderCaseOrigin : 0
        y: deck.px7NativeHardware ? px7NativeHost.item.faceTop - rightSidePanel.y : 0
    }

    // Keep the entire mouth inside the straight lower edge. Allow for
    // the 10px real case cut, the tapered mouth's approach and its stroke.
    readonly property real recorderTapeMinimumLeft: 18
    readonly property real recorderTapePreferredLeft: 24
    readonly property real recorderTapeRightLimit: rightSidePanelWidth - speakerModuleWidth
        - Math.round(rightSidePanelWidth * .075) - 2
    readonly property real recorderTapeFitScale: Math.max(0,
        Math.min(loadedMp3Cassette.item?.fitScale ?? 0,
            (recorderTapeRightLimit - recorderTapeMinimumLeft) / Math.max(1, px7Cassette.sourceBounds.width)))
    // Admission allows up to .6 px beyond the nominal fit. The magazine can
    // eject a cassette 20 px below the mouth (10 px loose gap + 10 px).
    readonly property real recorderCassetteExitWidth: recorderTapeFitScale > 0
        ? px7Cassette.sourceBounds.width * recorderTapeFitScale + .6 : 0
    readonly property real recorderCassetteExitRight: recorderCassetteExitWidth > 0
        ? Math.min(recorderTapeRightLimit + .25, recorderTapePreferredLeft + recorderCassetteExitWidth) : 0
    readonly property real recorderCassetteExitBottom: recorderCassetteExitWidth > 0
        ? Math.min(shadowOutputHeight - dragScreenTop - 2,
            px7Cassette.y + 20 + recorderCassetteExitWidth * px7Cassette.sourceBounds.height
                / Math.max(1, px7Cassette.sourceBounds.width)) : 0
    // The physical slit is visible even without a folder-backed cassette.
    // Keep its opening the same width as a tape would use at this fit.
    readonly property real recorderCassetteMouthWidth: px7Cassette.tapeWidth > 0 ? px7Cassette.tapeWidth
        : Math.max(0, px7Cassette.sourceBounds.width * recorderTapeFitScale)
    // Give the painted rail 4 px of clearance per side without resizing
    // the tape or changing the receipt used for pickup and return.
    readonly property real recorderMouthSideClearance: 4
    readonly property real recorderTapeLeft: Math.max(recorderTapeMinimumLeft - 3,
        Math.min(recorderTapePreferredLeft, Math.floor(recorderTapeRightLimit
            - recorderCassetteMouthWidth - (recorderMouthSideClearance - 1) + .01)))
    readonly property bool recorderFullTapeRoom: !px7Detached && recorderControlsReady
        && (px7Cassette.available || PhysicalCassette.valid(px7LooseTape.token))
        && px7Cassette.bayFitScale > 0
        && recorderTapeLeft + px7Cassette.tapeWidth <= recorderTapeRightLimit + .25
        && px7Cassette.y + px7Cassette.height + 2 <= shadowOutputHeight - dragScreenTop

    // A captured tape owns one physical identity. During any overlap the
    // real PX-7 face paints in front of the projection, including its chamfer.
    function px7TapeScreenPoint(local) {
        const p = px7Cassette.mapToItem(contentItem,local.x,local.y);
        return Qt.point(p.x + margins.left,p.y + dragScreenTop);
    }
    function px7TapeLocal(global) {
        const p = px7TapeScreenPoint(Qt.point(0,0));
        return Qt.point(global.x-p.x,global.y-p.y);
    }
    // One physical token stays with PX-7, the desktop, or one seated bay.
    // Tape A explicitly selects the validated cassette folder if needed.
    // Tape B is an independent silent seat and never switches Library.
    property var physicalTapeA: null
    property var cassetteEjectPlan: null
    readonly property bool tapeAPlaybackBlocked: !!physicalTapeA && !loadedMp3Cassette.item?.lidClosed
        && libraryFolderState?.activeFolder === physicalTapeA.folder
        && playbackController === ownedMpd
    readonly property bool tapeAOwnsLibraryPlay: !!physicalTapeA && transportMode === "mpd"
        && splitLibraryView && playbackController === ownedMpd
    readonly property var tapeAPlayTicket: {
        const owner = ownedMpd.ownerStamp(ownedMpd.snapshot);
        const folder = libraryFolderState;
        return menuOpen && tapeAOwnsLibraryPlay && !!loadedMp3Cassette.item?.lidClosed
            && owner && !cassetteEjectPlan && !bayCassetteAdmission && !pendingLoadController
            && ownedMpd.permittedRoute && !ownedMpd.errorText && !ownedMpd.busy
            && ownedMpd.snapshot?.session?.observed === true
            && folder?.state === "ready" && folder.activeFolder === physicalTapeA?.folder
            ? {tape:physicalTapeA,owner} : null;
    }
    Connections {
        target: ownedMpd
        function onLibraryCassettePlayFinished(accepted, reason) {
            if (!deck.tapeAOwnsLibraryPlay) return;
            deck.browserStatus = accepted ? "TAPE A PLAYING" : "TAPE A NOT PLAYED / " + (reason || "TRY AGAIN");
        }
    }
    function cassetteToken(which) {
        return which === "A" ? physicalTapeA : which === "B" ? tapeB.physicalCassette : null;
    }
    function cassetteAudioEjectProof(which,object) {
        if (which === "B") return {mode:"silent"};
        const folder = libraryFolderState;
        if (!folder?.activeFolder || folder.state !== "ready" || !ownedMpd.permittedRoute || ownedMpd.errorText
                || !ownedMpd.snapshot?.session?.observed) return null;
        if (folder.activeFolder !== object.folder) return {mode:"other-folder"};
        const session = ownedMpd.snapshot.session;
        const owner = ownedMpd.ownerStamp(ownedMpd.snapshot);
        if (!owner || (ownedMpd.activeRequest && ownedMpd.activeRequest.action !== "snapshot")) return null;
        if (!ownedMpd.loaded && ["stop","unloaded"].includes(session.state)) return {mode:"silent"};
        const cue = ownedMpd.playTarget(ownedMpd.snapshot);
        if (cue?.source !== "local-mpd" || !cue.queueId) return null;
        if (["play","pause"].includes(session.state) && (!session.ownedByController
                || String(session.current?.queueId ?? "") !== cue.queueId || session.current?.ref?.id !== cue.id))
            return null;
        return {mode:"owned-cue",owner,cue};
    }
    property var bayCassettePreview: null
    property var bayCassetteAdmission: null
    property real bayCassetteDepth: 0
    // Observed playback animates the physical tape, but does not relabel it.
    readonly property var physicalTapeAMedia: physicalTapeA && libraryFolderState?.activeFolder === physicalTapeA.folder
        ? cassetteView : null

    function cassetteBayTarget(which, object) {
        if (which==="OPTICAL") {
            const mouth=opticalCartridgeMouth();
            const turn=px7LooseTape.token === object ? px7LooseTape.quarterTurns : 0;
            if (!mouth || ![1,3].includes(turn) || opticalCartridgeCdHover || !PhysicalCassette.valid(object)
                    || px7LooseTape.parkedOutput!==screen || !opticalCanStageCartridge(object.height,object.width)
                    || opticalCassetteMagazine.length>=opticalCassetteLimit
                    || opticalCassetteMagazine.some(t=>t.media.id===object.id || t.media.folder===object.folder))
                return null;
            return {which,turn,rect:Qt.rect(mouth.x-object.height/2,mouth.y,object.height,object.width),epoch:""};
        }
        if (px7LooseTape.turned) return null;
        const bay = which === "A" ? loadedMp3Cassette.item : tapeB.bay;
        if (!PhysicalCassette.valid(object) || !menuOpen || px7LooseTape.parkedOutput !== screen
                || !bay?.visible || !bay.lidOpen || bay.lidAngle < 105
                || bay.loaded || !bay.canFitPhysical(object)) return null;
        if (which === "A") {
            const now = Date.now();
            const session = ownedMpd.snapshot?.session;
            const sameFolder = libraryFolderState?.activeFolder === object.folder;
            const cassetteSwitch = bayCassetteAdmission?.object === object
                && bayCassetteAdmission.target.which === "A"
                && ["request-folder","index-folder"].includes(bayCassetteAdmission.phase);
            if (physicalTapeA || catalogSource !== "local-mpd" || transportMode !== "mpd"
                    || cassetteOwner !== ownedMpd || !ownedMpd.permittedRoute || ownedMpd.errorText
                    || !ownedMpd.ownerStamp(ownedMpd.snapshot)?.epoch
                    || !ownedMpd.lastRouteObservationAt || now-ownedMpd.lastRouteObservationAt > 3200
                    || (!cassetteSwitch && (libraryFolderState?.state !== "ready"
                        || (!sameFolder && (!splitLibraryView || !managedLibrary.ready || libraryPlayerNeedsUpdate))))
                    || !!queuedLibraryFolder || !!requestedLibraryFolder
                    || !session?.observed || !["stop","unloaded"].includes(session.state)
                    || ownedMpd.loaded || pendingLoadController || pendingLibraryFavoritePlay
                    // A folder readback refreshes the visible Queue count.
                    // Accept that read-only request, not load/seek/play or edits.
                    || (ownedMpd.activeRequest && !["snapshot","queue"].includes(ownedMpd.activeRequest.action)
                        && (!cassetteSwitch || ownedMpd.activeRequest.action !== "library-folder-set")))
                return null;
        } else if (tapeB.seated) return null;
        return {which,rect:cassetteBayFaceRect(bay,object.scale),
            epoch:which==="A" ? ownedMpd.ownerStamp(ownedMpd.snapshot).epoch : "",
            route:which==="A" ? ownedMpd.routeKey : ""};
    }
    function cassetteBayFaceRect(bay, scale) {
        const face = bay.physicalFrontAt(scale);
        const p = bay.mapToItem(contentItem,face.x,face.y);
        return Qt.rect(p.x+margins.left,p.y+dragScreenTop,face.width,face.height);
    }
    function reportCassetteBayRefusal(object) {
        if (!PhysicalCassette.valid(object) || !menuOpen || px7LooseTape.parkedOutput !== screen) return;
        for (const which of ["A","B"]) {
            const bay = which === "A" ? loadedMp3Cassette.item : tapeB.bay;
            if (!bay?.visible) continue;
            const bed = cassetteBayFaceRect(bay,bay.fitScale);
            const pose = px7LooseTape.pose;
            if (Math.abs(pose.x + pose.width/2 - bed.x - bed.width/2) > bed.width*.52
                    || Math.abs(pose.y + pose.height/2 - bed.y - bed.height/2) > bed.height*.52) continue;
            if (!bay.lidOpen || bay.lidAngle < 105) browserStatus = "OPEN TAPE " + which + " FULLY BEFORE LOADING";
            else if (bay.loaded) browserStatus = "TAPE " + which + " ALREADY OCCUPIED";
            else if (!bay.canFitPhysical(object)) browserStatus = "CASSETTE TOO LARGE FOR TAPE " + which;
            else if (which === "A" && libraryFolderState?.activeFolder !== object.folder
                    && (!splitLibraryView || !managedLibrary.ready || libraryPlayerNeedsUpdate))
                browserStatus = "PREPARE HI-FI LIBRARY BEFORE SWITCHING TAPE A";
            else if (which === "A" && !cassetteBayTarget(which,object))
                browserStatus = "STOP LIBRARY PLAYBACK / VERIFY TAPE A OWNER";
            else browserStatus = "ALIGN CASSETTE WITH THE TAPE " + which + " TRANSPORT";
            return;
        }
    }
    function pointFitsCassetteBay(target, pose) {
        if (target.which==="OPTICAL")
            return opticalSourceCartridge.aligns(pose.x,pose.y,pose.width,target.rect.x+target.rect.width/2,target.rect.y);
        return Math.abs(pose.x-target.rect.x) <= Math.max(12,target.rect.width*.23)
            && Math.abs(pose.y-target.rect.y) <= Math.max(10,target.rect.height*.26);
    }
    function sameCassetteBayPose(a,b) {
        return a && b && a.which === b.which && a.turn === b.turn && a.epoch === b.epoch && a.route === b.route
            && Math.abs(a.rect.x-b.rect.x) <= 2 && Math.abs(a.rect.y-b.rect.y) <= 2
            && Math.abs(a.rect.width-b.rect.width) <= 1 && Math.abs(a.rect.height-b.rect.height) <= 1;
    }
    function retireCassettePreview() {
        bayCassetteDepth = 0;
        bayCassettePreview = null;
        bayCassetteAdmission = null;
        px7LooseTape.receiving = false;
        px7LooseTape.mountedProjection = false;
    }
    function projectHiFiLooseTape(object) {
        if (bayCassetteAdmission) return true;
        for (const which of ["OPTICAL","A","B"]) {
            const target = cassetteBayTarget(which,object);
            if (!target || !pointFitsCassetteBay(target,px7LooseTape.pose)) continue;
            bayCassettePreview = target;
            px7LooseTape.acceptsSeat = false;
            px7LooseTape.mountedProjection = which!=="OPTICAL";
            px7Cassette.projectionActive = px7Cassette.projectionAtMouth = false;
            return true;
        }
        bayCassettePreview = null;
        return false;
    }
    function beginHiFiCassetteSeat(object) {
        const shown = bayCassettePreview;
        // A fast last move can reach the exact Optical mouth before its
        // preview is painted. Recheck the released position, not the paint.
        const target = shown ? cassetteBayTarget(shown.which,object) : cassetteBayTarget("OPTICAL",object);
        if (!target || !pointFitsCassetteBay(target,px7LooseTape.pose) || cassetteFolderProof.running)
            return false;
        bayCassetteAdmission = {object,target,phase:"verify-folder"};
        px7LooseTape.receiving = true;
        cassetteFolderProof.reply = "";
        cassetteFolderProof.haveReply = cassetteFolderProof.exited = false;
        const verify=object.folderIdentity ? [Quickshell.shellPath("scripts/media/shelf_media_source.py"),
            "tape-exact",object.folder,object.folderIdentity] : [Quickshell.shellPath("scripts/media/hifi_choose_directory.py"),
            target.which==="OPTICAL" ? "--verify-existing-identity" : "--verify-existing",object.folder];
        cassetteFolderProof.exec(["/usr/bin/python3","-B"].concat(verify));
        return true;
    }
    function finishHiFiCassetteSeat() {
        const exact = bayCassetteAdmission;
        if (!exact || px7LooseTape.token !== exact.object) {
            retireCassettePreview();
            return;
        }
        const target = cassetteBayTarget(exact.target.which,exact.object);
        if (!sameCassetteBayPose(target,exact.target)) {
            retireCassettePreview();
            return;
        }
        if (target.which === "A" && (libraryFolderState?.state !== "ready"
                || libraryFolderState.activeFolder !== exact.object.folder)) {
            browserStatus = "TAPE A LIBRARY FOLDER NOT VERIFIED / NOT INSERTED";
            retireCassettePreview();
            return;
        }
        const placed = target.which === "B" ? tapeB.seatPhysicalCassette(exact.object)
            : target.which === "OPTICAL" ? stageOpticalCartridge({kind:"tape",media:exact.object,feedTurns:target.turn,
                label:exact.object.label,folderIdentity:exact.folderIdentity}) : true;
        if (placed) {
            if (target.which === "A") {
                physicalTapeA = exact.object;
                if (exact.switched) {
                    browserControls.queryText = "";
                    browseIndex = 0;
                    navigationZone = 1;
                }
                browserStatus = "TAPE A INSERTED / CLOSE TO PLAY";
            }
            px7LooseTape.retire(exact.object);
        }
        retireCassettePreview();
    }
    function cassetteExitPlacement(which, object) {
        const bay = which === "A" ? loadedMp3Cassette.item : tapeB.bay;
        if (!object || !bay?.visible || !screen || px7LooseTape.token) return null;
        const bounds = PhysicalCassette.front;
        const p = bay.transportItem.mapToItem(contentItem,bounds.x,bounds.y);
        const from = Qt.point(p.x+margins.left,p.y+dragScreenTop);
        if (![from.x,from.y].every(Number.isFinite) || from.x < 0 || from.y < 0
                || from.x+object.width > screen.width || from.y+object.height > screen.height) return null;
        // Pop straight off this transport. The loose overlay retains
        // this exact tape and starts at the same x as the seated cassette.
        const rise = Math.min(18,Math.round(object.height*.16),from.y-4);
        if (rise < 5) return null;
        return {from,to:Qt.point(from.x,from.y-rise),bay,output:screen};
    }
    function ejectBayCassette(which, object) {
        if (!object || cassetteToken(which) !== object || cassetteEjectPlan) return false;
        const spot = cassetteExitPlacement(which,object);
        const proof = cassetteAudioEjectProof(which,object);
        if (!spot || !proof) {
            loadGuardStatus = spot ? "CASSETTE OWNER NOT VERIFIED / EJECT NOT SENT"
                                   : "CLEAR ROOM ABOVE THE CASSETTE TO EJECT";
            return false;
        }
        cassetteEjectPlan = {which,object,spot,proof,phase:"confirm",until:Date.now()+900};
        if (proof.mode === "owned-cue") {
            if (ownedMpd.activeRequest?.action === "snapshot") return true;
            return sendCassetteAudioEject();
        }
        finishCassetteAudioEject(true,"");
        return true;
    }
    function sendCassetteAudioEject() {
        const exact = cassetteEjectPlan;
        if (!exact || exact.phase !== "confirm" || cassetteToken(exact.which) !== exact.object
                || !cassetteExitPlacement(exact.which,exact.object)
                || !ownedMpd.ejectLibraryCassette(exact.object.folder,exact.proof.owner,exact.proof.cue)) {
            cassetteEjectPlan = null;
            loadGuardStatus = "TAPE A CHANGED / EJECT NOT SENT";
            return false;
        }
        cassetteEjectPlan = Object.assign({},exact,{phase:"audio"});
        return true;
    }
    function finishCassetteAudioEject(accepted, reason) {
        const exact = cassetteEjectPlan;
        if (!exact) return;
        if (!accepted || cassetteToken(exact.which) !== exact.object || !menuOpen
                || exact.spot.output !== screen || !cassetteExitPlacement(exact.which,exact.object)) {
            cassetteEjectPlan = null;
            if (!accepted) loadGuardStatus = reason || "EXACT CASSETTE STOP NOT CONFIRMED";
            return;
        }
        exact.spot.bay.lidOpen = true;
        cassetteEjectPlan = Object.assign({},exact,{phase:"open",until:Date.now()+1100});
    }
    function updateCassetteEject() {
        const exact = cassetteEjectPlan;
        if (!exact || exact.phase === "audio") return;
        if (!menuOpen || cassetteToken(exact.which) !== exact.object || Date.now()>exact.until
                || exact.spot.output !== screen) {
            cassetteEjectPlan = null;
            return;
        }
        if (exact.phase === "confirm") {
            if (!ownedMpd.activeRequest) sendCassetteAudioEject();
            return;
        }
        const fresh = cassetteExitPlacement(exact.which,exact.object);
        if (!fresh || fresh.bay !== exact.spot.bay || !fresh.bay.lidOpen) {
            cassetteEjectPlan = null;
            return;
        }
        if (fresh.bay.lidAngle < 105) return;
        if (px7LooseTape.park(exact.object,fresh.to,fresh.from)) {
            if (exact.which === "A") physicalTapeA = null;
            else tapeB.releasePhysicalCassette(exact.object);
            loadGuardStatus = "CASSETTE EJECTED";
        }
        cassetteEjectPlan = null;
    }
    Timer {
        interval: 20; repeat: true; running: !!deck.cassetteEjectPlan && deck.cassetteEjectPlan.phase !== "audio"
        onTriggered: deck.updateCassetteEject()
    }
    function beginVerifiedCassetteLowering(exact) {
        if (exact !== bayCassetteAdmission || px7LooseTape.token !== exact.object) return;
        if (exact.target.which === "A" && libraryFolderState?.activeFolder !== exact.object.folder) {
            bayCassetteAdmission = Object.assign({},exact,{phase:"request-folder",until:Date.now()+9000});
            browserStatus = "TAPE A / INDEXING CASSETTE FOLDER";
            return;
        }
        cassetteSeatDelay.start();
    }
    function advanceCassetteFolderSwitch() {
        const exact = bayCassetteAdmission;
        if (!exact || !["request-folder","index-folder"].includes(exact.phase)) return;
        const target = cassetteBayTarget("A",exact.object);
        if (Date.now() >= exact.until || px7LooseTape.token !== exact.object
                || !sameCassetteBayPose(target,exact.target)) {
            browserStatus = "TAPE A TARGET OR LIBRARY CHANGED / NOT INSERTED";
            retireCassettePreview();
            return;
        }
        const state = libraryFolderState;
        if (exact.phase === "request-folder") {
            // The same verified Library controller RPC used by the normal
            // folder picker. This stages an index; it sends no load or play.
            if (!ownedMpd.activeRequest && ownedMpd.changeLibraryFolder(exact.object.folder))
                bayCassetteAdmission = Object.assign({},exact,{phase:"index-folder",switched:true});
        } else if (state?.requestedFolder === exact.object.folder) {
            if (state.state === "ready" && state.activeFolder === exact.object.folder) {
                bayCassetteAdmission = Object.assign({},exact,{phase:"lowering"});
                cassetteSeatDelay.start();
            } else if (state.state === "failed") {
                browserStatus = "TAPE A FOLDER INDEX FAILED / CASSETTE NOT INSERTED";
                retireCassettePreview();
            }
        }
    }
    Timer {
        interval: 90; repeat: true
        running: ["request-folder","index-folder"].includes(deck.bayCassetteAdmission?.phase ?? "")
        onTriggered: deck.advanceCassetteFolderSwitch()
    }
    Connections {
        target: ownedMpd
        function onLibraryFolderRequestFinished(accepted, reason) {
            if (accepted || deck.bayCassetteAdmission?.phase !== "index-folder") return;
            deck.browserStatus = "TAPE A FOLDER NOT SWITCHED / " + (reason || "CASSETTE NOT INSERTED");
            deck.retireCassettePreview();
        }
    }
    NumberAnimation {
        id: cassetteSeatDelay
        target: deck; property:"bayCassetteDepth"
        from: 0; to: 1; duration: 168; easing.type: Easing.OutCubic
        onFinished: deck.finishHiFiCassetteSeat()
    }
    Process {
        id: cassetteFolderProof
        property string reply: ""
        property bool haveReply: false
        property bool exited: false
        property int exitCode: -1
        stdout: StdioCollector {
            onStreamFinished: {
                cassetteFolderProof.reply = text.length <= 16000 ? text : "";
                cassetteFolderProof.haveReply = true;
                cassetteFolderProof.complete();
            }
        }
        onExited: (code,status) => {
            exitCode = status === 0 ? code : -1;
            exited = true;
            complete();
        }
        function complete() {
            if (!haveReply || !exited) return;
            haveReply = exited = false;
            const exact = deck.bayCassetteAdmission;
            let receipt = null;
            try { receipt = JSON.parse(reply); } catch (_) {}
            const target = exact && deck.cassetteBayTarget(exact.target.which,exact.object);
            if (exitCode !== 0 || !deck.sameCassetteBayPose(target,exact?.target)
                    || receipt?.version !== 1 || receipt.folder !== exact.object.folder
                    || (!!exact.object.folderIdentity && receipt.identity!==exact.object.folderIdentity)) {
                if (exact) deck.browserStatus = exitCode !== 0 || !receipt
                    ? "CASSETTE FOLDER UNAVAILABLE / NOT INSERTED"
                    : "CASSETTE TARGET CHANGED / NOT INSERTED";
                deck.retireCassettePreview();
                return;
            }
            if (exact.target.which==="OPTICAL") {
                if (!/^[0-9]+:[0-9]+$/.test(receipt.identity ?? "")) {
                    deck.retireCassettePreview();
                    return;
                }
                deck.bayCassetteAdmission=Object.assign({},exact,{folderIdentity:receipt.identity});
                deck.beginVerifiedCassetteLowering(deck.bayCassetteAdmission);
            } else deck.beginVerifiedCassetteLowering(exact);
        }
    }
    Item {
        id: cassetteBayApproach
        readonly property var target: deck.bayCassettePreview
        readonly property bool lowering: cassetteSeatDelay.running
        objectName: "mediaDeckCassetteBayApproach"
        z: 26
        visible: !!target && target.which!=="OPTICAL" && !!px7LooseTape.token
        x: target ? target.rect.x-deck.margins.left : 0
        y: target ? target.rect.y-deck.dragScreenTop-(1-deck.bayCassetteDepth)*5 : 0
        width: target?.rect.width ?? 0
        height: target?.rect.height ?? 0
        Rectangle {
            anchors.fill: parent
            anchors.margins: -2
            radius: 4
            color: "transparent"
            border.color: "#c873af"
            visible: !cassetteBayApproach.lowering
        }
        MediaCassettePhysicalFace { physicalCassette: px7LooseTape.token }
    }
    // Session-only magazine. The mouth owns its presented cassette and
    // this array owns only the other seated cassettes, never the loose one.
    property var px7Magazine: []
    property var px7MagazineAdmission: null
    readonly property int px7MagazineCapacity: 4
    property var px7MagazineStage: null
    // Session-only exact object keys; ejecting a tape is not permission to
    // repoint that same physical receipt at a replacement directory.
    readonly property var px7FolderFingerprints: new WeakMap()
    readonly property var px7CassetteAtMouth: !px7Cassette.transferred && !px7Cassette.awaitingFeed
        && px7Cassette.stage >= 1 ? px7Cassette.physicalTape : null
    readonly property var px7MouthActionReceipt: px7MagazineStage?.object ?? px7MagazineSelection
    readonly property bool px7MouthCanFeed: !px7MagazineAdmission && !px7MagazineProof.running
        && (px7MagazineStage ? !!px7MagazineStage.directory
            : px7Cassette.stage===1 && !!px7CassetteAtMouth && px7MagazineSelection===px7CassetteAtMouth)
    readonly property bool px7MouthCanEject: !!px7MagazineStage || px7MagazineCanEject
    readonly property var px7MagazineTapes: (px7CassetteAtMouth ? [px7CassetteAtMouth] : []).concat(px7Magazine)
    property string px7MagazineSelectedId: ""
    property bool px7TapeRackView: false
    readonly property var px7MagazineSelection: px7MagazineTapes.find(tape => tape.id === px7MagazineSelectedId)
        ?? px7CassetteAtMouth ?? px7Magazine[0] ?? null
    readonly property var px7PlaylistSelection: menuOpen && recorderTakeBrowserOpen
        && recorderControlsReady && px7TapeRackView && !px7TopMenu?.tapeRackTurning
        ? px7MagazineSelection : null
    property var px7PlaylistRequest: null
    property var px7PlaylistRows: []
    property string px7PlaylistMessage: ""
    property var px7PlaylistHover: null
    onPx7PlaylistSelectionChanged: {
        px7PlaylistRows=[];
        px7PlaylistHover=null;
        px7PlaylistMessage="";
        refreshPx7Playlist();
    }
    function refreshPx7Playlist() {
        if (px7PlaylistSelection && !px7PlaylistRequest)
            startPx7Playlist(px7PlaylistSelection,null);
    }
    function startPx7Playlist(cassette,disc) {
        if (px7PlaylistRequest || cassette!==px7PlaylistSelection || !PhysicalCassette.valid(cassette))
            return false;
        px7PlaylistRequest={cassette, disc};
        const command=["/usr/bin/python3","-B",
            Quickshell.shellPath("scripts/media/px7_cassette_playlist.py"),
            "--data",Quickshell.dataDir,"--folder",cassette.folder];
        if (disc) {
            command.push("--take",disc.ref,"--identity",disc.identity);
            px7PlaylistMessage="ADDING REFERENCE…";
        }
        px7PlaylistWorker.reply="";
        px7PlaylistWorker.haveReply=px7PlaylistWorker.exited=false;
        px7PlaylistWorker.exec(command);
        return true;
    }
    function px7PlaylistDrop(source,disc,pointer,released) {
        const cassette=px7PlaylistSelection;
        const face=px7TopMenu?.tapePlaylistTarget;
        const a=face?.visible ? px7TopPointFor(face,0,0,true) : null;
        const b=face?.visible ? px7TopPointFor(face,face.width,face.height,true) : null;
        const over=a && b && pointer.x>=Math.min(a.x,b.x) && pointer.x<=Math.max(a.x,b.x)
            && pointer.y>=Math.min(a.y,b.y) && pointer.y<=Math.max(a.y,b.y);
        const held=px7PlaylistHover;
        px7PlaylistHover=null;
        if (!over || source.disc!==disc || source.parkedOutput!==screen) return false;
        if (!disc || disc.kind!=="take"
                || sideRecorderCapture.savedTakeIdentities?.[disc.ref]!==disc.identity
                || !sideRecorderCapture.savedTakes.includes(disc.ref)) {
            if (released) px7PlaylistMessage="VERIFIED PX-7 WAV ONLY";
            return true;
        }
        if (!released) px7PlaylistHover={cassette,disc,source};
        else if (held?.cassette===cassette && held.disc===disc && held.source===source) {
            if (!startPx7Playlist(cassette,disc)) px7PlaylistMessage="BUSY // TRY AGAIN";
        }
        // Deliberately leave the same original disc on its existing portable surface.
        return true;
    }
    Process {
        id: px7PlaylistWorker
        property string reply: ""
        property bool haveReply: false
        property bool exited: false
        property int resultCode: -1
        stdout: StdioCollector {
            onStreamFinished: {
                px7PlaylistWorker.reply=text.length<=160000 ? text : "";
                px7PlaylistWorker.haveReply=true;
                px7PlaylistWorker.complete();
            }
        }
        onExited: (code,status) => {
            resultCode=status===0 ? code : -1;
            exited=true;
            complete();
        }
        function complete() {
            if (!haveReply || !exited) return;
            const request=deck.px7PlaylistRequest;
            deck.px7PlaylistRequest=null;
            if (request?.cassette!==deck.px7PlaylistSelection) {
                deck.refreshPx7Playlist();
                return;
            }
            let packet=null;
            try { if (resultCode===0) packet=JSON.parse(reply); } catch (_) {}
            if (Array.isArray(packet?.entries)) deck.px7PlaylistRows=packet.entries;
            deck.px7PlaylistMessage=({
                "added":"REFERENCE ADDED",
                "already-listed":"ALREADY ON TAPE",
                "listed":"",
                "cassette-unverified":"CASSETTE UNAVAILABLE",
                "disc-unverified":"SOURCE UNAVAILABLE"
            })[packet?.state] ?? "PLAYLIST UNAVAILABLE";
        }
    }
    readonly property bool px7MagazineMotionReady: recorderFullTapeRoom && !px7Cassette.transferGrab
        && !px7MagazineAdmission && !bayCassetteAdmission && !cassetteEjectPlan && !px7LooseTape.transferring
    readonly property bool px7MagazineCanEject: !!px7MagazineSelection && px7MagazineMotionReady
        && !px7MagazineStage && !px7LooseTape.token && !px7TopMenu?.tapeRackTurning
    function px7MagazineOwnable(object) {
        return PhysicalCassette.valid(object) && !px7MagazineTapes.some(tape =>
            tape === object || tape.id === object.id || tape.folder === object.folder)
            && px7MagazineTapes.length < px7MagazineCapacity
            && object !== physicalTapeA && object !== tapeB.physicalCassette;
    }
    function px7MagazineNext(direction) {
        const tapes=px7MagazineTapes;
        if (tapes.length < 2) return false;
        const index=tapes.indexOf(px7MagazineSelection);
        px7MagazineSelectedId=tapes[(index+direction+tapes.length)%tapes.length].id;
        return true;
    }
    function selectPx7MagazineTape(receiptId) {
        const object=px7MagazineTapes.find(tape => tape.id===receiptId);
        if (!object) return false;
        px7MagazineSelectedId=object.id;
        return true;
    }
    function canPreparePx7LibraryTape() {
        const folder=libraryFolderState?.activeFolder;
        return px7MagazineMotionReady && !px7MagazineStage && !px7LooseTape.token && libraryFolderState?.state==="ready"
            && !!folder && px7MagazineTapes.length < px7MagazineCapacity
            && !px7MagazineTapes.some(tape => tape.folder===folder)
            && [physicalTapeA,tapeB.physicalCassette].every(tape => tape?.folder!==folder)
            && (!px7Cassette.physicalTape || (px7CassetteAtMouth && px7Cassette.stage===2) || px7Cassette.transferred);
    }
    function preparePx7LibraryTape() {
        if (!canPreparePx7LibraryTape()) return false;
        if (px7CassetteAtMouth) px7Magazine=px7Magazine.concat([px7CassetteAtMouth]);
        px7Cassette.physicalTape=null;
        px7Cassette.transferred=false;
        px7Cassette.place(0,0);
        return true;
    }
    property string px7MouthNotice: ""
    function notePx7Mouth(message) {
        px7MouthNotice=message;
        px7MouthNoticeTimeout.restart();
    }
    Timer {
        id: px7MouthNoticeTimeout
        interval: 3000
        onTriggered: deck.px7MouthNotice=""
    }
    function px7MagazineFitIssue(object) {
        if (!PhysicalCassette.valid(object) || !screen || !recorderControlsReady || px7Detached)
            return "OPEN AND DOCK PX-7 TO FEED A CASSETTE";
        const nominal=px7Cassette.sourceBounds.width*px7Cassette.bayFitScale;
        const left=(nominal-object.width)/2;
        if (nominal<=0 || object.width>nominal+.6
                || recorderTapeLeft+left+object.width>recorderTapeRightLimit+.25)
            return "CASSETTE TOO WIDE FOR PX-7 / TRY TAPE A";
        if (px7Cassette.y+px7Cassette.looseGap+object.height+2>shadowOutputHeight-dragScreenTop)
            return "NOT ENOUGH ROOM BELOW PX-7 / MOVE DECK UP";
        return "";
    }
    function px7MagazinePhysicalFit(object) {
        return recorderFullTapeRoom && !px7MagazineFitIssue(object);
    }
    function px7MagazineEligible(object) {
        return px7MagazinePhysicalFit(object) && !px7MiniDisc.hasCart && px7MiniDisc.pending?.op!=="seat"
            && ((px7Cassette.transferred && object===px7Cassette.physicalTape) || px7MagazineOwnable(object));
    }
    function px7MagazineLooseApproach(object) {
        if (!object || !menuOpen || px7LooseTape.token!==object || px7LooseTape.parkedOutput!==screen) return null;
        const mount=px7TapeScreenPoint(Qt.point(0,0));
        const local=Qt.rect(px7LooseTape.pose.x-mount.x,px7LooseTape.pose.y-mount.y,
            object.width,object.height);
        const nominal=px7Cassette.sourceBounds.width*px7Cassette.bayFitScale;
        return Math.abs((nominal-object.width)/2-local.x)<=Math.max(8,object.width*.06)
            && local.y<=7 && local.y>=-object.height*.82 ? local : null;
    }
    function px7MagazineEntrance(object) {
        return px7MagazineEligible(object) ? px7MagazineLooseApproach(object) : null;
    }
    function stagePx7MagazineCassette(object, fromLoose) {
        if (px7MagazineStage || px7MagazineAdmission || px7MagazineProof.running
                || !recorderFullTapeRoom || px7MiniDisc.hasCart || !PhysicalCassette.valid(object)) return false;
        if (fromLoose ? !px7MagazineEntrance(object)
                : object!==px7Cassette.physicalTape || !px7Cassette.awaitingFeed || !px7MagazineOwnable(object)) return false;
        const staged={object,screen,fromLoose,directory:""};
        px7MagazineStage=staged;
        if (fromLoose) {
            px7LooseTape.acceptsSeat=false;
            px7LooseTape.mountedProjection=true;
            px7Cassette.projectionAtMouth=false;
        }
        return verifyPx7MagazineStage(staged,false);
    }
    function exactPx7MagazineStage(staged) {
        return !!staged && staged===px7MagazineStage && staged.screen===screen && recorderFullTapeRoom
            && !px7MiniDisc.hasCart && (staged.fromLoose
                ? px7LooseTape.token===staged.object && px7LooseTape.parkedOutput===screen
                    && px7MagazineEligible(staged.object)
                : px7Cassette.physicalTape===staged.object && px7Cassette.awaitingFeed && px7Cassette.stage===1
                    && px7MagazineOwnable(staged.object));
    }
    function verifyPx7MagazineStage(staged, feed) {
        if (!exactPx7MagazineStage(staged) || px7MagazineAdmission || px7MagazineProof.running) return false;
        px7MagazineAdmission={staged,feed};
        if (staged.fromLoose) px7LooseTape.receiving=true;
        px7MagazineProof.reply="";
        px7MagazineProof.haveReply=px7MagazineProof.exited=false;
        const expected=staged.object.folderIdentity || px7FolderFingerprints.get(staged.object) || "";
        const command=["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/shelf_media_source.py")];
        command.push(...(expected ? ["tape-exact",staged.object.folder,expected] : ["tape",staged.object.folder]));
        px7MagazineProof.exec(command);
        return true;
    }
    function finishPx7MouthAction(object, button) {
        if (!object || object!==px7MouthActionReceipt || !recorderFullTapeRoom) return false;
        if (button===(px7MagazineStage ? Qt.LeftButton : Qt.MiddleButton)) {
            if (!px7MouthCanFeed) return false;
            if (px7MagazineStage) return verifyPx7MagazineStage(px7MagazineStage,true);
            if (px7CassetteAtMouth && px7Cassette.stage===1) {
                px7Cassette.place(px7Cassette.seatDepth,2);
                return true;
            }
        } else if (button===Qt.RightButton) {
            return px7MagazineStage ? returnPx7MagazineStage() : ejectPx7MagazineCassette();
        }
        return false;
    }
    function clearPx7LooseProjection() {
        px7LooseTape.receiving=px7LooseTape.mountedProjection=px7LooseTape.acceptsSeat=false;
        px7Cassette.projectionActive=px7Cassette.projectionAtMouth=false;
        px7Cassette.projectedTape=null;
    }
    function returnPx7MagazineStage() {
        const staged=px7MagazineStage, object=staged?.object;
        if (!object || staged.screen!==screen || !screen) return false;
        const left=(px7Cassette.sourceBounds.width*px7Cassette.bayFitScale-object.width)/2;
        const from=px7TapeScreenPoint(Qt.point(left,px7Cassette.looseGap-px7Cassette.catchDepth));
        const to=px7TapeScreenPoint(Qt.point(left,px7Cassette.looseGap+8));
        const returned=staged.fromLoose ? px7LooseTape.returnParkedExact(object,from,to)
            : px7Cassette.physicalTape===object && px7Cassette.awaitingFeed && px7LooseTape.park(object,to,from);
        if (!returned) return false;
        if (!staged.fromLoose) {
            px7Cassette.physicalTape=null;
            px7Cassette.awaitingFeed=false;
            px7Cassette.place(0,0);
        }
        px7MagazineStage=px7MagazineAdmission=null;
        clearPx7LooseProjection();
        return true;
    }
    onRecorderFullTapeRoomChanged: {
        // Losing the visible slot never seats media. A loose staged
        // cassette stays the same desktop token and can be moved again.
        if (!recorderFullTapeRoom && px7MagazineStage?.fromLoose) {
            px7MagazineStage=px7MagazineAdmission=null;
            clearPx7LooseProjection();
        }
    }
    function completePx7MagazineAdmission(proof) {
        const exact=px7MagazineAdmission, staged=exact?.staged, object=staged?.object;
        const valid=exactPx7MagazineStage(staged) && proof?.folder===object.folder
            && /^[0-9]+:[0-9]+$/.test(proof.identity);
        px7MagazineAdmission=null;
        px7LooseTape.receiving=false;
        if (!valid) {
            if (staged && px7MagazineStage===staged)
                notePx7Mouth("FOLDER UNAVAILABLE OR CHANGED / RIGHT-CLICK TO RETURN");
            return;
        }
        const expected=object.folderIdentity || px7FolderFingerprints.get(object);
        if ((object.folderIdentity && proof.version!==1) || (expected && expected!==proof.identity)) {
            notePx7Mouth("FOLDER CHANGED / RIGHT-CLICK TO RETURN");
            return;
        }
        if (!exact.feed) {
            px7FolderFingerprints.set(object,proof.identity);
            px7MagazineStage=Object.assign({},staged,{directory:proof.identity});
            return;
        }
        if (proof.identity!==staged.directory) return;
        const front=px7CassetteAtMouth;
        if (staged.fromLoose && !px7LooseTape.retire(object)) return;
        if (front && front!==object) px7Magazine=px7Magazine.concat([front]);
        px7MagazineStage=null;
        px7Cassette.physicalTape=object;
        px7Cassette.awaitingFeed=px7Cassette.transferred=false;
        px7Cassette.place(px7Cassette.seatDepth,2);
        px7MagazineSelectedId=object.id;
        px7MouthNotice="";
        clearPx7LooseProjection();
    }
    function px7PhysicalEjectTicket() {
        // Cassette custody wins even if the current cassette cannot eject.
        if (px7MagazineStage || px7MagazineAdmission || px7MagazineTapes.length || px7Cassette.awaitingFeed)
            return px7MagazineCanEject && px7MagazineSelection
                ? {mode:"cassette", receipt:px7MagazineSelection} : null;
        const menu=px7TopMenu;
        if ((!menuOpen && !px7Detached) || !rightSidePanelOpen || !recorderControlsReady
                || !recorderTakeBrowserOpen || px7TapeRackView || !menu
                || !menu.visible || menu.lidRaised || !menu.glassSettled || menu.closeStackPending
                || menu.tapeReelBusy() || !menu.canBrowse || menu.slide < 1
                || recorderInputPickerOpen || recorderOutputPickerOpen
                || px7TopHover || px7TopLanding || px7MiniDisc.hasCart || !px7TopIdle()) return null;
        const seated=px7TopSeat;
        if (!seated && menu.canSetOutCartridge(menu.frontCartridge))
            return {mode:"cartridge-stock",receipt:menu.frontCartridge,menu,entry:menu.frontEntry};
        const receipt=seated ?? menu.visibleTopReceipt;
        if (!receipt || !["take","mini-cdr","data-cdr"].includes(receipt.kind)
                || !px7TopFits(receipt)) return null;
        return {mode:seated ? "seated" : "front",receipt,menu,entry:menu.frontEntry};
    }
    function executePx7PhysicalEject(pressed) {
        const current=px7PhysicalEjectTicket();
        if (!pressed || !current || pressed.mode!==current.mode
                || pressed.receipt!==current.receipt || pressed.menu!==current.menu
                || pressed.entry!==current.entry) return false;
        if (current.mode==="cassette") return ejectPx7MagazineCassette();
        if (current.mode==="seated") return current.menu.ejectSeatedExact(current.receipt);
        if (current.mode==="cartridge-stock") return current.menu.setOutCartridge(current.entry);
        return current.menu.ejectFront(current.entry,current.receipt);
    }
    function ejectPx7MagazineCassette() {
        if (!px7MagazineCanEject) return false;
        const tape=px7MagazineSelection, front=px7CassetteAtMouth;
        const left=(px7Cassette.sourceBounds.width*px7Cassette.bayFitScale-tape.width)/2;
        if (left<-.3) return false;
        const anchor=px7TapeScreenPoint(Qt.point(left,0));
        const destination=Qt.point(anchor.x,anchor.y+Math.min(px7Cassette.looseGap+10,
            Math.max(0,screen.height-anchor.y-tape.height)));
        if (!px7LooseTape.park(tape,destination,anchor)) return false;
        const stored=px7Magazine.filter(candidate=>candidate!==tape);
        px7Magazine=front && front!==tape ? stored.concat([front]) : stored;
        // The selected cassette alone exits the mouth; the former front
        // cassette is archived, not painted in the same transport slot.
        px7Cassette.physicalTape=tape;
        px7Cassette.transferred=true;
        px7Cassette.place(px7Cassette.seatDepth,2);
        px7MagazineSelectedId="";
        return true;
    }
    Process {
        id: px7MagazineProof
        property string reply: ""
        property bool haveReply: false
        property bool exited: false
        property int exitCode: -1
        stdout: StdioCollector {
            onStreamFinished: {
                px7MagazineProof.reply=text.length<=16000 ? text : "";
                px7MagazineProof.haveReply=true;
                px7MagazineProof.complete();
            }
        }
        onExited: (code,status) => {
            exitCode=status===0 ? code : -1;
            exited=true;
            complete();
        }
        function complete() {
            if (!haveReply || !exited) return;
            haveReply=exited=false;
            let proof=null;
            try { if (exitCode===0) proof=JSON.parse(reply); } catch (_) {}
            deck.completePx7MagazineAdmission(proof);
        }
    }
    function projectPx7LooseTape() {
        const object = px7LooseTape.token;
        if (px7LooseTape.turned) {
            if (px7LooseTape.sideways && projectHiFiLooseTape(object)) return;
            bayCassettePreview = null;
            px7LooseTape.acceptsSeat = px7LooseTape.mountedProjection = false;
            px7Cassette.projectionAtMouth = px7Cassette.projectionActive = false;
            return;
        }
        if (px7MagazineStage?.fromLoose && px7MagazineStage.object===object) return;
        if (shelfMediaPortOwner?.offerTopTape(px7LooseTape,object,false)) {
            bayCassettePreview=null;
            px7LooseTape.acceptsSeat=false;
            px7LooseTape.mountedProjection=false;
            return;
        }
        if (!object || projectHiFiLooseTape(object)) return;
        const mount = px7TapeScreenPoint(Qt.point(0,0));
        const local = Qt.rect(px7LooseTape.pose.x-mount.x,px7LooseTape.pose.y-mount.y,
            px7LooseTape.pose.width,px7LooseTape.pose.height);
        const onThisCase = recorderFullTapeRoom && px7LooseTape.parkedOutput === screen;
        px7LooseTape.acceptsSeat = !px7LooseTape.transferring && onThisCase
            && !!px7MagazineEntrance(object);
        px7LooseTape.mountedProjection = onThisCase && (px7LooseTape.acceptsSeat || (local.y < 0
            && local.y+local.height > -rightSidePanel.height
            && local.x + recorderTapeLeft < rightSidePanelWidth
            && local.x + recorderTapeLeft + local.width > 0));
        px7Cassette.projectionAtMouth = px7LooseTape.acceptsSeat;
        px7Cassette.projection = px7LooseTape.acceptsSeat
            ? Qt.rect(0,px7Cassette.looseGap-px7Cassette.catchDepth,local.width,local.height) : local;
        px7Cassette.projectedTape = px7LooseTape.mountedProjection ? object : null;
        px7Cassette.projectionActive = px7LooseTape.mountedProjection;
    }
    function finishPx7LooseTape(commit) {
        const object = px7LooseTape.token;
        if (px7LooseTape.turned) {
            if (commit && object && px7LooseTape.sideways && beginHiFiCassetteSeat(object)) return;
            retireCassettePreview();
            return;
        }
        if (px7MagazineStage?.fromLoose && px7MagazineStage.object===object) return;
        if (shelfMediaPortOwner?.offerTopTape(px7LooseTape,commit?object:null,true)) return;
        if (commit && object && beginHiFiCassetteSeat(object)) return;
        if (commit && object && px7MagazineLooseApproach(object)) {
            // Recompute from the final exact position. In particular a
            // native PX-7 pull suppresses its hover while transferring.
            if (stagePx7MagazineCassette(object,true)) return;
            const issue=px7MagazineFitIssue(object);
            if (issue) notePx7Mouth(issue);
        }
        if (commit && object) reportCassetteBayRefusal(object);
        bayCassettePreview = null;
        // Outside release belongs to the desktop, never to an old slot.
        px7LooseTape.mountedProjection = false;
        px7LooseTape.acceptsSeat = false;
        px7Cassette.projectionActive = false;
        px7Cassette.projectionAtMouth = false;
    }

    MediaDeckLooseCassette {
        id: px7LooseTape
        workingMode:deck.mediaWorkingMode
        output: deck.screen
        wheelRotationEnabled: true
        desktopSaveEnabled:!turned && desktopMedia.canSave("cassette",px7LooseTape,token)
        onDesktopSaveRequested: exact=>desktopMedia.request("cassette",px7LooseTape,exact)
        warm: deck.recorderFullTapeRoom
        mountedMiddleClick: !deck.px7MagazineStage
        mountedLeftClick: !!deck.px7MagazineStage
        mountedAccessibleName: mountedLeftClick ? "Staged folder cassette. Left-click to feed or right-click to return."
            : "PX-7 cassette. Pull to remove, middle-click to reseat, or right-click to eject."
        property var pressedStageReceipt: null
        mountedGestureOnly: !!deck.px7MagazineStage
        mountedGrip: {
            if (!deck.recorderFullTapeRoom) return Qt.rect(0,0,0,0);
            if (deck.px7MagazineStage?.fromLoose) {
                const r=px7Cassette.stagedLoosePose;
                const top=Math.max(px7Cassette.mouthCover,r.y);
                const p=deck.px7TapeScreenPoint(Qt.point(r.x,top));
                return Qt.rect(p.x,p.y,r.width,Math.max(0,r.y+r.height-top));
            }
            if (px7Cassette.transferred) return Qt.rect(0,0,0,0);
            const p = deck.px7TapeScreenPoint(Qt.point(px7Cassette.grip.x,px7Cassette.grip.y));
            return Qt.rect(p.x,p.y,px7Cassette.grip.width,px7Cassette.grip.height);
        }
        onMountedPressed: (pointer,button) => {
            pressedStageReceipt=deck.px7MagazineStage?.object ?? null;
            if (!pressedStageReceipt) px7Cassette.pressAt(deck.px7TapeLocal(pointer),button);
        }
        onMountedMoved: pointer => px7Cassette.moveAt(deck.px7TapeLocal(pointer))
        onMountedReleased: (pointer,button) => {
            const staged=pressedStageReceipt;
            pressedStageReceipt=null;
            if (staged) {
                if (deck.px7MagazineStage?.object===staged)
                    deck.finishPx7MouthAction(staged,button);
                return;
            }
            if (button===Qt.MiddleButton)
                deck.finishPx7MouthAction(deck.px7MouthActionReceipt,button);
            else px7Cassette.releaseAt(deck.px7TapeLocal(pointer),button);
        }
        onMountedCanceled: {
            if (!pressedStageReceipt) px7Cassette.cancelGrab();
            pressedStageReceipt=null;
        }
        onPoseDragged: deck.projectPx7LooseTape()
        onPoseReleased: commit => deck.finishPx7LooseTape(commit)
    }

    MediaDeckPx7Cassette {
        id: px7Cassette
        objectName: "mediaDeckPx7CassetteSlot"
        z: -.35
        parent: deck.px7NativeHardware ? recorderUnderbodyOrigin : deck.contentItem
        x: deck.recorderCaseOrigin + deck.recorderTapeLeft
        y: rightSidePanel.y + rightSidePanel.height
        bayFitScale: deck.recorderTapeFitScale
        looseGap: Math.max(2,Math.min(10,Math.floor(
            deck.shadowOutputHeight - deck.dragScreenTop - y - tapeHeight - 2)))
        libraryFolder: deck.libraryFolderState?.activeFolder || ""
        accessReady: deck.recorderFullTapeRoom
        stagedLooseTape: deck.px7MagazineStage?.fromLoose ? deck.px7MagazineStage.object : null
        visible: (available || hasProjection) && deck.recorderControlsReady && bayFitScale > 0
        onStageRequested: object => {
            if (deck.stagePx7MagazineCassette(object,false)) return;
            awaitingFeed=false;
            place(0,0);
        }
        onTakeAway: (pointer,tapeOrigin,cassette) => {
            if (px7LooseTape.takeOut(cassette,
                    deck.px7TapeScreenPoint(tapeOrigin),deck.px7TapeScreenPoint(pointer))) {
                transferred = true;
                transferGrab = true;
            }
        }
        onMoveAway: pointer => px7LooseTape.move(deck.px7TapeScreenPoint(pointer))
        onFinishAway: commit => px7LooseTape.finish(commit)
    }

    MediaDeckPx7MiniDisc {
        id:px7MiniDisc
        workingMode:deck.mediaWorkingMode
        objectName:"mediaDeckPx7MiniDisc"
        x:px7Cassette.x
        y:px7Cassette.y+3
        width:recorderCassetteMouthWidth
        height:Math.max(8,Math.min(depthVisible || 8,16))
        z:1.1
        output:deck.screen
        ready:deck.menuOpen && deck.recorderControlsReady && deck.rightSidePanelOpen
            && !deck.px7Detached && width>0 && !!deck.screen
        mechanismClear:!deck.px7CassetteAtMouth && !deck.px7MagazineStage && !deck.px7MagazineAdmission
            && !px7Cassette.transferGrab && !px7LooseTape.transferring
        readonly property var wavTransport:rightSidePanel.item?.transport
        transportIdle:!!wavTransport && !wavTransport.playing
            && !wavTransport.replayPaused && !wavTransport.recording
            && !wavTransport.captureBusy && !wavTransport.scrubbing
            && sideRecorderCapture.phase==="idle"
        pixelsPerMm:deck.physicalDiscFullDiameter/120
        portOnOutput: {
            const home=deck.px7TapeScreenPoint(Qt.point(0,3));
            return Qt.rect(home.x,home.y,width,height);
        }
        captureOwner:sideRecorderCapture
        formatBlocked:deck.px7SpecialMediaConflict
        opticalIntakeReady:deck.opticalCartridgeReady && !deck.opticalCartridgePacket && !deck.opticalCartridgeStaged
            && !deck.opticalCartridgeCdHover && deck.bayCassetteAdmission?.target?.which!=="OPTICAL"
        opticalPortOnOutput: {
            const p=deck.opticalCartridgeMouth();
            return p ? Qt.rect(p.x-opticalSourceCartridge.width/2,p.y,opticalSourceCartridge.width,7)
                : Qt.rect(0,0,0,0);
        }
        confirmOpticalSource: cart => {
            if (!px7MiniDisc.opticalIntakeReady || cart?.kind!=="dataplay-aac") return false;
            return deck.stageOpticalCartridge({kind:"dataplay",media:cart,label:"DATAPLAY"});
        }
        playbackDevice:wavTransport?.resolvedOutput ?? null
        gainPercent:deck.recorderMixerGain
        muted:deck.recorderMixerMuted
    }

    // Clip just the docked mouth planes at Hi-Fi's left edge. Keep the
    // bed and rail on opposite sides of the cassette in both real hosts.
    component RecorderMouthPlane: Item {
        parent: px7Cassette.parent
        width: Math.max(0, deckFrame.x)
        height: deck.height
        clip: !deck.px7NativeHardware
    }
    RecorderMouthPlane {
        id: recorderMouthBed
        z: px7Cassette.z - .05
    }
    RecorderMouthPlane {
        id: recorderMouthRail
        z: 1.2
    }
    MediaDeckCartridgeMouth {
        id: px7CassetteMouth
        objectName: "mediaDeckPx7CassetteMouth"
        parent: recorderMouthRail
        visible: deck.recorderCassetteMouthWidth > 0 && (deck.px7Detached
            ? !!deck.px7NativeHardware : deck.menuOpen && deck.recorderSurfaceReserved)
        x: px7Cassette.x - deck.recorderMouthSideClearance
        y: px7Cassette.y - 5
        width: deck.recorderCassetteMouthWidth + 2 * deck.recorderMouthSideClearance
        bedParent: recorderMouthBed
        bedName: "mediaDeckPx7CassetteLoadingBed"
        bedHeight: Math.max(5, Math.min(9, px7Cassette.looseGap + 1))
        bedZ: 0
        sideClearance: deck.recorderMouthSideClearance
        preview: px7Cassette.snapPreview || px7Cassette.projectionAtMouth || !!deck.px7MagazineStage
        actionReceipt: deck.px7MouthActionReceipt
        insertButton: deck.px7MagazineStage ? Qt.LeftButton : Qt.MiddleButton
        insertEnabled: deck.recorderControlsReady && !deck.px7Detached && deck.px7MouthCanFeed
        ejectEnabled: deck.recorderControlsReady && !deck.px7Detached && deck.px7MouthCanEject
        actionLabel: insertEnabled ? "Feed PX-7 folder cassette" : "Eject cassette from PX-7"
        onActionRequested: (exact,button) => deck.finishPx7MouthAction(exact,button)
    }

    Text {
        visible: deck.recorderControlsReady && !deck.px7Detached && px7CassetteMouth.visible && !!deck.px7MouthNotice
        x: px7CassetteMouth.x; y: px7CassetteMouth.y-29
        width: Math.max(px7CassetteMouth.width,speakerModuleWidth+px7CassetteMouth.width)
        height: 28; z: px7CassetteMouth.z+.1
        text: deck.px7MouthNotice
        font.pixelSize: 8; wrapMode: Text.WordWrap
        verticalAlignment: Text.AlignBottom
        color: Colors.orange
        style: Text.Outline; styleColor: "#201526"
        Accessible.name: text
    }

    // Keep the hanging modules on the same moving mounts, but below the
    // actual chassis paint rather than inside the full-height side clips.
    // When tucked, the housing hides the covered part and leaves only the
    // piece below its bottom edge visible. The input mask still waits for
    // the sidecar to finish opening.
    SidecarSpeakerModule {
        id: recorderHangingSpeaker
        parent: deck.px7NativeHardware ? recorderUnderbodyOrigin : deck.contentItem
        levelLight: deck.px7PlaybackSocketLevel
        objectName: "mediaDeckPx7SpeakerModule"
        z: -0.2
        socketMount: deck.px7NativeHardware ? recorderUnderbodyOrigin : deck.contentItem
        socketForeground: deck.recorderControlsReady
        x: rightSidePanel.x + (rightSidePanel.item?.chassisOffset || 0)
            + deck.rightSidePanelWidth - width - Math.round(deck.rightSidePanelWidth * 0.075)
        // Seat at the painted bottom seam; a compact screen may shorten the body,
        // but must never push the socket or its input area up over the chassis.
        mountY: rightSidePanel.y + rightSidePanel.height
        y: mountY
        height: deck.px7Detached ? deck.speakerModuleHeight
            : Math.max(0, Math.min(deck.speakerModuleHeight, deck.speakerScreenBottom - mountY - 2))
        visible: rightSidePanel.active && rightSidePanel.status === Loader.Ready && height >= 13
        dragAvailable: deck.recorderControlsReady && deck.px7SocketPublished()
        pickerAvailable: dragAvailable && !rightSidePanel.item?.transport?.scrubbing
        pickerLabel: "Choose the PX-7 saved-take playback output"
        hitName: "mediaDeckPx7SpeakerDrag"
        glowName: "mediaDeckPx7SpeakerHoverBleed"
        shadowName: "mediaDeckPx7SpeakerContactShadow"
        onPickOutput: deck.toggleRecorderOutputPicker()
    }

    SidecarSpeakerModule {
        id: mixerHangingSpeaker
        parent: deck.px6NativeHardware ? mixerUnderbodyOrigin : deck.contentItem
        levelLight: deck.px6ChannelSurface?.speakerSocketLevel ?? "idle"
        objectName: "mediaDeckPx6SpeakerModule"
        z: -0.2
        socketMount: deck.px6NativeHardware ? mixerUnderbodyOrigin : deck.contentItem
        socketForeground: deck.mixerControlsReady
        x: deck.mixerChassisOrigin + Math.round(deck.sideMixerWidth * 0.075)
        // Seat at the painted bottom seam; a compact screen may shorten the body,
        // but must never push the socket or its input area up over the chassis.
        mountY: sideMixerReveal.y + sideMixerReveal.height
        y: mountY
        height: deck.px6Detached ? deck.speakerModuleHeight
            : Math.max(0, Math.min(deck.speakerModuleHeight, deck.speakerScreenBottom - mountY - 2))
        visible: sideMixerReveal.active && sideMixerReveal.status === Loader.Ready && height >= 13
        dragAvailable: deck.mixerControlsReady && deck.px6SocketPublished()
        pickerLabel: deck.px6ChannelSurface?.exactRecorderInput
            ? "PX-6 speaker module (assigned mixer output)" : "PX-6 speaker module (mixer output not connected)"
        hitName: "mediaDeckPx6SpeakerDrag"
        glowName: "mediaDeckPx6SpeakerHoverBleed"
    }

    // These are empty mechanical patch points, not playback device
    // selectors. The existing top REC/LIB input and bottom speaker remain.
    MixerBottomOutputCollar {
        id: mixerAuxOut
        parent: deck.px6NativeHardware ? mixerUnderbodyOrigin : deck.contentItem
        patchId: "px6:aux-out"
        objectName: "mediaDeckPx6AuxOutSocket"
        accessibleLabel: "PX-6 AUX OUT"
        channelIndex: 0 // REC
    }
    MixerBottomOutputCollar {
        id: mixerCueOut
        parent: deck.px6NativeHardware ? mixerUnderbodyOrigin : deck.contentItem
        patchId: "px6:cue-out"
        objectName: "mediaDeckPx6CueOutSocket"
        accessibleLabel: "PX-6 CUE OUT"
        channelIndex: 1 // LIB
    }

    MixerBottomOutputCollar {
        id: mixerMixOut
        parent: deck.px6NativeHardware ? mixerUnderbodyOrigin : deck.contentItem
        patchId: "px6:main-mix-out"
        objectName: "mediaDeckPx6MainMixOutSocket"
        accessibleLabel: "PX-6 MAIN MIX OUT"
        channelIndex: 2
    }

    MixerBottomOutputCollar {
        id: mixerPatchIn
        parent: deck.px6NativeHardware ? mixerUnderbodyOrigin : deck.contentItem
        patchId: "px6:patch-in"
        objectName: "mediaDeckPx6PatchInSocket"
        accessibleLabel: "PX-6 PATCH IN"
        channelIndex: 3
        levelLight: deck.px6PatchLinked ? "live" : "idle"
        GohuText {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.top; bottomMargin: 1 }
            text: "IN"
            color: Colors.cyan
            font.pixelSize: Math.max(5, Math.min(8, parent.width * 0.42))
        }
    }

    MixerBottomOutputCollar {
        id: mixerCueMonitorIn
        parent: deck.px6NativeHardware ? mixerUnderbodyOrigin : deck.contentItem
        patchId: cueMonitorRoute.monitorPort
        objectName: "mediaDeckPx6CueMonitorInSocket"
        accessibleLabel: cueMonitorRoute.available ? "CUE MONITOR IN: " + cueMonitorRoute.available.name
                                                  : "CUE MONITOR IN: output unavailable"
        channelIndex: 4
        opacity: cueMonitorRoute.available ? 1 : .45
    }

    component MixerBottomOutputCollar: HiFiJackFixedCollar {
        required property string patchId
        required property string accessibleLabel
        required property int channelIndex
        readonly property bool speakerClear: x + (width - deck.speakerModuleWidth) / 2
                >= mixerHangingSpeaker.x + mixerHangingSpeaker.width
            && (deck.px6Detached || y + paintedBottomLip + deck.speakerModuleHeight + 1 <= deck.speakerScreenBottom)
        width: deck.mixerJackPaintWidth
        portScale: deck.sharedJackScale
        x: deck.mixerChassisOrigin + deck.mixerJackFirstCenter
            + channelIndex * deck.mixerJackPitch - width / 2
        y: mixerHangingSpeaker.mountY
        z: deck.mixerControlsReady ? 1 : -.2
        visible: mixerTopJack.visible
            && (deck.px6Detached || (x + width / 2 - 11 * mixerTopJack.scaleFactor >= deckFrame.x + deckFrame.width
                && y + height <= deck.speakerScreenBottom))
        Accessible.role: Accessible.Graphic
        Accessible.name: accessibleLabel
    }

    component SidecarSpeakerModule: Item {
        id: speakerModule
        required property real mountY
        width: deck.speakerModuleWidth
        height: deck.speakerModuleHeight
        y: Math.max(0, Math.min(mountY, deck.speakerScreenBottom - height - 2))
        property Item socketMount: speakerModule
        property bool socketForeground: true
        property real socketX: width / 2
        property real socketY: 0
        property string socketName: "mediaDeckFixedJackCollar"
        property bool dragAvailable: false
        property bool pickerAvailable: false
        property string pickerLabel: ""
        property string hitName: ""
        property string glowName: ""
        property string shadowName: ""
        property string levelLight: "idle"
        readonly property alias hitArea: speakerHit
        readonly property alias fixedSocket: speakerSocket
        signal pickOutput()

        MediaDeckDetachableSpeakerHousing {
            anchors.fill: parent
            // At the installed collar, use the same flush neck as a swapped seat.
            fittedNeck: true
            opacity: speakerHit.pulled || speakerHit.remotePark ? 0 : 1
            held: speakerHit.pressed
            hovered: speakerHit.enabled && speakerHit.containsMouse
            ExternalContactShadow {
                objectName: speakerModule.shadowName
                corner: 4
                offsetX: 0.8
                offsetY: 1.65
                opacity: 0.58
            }
        }
        HiFiJackFixedCollar {
            id: speakerSocket
            parent: speakerModule.socketMount
            objectName: speakerModule.socketName
            levelLight: speakerModule.levelLight
            z: !speakerModule.socketForeground ? speakerModule.z : parent !== speakerModule || levelLight !== "idle" ? 1 : 0
            width: 30
            x: speakerModule.socketX - width / 2 + (parent === speakerModule ? 0 : speakerModule.x)
            y: speakerModule.socketY + (parent === speakerModule ? 0 : speakerModule.y)
            visible: speakerModule.visible
            portScale: deck.sharedJackScale
        }
        JackPlugDragArea {
            id: speakerHit
            objectName: speakerModule.hitName
            anchors.fill: parent
            housing: speakerModule
            fixedCollar: speakerSocket
            speaker: true
            canPark: true
            enabled: speakerModule.visible && speakerModule.dragAvailable && !remotePark
            pickerAvailable: speakerModule.pickerAvailable
            activeFocusOnTab: enabled && pickerAvailable
            Accessible.role: Accessible.Button
            Accessible.name: speakerModule.pickerLabel
            Accessible.onPressAction: if (enabled && pickerAvailable) speakerModule.pickOutput()
            Keys.onReturnPressed: if (enabled && pickerAvailable) speakerModule.pickOutput()
            Keys.onEnterPressed: if (enabled && pickerAvailable) speakerModule.pickOutput()
            Keys.onSpacePressed: if (enabled && pickerAvailable) speakerModule.pickOutput()
            onPickOutput: speakerModule.pickOutput()
        }
    }

    function heldOpenerYellow(material, strength) {
        return Qt.tint(material, Qt.alpha(Colors.yellow, strength));
    }

    // Short magenta spill across the cut, without washing over the cap face.
    component HeldOpenerNotchGlow: ExternalHoverBleed {
        anchors.leftMargin: -falloff - 1
        anchors.rightMargin: -falloff - 1
        corner: 0.5
        fillFace: false
        pressedPaint: true
        opacity: .48
    }

    component RecorderModeKey: DeckButton {
        id: key
        property bool latched: false
        property bool topFacing: false
        property string capName: ""
        property string glowName: ""
        property string shadowName: ""
        readonly property bool capInset: pressed || latched
        readonly property bool heldInk: available && capInset
        visible: (deck.rightSidePanelCanOpen || deck.px7Detached) && rightSidePanel.status === Loader.Ready
        enabled: available
        alternateFace: Component {
            Item {
                anchors.fill: parent
                Item {
                    anchors.centerIn: parent
                    width: key.topFacing ? key.height : key.width
                    height: key.topFacing ? key.width : key.height
                    rotation: key.topFacing ? 90 : 0
                    Rectangle {
                        objectName: key.capName
                        ExternalContactShadow {
                            objectName: key.shadowName
                            corner: 2
                            offsetX: 0.65
                            offsetY: 1.25
                            opacity: 0.55
                        }
                        x: key.capInset ? 4 : 1
                        y: 2
                        width: parent.width - x
                        height: parent.height - 4
                        radius: 2
                        color: key.heldInk ? deck.heldOpenerYellow("#32223a", .88)
                                           : key.capInset ? "#32223a" : "#51415b"
                        readonly property bool hoverAccent: key.available && key.hovered && !key.pressed
                        border.color: key.heldInk ? Qt.tint(deck.sideKeyMoldedRim, Qt.alpha(Colors.magenta, .78)) : deck.sideKeyMoldedRim
                        ExternalHoverBleed {
                            objectName: key.glowName
                            corner: 2
                            pressedPaint: key.heldInk
                            fillFace: !key.heldInk
                            opacity: key.heldInk ? .42 : 1
                            visible: key.available && (parent.hoverAccent || pressedPaint)
                        }
                        Rectangle {
                            x: 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: 2
                            height: Math.min(14, parent.height - 2)
                            radius: 1
                            objectName: key.capName + "Notch"
                            color: key.heldInk ? Colors.magenta : "#312438"
                            HeldOpenerNotchGlow {
                                visible: key.heldInk
                            }
                        }
                    }
                }
            }
        }
    }

    RecorderModeKey {
        id: recorderLiveModeKey
        parent: deck.px7NativeHardware ? recorderHardwareOrigin : deck.contentItem
        objectName: "mediaDeckRecorderLiveModeKey"
        capName: "mediaDeckRecorderLiveModeCap"
        shadowName: "mediaDeckPx7LiveModeContactShadow"
        glowName: "mediaDeckLiveModeHoverAccent"
        x: rightSidePanel.x + (rightSidePanel.item?.chassisOffset || 0) - deck.recorderModeKeyOverhang
        y: rightSidePanel.y + rightSidePanel.height - deck.recorderTransportHeight + 10
        width: deck.recorderModeKeyOverhang + 2
        height: 45
        z: -0.5
        latched: deck.recorderLiveMode
        available: deck.recorderEdgeControls && visible && sideRecorderCapture.phase === "idle"
        accessibleLabel: deck.recorderLiveMode ? "Switch to Recorder mode"
            : "Switch to Live mode. Does not open the microphone."
        onTriggered: if (available) {
            deck.recorderLiveMode = !deck.recorderLiveMode;
            if (deck.recorderOrbFeature && deck.recorderLiveMode)
                deck.requestRecorderOrbInput(true);
        }
    }

    RecorderModeKey {
        id: recorderTopMemoKey
        objectName: "mediaDeckRecorderMemoLatch"
        capName: "mediaDeckRecorderMemoLatchCap"
        shadowName: "mediaDeckPx7MemoLatchContactShadow"
        glowName: "mediaDeckMemoLatchHoverAccent"
        parent: recorderHardwareOrigin
        topFacing: true
        z: 2
        readonly property real caseLeft: rightSidePanel.x + (rightSidePanel.item?.chassisOffset || 0)
        readonly property real screenCenter: rightSidePanel.item?.screenCenterX ?? deck.rightSidePanelWidth - 32
        readonly property real lastAnalogEdge: recorderTopPatchTwo.visible
            ? recorderTopPatchTwo.x + recorderTopPatchTwo.width
            : recorderTopPatchOne.visible ? recorderTopPatchOne.x + recorderTopPatchOne.width
            : recorderTopJack.x + recorderTopJack.width
        readonly property real nextPortEdge: recorderUsbC.visible
            ? recorderUsbC.x : caseLeft + deck.rightSidePanelWidth - 9
        readonly property real portGap: nextPortEdge - lastAnalogEdge
        // Keep the sockets fixed. Where the two ports nearly touch, tuck
        // the same switch just inside the top lip instead of over either port.
        readonly property bool exteriorSeat: portGap >= 24
        width: exteriorSeat ? Math.min(45, Math.floor(portGap - 4)) : 32
        height: exteriorSeat ? 10 : 8
        x: Math.round(Math.max(caseLeft + 9, Math.min(caseLeft + deck.rightSidePanelWidth - 9 - width,
            (lastAnalogEdge + nextPortEdge - width) / 2)))
        y: rightSidePanel.y + (exteriorSeat ? -height : 1)
        visible: recorderTab.visible && y + deck.dragScreenTop >= 0
        latched: deck.recorderMemoLatch
        available: deck.recorderControlsReady && visible && (deck.recorderMemoLatch || !sideRecorderCapture.memoActive)
        accessibleLabel: deck.recorderMemoLatch ? "Memo mode: Latch. Switch to Hold"
                                               : "Memo mode: Hold. Switch to Latch"
        onTriggered: {
            if (!available) return;
            deck.recorderMemoLatch = !deck.recorderMemoLatch;
            if (!deck.recorderMemoLatch) sideRecorderCapture.stopMemo();
        }
    }

    // The tab projects above the housing. Its small input strip is
    // separate from the sidecar's clipped screen and click-through shadow.
    Item {
        id: recorderTab
        objectName: "mediaDeckRecorderPositionTab"
        parent: recorderHardwareOrigin
        width: 46
        height: 26
        x: rightSidePanel.x + (rightSidePanel.item?.chassisOffset || 0) + deck.sidecarHardwareInset
        y: rightSidePanel.y - height + 1
        visible: rightSidePanel.active && rightSidePanel.status === Loader.Ready
        enabled: visible && deck.recorderControlsReady && !sideRecorderCapture.busy && sideRecorderCapture.phase === "idle"
        z: 1
        readonly property int thumbWidth: 9
        readonly property int firstStop: 8
        readonly property int stopSpacing: 15
        readonly property int thumbLeft: firstStop + stopSpacing * deck.recorderInputPosition - Math.floor(thumbWidth / 2)
        activeFocusOnTab: enabled
        Accessible.role: Accessible.Button
        Accessible.name: "PX-7 Record source: " + ["Microphone","Hi-Fi playback","Patch In"][deck.recorderInputPosition]
        Accessible.onPressAction: cycle()

        function pick(position) {
            if (!enabled) return;
            deck.recorderInputPosition = Math.max(0, Math.min(2, position));
        }
        function pickAt(x) { pick(Math.round((x - firstStop) / stopSpacing)); }
        // The tab has no in-between position. Require a small extra push
        // across the midpoint when dragging, so a detent does not chatter.
        function dragAt(x) {
            const current = deck.recorderInputPosition;
            const stop = firstStop + current * stopSpacing;
            const offset = x - stop;
            if (Math.abs(offset) >= stopSpacing / 2 + 2)
                pickAt(x);
        }
        function cycle() { pick((deck.recorderInputPosition + 1) % 3); }
        Keys.onPressed: event => {
            switch (event.key) {
            case Qt.Key_Left: pick(deck.recorderInputPosition - 1); break;
            case Qt.Key_Right: pick(deck.recorderInputPosition + 1); break;
            case Qt.Key_Home: pick(0); break;
            case Qt.Key_End: pick(2); break;
            case Qt.Key_Space:
            case Qt.Key_Enter:
            case Qt.Key_Return: if (!event.isAutoRepeat) cycle(); break;
            default: return;
            }
            event.accepted = true;
        }

        Repeater {
            model: 3
            delegate: Item {
                required property int index
                objectName: "mediaDeckRecorderTabDetent" + index
                x: recorderTab.firstStop + index * recorderTab.stopSpacing - 1.5
                y: recorderTab.height - 1
                width: 3
                height: 2
                Rectangle {
                    width: parent.width
                    height: 1
                    color: "#3b2f43"
                }
                Rectangle {
                    y: 1
                    width: parent.width
                    height: 1
                    color: "#5e5267"
                    opacity: 0.58
                }
            }
        }
        Shape {
            id: recorderTabThumb
            objectName: "mediaDeckRecorderPositionTabThumb"
            ExternalContactShadow {
                objectName: "mediaDeckPx7SelectorContactShadow"
                corner: 2.5
                offsetX: 0.85
                offsetY: 1.55
                opacity: 0.56
            }
            x: recorderTab.thumbLeft
            y: thumbPointer.pressed ? 2 : 0
            width: recorderTab.thumbWidth
            height: parent.height - y
            readonly property real rightChamfer: 2.5
            readonly property bool hoverAccent: recorderTab.enabled && thumbPointer.containsMouse && !thumbPointer.pressed
            readonly property string frontShapePath: "M 1 .5 H " + (width - rightChamfer - .5)
                + " L " + (width - .5) + " 3 V " + (height - .5) + " H .5 V 1 Z"
            preferredRendererType: Shape.CurveRenderer
            ExternalHoverBleed {
                objectName: "mediaDeckRecorderTabHoverBleed"
                corner: recorderTabThumb.rightChamfer
                topRightChamfer: true
                pressedPaint: thumbPointer.pressed
                visible: recorderTab.enabled && (recorderTabThumb.hoverAccent || pressedPaint)
            }
            ShapePath {
                strokeWidth: 0.7
                strokeColor: recorderTab.activeFocus ? "#b0a4bd" : "#82748d"
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: 0; y2: recorderTabThumb.height
                    GradientStop { position: 0; color: "#aaa1b3" }
                    GradientStop { position: 0.31; color: "#71677d" }
                    GradientStop { position: 0.8; color: "#4a4058" }
                    GradientStop { position: 1; color: "#2a1f32" }
                }
                PathSvg { path: recorderTabThumb.frontShapePath }
            }
            ShapePath {
                strokeWidth: 0
                fillColor: "#605469"
                PathSvg {
                    path: "M " + (recorderTabThumb.width - recorderTabThumb.rightChamfer - .5)
                        + " .8 L " + (recorderTabThumb.width - .85) + " 3.1 V " + (recorderTabThumb.height - .85)
                        + " H " + (recorderTabThumb.width - recorderTabThumb.rightChamfer - .5) + " Z"
                }
            }
            Rectangle {
                x: 2
                y: 2
                width: 1
                height: parent.height - 5
                color: "#a08eab"
            }
        }
        MouseArea {
            id: thumbPointer
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            onPressed: mouse => {
                recorderTab.forceActiveFocus();
                recorderTab.pickAt(mouse.x);
            }
            onPositionChanged: mouse => {
                if (pressed) recorderTab.dragAt(mouse.x);
            }
        }
    }

    component SidecarTopJackShadow: ExternalContactShadow {
        contourHeight: deck.jackHeadHeight - 5
        contourWidth: parent.width - 5
        // Parent is rotated: negative local offsets cast down/right.
        offsetX: -0.4
        offsetY: -0.65
        opacity: 0.64
        traceContour: (ctx, w, h) => {
            ctx.beginPath();
            ctx.moveTo(6, 2); ctx.lineTo(w, 2);
            ctx.lineTo(w + 2, 7); ctx.lineTo(w + 2, h * 0.63);
            ctx.lineTo(w * 0.72, h * 0.78); ctx.lineTo(w * 0.72, h);
            ctx.lineTo(w * 0.47, h); ctx.lineTo(w * 0.43, h * 0.78);
            ctx.lineTo(4, h * 0.66); ctx.lineTo(4, 8);
            ctx.closePath();
        }
    }

    readonly property real mixerChassisOrigin: sideMixerReveal.x + sideMixerReveal.width - sideMixerWidth
    // Mirror the PX-7 selector's edge inset without crowding the screen at minimum width.
    readonly property int mixerJackRightInset: Math.min(sidecarHardwareInset,
        Math.max(10, Math.floor((sideMixerWidth - 116) / 4) + 10))
    readonly property real mixerJackOutCenter: sideMixerWidth - mixerJackRightInset - mixerJackPaintWidth / 2
    readonly property int mixerScreenWidth: Math.min(76, Math.max(38, Math.round(sideMixerWidth * 0.28)))
    readonly property real mixerCompactJackPitch: Math.max(0, Math.min(30,
        (sideMixerWidth - (10 + mixerScreenWidth + 3) - mixerJackRightInset + 2) / 6))
    // Aim for the reference track pitch, but keep the mirrored screen column clear.
    readonly property real mixerJackPitch: Math.max(mixerCompactJackPitch, Math.min(sideMixerWidth * 0.118,
        (sideMixerWidth - mixerJackRightInset - 14 - (10 + mixerScreenWidth + 15)) / 5))
    readonly property real mixerJackFirstCenter: mixerJackOutCenter - 5 * mixerJackPitch
    readonly property real mixerJackPaintWidth: JackDimensions.barrelSpan * deck.sharedJackScale

    // PX-6 mixes the deck's channels; this plug shares Hi-Fi's output owner.
    Item {
        id: mixerTopJack
        objectName: "mediaDeckPx6TopJack35mm"
        parent: mixerHardwareOrigin
        readonly property int naturalWidth: 30
        readonly property real scaleFactor: width / naturalWidth
        readonly property real seatY: sideMixerReveal.y + 1
        readonly property int cordLength: Math.max(0, Math.min(18, seatY - deck.jackHeadHeight))
        readonly property real naturalHeight: deck.jackHeadHeight + cordLength
        width: deck.mixerJackPaintWidth
        height: naturalHeight * scaleFactor
        x: deck.mixerChassisOrigin + deck.mixerJackOutCenter - width / 2
        y: sideMixerReveal.y + scaleFactor - height
        z: 1
        visible: width >= 5 && sideMixerReveal.active && sideMixerReveal.status === Loader.Ready

        Item {
            width: mixerTopJack.naturalWidth
            height: mixerTopJack.naturalHeight
            transformOrigin: Item.TopLeft
            scale: mixerTopJack.scaleFactor

            Item {
                anchors.fill: parent
                rotation: 180
                HiFiJackFixedCollar {
                    id: mixerSystemCollar
                    levelLight: deck.sysApolloSongHomeOccupied ? deck.px6SocketLevel("system") : "idle"
                }
            }
        }
    }

    // Five source plugs sit to the left of PX-6 OUT.
    property var mixerSourcePlugItems: []
    function registerMixerJack(index, item) {
        const items = mixerSourcePlugItems.slice();
        items[index] = item;
        mixerSourcePlugItems = items;
    }
    Repeater {
        id: mixerInputPlugs
        parent: mixerHardwareOrigin
        model: 5
        onItemAdded: (index, item) => deck.registerMixerJack(index, item)
        onItemRemoved: (index, item) => deck.registerMixerJack(index, null)
        delegate: Item {
            id: mixerInputPlug
            required property int index
            objectName: "mediaDeckPx6TopInputPlug_" + index
            readonly property bool sharedCable: true
            readonly property var externalCollar: sharedCollar.item?.socket ?? null
            readonly property real scaleFactor: mixerTopJack.scaleFactor
            width: deck.mixerJackPaintWidth
            height: mixerTopJack.height
            x: deck.mixerChassisOrigin + deck.mixerJackFirstCenter + (4 - index) * deck.mixerJackPitch - width / 2
            y: sideMixerReveal.y + scaleFactor - height
            z: mixerTopJack.z
            visible: mixerTopJack.visible && width >= 5
            readonly property bool pullable: visible
                && x + width * 0.83 > deckFrame.x + deckFrame.width

            Item {
                width: mixerTopJack.naturalWidth
                height: mixerTopJack.naturalHeight
                transformOrigin: Item.TopLeft
                scale: mixerInputPlug.scaleFactor
                Loader {
                    id: sharedCollar
                    active: mixerInputPlug.sharedCable
                    anchors.fill: parent
                    rotation: 180
                    sourceComponent: Item {
                        readonly property alias socket: fixedWeatherCollar
                        HiFiJackFixedCollar {
                            id: fixedWeatherCollar
                            levelLight: mixerInputPlug.index !== deck.weatherJackDelegate || deck.wxApolloSongHomeOccupied
                                ? deck.px6SocketLevel(["empress","weather","radio","library","recorder"][mixerInputPlug.index])
                                : "idle"
                        }
                    }
                }

            }
        }
    }

    // The cord artwork connects the same hardware endpoints as the labels.
    // Draw behind the cases, so the lead can pass underneath a chassis on
    // tight layouts without adding surface/input space or touching routing.
    function mixerSeamPoint(y) {
        return Qt.point(deckFrame.x + deckFrame.width - 7,
            Math.max(deckFrame.y + 13, Math.min(deckFrame.y + deckFrame.height - 13, y)));
    }

    // Pick a point on the actual Hi-Fi case, not the window bounds.
    // The endpoint sits just under the lip so the chassis occludes the cut.
    function nearestCableSeam(p) {
        const l = deckFrame.x, t = deckFrame.y;
        const r = l + deckFrame.width, b = t + deckFrame.height;
        const x = Math.max(l + 13, Math.min(r - 13, p.x));
        const y = Math.max(t + 13, Math.min(b - 13, p.y));
        const edges = [
            { x: l, y: y, nx: 1, ny: 0 }, { x: r, y: y, nx: -1, ny: 0 },
            { x: x, y: t, nx: 0, ny: 1 }, { x: x, y: b, nx: 0, ny: -1 }
        ];
        let best = edges[0], nearest = Infinity;
        for (const edge of edges) {
            const d = Math.hypot(edge.x - p.x, edge.y - p.y);
            if (d < nearest) { best = edge; nearest = d; }
        }
        return best;
    }

    MediaDeckApolloSongRecorder {
        id: recorderApolloCord
        sourceScreen: deck.screen
        hardwareScale: deck.sharedJackScale
        registry: patchSockets
        deckOpen: deck.menuOpen
        dockFace: deck.closedCordLauncherFace
        replayOwner: receiverReplayPatch
        liveMode: deck.recorderLiveMode
        speakerAttached: !deck.unpluggedJacks[mixerHangingSpeaker.objectName]
        readonly property var replayPoint: deck.outputSocketPoint(recorderTopJack,
            recorderTopJack.width / 2, recorderTopJack.height)
        homePainted: recorderTopJack.visible && (deck.menuOpen || deck.px7Detached) && !!replayPoint
            && (deck.px7Detached || recorderTopJack.x + recorderTopJack.width / 2 < deckFrame.x)
        homeRow: ({
            id:initialSocket, home:firstId, angle:deck.analogSocketFrame(recorderReplayCollar,recorderReplayCollar.contactCenter)?.angle ?? 180, role:"out", painted:homePainted,
            visible:homePainted && deck.recorderControlsReady,
            point:replayPoint ?? Qt.point(-1,-1),
            jointPoint:deck.paintedJackLip(recorderReplayCollar),
            nativeHeadSeat:deck.nativeAnalogCordSeat(recorderReplayCollar),
            paintedJointOwner:deck, paintedJointItem:recorderReplayCollar,
            seatedBodyDepth:deck.dockedSidecarBodyDepth(deck.sharedJackScale, deck.px7Detached),
            coveredContact:deck.menuOpen && !deck.px7Detached && !homePainted && replayPoint
                ? deck.localRetreatPoint(replayPoint) : null,
            launcherOwner: deck.px7Detached ? null : deck.internalCordLauncherOwner,
            closedLauncherRect:dockSide(false)
        })
        secondHomeRow: {
            const mount = deck.mixerSourcePlugItems[4];
            const row = deck.px6VisualSocket(mount,mount?.externalCollar,"in");
            return row ? Object.assign({},row,{closedLauncherRect:dockSide(true)}) : null;
        }
        firstOutputPicker: deck.recorderControlsReady && !!rightSidePanel.item?.transport
        onPickFirstOutput: deck.toggleRecorderOutputPicker()
        cordsVisible: deck.cordsVisible
        routeOccluder: deck.externalCordChassis
        routeOccluderCorner: deck.externalCordChassisCorner
    }

    MediaDeckReceiverSourcePatches { id: receiverSourcePatches }
    property var receiverApolloSongLinks: []
    function registerReceiverApolloSongLink(index, link) {
        const next = receiverApolloSongLinks.slice();
        next[index] = link;
        receiverApolloSongLinks = next;
    }
    // Both ends share the same physical compact launcher. Assign
    // non-overlapping sub-faces only when six standard grips really fit.
    function programLauncherLane(seat, second) {
        const face = closedCordLauncherFace;
        if (menuOpen || !screen || face.width <= 16 || face.height < 12) return null;
        const pitch = (face.width - 16) / 6;
        if (pitch < 30 * sharedJackScale + 4) return null;
        return Qt.rect(face.x + 8 + (seat * 2 + (second ? 1 : 0)) * pitch, face.y, pitch, face.height);
    }
    Instantiator {
        model: receiverSourcePatches.connections
        onObjectAdded: (index, object) => deck.registerReceiverApolloSongLink(index, object)
        onObjectRemoved: (index, _object) => deck.registerReceiverApolloSongLink(index, null)
        delegate: MediaDeckApolloSongAnalog {
            id: program
            required property var modelData
            sourceScreen: deck.screen
            registry: patchSockets
            hardwareScale: deck.sharedJackScale
            cordId: "stock-receiver-" + modelData.source
            initialSocket: modelData.from
            secondInitialSocket: modelData.to
            firstId: "mediaDeckReceiverSendPlug_" + modelData.source
            secondId: "mediaDeckPx6TopInputPlug_" + (4 - modelData.slot)
            firstName: "mediaDeckReceiverSendDrag_" + modelData.source
            secondName: "mediaDeckPx6SourceJackDrag_" + (4 - modelData.slot)
            ropeName: "mediaDeckReceiverProgramCable_" + modelData.source
            firstAccessibilityLabel: modelData.label + " " + deck.receiverModelName + " receiver send plug"
            secondAccessibilityLabel: modelData.label + " PX-6 plug"
            readonly property var mixerMount: deck.mixerSourcePlugItems[4 - modelData.slot] ?? null
            // This stock descriptor bypasses the published row, so the
            // painted fit must carry its deck cover provider directly.
            homeRow: {
                const row = receiverSendRail.socketRow(modelData, firstId);
                return row ? Object.assign({}, row, {coverProvider: deck}) : null;
            }
            homePainted: homeRow?.painted === true
            secondHomeRow: {
                const row = deck.px6VisualSocket(mixerMount, mixerMount?.externalCollar,
                    modelData.source === "emp" ? "control" : "in");
                return row ? Object.assign({}, row, {
                    coverProvider: deck,
                    closedLauncherRect: deck.programLauncherLane(modelData.seat, true)
                }) : null;
            }
            allowCoveredPickup: true
            cordsVisible: deck.cordsVisible
            routeOccluder: deck.externalCordChassis
            routeOccluderCorner: deck.externalCordChassisCorner
        }
    }

    // USB-C is visual only, never a 3.5 mm magnetic target.
    component MediaDeckHdmiReceptacle: Image {
        readonly property point contactCenter: Qt.point(width/2,
            HdmiGeometry.outerLip(height,paintedHeight))
    }

    component MediaDeckUsbCReceptacle: MediaDeckUsbCSocket {
        required property string deviceLabel
        width: deck.usbReceptacleWidth
        height: deck.usbReceptacleHeight
        z: 1
        source: "../assets/icons/hifi-usbc-receptacle.svg"
        sourceSize: Qt.size(Math.ceil(width * 2), Math.ceil(height * 2))
        Accessible.role: Accessible.Graphic
        property string useLabel: "receptacle (visual only)"
        Accessible.name: deviceLabel + " USB-C " + useLabel
    }

    MediaDeckUsbCReceptacle {
        id: mixerUsbC
        objectName: "mediaDeckPx6UsbCSocket"
        deviceLabel: "PX-6"
        parent: mixerHardwareOrigin
        x: deck.mixerChassisOrigin + (sideMixerReveal.item?.screenCenterX ?? 0) - width / 2
        // Sit above the chassis paint, with the bottom lip at its top seam.
        y: sideMixerReveal.y - height + .15
        visible: mixerTopJack.visible && !!sideMixerReveal.item
            && (deck.px6Detached || (x >= deckFrame.x + deckFrame.width && y + deck.dragScreenTop >= 0))
            && x + width + 3 <= deck.mixerChassisOrigin + deck.mixerJackFirstCenter
                - 11 * deck.sharedJackScale
    }

    MediaDeckUsbCReceptacle {
        id: recorderUsbC
        objectName: "mediaDeckPx7UsbCSocket"
        deviceLabel: "PX-7"
        parent: recorderHardwareOrigin
        readonly property real minLeft: recorderTopPatchTwo.x + recorderTopPatchTwo.width
            + deck.recorderTopPatchGap
        x: Math.max(minLeft, Math.min(Math.min(deck.recorderTopPatchLimit, deckFrame.x) - width,
            recorderTopMemoKey.caseLeft + recorderTopMemoKey.screenCenter - width / 2))
        y: rightSidePanel.y - height + .15
        visible: recorderTopPatchTwo.visible && x >= minLeft - .01
            && y + deck.dragScreenTop >= 0
    }

    function mountedDigitalMouth(socket) {
        return CordGeometry.mountedSocketFrame(socket,socket?.contactCenter,
            (item,x,y) => outputSocketPoint(item,x,y));
    }
    property var externalUsbCPorts: []
    property var externalEthernetPorts: []
    property var externalRcaPorts: []
    property var externalHdmiPorts: []
    readonly property alias digitalCordRegistry: digitalCordBank
    readonly property var opticalCompositeReceiver: opticalCompositePreview.active
        ? opticalCompositePreview.item ?? null : null
    readonly property string shelfOpticalUsbLink: digitalCordBank.shelfOpticalLink
    readonly property string trayOpticalUsbLink: digitalCordBank.trayOpticalLink
    readonly property bool trayHardwarePainted: !!contextNativeOwner
        ? contextNativeOwner.visible && contextTrayMotion.ready
        : menuOpen && contextTrayOutside && contextTray.visible
            && !contextTrayDetached && !contextTrayDetachQueued
    readonly property real trayHardwareExposedWidth: contextNativeOwner ? contextTrayShellWidth : contextTray.width
    function trayPortRevealed(localX,w) {
        return trayHardwarePainted && localX >= 0 && localX+w <= trayHardwareExposedWidth+.01;
    }
    readonly property bool trayUsbExposed: menuOpen && contextTrayOutside && contextTrayMotion.ready
        && !contextTrayDetached && !contextTrayDetachQueued && contextTrayUsbC.visible
    readonly property bool trayUsbBottomExposed: menuOpen && contextTrayOutside && contextTrayMotion.ready
        && !contextTrayDetached && !contextTrayDetachQueued && contextTrayUsbCBottom.visible
    property int trayUsbBottomEpoch: 1
    onTrayUsbBottomExposedChanged: trayUsbBottomEpoch++
    property int trayUsbEpoch: 1
    onTrayUsbExposedChanged: trayUsbEpoch++
    readonly property bool shelfOpticalUsbAvailable: opticalUsbInbox.available
    readonly property bool opticalUsbExposed: (menuOpen || opticalDetached) && opticalOpen && opticalMotion.ready && opticalUsbC.visible
    property int opticalUsbEpoch: 1
    onOpticalUsbExposedChanged: opticalUsbEpoch++
    MediaDeckOpticalUsbInbox {
        id: opticalUsbInbox
        link: deck.shelfOpticalUsbLink
        output: deck.screen
    }
    function receiveShelfUsb(request) { return opticalUsbInbox.receive(request); }
    MediaDeckPx9RcaAudio {
        id: px9RcaAudio
        presented: (deck.menuOpen || deck.opticalDetached) && deck.opticalOpen && opticalMotion.ready
        readonly property var program: digitalCordBank.opticalRcaAudioProgram
        pairs: program?.pairs ?? ({})
        sourceKind: program?.kind ?? ""
        sourcePeer: program?.peer ?? ""
        sourceSerial: sourceKind==="empress" ? deck.empressPatchSourceId : program?.serial ?? ""
    }
    function ethernetPort(socket,key,nativeOwner,accepting) {
        const mouth=socket.visible && screen ? mountedDigitalMouth(socket) : null;
        const p=mouth?.point ?? null;
        const visible=!!p && p.x>=0 && p.y>=0 && p.x<screen.width && p.y<screen.height;
        return {key,kind:"ethernet",angle:mouth?.angle ?? 0,visible,accepting,
            seat:visible ? p : Qt.point(-1,-1),
            nativeHeadSeat: visible ? digitalMountedPaintSeat(socket,socket.contactCenter,p) : null,
            coverProvider: deck, launcherFace:nativeOwner ? null : deck.closedCordLauncherFace,
            launcherOwner:nativeOwner ? null : deck.internalCordLauncherOwner};
    }
    function externalEthernetRows(ports) {
        return ports.filter(port => port?.connector === "ethernet" && port.id && !!port.screen
                && (port.screen === screen || (!!port.screen.name && port.screen.name === screen?.name)))
            .map(port => ({key:port.id,kind:"ethernet",seat:port.point,angle:port.angle,
                visible:port.visible,accepting:port.accepting,launcherFace:port.launcherFace}));
    }
    MediaDeckTypedCordRegistry {
        id: digitalCordBank
        rows: [deck.digitalCordPort(recorderUsbC, "px7"), deck.digitalCordPort(mixerUsbC, "px6")]
            .concat(deck.opticalCanOpen || deck.opticalDetached ? [deck.opticalUsbPort()] : [])
            .concat([deck.trayUsbPort(), deck.trayUsbBottomPort(), deck.trayUsbMicInputPort(),
                     deck.hdmiPort(contextTrayHdmiBottom, "tray:hdmi", "in", deck),
                     deck.hdmiPort(contextTrayHdmiTop, "tray:hdmi-top", "", deck),
                     deck.hdmiPort(opticalHdmiOut, "optical:hdmi", "out", deck),
                     deck.ethernetPort(trayEthernet,"tray:ethernet",deck.contextNativeOwner,contextTrayMotion.ready),
                     deck.ethernetPort(opticalEthernet,"optical:ethernet",deck.opticalNativeHardware,opticalMotion.ready)])
            .concat(deck.externalEthernetRows(deck.externalEthernetPorts))
            .concat(deck.trayRcaPorts(), deck.opticalRcaPorts(), deck.externalRcaPorts
                .filter(port => /^rca:(right|video|left)$/.test(port?.connector ?? "")
                    && port.id && (port.role === "out" || port.role === "in") && !!port.screen
                    && (port.screen === deck.screen || (!!port.screen.name && port.screen.name === deck.screen?.name)))
                .map(port => ({key:port.id, kind:port.connector, role:port.role,
                    seat:port.point, visible:port.visible, angle:port.angle, launcherFace:port.launcherFace,
                    audioSourceSerial:port.audioSourceSerial, audioSourcePeer:port.audioSourcePeer})))
            .concat(deck.externalHdmiPorts
                .filter(port => port?.connector === "hdmi" && port.id && !!port.screen
                    && (port.role === "out" || port.role === "in")
                    && (port.screen === deck.screen || (!!port.screen.name && port.screen.name === deck.screen?.name)))
                .map(port => ({key:port.id, kind:"hdmi", role:port.role, seat:port.point,
                    visible:port.visible, angle:port.angle, launcherFace:port.launcherFace,
                    seatedMouthDepth:port.seatedMouthDepth})))
            .concat(deck.externalUsbCPorts
                .filter(port => port?.connector === "usb-c" && port.id && port.screen
                    && (port.screen === deck.screen || (!!port.screen.name && port.screen.name === deck.screen?.name)))
                .map(port => ({key:port.id, kind:"usb-c", visible:port.visible,
                    seat:port.point, angle:digitalCordBankAngle(port.outward), launcherFace:port.launcherFace,
                    dataRole:port.dataRole, dataEpoch:port.dataEpoch})))
        function digitalCordBankAngle(axis) {
            return axis?.x > .5 ? -90 : axis?.x < -.5 ? 90 : axis?.y > .5 ? 0 : 180;
        }
    }
    readonly property var trayRcaChannels: ["right", "video", "left"]
    // Keep the established stereo pair and add a separate yellow
    // composite input. Typed visual seating alone grants no AV route.
    readonly property var opticalRcaChannels: ["right", "left", "video"]
    function opticalRcaPorts() {
        return opticalRcaChannels.map((channel,index) => {
            const socket = opticalRcaSockets?.itemAt(index);
            const mouth = socket?.visible ? CordGeometry.mountedSocketFrame(socket,
                socket.contactCenter, (item,x,y) => outputSocketPoint(item,x,y)) : null;
            const point = mouth?.point ?? null;
            const exposed = !!screen && !!point && point.x >= 0 && point.y >= 0
                && point.x < screen.width && point.y < screen.height;
            return {key:"optical:rca:"+channel,kind:"rca:"+channel,role:"in",visible:exposed,
                seat:point ?? Qt.point(-1,-1),angle:mouth?.angle ?? 0};
        });
    }
    function trayRcaPorts() {
        return trayRcaChannels.map((channel,index) => {
            const socket = rcaBank.socketAt(index);
            const mouth = contextTrayRcaMount.visible && socket?.visible
                ? CordGeometry.mountedSocketFrame(socket,socket.contactCenter,
                    (item,x,y) => outputSocketPoint(item,x,y)) : null;
            const point = mouth?.point ?? null;
            const exposed = !!screen && !!point && point.x >= 0 && point.y >= 0
                && point.x < screen.width && point.y < screen.height;
            return {key:"tray:rca:"+channel,kind:"rca:"+channel,visible:exposed,
                seat:point ?? Qt.point(-1,-1),angle:mouth?.angle ?? 0,accepting:contextTrayMotion.ready,
                paintedJointOwner:deck, paintedJointItem:socket};
        });
    }
    Instantiator {
        model: deck.trayRcaChannels
        delegate: MediaDeckRcaLead {
            required property var modelData
            channel: modelData
            cordId: "stock-tray-rca-" + channel
            initialSocket: "tray:rca:" + channel
            sourceScreen: deck.screen
            registry: digitalCordBank
            hardwareScale: deck.sharedJackScale
            cordsVisible: deck.cordsVisible && contextTrayRcaMount.visible
        }
    }
    function opticalUsbPort() {
        const mouth = opticalUsbC.visible ? mountedDigitalMouth(opticalUsbC) : null;
        const point = mouth?.point ?? null;
        return {key:"optical:usb-c",kind:"usb-c",visible:!!point && opticalUsbExposed,
            seat:point ?? Qt.point(-1,-1),angle:mouth?.angle ?? 0, dataRole:"rx", dataEpoch:opticalUsbEpoch};
    }
    function trayUsbPort() {
        const mouth = contextTrayUsbC.visible ? mountedDigitalMouth(contextTrayUsbC) : null;
        const point = mouth?.point ?? null;
        return {key:"tray:usb-c-out",kind:"usb-c",visible:!!point,
            seat:point ?? Qt.point(-1,-1),angle:mouth?.angle ?? 0, accepting:contextTrayMotion.ready, dataRole:"tx", dataEpoch:trayUsbExposed ? trayUsbEpoch : 0};
    }
    function trayUsbMicInputPort() {
        const mouth = contextTrayUsbCMicIn.visible ? mountedDigitalMouth(contextTrayUsbCMicIn) : null;
        const point = mouth?.point ?? null;
        const visible = !!screen && !!point && point.x >= 0 && point.y >= 0
            && point.x < screen.width && point.y < screen.height;
        // Direction only. No data epoch, capture owner, or permission to
        // open a microphone follows from this visual USB-C fitting.
        return {key:"tray:usb-c-in",kind:"usb-c",visible,
            seat:visible ? point : Qt.point(-1,-1),angle:mouth?.angle ?? 0,accepting:contextTrayMotion.ready,dataRole:"rx"};
    }
    function trayUsbBottomPort() {
        const mouth = contextTrayUsbCBottom.visible ? mountedDigitalMouth(contextTrayUsbCBottom) : null;
        const point = mouth?.point ?? null;
        return {key:"tray:usb-c-out-bottom",kind:"usb-c",visible:!!point,
            seat:point ?? Qt.point(-1,-1),angle:mouth?.angle ?? 0, accepting:contextTrayMotion.ready, dataRole:"tx", dataEpoch:trayUsbBottomExposed ? trayUsbBottomEpoch : 0};
    }
    function digitalMountedPaintSeat(socket, contact, outputSeat) {
        if (!outputSeat) return null;
        // The global cord lives below the Hi-Fi Optical/Tray compositor
        // surface. Keep its input and exact claim there, but paint the
        // fitted plug and its front lip in the socket's own scene.
        const host = nativeAccessory(socket)?.accessoryHost ?? socket.parent;
        const point = CordGeometry.mountedPoint(socket,host,contact.x,contact.y);
        return point ? {host,point,paintZ:Math.max(3,socket.z+1)} : null;
    }
    function hdmiPort(socket, key, role, coverProvider) {
        const first = socket.visible ? outputSocketPoint(socket, 0, 0) : null;
        const last = first ? outputSocketPoint(socket, socket.width, socket.height) : null;
        // Validate rotated as well as horizontal sockets against the output.
        const whole = first && last && screen
            && Math.min(first.x,last.x) >= 0 && Math.min(first.y,last.y) >= 0
            && Math.max(first.x,last.x) <= screen.width && Math.max(first.y,last.y) <= screen.height;
        // The outgoing lip is the outermost shield edge in the 38x11 SVG,
        // positioned inside the Image's preserved-aspect content.
        const mouth = whole && socket.status === Image.Ready ? mountedDigitalMouth(socket) : null;
        const point = mouth?.point ?? null;
        const seatedMouthDepth = HdmiGeometry.mouthDepth(socket.paintedHeight);
        return {key, kind: "hdmi", role, visible: !!point, coverProvider,
            accepting: !key.startsWith("tray:") || contextTrayMotion.ready,
            seat: point ?? Qt.point(-1,-1), angle: mouth?.angle ?? 0, seatedMouthDepth,
            nativeHeadSeat: digitalMountedPaintSeat(socket,socket.contactCenter,point)};
    }
    function digitalCordPort(socket, key) {
        const mouth = mountedDigitalMouth(socket);
        const actual = mouth?.point ?? null;
        const detached = key === "px6" ? px6Detached : px7Detached;
        return {key, kind: "usb-c", visible: (deck.menuOpen || detached) && socket.visible && !!actual,
            launcherFace: detached ? null : deck.closedCordLauncherFace,
            launcherOwner: detached ? null : deck.internalCordLauncherOwner,
            seatedBodyDepth: dockedSidecarBodyDepth(baseJackScale, detached),
            seat: actual ?? Qt.point(-1,-1), angle: mouth?.angle ?? 0,
            nativeHeadSeat: deck.nativeCordSeat(socket,socket.contactCenter.x,socket.contactCenter.y)};
    }
    MediaDeckUsbCLead {
        cordId: "stock-px-usbc"
        sourceScreen: deck.screen
        hardwareScale: deck.baseJackScale
        registry: digitalCordBank
        cordsVisible: deck.cordsVisible
        initialSocket: "px7"
    }

    MediaDeckHdmiLead {
        cordId: "stock-tray-hdmi"
        sourceScreen: deck.screen
        hardwareScale: deck.baseJackScale
        registry: digitalCordBank
        cordsVisible: deck.cordsVisible
        initialSocket: "tray:hdmi"
        factoryHangsStraight: true
    }

    RecorderTopPatchCollar {
        id: recorderTopPatchOne
        objectName: "mediaDeckPx7TopPatchOne"
        patchId: "px7:patch-1"
        ordinal: 0
    }
    RecorderTopPatchCollar {
        id: recorderTopPatchTwo
        objectName: "mediaDeckPx7TopPatchTwo"
        patchId: "px7:patch-2"
        ordinal: 1
    }

    component RecorderTopPatchCollar: HiFiJackFixedCollar {
        required property string patchId
        required property int ordinal
        parent: recorderHardwareOrigin
        width: recorderTopJack.width
        portScale: deck.sharedJackScale
        // The shared collar faces upward on this mounting plane.
        rotation: 180
        x: deck.recorderTopPatchStart + ordinal * (width + deck.recorderTopPatchGap)
        y: rightSidePanel.y + deck.sharedJackScale - height
        z: 1
        visible: recorderTab.visible && x + width <= deck.recorderTopPatchLimit
            && x + width / 2 + 11 * deck.sharedJackScale <= deckFrame.x
            && y + deck.dragScreenTop >= 0
        Accessible.role: Accessible.Graphic
        Accessible.name: ordinal === 0 ? "PX-7 RECORD IN" : "PX-7 unassigned patch socket " + (ordinal + 1)
    }

    // Same plug art; this jack opens only the saved-take player's output picker.
    Item {
        id: recorderTopJack
        objectName: "mediaDeckRecorderTopJack35mm"
        parent: recorderHardwareOrigin
        width: JackDimensions.barrelSpan * deck.sharedJackScale
        // The SVG has a transparent first pixel above its metal collar.
        readonly property real seatY: rightSidePanel.y + 1
        readonly property int cordLength: Math.max(0, Math.min(18, seatY - deck.jackHeadHeight))
        height: (deck.jackHeadHeight + cordLength) * deck.sharedJackScale
        x: recorderTab.x + recorderTab.width + 7
        y: seatY - height
        rotation: 180
        z: 1
        visible: recorderTab.visible

        Item {
            width: 30
            height: deck.jackHeadHeight + recorderTopJack.cordLength
            transformOrigin: Item.TopLeft
            scale: deck.sharedJackScale
            HiFiJackFixedCollar {
                id: recorderReplayCollar
                levelLight: recorderApolloCord.sourceAttached ? deck.px7PlaybackSocketLevel : "idle"
            }
        }
    }

    Item {
        id: recorderRocker
        parent: deck.px7NativeHardware ? recorderHardwareOrigin : deck.contentItem
        objectName: "mediaDeckRecorderRocker"
        readonly property real pivotX: width - 12.5
        readonly property real pivotY: height / 2
        readonly property int laneHeight: Math.max(0, Math.floor(height / 2) - 11)
        readonly property int splitAt: Math.floor(laneHeight / 2)
        readonly property int lowerStart: Math.ceil(height / 2) + 9
        property int directionPressed: 0
        readonly property real targetTilt: directionPressed * 2.55
        visible: (deck.rightSidePanelCanOpen || deck.px7Detached) && rightSidePanel.status === Loader.Ready
        x: rightSidePanel.x + (rightSidePanel.item?.chassisOffset || 0) - width
        y: rightSidePanel.y + Math.round(rightSidePanel.height * 0.137)
        width: deck.recorderRockerOverhang
        readonly property var transport: rightSidePanel.item?.transport
        readonly property bool seekAvailable: deck.recorderEdgeControls && visible
            && transport?.canSeekKey === true
        height: Math.round(rightSidePanel.height * 0.53)
        z: 1

        // The support stays fixed while the two-ended lever tilts around its screw.
        Rectangle {
            x: recorderRocker.width - 15
            y: recorderRocker.pivotY - 8
            width: 15
            height: 16
            gradient: Gradient {
                GradientStop { position: 0; color: "#67566e" }
                GradientStop { position: 0.45; color: "#3d3046" }
                GradientStop { position: 1; color: "#211629" }
            }
        }
        Canvas {
            id: rockerMetal
            objectName: "mediaDeckRecorderRockerFace"
            anchors.fill: parent
            function traceLever(ctx, w, h) {
                const mid = h / 2;
                const rail = w - 12;
                ctx.beginPath();
                ctx.moveTo(1, 8);
                ctx.quadraticCurveTo(1, 1, 6, 1);
                ctx.quadraticCurveTo(rail, 1, rail, 8);
                ctx.lineTo(rail, mid - 21);
                ctx.quadraticCurveTo(rail, mid - 10, w - 8, mid - 10);
                ctx.quadraticCurveTo(w - 5, mid - 8, w - 5, mid);
                ctx.quadraticCurveTo(w - 5, mid + 8, w - 8, mid + 10);
                ctx.quadraticCurveTo(rail, mid + 10, rail, mid + 21);
                ctx.lineTo(rail, h - 8);
                ctx.quadraticCurveTo(rail, h - 1, 6, h - 1);
                ctx.quadraticCurveTo(1, h - 1, 1, h - 8);
                ctx.closePath();
            }
            ExternalContactShadow {
                objectName: "mediaDeckPx7RockerContactShadow"
                traceContour: rockerMetal.traceLever
                offsetX: 0.9
                offsetY: 2.1
                opacity: 0.7
            }
            transform: Rotation {
                origin.x: recorderRocker.pivotX
                origin.y: recorderRocker.pivotY
                angle: recorderRocker.targetTilt
                Behavior on angle {
                    NumberAnimation { duration: 85; easing.type: Easing.OutCubic }
                }
            }
            onAvailableChanged: if (available) requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const mid = height / 2;
                const rail = width - 12;
                traceLever(ctx, width, height);
                const metal = ctx.createLinearGradient(1, 0, width, 0);
                metal.addColorStop(0, "#352939");
                metal.addColorStop(0.14, "#6d6072");
                metal.addColorStop(0.23, "#514655");
                metal.addColorStop(0.82, "#4b4050");
                metal.addColorStop(1, "#362b3a");
                ctx.fillStyle = metal;
                ctx.fill();
                ctx.strokeStyle = "#140c1a";
                ctx.lineWidth = 1;
                ctx.stroke();
                // Two engraved seams distinguish slower inner pads from the end pads.
                if (recorderRocker.splitAt >= 5) {
                    for (const split of [2 + recorderRocker.splitAt, recorderRocker.lowerStart + recorderRocker.splitAt]) {
                        for (const [offset, ink] of [[0, "#25162a"], [1, "#8c7e92"]]) {
                            ctx.beginPath();
                            ctx.moveTo(3, split + offset);
                            ctx.lineTo(rail - 2, split + offset);
                            ctx.lineWidth = 0.8;
                            ctx.strokeStyle = ink;
                            ctx.stroke();
                        }
                    }
                }
                ctx.beginPath();
                ctx.arc(width - 12.5, mid, 3.6, 0, Math.PI * 2);
                ctx.fillStyle = "#211829";
                ctx.fill();
                ctx.strokeStyle = "#96899b";
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(width - 14.4, mid + 1.9);
                ctx.lineTo(width - 10.6, mid - 1.9);
                ctx.stroke();
            }
        }

        Item {
            id: rockerArrowClip
            // Only the exposed part of the recorder can show its engravings.
            // Allow their original vertical overhang without painting over Hi-Fi.
            y: -32
            width: deck.px7Detached ? recorderRocker.width : Math.max(0, deckFrame.x - recorderRocker.x)
            height: recorderRocker.height + 64
            clip: true
        }

        Repeater {
            id: rockerPads
            onItemAdded: (index, item) => {
                const peer = rockerPads.itemAt(index ^ 1);
                if (peer) {
                    item.pairedPad = peer;
                    peer.pairedPad = item;
                }
            }
            model: [
                {action: "forward", label: "Fast-forward take", delta: 5000, lower: false, fine: false},
                {action: "forwardFine", label: "Forward take at half scrub speed", delta: 2500, lower: false, fine: true},
                {action: "rewindFine", label: "Rewind take at half scrub speed", delta: -2500, lower: true, fine: true},
                {action: "rewind", label: "Rewind take", delta: -5000, lower: true, fine: false}
            ]
            DeckButton {
                id: takeSeekKey
                required property var modelData
                property var pairedPad: null
                readonly property bool pairedPressed: pairedPad?.available === true && pairedPad.pressed
                readonly property bool pairedHovered: pairedPad?.available === true && pairedPad.hovered
                readonly property var transport: recorderRocker.transport
                property bool repeated: false
                property var repeatContext: null
                objectName: "mediaDeckRecorderSeek_" + modelData.action
                readonly property int laneTop: modelData.lower ? recorderRocker.lowerStart : 2
                readonly property bool secondHalf: modelData.lower !== modelData.fine
                x: 0
                y: laneTop + (secondHalf ? recorderRocker.splitAt : 0)
                width: recorderRocker.width - 11
                height: secondHalf ? recorderRocker.laneHeight - recorderRocker.splitAt : recorderRocker.splitAt
            available: height >= 5 && recorderRocker.seekAvailable
            enabled: available
            accessibleLabel: modelData.label
            pinActivation: true
            activationContext: available ? Object.freeze({take:String(transport.take)}) : null
                onPressStateChanged: down => {
                    const direction = modelData.lower ? -1 : 1;
                    if (down) recorderRocker.directionPressed = direction;
                    else if (recorderRocker.directionPressed === direction) recorderRocker.directionPressed = 0;
                    if (down) {
                        repeated = false;
                    repeatContext = activationContext;
                    repeatTick.interval = 330;
                    repeatTick.start();
                } else {
                    repeatTick.stop();
                    repeatContext = null;
                }
            }
            onContextTriggered: context => {
                if (!repeated && context === activationContext)
                    transport?.seekByKey(modelData.delta, context.take);
            }
            Timer {
                id: repeatTick
                repeat: true
                onTriggered: {
                    const cue = takeSeekKey.repeatContext;
                    if (!takeSeekKey.pressed || !cue || cue !== takeSeekKey.activationContext
                            || !takeSeekKey.transport.seekByKey(takeSeekKey.modelData.delta, cue.take)) {
                        stop();
                        return;
                    }
                    takeSeekKey.repeated = true;
                    interval = 210;
                }
            }
                alternateFace: Component {
                    Item {
                        anchors.fill: parent
                        Rectangle {
                            objectName: "mediaDeckRecorderRockerHover_" + takeSeekKey.modelData.action
                            // Paint in the moving lever's coordinates; the input key
                            // and the chassis legends keep their original hit geometry.
                            parent: rockerMetal
                            x: takeSeekKey.x + 1
                            y: takeSeekKey.y + 1
                            width: Math.max(0, takeSeekKey.width - 2)
                            height: Math.max(0, takeSeekKey.height - 2)
                            radius: 6
                            readonly property bool hoverAccent: takeSeekKey.available && takeSeekKey.hovered
                                && !takeSeekKey.pressed && !takeSeekKey.pairedPressed
                            color: takeSeekKey.pressed ? "#550c0510" : "transparent"
                            Rectangle {
                                id: pairedWash
                                objectName: "mediaDeckRecorderRockerSpill_" + takeSeekKey.modelData.action
                                anchors.fill: parent
                                radius: parent.radius
                                readonly property color ink: takeSeekKey.pairedPressed ? Colors.magenta : deck.externalHoverOrange
                                readonly property real nearAlpha: takeSeekKey.pairedPressed ? 0.17 : 0.13
                                readonly property real farAlpha: takeSeekKey.pairedPressed ? 0.055 : 0.035
                                visible: takeSeekKey.available && !takeSeekKey.pressed && !parent.hoverAccent
                                    && (takeSeekKey.pairedPressed || takeSeekKey.pairedHovered)
                                gradient: Gradient {
                                    GradientStop { position: 0; color: Qt.alpha(pairedWash.ink, takeSeekKey.secondHalf ? pairedWash.nearAlpha : pairedWash.farAlpha) }
                                    GradientStop { position: 1; color: Qt.alpha(pairedWash.ink, takeSeekKey.secondHalf ? pairedWash.farAlpha : pairedWash.nearAlpha) }
                                }
                            }
                            ExternalHoverBleed {
                                corner: parent.radius
                                pressedPaint: takeSeekKey.pressed
                                visible: takeSeekKey.available && (parent.hoverAccent || pressedPaint)
                            }
                        }
                        // Direction legends sit on the housing; only the rocker is clickable.
                        Canvas {
                            objectName: !takeSeekKey.modelData.fine
                                ? "mediaDeckRecorderSeekEngraving_" + takeSeekKey.modelData.action : ""
                            visible: !takeSeekKey.modelData.fine
                            parent: rockerArrowClip
                            y: takeSeekKey.laneTop + (recorderRocker.laneHeight - height) / 2
                                + (downArrow ? 21 : -21) - rockerArrowClip.y
                            x: recorderRocker.width + 5
                            width: 16
                            height: 26
                            readonly property bool downArrow: takeSeekKey.modelData.lower
                            onAvailableChanged: if (available) requestPaint()
                            onDownArrowChanged: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                for (let row = 0; row < 2; ++row) {
                                    for (let pass = 0; pass < 3; ++pass) {
                                        const y = 2 + row * 10 + (pass === 0 ? 1.2 : pass === 2 ? 0.1 : 0);
                                        ctx.beginPath();
                                        ctx.moveTo(width / 2, y + (downArrow ? 7.5 : 0));
                                        ctx.lineTo(1.5, y + (downArrow ? 0 : 7.5));
                                        ctx.lineTo(width - 1.5, y + (downArrow ? 0 : 7.5));
                                        ctx.closePath();
                                        if (pass === 2) {
                                            ctx.lineWidth = 0.65;
                                            ctx.strokeStyle = "#4a3b51";
                                            ctx.stroke();
                                        } else {
                                            ctx.fillStyle = pass === 0 ? "#24162c" : "#ffffff";
                                            ctx.fill();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }


    component RecorderLidCapPointer: MouseArea {
        id: capHit
        required property Item lidOwner
        pressAndHoldInterval: 650
        property point grabStart: Qt.point(0,0)
        property point raisedDragWorldStart
        property point raisedDragWorldPrevious
        property bool raisedCapRolling: false
        property bool latchCanceled: false
        property bool latchHandled: false
        containmentMask: QtObject {
            function contains(point: point): bool {
                const x=(2*point.x/capHit.width)-1, y=(2*point.y/capHit.height)-1;
                return x*x+y*y<=1;
            }
        }
        hoverEnabled: true
        activeFocusOnTab: enabled
        Accessible.role: Accessible.Button
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        property string ejectEntry: ""
        property var ejectReceipt: null
        property var ejectBrowseReceipt: null
        onPressed: mouse => {
            grabStart=Qt.point(mouse.x,mouse.y);
            raisedDragWorldStart=raisedDragWorldPrevious=capHit.mapToItem(deck.contentItem,mouse.x,mouse.y);
            raisedCapRolling=false;
            latchCanceled=false;
            latchHandled=false;
            if (mouse.button === Qt.RightButton) {
                ejectEntry=lidOwner.frontEntry;
                ejectReceipt=deck.px7TopSeat;
                ejectBrowseReceipt=lidOwner.visibleTopReceipt;
            }
        }
        onPositionChanged: mouse => {
            if (!pressed) return;
            const world=capHit.mapToItem(deck.contentItem,mouse.x,mouse.y);
            if (DomeTrackball.legitimateDrag(raisedDragWorldStart.x,raisedDragWorldStart.y,world.x,world.y))
                latchCanceled=true;
            // Open lid already publishes only its real latch to Wayland's
            // transparent upper hit mask. Use that existing grip, without
            // blocking cords or controls behind the glass.
            if (!latchHandled && latchCanceled && lidOwner.lidRaised && lidOwner.glassSettled
                    && (pressedButtons & Qt.LeftButton)) {
                if (!raisedCapRolling) lidOwner.beginSurfaceGrab();
                raisedCapRolling=true;
                lidOwner.nudgeRaisedSurface(world.x-raisedDragWorldPrevious.x,world.y-raisedDragWorldPrevious.y);
                raisedDragWorldPrevious=world;
            }
        }
        onWheel: wheel => {
            const delta=wheel.pixelDelta.y!==0 ? wheel.pixelDelta.y*3 : wheel.angleDelta.y;
            wheel.accepted=lidOwner.lidRaised && lidOwner.glassSettled && delta!==0;
            if (wheel.accepted) lidOwner.wheelSurface(delta);
        }
        onPressAndHold: mouse => {
            if (mouse.button!==Qt.LeftButton || latchCanceled || !lidOwner.glassSettled) {
                mouse.accepted=false;
                return;
            }
            latchHandled=true;
            lidOwner.toggleLidFromCap();
        }
        function finishRaisedRoll() {
            if (raisedCapRolling) lidOwner.settleSurface();
            raisedCapRolling=false;
        }
        onReleased: finishRaisedRoll()
        onCanceled: {finishRaisedRoll();ejectEntry="";ejectReceipt=null;ejectBrowseReceipt=null;latchCanceled=true;}
        Accessible.name: "Back to the PX-7 reel"
        Accessible.description: "Middle-click to move the glass lid; Menu key or Shift+F10 switches the media view."
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier))) {
                if (!event.isAutoRepeat) lidOwner.rollCarrier();
                event.accepted=true;
            }
        }
        Accessible.onPressAction: lidOwner.closeMenu()
        Keys.onReturnPressed: lidOwner.closeMenu()
        Keys.onSpacePressed: lidOwner.closeMenu()
        onClicked: mouse => {
            if (mouse.button===Qt.MiddleButton) {
                if (!latchHandled && !latchCanceled && lidOwner.glassSettled) lidOwner.toggleLidFromCap();
            } else if (mouse.button===Qt.RightButton) {
                if (!latchCanceled && lidOwner.orbSettingsMode) lidOwner.closeMenu();
                else if (!latchCanceled && deck.px7TapeRackView) lidOwner.rollCarrier();
                else if (!latchCanceled && ejectReceipt) lidOwner.ejectSeatedExact(ejectReceipt);
                else if (!latchCanceled && ejectEntry) lidOwner.ejectFront(ejectEntry,ejectBrowseReceipt);
                else if (!latchCanceled && !lidOwner.frontEntry && !deck.px7TopSeat) lidOwner.rollCarrier();
                ejectEntry="";
                ejectReceipt=null;
                ejectBrowseReceipt=null;
            } else if (!latchHandled&&!latchCanceled) lidOwner.closeMenu();
        }
    }

    component DeckSidePanelFace: Item {
        id: moduleFace
        readonly property var channelSurface: px6ChannelLoader.item
        readonly property alias px6RouteMenu: px6Menu
        // Move only from the engraving, not the screen, knobs or top jacks.
        readonly property real nativeGripWidth: Math.min(moduleNameEtch.width, Math.round(moduleNameEtch.pixelSize * 3.2))
        readonly property rect nativeMoveGrip: Qt.rect(showsTransport ? moduleNameEtch.x
            : moduleNameEtch.x + moduleNameEtch.width - nativeGripWidth, moduleNameEtch.y,
                nativeGripWidth, Math.max(0, Math.min(17, moduleNameEtch.height)))
        readonly property var takeTransport: recorderControls.item
        readonly property real recorderScreenCenterX: panelReadout.x + panelReadout.width / 2
        readonly property real px6ScreenCenterY: px6FaceControls.y + px6Screen.y + px6Screen.height / 2
        readonly property real px6ScreenCenterX: px6FaceControls.x + px6Screen.x + px6Screen.width / 2
        required property string heading
        property bool rightFacing: false
        property bool showsTransport: false
        readonly property bool recorderPanelPressed: showsTransport
            ? (rightSidePanelKey.pressed || recorderHangingSpeaker.hitArea.pressed || thumbPointer.pressed
                || recorderTopMemoKey.pressed || recorderLiveModeKey.pressed || recorderRocker.directionPressed !== 0
                || reelPointer.pressed || reelPointer.coasting || memoBadge.memoPointerHeld
                || memoBadge.physicalKeyHeld || recorderControls.item?.transportKeyPressed === true)
            : sideMixerKey.pressed || mixerFacePress.active || mixerHangingSpeaker.hitArea.pressed
        readonly property bool recorderPanelHovered: showsTransport
            ? (recorderChassisHover.hovered || rightSidePanelKey.containsMouse
                || recorderHangingSpeaker.hitArea.containsMouse || thumbPointer.containsMouse
                || recorderTopMemoKey.hovered || recorderLiveModeKey.hovered)
            : recorderChassisHover.hovered || sideMixerKey.containsMouse || mixerHangingSpeaker.hitArea.containsMouse
        readonly property bool recorderPanelLit: recorderPanelPressed || recorderPanelHovered
        readonly property color recorderPanelInk: recorderPanelPressed ? Colors.magenta
            : recorderPanelHovered ? deck.externalHoverOrange : Colors.cyan
        HoverHandler {
            id: recorderChassisHover
            enabled: moduleFace.showsTransport ? deck.recorderControlsReady : deck.mixerControlsReady
            blocking: false
        }
        PointHandler {
            id: mixerFacePress
            enabled: !moduleFace.showsTransport && deck.mixerControlsReady
            acceptedButtons: Qt.LeftButton
        }

        MediaDeckAnodizedFace {
            id: mixerFace
            objectName: moduleFace.showsTransport ? "mediaDeckRightPanelAluminum" : "mediaDeckSideMixerAluminum"
            anchors.fill: parent
        }

        Canvas {
            id: recorderTuckShade
            objectName: moduleFace.showsTransport ? "mediaDeckPx7TuckedFaceShadow" : "mediaDeckPx6TuckedFaceShadow"
            readonly property real revealWidth: moduleFace.showsTransport ? rightSidePanel.width : sideMixerReveal.width
            width: Math.min(13, revealWidth)
            height: moduleFace.height
            x: moduleFace.showsTransport ? revealWidth - width : moduleFace.width - revealWidth
            opacity: Math.pow(1 - (moduleFace.showsTransport ? deck.recorderSlide : deck.mixerSlide), 1.6)
            visible: width > 0 && opacity > 0
            onXChanged: if (visible) requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            onAvailableChanged: if (available) requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                if (!visible || width < 1) return;
                // Match the actual chassis chamfer, including when only its
                // first few pixels are exposed. The Hi-Fi edge casts from the right.
                ctx.save();
                ctx.translate(-x, 0);
                mixerFace.outline(ctx, moduleFace.width, moduleFace.height, 0);
                ctx.clip();
                ctx.translate(x, 0);
                const shade = ctx.createLinearGradient(moduleFace.showsTransport ? 0 : width, 0,
                    moduleFace.showsTransport ? width : 0, 0);
                shade.addColorStop(0, Qt.rgba(.04, .02, .06, .06));
                shade.addColorStop(.47, Qt.rgba(.035, .017, .055, .23));
                shade.addColorStop(1, Qt.rgba(.025, .012, .04, .67));
                ctx.fillStyle = shade;
                ctx.fillRect(0, 0, width, height);
                ctx.restore();
            }
        }

        Loader {
            anchors.fill: parent
            active: moduleFace.visible && (moduleFace.showsTransport ? deck.rightSidePanelOpen : deck.sideMixerOpen)
            sourceComponent: MediaDeckAnodizedRim {
                metalFace: mixerFace
                ink: moduleFace.recorderPanelInk
                lit: moduleFace.recorderPanelLit
                rimName: moduleFace.showsTransport ? "mediaDeckPx7HashRimSource" : "mediaDeckPx6HashRimSource"
                glowName: moduleFace.showsTransport ? "mediaDeckPx7ChassisHashGlow" : "mediaDeckPx6ChassisHashGlow"
            }
        }

        MediaDeckAnodizedTitle {
            id: moduleNameEtch
            anchors {
                left: parent.left
                top: parent.top
                right: moduleFace.showsTransport ? panelReadout.left : parent.right
                leftMargin: moduleFace.showsTransport ? 12 : px6Screen.width + 14
                rightMargin: moduleFace.showsTransport ? 4 : 12
                topMargin: 12
            }
            alignment: moduleFace.showsTransport ? Text.AlignLeft : Text.AlignRight
            objectName: moduleFace.showsTransport ? "mediaDeckPx7Engraving" : "mediaDeckMixerEngraving"
            text: moduleFace.heading
            ink: moduleFace.recorderPanelInk
            lit: moduleFace.recorderPanelLit
            recess: deck.housingMaterial.recess
            highlight: deck.housingMaterial.highlight
            pixelSize: moduleFace.showsTransport ? Math.min(26, Math.floor((panelReadout.x - 16) / 2.55))
                : Math.max(10, Math.min(24, Math.floor(width / 2.6)))
        }
        Repeater {
            model: moduleFace.showsTransport ? [true, false] : []
            delegate: Item {
                id: topMark
                required property bool modelData
                objectName: modelData ? "mediaDeckPx7DarkTopStar" : "mediaDeckPx7LightTopDot"
                width: modelData ? 14 : 5
                height: width
                readonly property real centerX: modelData
                    ? Math.max(moduleFace.width * 0.338,
                        Math.min(moduleFace.width * 0.5 - 11, moduleNameEtch.x + moduleNameEtch.pixelSize * 2.65))
                    : moduleFace.width * 0.5
                x: Math.round(centerX - width / 2)
                readonly property real centerY: modelData
                    ? moduleNameEtch.y + moduleNameEtch.height / 2 + 2
                    : moduleFace.height * 0.061
                y: Math.max(0, Math.round(centerY - height / 2))
                Canvas {
                    id: markPaint
                    objectName: topMark.modelData ? "mediaDeckPx7TopStarPaint" : ""
                    anchors.fill: parent
                    readonly property color ink: !topMark.modelData ? "#63566a"
                        : moduleFace.recorderPanelInk
                    onInkChanged: requestPaint()
                    onAvailableChanged: if (available) requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        const c = width / 2;
                        const r = c - 0.5;
                        if (!topMark.modelData) {
                            ctx.beginPath();
                            ctx.arc(c, c, r, 0, Math.PI * 2);
                            ctx.fillStyle = markPaint.ink;
                            ctx.fill();
                            return;
                        }
                        CelestialStar.fill(ctx, c, c, r, markPaint.ink);
                    }
                }
                TextHashGlow {
                    objectName: "mediaDeckPx7TopStarHash"
                    safeSource: topMark.modelData && topMark.visible ? markPaint : null
                    foregroundColor: markPaint.ink
                    opacity: moduleFace.recorderPanelLit ? 0.62 : 0.34
                }
            }
        }

        FocusScope {
            id: px6FaceControls
            // The reference row is 91% down the case. Both inset cap faces
            // sit 1.5px above the centers of their mechanical key bounds.
            readonly property real bottomKeyCenter: Math.min(height - 17,
                Math.round(moduleFace.height * 0.91) - y + 1.5)
            property bool shiftKeyHeld: false
            onActiveFocusChanged: if (!activeFocus) shiftKeyHeld = false
            Keys.onPressed: event => {
                if (!deck.mixerControlsReady) return;
                if (event.key !== Qt.Key_Shift) {
                    shiftKeyHeld = false;
                    return;
                }
                if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return;
                if (!event.isAutoRepeat) shiftKeyHeld = true;
                event.accepted = true;
            }
            Keys.onReleased: event => {
                if (event.key !== Qt.Key_Shift || !shiftKeyHeld) return;
                if (!event.isAutoRepeat) {
                    shiftKeyHeld = false;
                    if (deck.mixerControlsReady) deck.mixerShiftLatched = !deck.mixerShiftLatched;
                }
                event.accepted = true;
            }
            Connections {
                target: deck
                function onMixerControlsReadyChanged() {
                    if (!deck.mixerControlsReady) {
                        px6FaceControls.shiftKeyHeld = false;
                        if (deck.mixerPhysicalShiftArmed) deck.mixerShiftLatched = false;
                    }
                }
            }
            TapHandler {
                enabled: deck.mixerControlsReady && px6FaceControls.visible
                gesturePolicy: TapHandler.DragThreshold
                onTapped: if (!px6FaceControls.activeFocus) px6FaceControls.forceActiveFocus(Qt.MouseFocusReason)
            }
            visible: !moduleFace.showsTransport
            x: 10
            y: 12
            width: Math.max(0, moduleFace.width - 20)
            height: Math.max(0, moduleFace.height - y - 13)

            Item {
                id: px6Screen
                objectName: "mediaDeckSideMixerScreen"
                anchors.left: parent.left
                y: Math.max(0, Math.ceil(moduleNameEtch.y + moduleNameEtch.height + 7 - px6FaceControls.y))
                width: deck.mixerScreenWidth
                height: Math.max(0, Math.min(Math.max(88, width + 16),
                    Math.max(58, px6ShiftLegend.y - y - px6Dial.preferredDiameter - px6FxStack.preferredStackHeight - 25),
                    px6ShiftLegend.y - y - px6Dial.preferredDiameter - px6FxStack.minimumStackHeight - 25))

                Canvas {
                    anchors.fill: parent
                    readonly property color rimInk: Colors.cyan
                    readonly property color recess: deck.housingMaterial.recess
                    readonly property color lipLight: deck.housingMaterial.highlight
                    onRimInkChanged: requestPaint()
                    onRecessChanged: requestPaint()
                    onLipLightChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onAvailableChanged: if (available) requestPaint()

                    function outline(ctx, inset, cut, sideExtension=0) {
                        const farX = width - inset, farY = height - inset;
                        const leftSide = inset + sideExtension, rightSide = farX - sideExtension;
                        ctx.beginPath();
                        ctx.moveTo(inset + cut, inset);
                        ctx.lineTo(farX - cut, inset); ctx.lineTo(rightSide, inset + cut);
                        ctx.lineTo(rightSide, farY - cut); ctx.lineTo(farX - cut, farY);
                        ctx.lineTo(inset + cut, farY); ctx.lineTo(leftSide, farY - cut);
                        ctx.lineTo(leftSide, inset + cut); ctx.closePath();
                    }
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        if (width < 18 || height < 18) return;
                        outline(ctx, 0.75, 6);
                        const lip = ctx.createLinearGradient(0, 0, 0, height);
                        lip.addColorStop(0, Qt.darker(recess, 1.7));
                        lip.addColorStop(0.65, recess);
                        lip.addColorStop(1, Qt.darker(lipLight, 1.4));
                        ctx.fillStyle = lip; ctx.fill();
                        ctx.lineWidth = 1;
                        ctx.strokeStyle = Qt.alpha(rimInk, 0.47); ctx.stroke();
                        // Let the existing purple plastic run 1.5 px farther
                        // inward at both sides without moving the display content.
                        outline(ctx, 4, 3, 1.5);
                        const glass = ctx.createLinearGradient(0, 0, 0, height);
                        glass.addColorStop(0, "#21162b");
                        glass.addColorStop(1, Colors.dark);
                        ctx.fillStyle = glass; ctx.fill();
                        ctx.strokeStyle = Qt.alpha(recess, 0.74); ctx.stroke();
                    }
                }

                Item {
                    id: px6ScreenContent
                    anchors.fill: parent
                    anchors.margins: 7
                    clip: true
                    visible: !px6Menu.visible
                }
                MediaDeckPx6Menu {
                    id: px6Menu
                    anchors.fill: px6ScreenContent
                    ready: deck.mixerControlsReady && px6Screen.visible
                    routes: deck.px6RouteDraft
                    onPageChanged: mixerRouteDraft.cuePickerOpen = page === "cue-out"
                    rangeFloor: deck.mixerMeterRangeFloor
                    brightness: deck.mixerMeterBrightness
                    onRangeEdited: value => deck.mixerMeterRangeFloor = value
                    onBrightnessEdited: value => deck.mixerMeterBrightness = value
                }
            }

            // The outer ring turns; the center has its own axial Select switch.
            Item {
                id: px6Dial
                objectName: "mediaDeckPx6SelectorDial"
                x: Math.round(px6Screen.x + (px6Screen.width - width) / 2)
                y: px6Screen.y + px6Screen.height + 9
                readonly property int centerReferenceDiameter: Math.max(26, Math.min(42, px6Screen.width - 8))
                // Match the TX-6's larger selector on the nominal 288px-wide chassis.
                // Keep the inner grip at its old diameter; only the metal base grows.
                readonly property int preferredDiameter: Math.min(px6Screen.width - 4, centerReferenceDiameter + 14)
                readonly property int centerDiameter: Math.max(0, Math.min(width - 8, centerReferenceDiameter
                    - 2 * Math.max(4, Math.round(centerReferenceDiameter * 0.15))))
                width: Math.min(preferredDiameter, Math.max(0, Math.floor(px6ShiftLegend.y - y - 8)))
                height: width
                visible: width >= 24
                enabled: deck.mixerControlsReady && visible
                property real angle: -37
                MediaDeckControlLight {
                    id: selectorLight
                    available: px6Dial.enabled
                    hovered: px6DialPointer.containsMouse
                    held: px6DialPointer.pressed
                }
                readonly property bool showEdgeFeedback: selectorLight.engaged
                readonly property color rimInk: selectorLight.rim(deck.recorderPlatterLip)

                ExternalHoverBleed {
                    objectName: "mediaDeckPx6SelectorRimGlow"
                    visible: px6Dial.showEdgeFeedback
                    corner: px6Dial.width / 2
                    fillFace: false
                    hoverTint: Colors.yellow
                    pressedPaint: px6DialPointer.pressed
                }

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: "#110918"
                    border.color: deck.recorderPlatterShade
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    radius: width / 2
                    border.color: px6Dial.rimInk
                    gradient: Gradient {
                        GradientStop { position: 0; color: deck.recorderPlatterLight }
                        GradientStop { position: 0.52; color: deck.recorderPlatterMid }
                        GradientStop { position: 1; color: deck.recorderPlatterShade }
                    }
                }

                // Fixed metal foot around the axial cap. Keep its footprint
                // inside the old seat so the rotary ring retains its clearance.
                Rectangle {
                    id: px6DialPedestal
                    objectName: "mediaDeckPx6SelectorCapCrescent"
                    anchors.centerIn: parent
                    width: px6Dial.centerDiameter + 2.5
                    height: width
                    radius: width / 2
                    border.width: .65
                    border.color: "#5f4b63"
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#89758b" }
                        GradientStop { position: .37; color: "#453449" }
                        GradientStop { position: 1; color: "#201623" }
                    }
                }

                Item {
                    objectName: "mediaDeckPx6SelectorPushRing"
                    anchors.centerIn: parent
                    width: px6Dial.centerDiameter + 3
                    height: width
                    MediaDeckControlLight {
                        id: centerLight
                        available: px6DialSelect.enabled
                        hovered: px6DialSelect.containsMouse
                        held: px6DialSelect.engaged
                    }
                    readonly property color ink: centerLight.rim("#aa302038", px6DialSelect.activeFocus ? .40 : .24)
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: "transparent"
                        border.color: parent.ink
                        border.width: 1
                    }
                    ExternalHoverBleed {
                        visible: centerLight.engaged
                        corner: parent.width / 2
                        fillFace: false
                        opacity: .54
                        hoverTint: Colors.yellow
                        pressedPaint: px6DialSelect.engaged
                    }
                }

                Item {
                    id: px6DialDish
                    objectName: "mediaDeckPx6SelectorDish"
                    anchors.centerIn: parent
                    width: px6Dial.centerDiameter
                    height: width
                    property real axialTravel: px6DialSelect.engaged ? 1 : 0
                    readonly property real proudHeight: 1.8 - .9 * axialTravel
                    Behavior on axialTravel { NumberAnimation { duration: 70; easing.type: Easing.OutCubic } }

                    // Fixed sidewall shows below the cap at rest and remains
                    // visible when the cap makes its short press stroke.
                    Rectangle {
                        objectName: "mediaDeckPx6SelectorCapWall"
                        x: (parent.width - width) / 2
                        y: 1.25
                        width: pushFace.width
                        height: width
                        radius: width / 2
                        border.width: .65
                        border.color: "#392b3d"
                        gradient: Gradient {
                            GradientStop { position: 0; color: "#65556a" }
                            GradientStop { position: .68; color: "#53435a" }
                            GradientStop { position: 1; color: "#28202f" }
                        }
                    }

                    Rectangle {
                        id: pushFace
                        objectName: "mediaDeckPx6SelectorPushFace"
                        x: (parent.width - width) / 2
                        y: (parent.height - height) / 2 - px6DialDish.proudHeight
                        width: Math.max(0, parent.width - 1.6)
                        height: width
                        radius: width / 2
                        color: Qt.tint(deck.recorderSkipCapLight, Qt.rgba(.16, .09, .18,
                            .08 + .17 * px6DialDish.axialTravel))
                        border.color: Qt.tint("#9d879f", Qt.rgba(.21, .12, .24,
                            .16 + .38 * px6DialDish.axialTravel))
                        border.width: .55

                        PlasticGrain {
                            objectName: "mediaDeckPx6SelectorMatteGrain"
                            anchors.fill: parent
                            anchors.margins: .5
                            circularClip: true
                            strength: 0.10
                            density: 0.075
                            mottleStrength: 0.02
                        }
                    }
                }

                // One scribed line with a break where it crosses the matte insert.
                Item {
                    id: px6DialIndex
                    anchors.fill: parent
                    rotation: px6Dial.angle
                    Repeater {
                        model: 2
                        Rectangle {
                            required property int index
                            objectName: index === 0 ? "mediaDeckPx6SelectorMetalNotch"
                                : "mediaDeckPx6SelectorOppositeNotch"
                            x: index === 0 ? px6DialIndex.width - width - 2 : 2
                            y: (px6DialIndex.height - height) / 2
                            width: Math.max(1, (px6DialIndex.width - px6DialDish.width) / 2 - 2.5)
                            height: 1.4
                            radius: 0.5
                            color: "#24172b"
                            Rectangle {
                                objectName: parent.index === 0 ? "mediaDeckPx6SelectorNotchLight"
                                    : "mediaDeckPx6SelectorOppositeNotchLight"
                                x: 0.3
                                y: 0.2
                                width: Math.max(0, parent.width - 0.6)
                                height: 1
                                radius: 0.35
                                visible: selectorLight.available
                                color: selectorLight.ink
                                opacity: px6DialPointer.pressed ? .95 : px6Dial.showEdgeFeedback ? .82 : .22
                            }
                            Rectangle {
                                x: 0.4
                                y: parent.height
                                width: Math.max(0, parent.width - 0.8)
                                height: 0.55
                                color: px6Dial.showEdgeFeedback ? Qt.tint(deck.recorderPlatterLip,
                                    Qt.alpha(px6Dial.rimInk, 0.40)) : deck.recorderPlatterLip
                            }
                        }
                    }
                }

                QtObject {
                    id: px6DialCircle
                    function contains(point: point): bool {
                        const r = px6Dial.width / 2;
                        const distance = Math.hypot(point.x - r, point.y - r);
                        return distance <= r && distance > px6Dial.centerDiameter / 2;
                    }
                }
                MouseArea {
                    id: px6DialPointer
                    objectName: "mediaDeckPx6SelectorGrip"
                    anchors.fill: parent
                    containmentMask: px6DialCircle
                    hoverEnabled: enabled
                    acceptedButtons: Qt.LeftButton
                    preventStealing: true
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property real previousAngle: NaN
                    function pointerAngle(mouse) {
                        const dx = mouse.x - width / 2;
                        const dy = mouse.y - height / 2;
                        return Math.hypot(dx, dy) < 4 ? NaN : Math.atan2(dy, dx) * 180 / Math.PI;
                    }
                    onPressed: mouse => {
                        px6FaceControls.forceActiveFocus(Qt.MouseFocusReason);
                        previousAngle = pointerAngle(mouse);
                    }
                    onPositionChanged: mouse => {
                        if (!pressed) return;
                        const nextAngle = pointerAngle(mouse);
                        if (Number.isFinite(previousAngle) && Number.isFinite(nextAngle)) {
                            const delta = ((nextAngle - previousAngle + 540) % 360) - 180;
                            px6Dial.angle = ((px6Dial.angle + delta + 540) % 360) - 180;
                            px6Menu.ringTurn(delta);
                        }
                        previousAngle = nextAngle;
                    }
                    onReleased: previousAngle = NaN
                    onCanceled: previousAngle = NaN
                }

                QtObject {
                    id: px6DialCenterMask
                    function contains(point: point): bool {
                        const r = px6Dial.centerDiameter / 2;
                        return Math.hypot(point.x - r, point.y - r) <= r;
                    }
                }
                MouseArea {
                    id: px6DialSelect
                    objectName: "mediaDeckPx6SelectorPush"
                    anchors.centerIn: parent
                    width: px6Dial.centerDiameter
                    height: width
                    containmentMask: px6DialCenterMask
                    acceptedButtons: Qt.LeftButton
                    hoverEnabled: enabled
                    cursorShape: Qt.PointingHandCursor
                    activeFocusOnTab: enabled
                    property point pressAt
                    property bool moved: false
                    property bool keyboardHeld: false
                    readonly property bool engaged: (pressed && !moved) || keyboardHeld
                    function activate(physical = false) {
                        if (!enabled) return;
                        if (physical && deck.mixerPhysicalShiftArmed && px6Menu.ready) {
                            deck.mixerShiftLatched = false;
                            px6Menu.openSystem();
                        } else if (!px6Menu.select()) {
                            deck.mixerSelectActivated();
                        }
                    }
                    onPressed: event => {
                        pressAt = Qt.point(event.x, event.y);
                        moved = false;
                        px6FaceControls.forceActiveFocus(Qt.MouseFocusReason);
                    }
                    onPositionChanged: event => {
                        if (pressed && Math.hypot(event.x - pressAt.x, event.y - pressAt.y) > 5)
                            moved = true;
                    }
                    onClicked: if (!moved) activate(true)
                    onActiveFocusChanged: if (!activeFocus) keyboardHeld = false
                    onEnabledChanged: if (!enabled) keyboardHeld = false
                    Keys.onPressed: event => {
                        if (event.key !== Qt.Key_Space && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) return;
                        if (!event.isAutoRepeat) keyboardHeld = true;
                        event.accepted = true;
                    }
                    Keys.onReleased: event => {
                        if (event.key !== Qt.Key_Space && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) return;
                        if (!event.isAutoRepeat && keyboardHeld) {
                            keyboardHeld = false;
                            activate();
                        }
                        event.accepted = true;
                    }
                    Accessible.role: Accessible.Button
                    Accessible.name: "PX-6 Select"
                    Accessible.description: "Center push. Press the physical Shift key first to open System."
                    Accessible.onPressAction: activate()
                }
            }

            // Separate effects hardware; no preset is mapped to these keys yet.
            Item {
                id: px6FxStack
                objectName: "mediaDeckPx6FxStack"
                readonly property int titleHeight: 12
                readonly property int titleGap: 4
                readonly property int keyGap: 5
                readonly property int minimumKeyHeight: 20
                readonly property int minimumStackHeight: titleHeight + titleGap + keyGap + 2 * minimumKeyHeight
                // FX buttons are about four fifths of the full selector diameter.
                readonly property int preferredStackHeight: titleHeight + titleGap + keyGap
                    + 2 * Math.round(px6Dial.preferredDiameter * 0.80)
                readonly property int keyDiameter: Math.max(0, Math.min(Math.round(width * 0.80),
                    Math.floor((px6ShiftLegend.y - y - 7 - titleHeight - titleGap - keyGap) / 2)))
                anchors.horizontalCenter: px6Dial.horizontalCenter
                y: px6Dial.y + px6Dial.height + 8
                width: px6Dial.width
                height: titleHeight + titleGap + 2 * keyDiameter + keyGap
                visible: px6Dial.visible && keyDiameter >= minimumKeyHeight

                ShelfEngravedText {
                    objectName: "mediaDeckPx6FxEngraving"
                    width: parent.width
                    height: px6FxStack.titleHeight
                    alignment: Text.AlignHCenter
                    text: "FX"
                    ink: Qt.lighter(deck.housingMaterial.highlight, 1.34)
                    recess: deck.housingMaterial.recess
                    highlight: deck.housingMaterial.highlight
                    pixelSize: 9
                    sharpDeepCut: true
                }

                Repeater {
                    model: ["I", "II"]
                    Item {
                        id: fxSlot
                        required property int index
                        required property string modelData
                        y: px6FxStack.titleHeight + px6FxStack.titleGap
                            + index * (px6FxStack.keyDiameter + px6FxStack.keyGap)
                        x: (px6FxStack.width - width) / 2
                        width: px6FxStack.keyDiameter
                        height: width
                        PlaybackTransportKey {
                            id: fxKey
                            objectName: "mediaDeckPx6FxKey" + fxSlot.modelData
                            anchors.fill: parent
                            symbol: ""
                            compactMaterial: deck.plasticMaterial
                            compactCapColor: Qt.darker(mixerFace.anodizedBlack, 1.16)
                            compactInnerEdgeHighlight: deck.housingMaterial.highlight
                            compactStateSpill: true
                            compactBrushedMetal: true
                            compactFlatMetal: true
                            compactCircular: true
                            compactCircularCapInset: 1
                            // The lower socket edge covers the cap during its press.
                            clip: true
                            available: deck.mixerControlsReady && px6FxStack.visible && !deck.mixerFxBypassed
                            enabled: available
                            accessibleLabel: "PX-6 FX " + fxSlot.modelData
                                + (deck.mixerFxBypassed ? " (bypassed)" : " (unassigned)")
                        }
                        Canvas {
                            id: fxBadge
                            objectName: "mediaDeckPx6FxBadge" + fxSlot.modelData
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: fxKey.hiFiCapRest + (fxKey.compactEngaged ? fxKey.hiFiCapTravel : 0)
                                + Math.floor((fxSlot.height - 2 * fxKey.hiFiCapInset - height) / 2)
                            width: Math.min(30, fxSlot.width - 12)
                            height: Math.max(10, Math.min(15, fxSlot.height - 12))
                            readonly property color color: fxSlot.index === 0 ? "#0b080e" : Colors.orange
                            readonly property color markInk: fxSlot.index === 0 ? Colors.white : "#211326"
                            readonly property string markText: fxSlot.modelData
                            antialiasing: true
                            onAvailableChanged: if (available) requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onColorChanged: requestPaint()
                            onMarkInkChanged: requestPaint()

                            function rounded(ctx, left, top, right, bottom, r) {
                                ctx.beginPath();
                                ctx.moveTo(left + r, top);
                                ctx.lineTo(right - r, top);
                                ctx.quadraticCurveTo(right, top, right, top + r);
                                ctx.lineTo(right, bottom - r);
                                ctx.quadraticCurveTo(right, bottom, right - r, bottom);
                                ctx.lineTo(left + r, bottom);
                                ctx.quadraticCurveTo(left, bottom, left, bottom - r);
                                ctx.lineTo(left, top + r);
                                ctx.quadraticCurveTo(left, top, left + r, top);
                                ctx.closePath();
                            }
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                if (width < 10 || height < 9) return;
                                const w = width, h = height;
                                const warmBadge = fxSlot.index === 1;

                                // A cut in the cap, not an applied badge. The inward
                                // top/right wall is dark; the opposite lip catches light.
                                const well = ctx.createLinearGradient(w * 0.76, 0, w * 0.24, h);
                                well.addColorStop(0, "#08040b");
                                well.addColorStop(0.46, "#2b1b32");
                                well.addColorStop(1, "#9d8aa9");
                                rounded(ctx, 0.2, 0.2, w - 0.2, h - 0.2, 2.1);
                                ctx.fillStyle = well;
                                ctx.fill();
                                rounded(ctx, 1.5, 1.5, w - 1.5, h - 1.5, 1.15);
                                ctx.fillStyle = fxBadge.color;
                                ctx.fill();

                                // Draw the Roman grooves as vector cuts. All shading
                                // is clipped inside the letter, with no raised halo.
                                const n = fxBadge.markText.length;
                                const serif = Math.min(1.9, w / 8);
                                const stem = Math.min(1.15, serif - 0.55);
                                const top = Math.max(2.8, h * 0.24);
                                const bottom = h - top;
                                for (let i = 0; i < n; ++i) {
                                    const x = w / 2 + (i - (n - 1) / 2) * (2 * serif + 1);
                                    const left = x - serif, right = x + serif;
                                    ctx.save();
                                    ctx.beginPath();
                                    ctx.moveTo(left, top); ctx.lineTo(right, top);
                                    ctx.lineTo(right, top + 1); ctx.lineTo(x + stem, top + 1);
                                    ctx.lineTo(x + stem, bottom - 1); ctx.lineTo(right, bottom - 1);
                                    ctx.lineTo(right, bottom); ctx.lineTo(left, bottom);
                                    ctx.lineTo(left, bottom - 1); ctx.lineTo(x - stem, bottom - 1);
                                    ctx.lineTo(x - stem, top + 1); ctx.lineTo(left, top + 1);
                                    ctx.closePath();
                                    ctx.clip();
                                    const groove = ctx.createLinearGradient(right, top, left, bottom);
                                    groove.addColorStop(0, warmBadge ? "#08050b" : "#302238");
                                    groove.addColorStop(0.29, warmBadge ? "#110b15" : "#8a7991");
                                    groove.addColorStop(0.66, fxBadge.markInk);
                                    groove.addColorStop(1, warmBadge ? "#463344" : "#f1e8f6");
                                    ctx.fillStyle = groove;
                                    ctx.fillRect(left, top, 2 * serif, bottom - top);
                                    ctx.fillStyle = warmBadge ? "rgba(255,222,186,0.56)" : "rgba(255,249,255,0.85)";
                                    ctx.fillRect(left, bottom - 0.55, 2 * serif, 0.55);
                                    ctx.restore();
                                }
                            }
                        }
                    }
                }
            }

            ShelfEngravedText {
                id: px6ShiftLegend
                objectName: "mediaDeckPx6ShiftEngraving"
                anchors.horizontalCenter: px6ShiftKey.horizontalCenter
                y: px6ShiftKey.y - height - 4
                text: "SHIFT"
                ink: Qt.lighter(deck.housingMaterial.highlight, 1.15)
                recess: deck.housingMaterial.recess
                highlight: deck.housingMaterial.highlight
                pixelSize: 9
                sharpDeepCut: true
            }

            // This latch owns Shift state only; channel actions stay unchanged.
            PlaybackTransportKey {
                id: px6ShiftKey
                objectName: "mediaDeckPx6ShiftKey"
                x: Math.max(0, Math.round(moduleFace.width * 0.14 - width / 2 - px6FaceControls.x))
                y: px6FaceControls.bottomKeyCenter - height / 2
                width: Math.min(54, deck.mixerScreenWidth)
                height: Math.min(30, Math.floor(width * 0.74))
                z: 2
                available: deck.mixerControlsReady && visible
                enabled: available
                readonly property bool capInset: compactEngaged
                accessibleLabel: "PX-6 Shift"
                Accessible.checkable: true
                Accessible.checked: deck.mixerShiftLatched
                onTriggered: if (available) {
                    forceActiveFocus(Qt.MouseFocusReason);
                    deck.mixerShiftLatched = !deck.mixerShiftLatched;
                }
                onActivatedByDevice: device => deck.mixerPhysicalShiftArmed = device === "pointer" && deck.mixerShiftLatched
                symbol: "four-point-star"
                compactMaterial: deck.plasticMaterial
                compactCapColor: Qt.darker(mixerFace.anodizedBlack, 1.16)
                compactInnerEdgeHighlight: deck.housingMaterial.highlight
                compactStateSpill: true
                compactBrushedMetal: true
                compactSmallGlyph: true
                compactLatched: deck.mixerShiftLatched
                compactKeyboardPress: px6FaceControls.shiftKeyHeld
            }

            Loader {
                id: px6ChannelLoader
                anchors.fill: parent
                // Preserve the same hardware instance in the native PX-6.
                // Monitoring remains governed by the existing Hi-Fi owner.
                active: px6FaceControls.visible && (deck.menuOpen || deck.px6Detached)
                asynchronous: true
                sourceComponent: MediaDeckPx6Channels {
                    keepHardwareVisible: true
                    showEqPresets: true
                    eqBypassed: deck.mixerFxBypassed
                    eqPresets: deck.mixerEqPresets
                    onEqEdited: (key, db) => deck.mixerEqPresets = Object.assign({}, deck.mixerEqPresets, {[key]: db})
                    monitoring: deck.menuOpen && deck.mixerControlsReady
                    patchActive: deck.px6PatchLinked
                    libraryPeer: ownedMpd.permittedRoute ? ownedMpd.ownedHifiPeer : ""
                    radioPeer: splitRadioMpd.permittedRoute ? splitRadioMpd.ownedHifiPeer : ""
                    weatherPort: deck.weatherRadioTransport
                    empressOwner: deck.transportMode === "mpris" ? deck.empressStream : null
                    hasRecorderChannel: true
                    recorderPort: sideRecorderCapture.replayOwner
                    recorderPlaybackPeak: sideRecorderCapture.desiredReplay && recorderPort?.outputRouteReady
                        && !recorderPort.mixerMuted
                        ? Math.max(sideRecorderCapture.meterLeft, sideRecorderCapture.meterRight)
                            * recorderPort.mixerGainPercent / 100 : 0
                    insetPlastic: deck.sliderPlastic
                    readoutHost: px6ScreenContent
                    meterRangeFloor: deck.mixerMeterRangeFloor
                    meterBrightness: deck.mixerMeterBrightness
                    screenWidth: px6Screen.width
                    screenHeight: px6Screen.height
                    screenTop: px6Screen.y
                    besideFaderTop: Math.ceil(moduleNameEtch.height + 11)
                    fxTrackTop: px6FxStack.visible ? px6FxStack.y + px6FxStack.titleHeight + px6FxStack.titleGap : -1
                    fxTrackBottom: px6FxStack.visible ? px6FxStack.y + px6FxStack.height : -1
                    fxMeterTop: px6FxStack.visible ? Math.round(px6Dial.y + px6Dial.height / 2) : -1
                    bottomKeyCenter: px6FaceControls.bottomKeyCenter
                    jackPitch: deck.mixerJackPitch
                    firstJackCenter: deck.mixerJackFirstCenter - px6FaceControls.x
                    outputJackCenter: deck.mixerJackOutCenter - px6FaceControls.x
                }
            }
        }
        property bool px7ExamplesOpen: false
        readonly property bool px7ExamplesAllowed: moduleFace.showsTransport && deck.recorderControlsReady
            && !deck.recorderInputPickerOpen && !deck.recorderOutputPickerOpen
            && !deck.recorderTakeBrowserOpen && !liveMic.visible
            && sideRecorderCapture.phase === "idle" && !recorderControls.item?.playing
            && !recorderControls.item?.replayPaused
            && !px7MiniDisc.playing && !px7MiniDisc.paused && !px7MiniDisc.pending
        onPx7ExamplesAllowedChanged: if (!px7ExamplesAllowed) px7ExamplesOpen=false
        Rectangle {
            objectName: "mediaDeckPx7FormatExamples"
            visible: moduleFace.px7ExamplesOpen && moduleFace.px7ExamplesAllowed
            x: 10
            y: panelReadout.y+panelReadout.height+4
            width: Math.max(0,moduleFace.width-20)
            height: Math.max(0,recorderControls.y-y-5)
            z: 5
            radius: 4
            color: "#150d1d"
            border.color: "#8c718f"
            // Catch empty-space clicks rather than sending them to the jog
            // wheel underneath. The ListView remains on top for scrolling.
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
            Column {
                anchors.fill: parent; anchors.margins: 5; spacing: 3
                Text {
                    text: "FORMAT EXAMPLES · NOT LOADED"
                    color: Colors.cyan
                    font.pixelSize: 9; font.bold: true
                    width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                }
                ListView {
                    width: parent.width
                    height: Math.max(0,parent.height-y)
                    clip: true
                    model: Px7Examples.samples
                    delegate: Item {
                        id: exampleRow
                        required property var modelData
                        width: ListView.view.width
                        readonly property bool blankStock: modelData.id === "blank-dataplay"
                        height: (blankStock ? blankStockKey.y+blankStockKey.height : description.y+description.height)+5
                        Accessible.role: Accessible.StaticText
                        Accessible.name: modelData.title + ". " + modelData.tier + ". " + modelData.note
                        Image {
                            x: 3; y: 2; width: 36; height: 34
                            source: Qt.resolvedUrl("../assets/media/"+exampleRow.modelData.art)
                            fillMode: Image.PreserveAspectFit
                        }
                        Text {
                            id: exampleHeader
                            x: 43; width: Math.max(0,parent.width-x-3)
                            text: exampleRow.modelData.title + "\n" + exampleRow.modelData.tier
                            color: Colors.cyan; font.pixelSize: 8; font.bold: true; wrapMode: Text.WordWrap
                        }
                        Text {
                            id: description
                            x: exampleHeader.x; width: exampleHeader.width; y: exampleHeader.height+1
                            text: exampleRow.modelData.note
                            color: "#dfd3e3"; font.pixelSize: 8; wrapMode: Text.WordWrap
                        }
                        ActionButton {
                            id: blankStockKey
                            objectName: "mediaDeckPx7BlankDataPlayStock"
                            x: exampleHeader.x; y: description.y+description.height+3
                            width: Math.min(exampleHeader.width,112); height: 19
                            visible: exampleRow.blankStock
                            available: visible && moduleFace.px7ExamplesOpen && px7MiniDisc.canUseDataPlayStock
                            label: px7MiniDisc.blankDataPlayStockState === "seated" ? "SEATED / EJECT AT SLOT"
                                : px7MiniDisc.blankDataPlayStockState === "out" ? "RETURN BLANK"
                                : "SET OUT BLANK"
                            labelPixelSize: 7; contentPadding: 1
                            Accessible.name: label + " DataPlay"
                            onTriggered: px7MiniDisc.useDataPlayStock()
                        }
                    }
                }
            }
        }

        Item {
            id: panelReadout
            objectName: moduleFace.showsTransport ? "mediaDeckRightPanelScreen" : ""
            visible: moduleFace.showsTransport
            x: moduleFace.width - width - 9
            y: deck.recorderMemoTopHasClearance ? 10 : 18
            width: Math.max(42, Math.round(moduleFace.width * 0.245))
            height: 35
            readonly property real cornerCut: 5
            Accessible.name: statusLine.text
            Canvas {
                anchors.fill: parent
                onWidthChanged: requestPaint()
                onAvailableChanged: if (available) requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    if (width < 16) return;
                    function glassPath(inset, cut) {
                        const r = width - inset;
                        const b = height - inset;
                        ctx.beginPath();
                        ctx.moveTo(inset + cut, inset);
                        ctx.lineTo(r - cut, inset);
                        ctx.lineTo(r, inset + cut);
                        ctx.lineTo(r, b - cut);
                        ctx.lineTo(r - cut, b);
                        ctx.lineTo(inset + cut, b);
                        ctx.lineTo(inset, b - cut);
                        ctx.lineTo(inset, inset + cut);
                        ctx.closePath();
                    }
                    glassPath(0.5, panelReadout.cornerCut);
                    const lip = ctx.createLinearGradient(0, 0, 0, height);
                    lip.addColorStop(0, "#0a0410");
                    lip.addColorStop(0.62, "#170b20");
                    lip.addColorStop(1, "#504058");
                    ctx.fillStyle = lip;
                    ctx.fill();
                    ctx.strokeStyle = "#4c3e57";
                    ctx.lineWidth = 1;
                    ctx.stroke();
                    glassPath(2.5, panelReadout.cornerCut - 1);
                    ctx.fillStyle = "#120518";
                    ctx.fill();
                    const glow = ctx.createLinearGradient(0, 0, 0, height);
                    glow.addColorStop(0, Qt.alpha(Colors.cyan, 0.84));
                    glow.addColorStop(0.58, Qt.alpha(Colors.cyan, 0.41));
                    glow.addColorStop(1, Qt.alpha(Colors.cyan, 0.57));
                    ctx.lineWidth = 1;
                    ctx.strokeStyle = glow;
                    ctx.stroke();
                }
            }
            HiFiScreenText {
                id: statusLine
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                          leftMargin: 7; rightMargin: 7
                          verticalCenterOffset: exampleToggle.visible ? -5 : 0 }
                text: deck.px7SpecialMediaConflict ? "REMOVE ONE RECORDER MEDIUM"
                    : px7MiniDisc.hasCart ? (px7MiniDisc.recording ? "RECORDING ATRAC1"
                        : px7MiniDisc.playing ? "PLAYING "+px7MiniDisc.mediaBrand
                        : px7MiniDisc.paused ? px7MiniDisc.mediaBrand+" PAUSED" : px7MiniDisc.status)
                    : deck.recorderLiveMode && sideRecorderCapture.phase === "idle"
                    ? liveMic.headline : (recorderControls.item?.headline || "RECORDER")
                color: px7MiniDisc.recording || recorderControls.item?.recording || liveMic.phase === "live"
                    ? Colors.red : Colors.cyan
                font.pixelSize: 8
                wrapMode: Text.WordWrap
                maximumLineCount: exampleToggle.visible ? 1 : 2
                elide: Text.ElideRight
                clip: true
            }
            Text {
                id: exampleToggle
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom; anchors.bottomMargin: 3
                visible: moduleFace.px7ExamplesAllowed
                text: moduleFace.px7ExamplesOpen ? "CLOSE" : "FORMATS"
                color: Colors.cyan; font.pixelSize: 7; font.bold: true
                MouseArea {
                    anchors.fill: parent; anchors.margins: -2
                    cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: moduleFace.px7ExamplesOpen ? "Close format examples" : "Show PX-7 format examples"
                    Accessible.onPressAction: moduleFace.px7ExamplesOpen=!moduleFace.px7ExamplesOpen
                    onClicked: moduleFace.px7ExamplesOpen=!moduleFace.px7ExamplesOpen
                }
            }
        }

        MediaDeckPx7Live {
            id: liveMic
            objectName: moduleFace.showsTransport ? "mediaDeckPx7LiveControls" : ""
            visible: allowed && !deck.recorderOrbFeature
            readonly property var micFace: reelTakeScreen.item?.activeMicrophoneMenu ?? null
            controlsHost: deck.recorderOrbFeature && micFace?.enabled ? micFace.liveControlsHost : null
            allowed: moduleFace.showsTransport && deck.menuOpen && deck.recorderControlsReady
                && deck.recorderLiveMode && !deck.recorderInputPickerOpen && !deck.recorderOutputPickerOpen
                && (deck.recorderOrbFeature ? !!controlsHost : !deck.recorderTakeBrowserOpen)
                && sideRecorderCapture.phase === "idle" && !recorderControls.item?.playing
            readonly property bool micRecording: sideRecorderCapture.busy && sideRecorderCapture.phase === "recording"
                && !!sideRecorderCapture.verifiedMicSerial
            observedMic: !moduleFace.showsTransport || !deck.menuOpen || !deck.recorderControlsReady ? ""
                : sideRecorderCapture.verifiedMicSerial || (deck.recorderLiveMode ? selected : "default")
            readonly property bool micActive: micReady && ((micRecording
                && verifiedMic === sideRecorderCapture.verifiedMicSerial)
                || (phase === "live" && verifiedMic === selected))
            material: deck.plasticMaterial
            x: 10
            y: takeReel.regionTop
            width: Math.max(0, moduleFace.width - 20)
            height: Math.max(0, takeReel.regionBottom - y)
            z: 1
        }

        // Only the recorder player responds to its own jog wheel.
        Canvas {
            id: takeReel
            objectName: moduleFace.showsTransport ? "mediaDeckRecorderReel" : ""
            visible: moduleFace.showsTransport && !liveMic.visible
            rotation: faceSplit > 0 ? 0 : reelPointer.phase + settledPlatePhaseOffset
            property real breakawayDegrees: 0
            readonly property real reelSeamAngle: -Math.PI / 4
            property real settledPlatePhaseOffset: 0
            NumberAnimation on settledPlatePhaseOffset {
                id: settlePlatePhase
                to: 0; duration: 150; easing.type: Easing.OutCubic
                running: false
            }
            property real faceSplit: 0
            property real domeRise: 1
            property bool ownsEntrance: false
            readonly property bool presentationBusy: splitCover.running || raiseDome.running
                || lowerDome.running || joinCover.running
            readonly property real wellRadius: Math.max(0,width/2-4)
            readonly property real enclosedDomeDrop: (1-domeRise)*12
            readonly property real enclosedDomeScale: 1-(1-domeRise)*.115
            onFaceSplitChanged: requestPaint()
            function presentStack() {
                if (presentationBusy || deck.recorderTakeBrowserOpen || !deck.recorderControlsReady) return;
                breakawayDegrees = rotation;
                settlePlatePhase.stop();
                ownsEntrance = true;
                domeRise = 0;
                splitCover.start();
            }
            function lowerStack() {
                if (presentationBusy || !deck.recorderTakeBrowserOpen || !deck.recorderControlsReady) return;
                ownsEntrance=true;
                faceSplit=1;
                lowerDome.start();
            }
            Connections {
                target: deck
                function onRecorderTakeBrowserOpenChanged() {
                    if (!deck.recorderTakeBrowserOpen && takeReel.ownsEntrance
                            && !splitCover.running && deck.recorderControlsReady) {
                        raiseDome.stop();
                        lowerDome.stop();
                        joinCover.start();
                    }
                }
                function onRecorderControlsReadyChanged() {
                    if (deck.recorderControlsReady) return;
                    takeReel.ownsEntrance=false;
                    splitCover.stop();raiseDome.stop();lowerDome.stop();joinCover.stop();
                    settlePlatePhase.stop();
                    takeReel.settledPlatePhaseOffset=0;
                    takeReel.faceSplit=0;
                    takeReel.domeRise=1;
                }
            }
            NumberAnimation {
                id: splitCover
                target: takeReel; property: "faceSplit"; from: 0; to: 1
                duration: 225; easing.type: Easing.InOutCubic
                onFinished: {
                    if (!takeReel.ownsEntrance || !deck.recorderControlsReady) return;
                    deck.recorderTakeBrowserOpen=true;
                    raiseDome.start();
                }
            }
            NumberAnimation {
                id: raiseDome
                target: takeReel; property: "domeRise"; from: 0; to: 1
                duration: 235; easing.type: Easing.OutCubic
            }
            NumberAnimation {
                id: lowerDome
                target: takeReel; property: "domeRise"; to: 0
                duration: 235; easing.type: Easing.InOutCubic
                // Keep the live glass layers visible until below the bore.
                onFinished: if (deck.recorderTakeBrowserOpen) deck.recorderTakeBrowserOpen=false
            }
            NumberAnimation {
                id: joinCover
                target: takeReel; property: "faceSplit"; to: 0
                duration: 205; easing.type: Easing.OutCubic
                onFinished: {
                    takeReel.ownsEntrance=false;
                    takeReel.domeRise=1;
                    settlePlatePhase.start();
                }
                onStarted: takeReel.settledPlatePhaseOffset =
                    DomeTrackball.nearestDegreeOffset(takeReel.breakawayDegrees,reelPointer.phase)
            }
            readonly property real regionTop: panelReadout.y + panelReadout.height + 3
            readonly property real regionBottom: recorderControls.y - 6
            width: Math.max(0, Math.min(moduleFace.width - 16, regionBottom - regionTop))
            height: width
            x: Math.floor((moduleFace.width - width) * 0.40)
            y: Math.max(regionTop - 10,
                Math.round(regionTop + Math.max(0, regionBottom - regionTop - height) * 0.33) - 13)
            // Reproduce the small engraved M's position on the reference
            // platter (not the orange memo key on the housing).
            readonly property point brandStarCenter: Qt.point(width * 0.755, height * 0.755)
            // The unlit recess and active mask use the very same cuts.
            function paintReelEtching(ctx, c, ink) {
                const lit = ink !== undefined;
                // Two halves of the etched diagonal terminate at the hub.
                ctx.save();
                ctx.translate(c, c);
                ctx.rotate(reelSeamAngle);
                function seam(y, ink, weight) {
                    const lip = c - 10;
                    const hubGap = c * 0.34;
                    ctx.beginPath();
                    ctx.moveTo(-lip, y);
                    ctx.lineTo(-hubGap, y);
                    ctx.moveTo(hubGap, y);
                    ctx.lineTo(lip, y);
                    ctx.strokeStyle = ink;
                    ctx.lineWidth = weight;
                    ctx.stroke();
                }
                if (!lit) seam(0.9, "rgba(208,195,223,0.50)", 1);
                seam(0, lit ? ink : "#302538", 1.25);
                ctx.restore();

                // Engravings catch light on the lower wall of the cut.
                ctx.save();
                const engravingY = c * 0.54;
                const engravingAngle = Math.PI / 4;
                ctx.translate(c * 0.54, engravingY);
                ctx.rotate(engravingAngle);
                ctx.font = Math.max(7, Math.round(c * 0.103)) + "px monospace";
                ctx.textAlign = "center";
                ctx.textBaseline = "middle";
                if (!lit) {
                    ctx.fillStyle = "rgba(214,202,225,0.75)";
                    ctx.fillText("PA//2008", 0, 0.85);
                }
                ctx.fillStyle = lit ? ink : "#211828";
                ctx.fillText("PA//2008", 0, 0);
                ctx.restore();

                const starX = brandStarCenter.x, starY = brandStarCenter.y;
                const ray = Math.max(4, c * 0.064);
                if (!lit) CelestialStar.fill(ctx, starX, starY + 0.9, ray,
                    "rgba(214,202,225,0.70)", engravingAngle);
                CelestialStar.fill(ctx, starX, starY, ray, lit ? ink : "#211828", engravingAngle);

            }

            Loader {
                anchors.fill: parent
                active: takeReel.visible && reelPointer.enabled && !takeReel.presentationBusy
                    && (reelPointer.containsMouse && (reelPointer.rimHovered || reelPointer.hubHovered)
                        || reelPointer.pressed)
                sourceComponent: Item {
                    Canvas {
                        id: activeEtch
                        objectName: "mediaDeckRecorderReelEngravingLight"
                        anchors.fill: parent
                        readonly property color ink: reelPointer.pressed ? Colors.magenta : Colors.yellow
                        onInkChanged: requestPaint()
                        onAvailableChanged: if (available) requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            if (width >= 20) takeReel.paintReelEtching(ctx, width / 2, ink);
                        }
                    }
                    TextHashGlow {
                        objectName: "mediaDeckRecorderReelEngravingHash"
                        safeSource: activeEtch
                        foregroundColor: activeEtch.ink
                        opacity: 0.62
                    }
                }
            }
            function reelHubFaceOffset(c, depressed) {
                return depressed ? Math.min(5.2, Math.max(4.55,c*.040)) : -Math.min(1.6, Math.max(1.15, c * 0.012));
            }

            function clipReelHubWell(ctx,c) {
                // The center of the seat does not follow the face. The tiny
                // rightward bias lets the near-left lip cross the lowered cap.
                ctx.beginPath();
                ctx.arc(c+1.38,c+reelHubFaceOffset(c,false),c*.27+1.46,0,Math.PI*2);
                ctx.clip();
            }

            // Depth and lighting stay fixed; the screw heads on the cap
            // still share the dome's phase.
            function paintReelHub(ctx, c, phase, rise, depressed) {
                function circle(radius, centerY) {
                    ctx.beginPath();
                    ctx.arc(c, centerY, radius, 0, Math.PI * 2);
                }
                function cap(radius, centerY, stops, stroke) {
                    const grad = ctx.createLinearGradient(0,centerY-radius,0,centerY+radius);
                    for (const stop of stops) grad.addColorStop(stop[0],stop[1]);
                    circle(radius,centerY);
                    ctx.fillStyle = grad;
                    ctx.fill();
                    if (!stroke) return;
                    ctx.strokeStyle = stroke;
                    ctx.lineWidth = 0.85;
                    ctx.stroke();
                }
                const radius = c * 0.27;
                const footY = c + .6;
                const rest = reelHubFaceOffset(c,false);
                const pressDepth = Math.max(0,Math.min(1,(rise-rest)/(reelHubFaceOffset(c,true)-rest)));
                // The dome remains exposed right up to the cap edge. Only
                // contact occlusion is painted here, not a separate collar.
                const shadow = ctx.createRadialGradient(c,c+.65,radius-.3,c,c+.65,radius+(depressed ? 2.65 : 2.25));
                shadow.addColorStop(0,depressed ? "rgba(7,4,11,0.58)" : "rgba(7,4,11,0.45)");
                shadow.addColorStop(.50,depressed ? "rgba(9,5,14,0.28)" : "rgba(9,5,14,0.18)");
                shadow.addColorStop(1,"rgba(9,5,14,0)");
                circle(radius+(depressed ? 2.65 : 2.25),c+.65);
                ctx.fillStyle = shadow;
                ctx.fill();
                if (pressDepth > .01) {
                    // The descending face reveals the upper inside wall.
                    // A shallow gradient, not a ring, grounds that gap.
                    const recess = ctx.createLinearGradient(0,c-radius,0,c-radius+13);
                    recess.addColorStop(0,Qt.rgba(.12,.08,.16,.70*pressDepth));
                    recess.addColorStop(.45,Qt.rgba(.18,.12,.22,.57*pressDepth));
                    recess.addColorStop(1,Qt.rgba(.20,.14,.25,0));
                    circle(radius+.3,c);
                    ctx.fillStyle = recess;
                    ctx.fill();
                }

                // Only the moving surface goes behind the fixed seat.
                // Contact shadow and the dome itself do not move with it.
                ctx.save();
                if (pressDepth > .01) clipReelHubWell(ctx,c);
                // This lower return is part of the same cap. Keep the
                // material continuous at rest.
                if (rise < footY) cap(radius,footY,[[0,"#776b85"],[.74,"#5a4c69"],[1,"#50435f"]],null);
                ctx.save();
                ctx.translate(0,rise);
                cap(radius,c,[[0,"#bfb1cd"],[.33,"#9787a7"],[.72,"#635575"],[1,"#635472"]],null);
                const bevel = Math.max(0.95,c*.0095);
                const crown = radius-bevel;
                // Same upper-left bias as the glass, but a softer response
                // across this raised crown. Darker far edges make it read as
                // a curved apex without more protrusion or a mirror streak.
                const crownLight = ctx.createRadialGradient(c-crown*.19,c-crown*.27,crown*.06,
                    c+crown*.10,c+crown*.16,crown*1.10);
                crownLight.addColorStop(0,"#b9adc6");
                crownLight.addColorStop(.30,"#ac9cb9");
                crownLight.addColorStop(.57,"#8c7c9c");
                crownLight.addColorStop(.83,"#6b5b7a");
                crownLight.addColorStop(1,"#554664");
                circle(crown,c);
                ctx.fillStyle = crownLight;
                ctx.fill();
                // A fine satin grain keeps the broad face from reading as
                // another shiny window. The bevel alone catches a sharp rim.
                ctx.save();
                circle(radius-bevel-0.5,c);
                ctx.clip();
                for (let stripe=0; stripe<radius*2; stripe+=2.5) {
                    ctx.fillStyle = stripe % 5 === 0 ? "rgba(235,214,243,0.032)" : "rgba(26,12,33,0.045)";
                    ctx.fillRect(c-radius,c-radius+stripe,radius*2,.65);
                }
                ctx.restore();
                // A little darker than the Play/Stop metal keys: this
                // cap sinks farther, but the brush and heads stay legible.
                if (depressed) {
                    circle(radius,c);
                    ctx.fillStyle = "rgba(0,0,0,0.32)";
                    ctx.fill();
                }
                ctx.beginPath();
                ctx.arc(c,c,radius-bevel*.48,Math.PI*1.06,Math.PI*1.82);
                ctx.lineWidth = 0.85;
                ctx.strokeStyle = depressed ? "#ab9bb5" : "#ccc0d5";
                ctx.stroke();
                // Retain enough metal between the three countersunk heads
                // and the hub rim even when the recorder must narrow.
                ctx.save();
                ctx.translate(c,c);
                ctx.rotate(phase);
                ctx.translate(-c,-c);
                const holeLight = pressDepth;
                for (let j = 0; j < 3; ++j) {
                    const angle = -1.77 + j * Math.PI * 2 / 3;
                    const x = c + Math.cos(angle) * c * 0.167;
                    const y = c + Math.sin(angle) * c * 0.167;
                    const radius = Math.min(Math.max(1.35, c * 0.024), c * 0.043);
                    ctx.save();
                    ctx.translate(x, y);
                    ctx.beginPath();
                    ctx.arc(0, 0, radius + 0.75, 0, Math.PI * 2);
                    ctx.fillStyle = "#291e2f";
                    ctx.fill();
                    if (holeLight > .01) {
                        // Magenta is visible below the dark screw, confined
                        // to the inside lip of its physical recess.
                        const hole = ctx.createRadialGradient(0,.38,radius*.65,0,.38,radius+1.55);
                        hole.addColorStop(0,Qt.alpha(Colors.magenta,.28*holeLight));
                        hole.addColorStop(.50,Qt.alpha(Colors.magenta,.78*holeLight));
                        hole.addColorStop(.76,Qt.alpha(Colors.magenta,.22*holeLight));
                        hole.addColorStop(1,Qt.alpha(Colors.magenta,0));
                        ctx.beginPath();
                        ctx.arc(0,.38,radius+1.55,0,Math.PI*2);
                        ctx.fillStyle = hole;
                        ctx.fill();
                    }
                    // Light hits the lower lip, not the recessed screw head.
                    ctx.beginPath();
                    ctx.arc(0, 0, radius + 0.32, Math.PI * 0.14, Math.PI * 0.88);
                    ctx.lineWidth = 0.72;
                    ctx.strokeStyle = "rgba(176,160,193,0.73)";
                    ctx.stroke();
                    const steel = ctx.createLinearGradient(0, -radius, 0, radius);
                    steel.addColorStop(0, "#2a2032");
                    steel.addColorStop(0.65, "#4c4057");
                    steel.addColorStop(1, "#675a73");
                    ctx.beginPath();
                    ctx.arc(0, 0, radius * 0.78, 0, Math.PI * 2);
                    ctx.fillStyle = steel;
                    ctx.fill();
                    ctx.rotate(j * 0.68 + 0.36);
                    ctx.strokeStyle = "#1c1322";
                    ctx.lineWidth = Math.max(0.65, radius * 0.29);
                    ctx.beginPath();
                    ctx.moveTo(-radius * 0.62, 0);
                    ctx.lineTo(radius * 0.62, 0);
                    ctx.stroke();
                    ctx.restore();
                }
                ctx.restore();
                ctx.restore();
                if (pressDepth > .01 && rise > 0) {
                    // The surrounding dome falls over the lower contact edge
                    // as the button sinks. Keep the face and screws clear.
                    const floor = ctx.createLinearGradient(0,c+radius-1,0,c+radius+rise);
                    floor.addColorStop(0,Qt.rgba(.11,.07,.15,0));
                    floor.addColorStop(.63,Qt.rgba(.11,.07,.15,.22*pressDepth));
                    floor.addColorStop(1,Qt.rgba(.11,.07,.15,.44*pressDepth));
                    circle(radius,c+rise);
                    ctx.fillStyle = floor;
                    ctx.fill();
                    // Fixed sidewall throws a soft shadow over the left
                    // edge of the moving face, not another drawn collar.
                    const left = ctx.createLinearGradient(c-radius,0,c-radius+12,0);
                    left.addColorStop(0,Qt.rgba(.10,.06,.14,.58*pressDepth));
                    left.addColorStop(.35,Qt.rgba(.12,.07,.17,.39*pressDepth));
                    left.addColorStop(1,Qt.rgba(.11,.07,.15,0));
                    ctx.fillStyle = left;
                    ctx.fill();
                }
                ctx.restore();
            }

            onWidthChanged: requestPaint()
            onAvailableChanged: if (available) requestPaint()
            function paintRegularPlate(ctx,c) {
                function disc(radius, stops, stroke, offset) {
                    const g = ctx.createLinearGradient(0, c - radius, c, c + radius);
                    for (const stop of stops) g.addColorStop(stop[0], stop[1]);
                    ctx.beginPath();
                    ctx.arc(c, c + (offset || 0), radius, 0, Math.PI * 2);
                    ctx.fillStyle = g;
                    ctx.fill();
                    if (stroke) {
                        ctx.lineWidth = 1;
                        ctx.strokeStyle = stroke;
                        ctx.stroke();
                    }
                }
                disc(c - 2, [[0,"#0e0812"],[1,"#08050b"]], null, 1);
                disc(c - 4, [[0,"#9c94aa"],[0.39,"#60586a"],[0.51,"#4e465b"],[0.78,"#544a60"],[1,"#292234"]], "#201728");
                disc(c - 7, [[0,deck.recorderPlatterLight],[0.55,deck.recorderPlatterMid],[1,deck.recorderPlatterShade]], deck.recorderPlatterLip);
                // Satin finish: faint directional brush marks, not rings.
                ctx.save();
                ctx.beginPath();
                ctx.arc(c, c, c - 8, 0, Math.PI * 2);
                ctx.clip();
                for (let y = 2; y < height; y += 2) {
                    const grain = (y * 29 % 59) / 59;
                    const x = (y * 13 % 127) * width / 255;
                    ctx.fillStyle = y % 4 === 0
                        ? Qt.rgba(0.86, 0.82, 0.90, 0.016 + grain * 0.026)
                        : Qt.rgba(0.15, 0.11, 0.19, 0.016 + grain * 0.021);
                    ctx.fillRect(x, y, width * (0.46 + grain * 0.44), 1);
                }
                ctx.restore();

                paintReelEtching(ctx, c);
            }
            onPaint: {
                const ctx=getContext("2d"), c=width/2;
                ctx.reset();
                if (c<10) return;
                if (faceSplit <= 0) {
                    paintRegularPlate(ctx,c);
                    return;
                }
                // This layer owns just the decorative shutter. Keep the
                // stationary aperture in Canvas coordinates, independent
                // of the translated halves and of the live disc under it.
                const aperture=wellRadius-1.5;
                ctx.save();
                ctx.beginPath();ctx.arc(c,c,aperture,0,Math.PI*2);ctx.clip();
                const bedInk=ctx.createRadialGradient(c,c,c*.21,c,c,c);
                bedInk.addColorStop(0,"#31253c");
                bedInk.addColorStop(1,"#0e0814");
                ctx.fillStyle=bedInk;
                ctx.fillRect(0,0,width,height);
                for (const dir of [-1,1]) {
                    ctx.save();
                    ctx.translate(c,c);
                    // Cut on the same local axis as the existing lit etch.
                    // Slide normal to it, then paint in the original plate
                    // coordinates so engravings retain their orientation.
                    const pose=breakawayDegrees*Math.PI/180;
                    const cut=pose+reelSeamAngle;
                    const shift=dir*c*1.05*faceSplit;
                    ctx.translate(-Math.sin(cut)*shift,Math.cos(cut)*shift);
                    ctx.rotate(pose);
                    ctx.translate(-c,-c);
                    const cs=Math.cos(reelSeamAngle), sn=Math.sin(reelSeamAngle);
                    const edge=(x,y)=>[c+cs*x-sn*y,c+sn*x+cs*y];
                    ctx.beginPath();
                    ctx.moveTo(...edge(-c,0));
                    ctx.lineTo(...edge(c,0));
                    ctx.lineTo(...edge(c,dir*c));
                    ctx.lineTo(...edge(-c,dir*c));
                    ctx.closePath();
                    ctx.clip();
                    paintRegularPlate(ctx,c);
                    ctx.restore();
                }

                // Paint the stationary inside lip above the sliding panels:
                // the halves enter its shadow, never carry an edge with
                // them. Fade it in/out only between the matched endpoints.
                const lipStrength=Math.min(1,.42+faceSplit*1.8);
                if (lipStrength > .01) {
                    const cut=aperture;
                    const occlusion=ctx.createRadialGradient(c,c,cut-10,c,c,cut);
                    occlusion.addColorStop(0,"transparent");
                    occlusion.addColorStop(.5,Qt.alpha("#0f0915",.20*lipStrength));
                    occlusion.addColorStop(1,Qt.alpha("#0d0811",.98*lipStrength));
                    ctx.fillStyle=occlusion;
                    ctx.fillRect(0,0,width,height);
                    // Small reflected edges at the opposite ends of the
                    // same round bore, not guide rails that travel outward.
                    for (const side of [0,Math.PI]) {
                        ctx.beginPath();
                        ctx.arc(c,c,cut-1,side-.55,side+.55,false);
                        ctx.lineWidth=1.05;
                        ctx.strokeStyle=Qt.alpha("#8f809e",.58*lipStrength);
                        ctx.stroke();
                    }
                }
                ctx.restore();

                // Clear the inverse circle in destination space *after*
                // painting both halves, all etched edges and the well
                // shadow. No graphics state from a moving half can carry
                // its own clip onto the chassis (including raster fringe).
                ctx.save();
                ctx.globalCompositeOperation="destination-out";
                ctx.fillStyle="black";
                ctx.beginPath();
                ctx.rect(0,0,width,height);
                ctx.moveTo(c+aperture,c);
                ctx.arc(c,c,aperture,0,-Math.PI*2,true);
                ctx.closePath();
                ctx.fill();
                ctx.restore();
            }
        }

        Canvas {
            id: reelRimFeedback
            objectName: moduleFace.showsTransport ? "mediaDeckRecorderReelRimFeedback" : ""
            anchors.fill: takeReel
            anchors.margins: -5
            MediaDeckControlLight {
                id: reelLight
                available: takeReel.visible && reelPointer.enabled
                hovered: reelPointer.rimHovered
                held: reelPointer.pressed && !reelPointer.hubTap
            }
            readonly property bool rimActive: reelLight.engaged
            readonly property color rimInk: reelLight.ink
            visible: reelLight.available
            onVisibleChanged: if (visible) requestPaint()
            onAvailableChanged: if (available && visible) requestPaint()
            onRimInkChanged: if (visible) requestPaint()
            onWidthChanged: if (visible) requestPaint()
            onHeightChanged: if (visible) requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const rimRadius = takeReel.width / 2 - 4;
                if (!visible || rimRadius < 4) return;
                ctx.beginPath();
                ctx.arc(width / 2, height / 2, rimRadius, 0, Math.PI * 2);
                ctx.closePath();
                if (rimActive) deck.paintExternalHoverBleed(ctx, rimInk);
                else {
                    ctx.strokeStyle = Qt.alpha(rimInk, .24);
                    ctx.lineWidth = .85;
                    ctx.stroke();
                }
            }
        }

        Canvas {
            id: reelHubFeedback
            objectName: moduleFace.showsTransport ? "mediaDeckRecorderHubFeedback" : ""
            readonly property bool outsideLid: savedTakeHub && reelTakeScreen.item.counterLidOutside
            parent: outsideLid ? deck.contentItem : moduleFace
            x: outsideLid ? reelTakeScreen.item.counterLidOrigin.x : takeReel.x
            y: outsideLid ? reelTakeScreen.item.counterLidOrigin.y : takeReel.y
            width: takeReel.width
            height: takeReel.height
            z: outsideLid ? 82 : reelTakeScreen.active || pickerRing.visible ? 1 : 0
            readonly property bool savedTakeHub: reelTakeScreen.active && !!reelTakeScreen.item
            opacity: savedTakeHub ? (reelTakeScreen.item?.closeStackPending ? Math.min(1,takeReel.domeRise*2.1) : 1)
                : joinCover.running ? 1-takeReel.faceSplit : 1
            transform: [
                Scale {
                    origin.y: reelHubFeedback.height/2
                    yScale: reelHubFeedback.savedTakeHub ? reelTakeScreen.item.carrierProjection : 1
                },
                Scale {
                    origin.y: reelTakeScreen.item?.hingeY ?? 0
                    yScale: reelTakeScreen.item?.lidProjectionY ?? 1
                },
                Scale {
                    origin.x: reelHubFeedback.width/2; origin.y: reelHubFeedback.height/2
                    xScale: reelTakeScreen.active ? takeReel.enclosedDomeScale : 1
                    yScale: xScale
                },
                Translate { y: reelTakeScreen.active ? takeReel.enclosedDomeDrop+(reelTakeScreen.item?.lidOpenScreenDrop ?? 0) : 0 }
            ]
            readonly property real hubVisualPhase: savedTakeHub ? reelTakeScreen.item.lensAngle
                : reelPointer.phase*Math.PI/180
            onSavedTakeHubChanged: requestPaint()
            onHubVisualPhaseChanged: requestPaint()
            readonly property bool hubDown: (reelPointer.pressed && reelPointer.hubTap)
                || reelTakeScreen.item?.menuHubPressed === true || pickerHub.pressed
            readonly property bool hubHot: (reelPointer.hubHovered && !reelPointer.pressed)
                || reelTakeScreen.item?.menuHubHovered === true || (pickerHub.containsMouse && !pickerHub.pressed)
            MediaDeckControlLight {
                id: reelHubLight
                available: takeReel.visible && deck.recorderControlsReady
                hovered: reelHubFeedback.hubHot
                held: reelHubFeedback.hubDown
            }
            // One paint owner for rest and travel avoids a stationary
            // duplicate beneath the deeper moving cap.
            property real hubFaceOffset: takeReel.reelHubFaceOffset(width/2,hubDown)
            Behavior on hubFaceOffset {
                enabled: reelHubLight.available
                NumberAnimation {
                    duration: reelHubFeedback.hubDown ? 95 : 150
                    easing.type: reelHubFeedback.hubDown ? Easing.OutQuad : Easing.OutBack
                    easing.overshoot: .60
                }
            }
            onHubFaceOffsetChanged: requestPaint()
            readonly property color rimInk: reelHubLight.ink
            visible: takeReel.visible && (!savedTakeHub || (!deck.px7TapeRackView && !reelTakeScreen.item.orbShowing))
            onVisibleChanged: if (visible) requestPaint()
            onAvailableChanged: if (available) requestPaint()
            onHubDownChanged: requestPaint()
            onHubHotChanged: requestPaint()
            onRimInkChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                if (!visible) return;
                const c = width / 2;
                const r = c * 0.27;
                const y = c + hubFaceOffset;
                if (r < 4) return;
                // The dome and cap share one phase. This Canvas never moves
                // the separate center hit handler or the disc behind the dome.
                ctx.save();
                if (savedTakeHub) {
                    ctx.beginPath();
                    ctx.arc(c,c,takeReel.wellRadius,0,Math.PI*2);
                    ctx.clip();
                    reelTakeScreen.item.applySurfacePose(ctx,c);
                }
                takeReel.paintReelHub(ctx,c,hubVisualPhase,hubFaceOffset,hubDown);
                ctx.restore();
                if (!reelHubLight.available || savedTakeHub) return;
                ctx.save();
                // The pressed rim goes under the same lip as the face.
                if (hubFaceOffset > takeReel.reelHubFaceOffset(c,false)+.15)
                    takeReel.clipReelHubWell(ctx,c);
                if (reelHubLight.engaged) {
                    const glowReach = r + 4.5;
                    const haze = ctx.createRadialGradient(c,y,r-1.5,c,y,glowReach);
                    haze.addColorStop(0,Qt.alpha(rimInk,0));
                    haze.addColorStop(.28,Qt.alpha(rimInk,hubDown ? .43 : .34));
                    haze.addColorStop(1,Qt.alpha(rimInk,0));
                    ctx.beginPath();
                    ctx.arc(c,y,glowReach,0,Math.PI*2);
                    ctx.fillStyle = haze;
                    ctx.fill();
                }
                ctx.beginPath();
                ctx.arc(c, y, r, 0, Math.PI * 2);
                ctx.strokeStyle = Qt.alpha(rimInk, hubDown ? .93 : hubHot ? .78 : .21);
                ctx.lineWidth = 1.1;
                ctx.stroke();
                ctx.restore();
            }
        }

        MouseArea {
            id: reelPointer
            objectName: moduleFace.showsTransport ? "mediaDeckRecorderJogWheel" : ""
            anchors.fill: takeReel
            visible: moduleFace.showsTransport && !deck.recorderTakeBrowserOpen && !deck.recorderInputPickerOpen && !deck.recorderOutputPickerOpen
            enabled: visible && deck.rightSidePanelOpen && !takeReel.presentationBusy
            acceptedButtons: Qt.LeftButton
            preventStealing: true
            hoverEnabled: true
            readonly property bool hubHovered: containsMouse
                && Math.hypot(mouseX - width/2, mouseY - height/2) <= width * 0.135
            readonly property bool rimHovered: containsMouse && !pressed && !hubHovered
                && Math.hypot(mouseX - width/2, mouseY - height/2) <= width * 0.49
            property real phase: 0
            property real angle: 0
            property real lastSampleAt: 0
            property bool angleReady: false
            property bool ownsScrub: false
            property bool hubTap: false
            property point hubOrigin: Qt.point(0, 0)
            property bool unloadedSpin: false
            property real angularVelocity: 0
            property real lastCoastAt: 0
            property real coastStartedAt: 0
            property bool coastSeeks: false
            property real coastStartTime: 0
            property real coastAngle: 0
            readonly property bool coasting: reelCoast.running

            // Motor paint uses the same reel phase as the hand-turned disc,
            // but cannot issue seeks or compete with a grab or scrub coast.
            FrameAnimation {
                id: reelPlaybackMotor
                readonly property real mediaRate: recorderControls.item?.takePlaybackRate ?? 0
                readonly property var transport: recorderControls.item
                running: takeReel.visible && (reelPointer.enabled || reelTakeScreen.active)
                    && !reelPointer.pressed && !reelPointer.coasting
                    && transport?.playing === true && !!transport.playbackTake && !transport.scrubbing
                    && Number.isFinite(mediaRate) && mediaRate > 0
                onTriggered: {
                    paintedPlaybackTake = transport.playbackTake;
                    reelPointer.applyTurn(Math.min(0.25, frameTime) * (Math.PI / 2) * mediaRate);
                }
                // Preserve the last real take's angle when playback pauses or stops.
                property string paintedPlaybackTake: ""
            }

            function applyTurn(arc) {
                phase = (phase + arc * 180 / Math.PI) % 360;
            }
            function settle(commit, resume) {
                if (coastSeeks) recorderControls.item?.endScrub(commit, resume);
                coastSeeks = false;
                reelCoast.stop();
                angularVelocity = 0;
            }
            Timer {
                id: reelCoast
                interval: 16
                repeat: true
                onTriggered: {
                    if (reelPointer.coastSeeks && !recorderControls.item?.scrubbing) {
                        reelPointer.settle(false, false);
                        return;
                    }
                    const now = Date.now();
                    const elapsed = Math.min(0.08, Math.max(0, (now - reelPointer.lastCoastAt) / 1000));
                    reelPointer.lastCoastAt = now;
                    const drag = reelPointer.unloadedSpin ? 0.86 : 0.25;
                    const decay = Math.exp(-elapsed / drag);
                    const arc = reelPointer.angularVelocity * drag * (1 - decay);
                    reelPointer.applyTurn(arc);
                    reelPointer.angularVelocity *= decay;
                    if (reelPointer.coastSeeks) {
                        reelPointer.coastAngle += arc;
                        const nudge = Math.max(-1500, Math.min(1500, reelPointer.coastAngle * 7200 / (2*Math.PI)));
                        recorderControls.item?.glideScrub(reelPointer.coastStartTime + nudge);
                    }
                    if (Math.abs(reelPointer.angularVelocity) < 0.24
                            || (!reelPointer.unloadedSpin && now - reelPointer.coastStartedAt >= 460))
                        reelPointer.settle(true, true);
                }
            }
            onEnabledChanged: if (!enabled) settle(false, false)
            function radiusAt(mouse) {
                return Math.hypot(mouse.x - width / 2, mouse.y - height / 2) / (width / 2);
            }
            function angleAt(mouse) {
                return Math.atan2(mouse.y - height / 2, mouse.x - width / 2);
            }
            onPressed: mouse => {
                const r = radiusAt(mouse);
                if (r > 0.98) {
                    mouse.accepted = false;
                    return;
                }
                // Record the gesture's capability once. A take becoming
                // available mid-spin never converts it into a seek.
                hubTap = r <= 0.27;
                hubOrigin = Qt.point(mouse.x, mouse.y);
                if (hubTap) {
                    settle(true, true);
                    ownsScrub = false;
                    angleReady = false;
                    return;
                }
                const catching = coastSeeks && recorderControls.item?.scrubbing === true;
                coastSeeks = false;
                reelCoast.stop();
                angularVelocity = 0;
                unloadedSpin = recorderControls.item?.hasTake !== true;
                ownsScrub = catching || recorderControls.item?.beginScrub() === true;
                angle = angleAt(mouse);
                lastSampleAt = Date.now();
                angleReady = r >= 0.10;
            }
            onPositionChanged: mouse => {
                if (!pressed) return;
                const r = radiusAt(mouse);
                if (hubTap) {
                    if (Math.hypot(mouse.x - hubOrigin.x, mouse.y - hubOrigin.y) < 4) return;
                    hubTap = false;
                    unloadedSpin = recorderControls.item?.hasTake !== true;
                    ownsScrub = recorderControls.item?.beginScrub() === true;
                    angleReady = false;
                }
                // Near the center the angle is unstable, so reseed on exit.
                if (r < 0.10) {
                    angleReady = false;
                    angularVelocity = 0;
                    return;
                }
                const next = angleAt(mouse);
                const now = Date.now();
                if (angleReady) {
                    const difference = next - angle;
                    const arc = Math.atan2(Math.sin(difference), Math.cos(difference));
                    if (Math.abs(arc) < Math.PI / 2) {
                        const elapsed = Math.max(12, now - lastSampleAt);
                        const visualArc = unloadedSpin ? arc * 1.65 : arc;
                        applyTurn(visualArc);
                        const limit = unloadedSpin ? 48 : 12;
                        const instant = Math.max(-limit, Math.min(limit, visualArc * 1000 / elapsed));
                        angularVelocity = elapsed > 120 ? instant : 0.64 * instant + 0.36 * angularVelocity;
                        if (ownsScrub) recorderControls.item?.updateScrub(arc, r, elapsed);
                    }
                }
                angleReady = true;
                angle = next;
                lastSampleAt = now;
            }
            function finish(commit) {
                const now = Date.now();
                if (commit && now - lastSampleAt < 125 && Math.abs(angularVelocity) >= 0.65) {
                    coastSeeks = ownsScrub && recorderControls.item?.scrubbing === true;
                    coastStartTime = coastSeeks ? recorderControls.item.scrubTime : 0;
                    coastAngle = 0;
                    coastStartedAt = now;
                    lastCoastAt = now;
                    ownsScrub = false;
                    reelCoast.start();
                } else {
                    if (ownsScrub) recorderControls.item?.endScrub(commit, true);
                    ownsScrub = false;
                    settle(false, false);
                }
            }
            onReleased: {
                if (hubTap) {
                    hubTap = false;
                    takeReel.presentStack();
                } else finish(true);
            }
            onCanceled: { hubTap = false; finish(false); }
        }

        Loader {
            id: reelTakeScreen
            objectName: "mediaDeckRecorderRoundTakeScreen"
            anchors.fill: takeReel
            active: moduleFace.showsTransport && deck.recorderTakeBrowserOpen && !deck.recorderInputPickerOpen && !deck.recorderOutputPickerOpen
            visible: active
            sourceComponent: Item {
                id: takeMenu
                Binding {
                    target: deck; property: "px7TopMenu"; value: takeMenu
                    when: reelTakeScreen.active && moduleFace.showsTransport
                }
                readonly property Item topLidCap: mirrorLatch.visible ? mirrorLatch : menuHub
                readonly property Item tapePlaylistTarget: selectedRackCassette
                readonly property bool topHardwareReady: lidRaised && glassSettled && !takeReel.presentationBusy
                    && !deck.px7TapeRackView
                readonly property var visibleTopReceipt: {
                    if (!frontTake) {
                        const example = exampleAt(frontEntry);
                        if (example) return Px7DiscStack.makeExample(frontEntry,fullDiameter,exampleArt(example));
                    }
                    const kind=frontTake ? "take" : frontEntry===miniStock ? "mini-cdr"
                        : frontEntry===dataStock ? "data-cdr" : frontEntry===voiceStock ? "voice-o-graph" : "";
                    if (!kind || (kind==="voice-o-graph" && !voiceFits)) return null;
                    return Object.freeze({kind,ref:frontTake || "",
                        identity:frontTake ? takePort.recordPort?.savedTakeIdentities?.[frontTake] ?? "" : frontEntry,
                        artwork:kind==="take" ? discArtwork : kind==="mini-cdr" ? takeAnnulus.miniBlank
                            : kind==="data-cdr" ? takeAnnulus.dataBlank : takeAnnulus.voiceBlank,
                        number:frontTake ? discNumber(frontTake) : 0, caption:frontTake ? caption(frontTake) : stockLabel,
                        diameter:kind==="data-cdr" ? fullDiameter : kind==="voice-o-graph" ? voiceDiameter : discDiameter});
                }
                readonly property var takePort: recorderControls.item
                readonly property var newestFirst: takePort?.savedTakes?.slice().reverse() || []
                MediaDeckTakeLabelEditor {
                    x: 4; y: 4
                    store: sideRecorderCapture.takeLabels
                    ref: deck.px7TopSeat?.kind === "take" ? deck.px7TopSeat.ref
                        : !deck.px7TopSeat ? takeMenu.frontTake : ""
                    identity: ref ? sideRecorderCapture.savedTakeIdentities?.[ref] ?? "" : ""
                    available: !!ref && !!identity && takeMenu.canBrowse && takeMenu.slide >= 1
                        && !takeMenu.tapeRackTurning && !takeMenu.insideGlassFacesViewer
                        && !takeMenu.lidRaised && !takeMenu.closeStackPending && !deck.px7TapeRackView
                }
                readonly property real hubRadius: width * 0.15 + 1
                // Reversible visual preview: no new disc admission or audio
                // ownership. Hold the cap deliberately to flip the cover.
                property bool lidRaised: false
                readonly property real hingeY: 7
                property bool closeStackPending: false
                readonly property real raisedLidAngle: -90
                readonly property real lidOpenFraction: Math.min(1,Math.abs(lidAngle/raisedLidAngle))
                readonly property point counterLidOrigin: {
                    const observed=rightSidePanel.x+rightSidePanel.y+takeReel.x+takeReel.y;
                    return Number.isFinite(observed) ? takeReel.mapToItem(deck.contentItem,0,0) : Qt.point(-1,-1);
                }
                readonly property bool counterLidFits: !deck.px7Detached && width>20
                    && counterLidOrigin.y>=height+8 && counterLidOrigin.y+deck.dragScreenTop>=height+8
                    && counterLidOrigin.x>=0 && counterLidOrigin.x+width<=deck.width
                readonly property real lidProjectionY: {
                    const phase=Math.cos(lidOpenFraction*Math.PI);
                    return phase >= 0 ? Math.max(.013,phase)
                        : Math.min(-.013,phase*(counterLidFits ? .97 : .54));
                }
                readonly property real lidOpenScreenDrop: {
                    if (lidProjectionY>=0) return 0;
                    if (counterLidFits) {
                        // The new circle and old well meet at the actual
                        // top inside rim, not at an overlapping band.
                        return -(1-lidProjectionY)*(hingeY-(width/2-takeReel.wellRadius));
                    }
                    const available=Math.max(10,takeReel.y+hingeY-12-takeReel.enclosedDomeDrop);
                    return Math.max(0,-lidProjectionY*(height-hingeY)-available);
                }
                readonly property bool insideGlassFacesViewer: lidProjectionY < 0
                readonly property bool counterLidOutside: counterLidFits && insideGlassFacesViewer
                readonly property rect counterLidCapRect: counterLidOutside && mirrorLatch.enabled
                    ? Qt.rect(mirrorLatch.x,mirrorLatch.y,mirrorLatch.width,mirrorLatch.height)
                    : Qt.rect(0,0,0,0)
                readonly property bool glassSettled: Math.abs(lidAngle - (lidRaised ? raisedLidAngle : 0)) < .5
                property real lidAngle: lidRaised ? raisedLidAngle : 0
                Behavior on lidAngle {
                    NumberAnimation { duration: 245; easing.type: Easing.OutCubic }
                }
                onLidRaisedChanged: if (lidRaised) deck.px7TapeRackView=false
                onLidAngleChanged: {
                    takeAnnulus.requestPaint();
                    domeProfile.requestPaint();
                }
                onInsideGlassFacesViewerChanged: glassSheet.requestPaint()
                onGlassSettledChanged: if (glassSettled && closeStackPending && !lidRaised)
                    takeReel.lowerStack()

                readonly property bool menuHubPressed: menuHub.pressed || mirrorLatch.pressed
                readonly property bool menuHubHovered: (menuHub.containsMouse || mirrorLatch.containsMouse) && !menuHubPressed
                readonly property real playbackAngle: reelPointer.phase * Math.PI / 180
                readonly property real lensAngle: playbackAngle + lensHandOffset
                // Private mounted test opt-in. The production media
                // controls and their exact hit/custody logic remain owners.
                readonly property bool orbPreviewEnabled: deck.recorderOrbFeature
                readonly property var activeMicrophoneMenu: orbMicMode && !orbReturn.running
                    && !domeTrackball.rolling ? recorderMediaGlobe.item?.microphoneMenuItem ?? null : null
                readonly property var activeOutputMenu: orbOutputMode && !orbReturn.running
                    && !domeTrackball.rolling ? recorderMediaGlobe.item?.outputMenuItem ?? null : null
                property var orbRotation: Px7Orb.identity()
                property var orbReturnFrom: Px7Orb.identity()
                property var orbReturnTo: Px7Orb.identity()
                property bool orbShowing: false
                property string orbTargetFace: "disc"
                property string orbRestFace: "disc"
                property bool liftAfterOrbInput: false
                readonly property bool orbMicMode: orbRestFace==="mic"
                readonly property bool orbOutputMode: orbRestFace==="output"
                readonly property bool orbSettingsMode: orbMicMode || orbOutputMode
                readonly property string orbMediaFace: deck.px7TapeRackView ? "tape" : "disc"
                function targetOrbFace(face) {
                    const livePose=orbShowing ? orbDisplayedRotation : Px7Orb.faceHome(orbMediaFace);
                    orbReturn.stop();
                    orbTargetFace=face;
                    orbReturnFrom=livePose;
                    orbReturnTo=Px7Orb.faceHome(face);
                    orbShowing=true;
                    orbReturn.restart();
                }
                readonly property bool orbInputReady: deck.recorderOrbInputRequested
                    && orbPreviewEnabled && slide >= 1 && glassSettled && !lidRaised
                    && !closeStackPending && !takeReel.presentationBusy && !carrierRoll.running
                    && recorderTab.enabled && !orbReturn.running
                onOrbInputReadyChanged: if (orbInputReady) Qt.callLater(takeMenu.acceptOrbInputRequest)
                function acceptOrbInputRequest() {
                    if (!orbInputReady || !deck.recorderTakeBrowserOpen) return;
                    deck.recorderOrbInputRequested=false;
                    if (!orbMicMode || !deck.recorderOrbInputForce)
                        targetOrbFace(orbMicMode ? orbMediaFace : "mic");
                }
                Component.onCompleted: {
                    if (orbInputReady) Qt.callLater(takeMenu.acceptOrbInputRequest);
                    if (orbOutputReady) Qt.callLater(takeMenu.acceptOrbOutputRequest);
                }
                readonly property bool orbOutputReady: deck.recorderOrbOutputRequested
                    && orbPreviewEnabled && slide >= 1 && glassSettled && !lidRaised
                    && !closeStackPending && !takeReel.presentationBusy && !carrierRoll.running
                    && !orbReturn.running
                onOrbOutputReadyChanged: if (orbOutputReady) Qt.callLater(takeMenu.acceptOrbOutputRequest)
                function acceptOrbOutputRequest() {
                    if (!orbOutputReady || !deck.recorderTakeBrowserOpen) return;
                    deck.recorderOrbOutputRequested=false;
                    targetOrbFace(orbOutputMode ? orbMediaFace : "output");
                }
                property real orbReturnProgress: 1
                readonly property var orbDisplayedRotation: orbReturn.running
                    ? Px7Orb.interpolate(orbReturnFrom,orbReturnTo,orbReturnProgress) : orbRotation
                NumberAnimation {
                    id: orbReturn
                    target: takeMenu; property: "orbReturnProgress"; from: 0; to: 1
                    duration: 220; easing.type: Easing.OutCubic
                    onFinished: {
                        takeMenu.orbRotation=takeMenu.orbReturnTo;
                        takeMenu.orbRestFace=takeMenu.orbTargetFace;
                        if (!takeMenu.orbSettingsMode)
                            deck.px7TapeRackView=takeMenu.orbRestFace==="tape";
                        takeMenu.orbShowing=takeMenu.orbSettingsMode;
                        if (takeMenu.liftAfterOrbInput) {
                            takeMenu.liftAfterOrbInput=false;
                            takeMenu.toggleLidFromCap();
                        }
                    }
                }
                property var surfacePose: DomeTrackball.home()
                readonly property var surfaceProjection: DomeTrackball.projection(surfacePose,takeReel.wellRadius)
                readonly property var discProjection: DomeTrackball.projection(surfacePose,takeReel.wellRadius,.13)
                readonly property var glassProjection: DomeTrackball.projection(surfacePose,takeReel.wellRadius,.42)
                function applySurfacePose(ctx,c,m=surfaceProjection) {
                    ctx.translate(c+m.x,c+m.y);
                    ctx.transform(m.a,m.b,m.c,m.d,0,0);
                    ctx.translate(-c,-c);
                }
                onSurfaceProjectionChanged: {
                    glassSheet?.requestPaint();
                    takeAnnulus?.requestPaint();
                    reelHubFeedback.requestPaint();
                }
                property var surfaceVelocity: DomeTrackball.home()
                property double surfaceLastSample: 0
                property int surfaceSettleTicks: 0
                function beginSurfaceGrab() {
                    surfaceWheelIdle.stop();
                    surfaceSettle.stop();
                    surfaceVelocity=DomeTrackball.home();
                    surfaceLastSample=0;
                }
                function sampleSurface(next) {
                    const now=Date.now();
                    surfaceVelocity=DomeTrackball.speed(surfacePose,next,
                        surfaceLastSample ? (now-surfaceLastSample)/1000 : .016);
                    surfaceLastSample=now;
                    surfacePose=next;
                }
                function rollSurface(previous,next) {
                    sampleSurface(DomeTrackball.move(surfacePose,previous.x-width/2,previous.y-height/2,
                        next.x-width/2,next.y-height/2,takeReel.wellRadius));
                }
                function wheelSurface(delta) {
                    if (!surfaceWheelIdle.running) beginSurfaceGrab();
                    sampleSurface(DomeTrackball.wheel(surfacePose,delta));
                    surfaceWheelIdle.restart();
                }
                function nudgeRaisedSurface(dx,dy) {
                    // Invert local y for the exposed underside presented by
                    // the hinged mirror transform.
                    sampleSurface(DomeTrackball.move(surfacePose,0,0,dx,-dy,takeReel.wellRadius));
                }
                function settleSurface(maySwitch = true) {
                    const idle=surfaceLastSample ? (Date.now()-surfaceLastSample)/1000 : .35;
                    surfaceVelocity=DomeTrackball.decay(surfaceVelocity,idle);
                    if (DomeTrackball.wantsReverse(surfacePose,surfaceVelocity,
                            maySwitch && glassSettled && !lidRaised && !closeStackPending && !tapeReelBusy()
                            && !sideRecorderCapture.busy && !sideRecorderCapture.recording && !sideRecorderCapture.capturedVoiceOGraphBlank))
                        rollCarrier();
                    surfaceSettleTicks=0;
                    surfaceSettle.restart();
                }
                Timer {
                    id: surfaceSettle
                    interval: 16; repeat: true
                    onTriggered: {
                        const frame=DomeTrackball.spring(takeMenu.surfacePose,takeMenu.surfaceVelocity,.016);
                        takeMenu.surfacePose=frame.pose;
                        takeMenu.surfaceVelocity=frame.velocity;
                        if (frame.done || ++takeMenu.surfaceSettleTicks>=56) stop();
                    }
                }
                Timer {
                    id: surfaceWheelIdle
                    interval: 95
                    onTriggered: takeMenu.settleSurface()
                }
                property real lensHandOffset: 0
                property real lensVelocity: 0
                readonly property real seatedHandAngle: deck.mountedHandAngle(deck.px7TopSeat ?? visibleTopReceipt)
                    * Math.PI / 180
                readonly property real seatedDiscAngle: seatedHandAngle + (slide >= 1 && !!frontTake
                    && frontTake === reelPlaybackMotor.paintedPlaybackTake
                    && frontTake === takePort?.playbackTake ? playbackAngle : 0)
                onSeatedHandAngleChanged: takeAnnulus.requestPaint()
                onSeatedDiscAngleChanged: takeAnnulus.requestPaint()
                onPlaybackAngleChanged: if (deck.px7TopSeat?.ref === takeMenu.takePort?.playbackTake)
                    takeAnnulus.requestPaint()
                readonly property color lensInk: frontDisc.pressed || lensCoast.running ? Colors.magenta
                    : frontDisc.containsMouse ? deck.externalHoverOrange : Colors.cyan
                onLensAngleChanged: glassSheet.requestPaint()
                onLensInkChanged: glassSheet.requestPaint()
                Timer {
                    id: lensCoast
                    interval: 16
                    repeat: true
                    onTriggered: {
                        takeMenu.lensHandOffset = (takeMenu.lensHandOffset + takeMenu.lensVelocity * interval / 1000) % (2*Math.PI);
                        takeMenu.lensVelocity *= .90;
                        if (Math.abs(takeMenu.lensVelocity) < .08) stop();
                    }
                }
                function toggleLidFromCap() {
                    if (orbSettingsMode) {
                        liftAfterOrbInput=true;
                        targetOrbFace(orbMediaFace);
                        return;
                    }
                    lensCoast.stop();
                    lidRaised=!lidRaised;
                }
                function closeMenu() {
                    if (orbSettingsMode) {
                        targetOrbFace(orbMediaFace);
                        return;
                    }
                    if (closeStackPending || takeReel.presentationBusy) return;
                    closeStackPending=true;
                    lensCoast.stop();
                    if (lidRaised || !glassSettled) {
                        lidRaised=false;
                    } else {
                        takeReel.lowerStack();
                    }
                }

                readonly property string miniStock: "stock:mini-cdr"
                readonly property string dataStock: "stock:data-cdr"
                readonly property string voiceStock: "stock:voice-o-graph"
                readonly property var exampleStock: Px7DiscStack.exampleKeys()
                readonly property var cartridgeStock: ["stock:blank-minidisc","stock:blank-dataplay"]
                readonly property string frontCartridge: cartridgeStock.includes(frontEntry) ? frontEntry : ""
                function cartridgeArtwork(entry) {
                    return Qt.resolvedUrl(entry === cartridgeStock[0] ? "../assets/media/atrac1-apollo-minidisc.svg"
                        : "../assets/media/dataplay-blank.svg");
                }
                function cartridgeSize(entry) {
                    const data = entry === cartridgeStock[1];
                    const w = data ? 42.5 : 68;
                    const h = data ? 33.5 : 72;
                    const scale = Math.min(deck.physicalDiscFullDiameter/120,fullDiameter/Math.hypot(w,h));
                    return Qt.size(w*scale,h*scale);
                }
                // Put the smaller cartridge below the hub, on the same
                // recessed shelf. Keep its corners inside the circular well.
                function cartridgeShelfOffset(size) {
                    const r = fullDiameter/2;
                    return Math.max(0,Math.min(fullDiameter*.21,
                        Math.sqrt(Math.max(0,r*r-size.width*size.width/4))-size.height/2-2));
                }
                // Match the hit rectangle to the exact carrier transform used
                // to paint it; a residual tilt must not move the art away
                // from its right-click action.
                function cartridgeFaceHit(entry,point) {
                    const m=discProjection, r=width/2;
                    const dx=point.x-r-m.x, dy=point.y-r-m.y;
                    const det=m.a*m.d-m.b*m.c;
                    if (Math.abs(det)<.0001) return false;
                    const x=(m.d*dx-m.c*dy)/det;
                    const y=(m.a*dy-m.b*dx)/det;
                    const size=cartridgeSize(entry);
                    return Math.abs(x)<=size.width/2+1.5
                        && Math.abs(y-(discCenterY-r)-cartridgeShelfOffset(size))<=size.height/2+1.5;
                }
                function canSetOutCartridge(entry) {
                    return !!entry && entry === frontCartridge && !deck.px7TopSeat && canBrowse && slide >= 1
                        && !deck.px7TapeRackView && !lidRaised && glassSettled
                        && px7MiniDisc.canSetOutGlassStock(entry);
                }
                function setOutCartridge(entry) {
                    return canSetOutCartridge(entry)
                        && px7MiniDisc.setOutGlassStock(entry,deck.recorderDiscExit(moduleFace));
                }
                function exampleAt(entry) {
                    return typeof entry === "string" && entry.startsWith("stock:")
                        ? Px7DiscStack.exampleFor(entry.slice(6)) : null;
                }
                function exampleArt(example) {
                    return Qt.resolvedUrl("../assets/media/"+example.art);
                }
                readonly property var availableStock: [miniStock,dataStock,voiceStock].concat(exampleStock)
                    .filter(entry => (entry !== voiceStock || (voiceFits && !deck.px7VoiceRecordedDisc))
                        && !ejectedTakeDisc.parkedStock.includes(entry)
                        && !deck.px7SeatedDiscs.some(disc => disc.identity === entry))
                readonly property var entries: newestFirst.filter(ref => {
                    const identity=takePort?.recordPort?.savedTakeIdentities?.[ref];
                    return !ejectedTakeDisc.outOfStack.concat(deck.px7SeatedDiscs)
                        .some(disc => ejectedTakeDisc.matches(disc,"take",ref,identity));
                }).concat(availableStock,cartridgeStock.filter(entry => px7MiniDisc.glassStockAvailable(entry)))
                property string focusedEntry: ""
                readonly property int frontIndex: {
                    const intended = entries.indexOf(focusedEntry || String(takePort?.take || ""));
                    return intended >= 0 ? intended : 0;
                }
                readonly property string frontEntry: entries[frontIndex] || ""
                readonly property string frontTake: newestFirst.includes(frontEntry) ? frontEntry : ""
                readonly property string stockLabel: frontCartridge === cartridgeStock[0] ? "BLANK MINIDISC / STORAGE"
                    : frontCartridge === cartridgeStock[1] ? "BLANK DATAPLAY / STORAGE"
                    : frontEntry === miniStock ? "BLANK MINI CD-R"
                    : frontEntry === dataStock ? "BLANK DATA CD-R"
                    : frontEntry === voiceStock ? "BLANK VOICE-O-GRAPH" : (exampleAt(frontEntry)?.caption ?? "NO DISCS IN THE STACK")
                function discNumber(uri) {
                    const index=newestFirst.indexOf(uri);
                    return index >= 0 ? newestFirst.length-index : 0;
                }
                property real tapeRackAngle: 0
                onTapeRackAngleChanged: glassSheet?.requestPaint()
                readonly property bool tapeRackTurning: carrierRoll.running
                readonly property real carrierProjection: Math.max(.02,Math.abs(Math.cos(tapeRackAngle*Math.PI/180)))
                function rollCarrier() {
                    if (orbSettingsMode) {
                        targetOrbFace(orbMediaFace);
                        return;
                    }
                    if (!glassSettled || lidRaised || closeStackPending || tapeReelBusy()
                            || sideRecorderCapture.capturedVoiceOGraphBlank) return;
                    carrierRoll.start();
                }
                function tapeReelBusy() { return takeReel.presentationBusy || carrierRoll.running; }
                SequentialAnimation {
                    id: carrierRoll
                    NumberAnimation {
                        target: takeMenu; property: "tapeRackAngle"; from: 0; to: 90
                        duration: 160; easing.type: Easing.InQuad
                    }
                    ScriptAction { script: deck.px7TapeRackView=!deck.px7TapeRackView }
                    NumberAnimation {
                        target: takeMenu; property: "tapeRackAngle"; from: 90; to: 180
                        duration: 180; easing.type: Easing.OutQuad
                    }
                    onFinished: takeMenu.tapeRackAngle=0
                }
                readonly property bool canBrowse: !!takePort && !takePort.recording
                    && !takePort.captureBusy && !takePort.trashBusy && !takePort.scrubbing
                property string departingEntry: ""
                property int direction: 1
                property real slide: 1
                readonly property url discArtwork: Qt.resolvedUrl("../assets/media/"
                    + MediaFormats.artworkName("wav") + ".svg")
                readonly property real fullDiameter: Math.max(0,Math.min(deck.physicalDiscFullDiameter,Math.min(width,height)-8))
                readonly property real discDiameter: fullDiameter*2/3
                // Six inches / 152.4 mm on the same ruler as the 120 mm CD.
                readonly property real voiceDiameter: deck.px7VoiceDiameter
                readonly property bool voiceFits: voiceDiameter > 0 && voiceDiameter <= Math.min(width,height) - 8
                // Stock already on the desktop/Optical is not in this
                // stack. Use the largest real stock that can sit here.
                readonly property var backingStock: [voiceStock,dataStock,...exampleStock,miniStock]
                    .filter(entry => availableStock.includes(entry) && (entry!==voiceStock || voiceFits))
                readonly property string physicalFloor: backingStock[0] || ""
                readonly property real discCenterY: height/2
                readonly property bool canCycleSeated: deck.px7SeatedDiscs.length > 1
                    && glassSettled && !closeStackPending && !tapeReelBusy() && slide >= 1
                    && !deck.px7TapeRackView && !deck.px7TopHover && !deck.px7TopLanding
                    && !deck.px7TopLiftSurface?.heldMount && !deck.px7VoicePendingFill
                    && !deck.px7MiniDiscPendingFill && deck.px7TopIdle()
                function seatedTarget(delta) {
                    return canCycleSeated ? Px7DiscStack.adjacent(deck.px7SeatedDiscs,delta) : null;
                }
                function cycleSeated(delta, stack, from, to) {
                    if (!canCycleSeated || deck.px7TopMenu !== takeMenu
                            || stack !== deck.px7SeatedDiscs || to !== seatedTarget(delta)) return false;
                    const ordered=Px7DiscStack.cycleExact(stack,delta,from,to);
                    if (!ordered) return false;
                    // Custody changes only the physical top, never issues a
                    // transport command or changes the unseated browse cursor.
                    takePort.browserSelection="";
                    ejectedTakeDisc.notice="";
                    deck.px7SeatedDiscs=ordered;
                    return true;
                }
                function browseTarget(delta) {
                    return canBrowse && !deck.px7TopSeat ? entries[frontIndex - delta] || "" : "";
                }
                function browse(delta, from, to) {
                    if (!to || from !== frontEntry || to !== browseTarget(delta)) return;
                    moveDisc.stop();
                    departingEntry = frontEntry;
                    direction = delta;
                    slide = 0;
                    focusedEntry = to;
                    // Keep the loaded take; a hidden or blank disc isn't a
                    // STOP trash target until a real take is selected again.
                    takePort.browserSelection = "";
                    ejectedTakeDisc.notice = "";
                    moveDisc.start();
                }
                function ejectSeatedExact(receipt) {
                    return ejectedTakeDisc.ejectTopExact(receipt,deck.recorderDiscMouth(moduleFace,receipt));
                }
                function ejectFront(entry, exact) {
                    if (!entry || entry !== frontEntry || !exact || exact !== visibleTopReceipt
                            || !canBrowse || slide < 1 || deck.px7TopEmpty || deck.px7TopSeat) return false;
                    return ejectedTakeDisc.parkFrontExact(exact,deck.recorderDiscMouth(moduleFace,exact));
                }
                function selectFront(uri) {
                    if (!deck.px7TopSeat && uri && uri === frontTake && canBrowse)
                        takePort.chooseTakeFromBrowser(uri);
                }
                function caption(uri) {
                    const label = takePort?.takeCaption(uri) || "";
                    if (label && label !== "Saved take") return label;
                    try {
                        return decodeURIComponent(uri.slice(uri.lastIndexOf("/") + 1))
                            .replace(/\.wav$/i,"") || "Saved take";
                    } catch (_) { return "Saved take"; }
                }
                NumberAnimation {
                    id: moveDisc
                    target: takeMenu; property: "slide"; from: 0; to: 1
                    duration: 165; easing.type: Easing.OutCubic
                    onFinished: takeMenu.departingEntry = ""
                }
                onSlideChanged: takeAnnulus.requestPaint()
                onFrontEntryChanged: takeAnnulus.requestPaint()
                onNewestFirstChanged: takeAnnulus.requestPaint()
                onAvailableStockChanged: takeAnnulus.requestPaint()
                onPhysicalFloorChanged: takeAnnulus.requestPaint()
                Connections {
                    target: deck
                    function refresh() {
                        const disc=deck.px7TopLanding?.disc ?? deck.px7TopHover?.disc ?? deck.px7TopSeat;
                        takeAnnulus.loadPhysicalArt(disc);
                        for (const rear of takeAnnulus.visiblePhysicalBacking(disc))
                            takeAnnulus.loadPhysicalArt(rear);
                        takeAnnulus.requestPaint();
                    }
                    function onPx7TopEmptyChanged() { refresh(); }
                    function onPx7TopSeatChanged() { refresh(); }
                    function onPx7SeatedDiscsChanged() { refresh(); }
                    function onPx7TopLandingChanged() { refresh(); }
                    function onPx7TopHoverChanged() { refresh(); }
                    function onPx7TopDepthChanged() { takeAnnulus.requestPaint(); }
                }
                // Both sides of the inner carrier roll inside the same
                // stationary recess. Only the glass paints its outer rim.
                Canvas {
                    id: commonMediaWell
                    objectName: "mediaDeckPx7SharedMediaWell"
                    anchors.fill: parent
                    readonly property real radius: takeReel.wellRadius
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onRadiusChanged: requestPaint()
                    onAvailableChanged: if (available) requestPaint()
                    onPaint: {
                        const ctx=getContext("2d"), c=width/2;
                        ctx.reset();
                        if (radius<=1) return;
                        const shade=ctx.createRadialGradient(c,c,radius*.53,c,c,radius);
                        shade.addColorStop(0,"#211229");
                        shade.addColorStop(1,"#0a050f");
                        ctx.beginPath();
                        ctx.arc(c,c,radius,0,Math.PI*2);
                        ctx.fillStyle=shade;
                        ctx.fill();
                    }
                }
                Canvas {
                    id: takeAnnulus
                    objectName: "mediaDeckRecorderTakeAnnulus"
                    anchors.fill: parent
                    visible: !takeMenu.orbShowing && !deck.px7TapeRackView
                    transform: Scale { origin.y: takeMenu.height/2; yScale: takeMenu.carrierProjection }
                    readonly property string artwork: String(takeMenu.discArtwork)
                    readonly property url dataBlank: Qt.resolvedUrl("../assets/media/data-cdr-blank.svg")
                    readonly property url miniBlank: Qt.resolvedUrl("../assets/media/mini-cdr-blank.svg")
                    readonly property url voiceBlank: Qt.resolvedUrl("../assets/media/voice-o-graph-blank.svg")
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onAvailableChanged: if (available) {
                        loadImage(artwork, Qt.size(480,480));
                        loadImage(dataBlank, Qt.size(360,360));
                        loadImage(miniBlank, Qt.size(300,300));
                        loadImage(voiceBlank, Qt.size(360,360));
                        for (const key of takeMenu.cartridgeStock)
                            loadImage(takeMenu.cartridgeArtwork(key),Qt.size(270,270));
                        for (const key of takeMenu.exampleStock)
                            loadImage(takeMenu.exampleArt(takeMenu.exampleAt(key)),Qt.size(360,360));
                        loadPhysicalArt(deck.px7TopSeat);
                        for (const rear of visiblePhysicalBacking(deck.px7TopSeat)) loadPhysicalArt(rear);
                        requestPaint();
                    }
                    onImageLoaded: requestPaint()
                    function loadPhysicalArt(disc) {
                        if (disc?.artwork && !isImageLoaded(disc.artwork))
                            loadImage(disc.artwork,Qt.size(480,480));
                    }
                    function visiblePhysicalBacking(front) {
                        // Walk top-to-bottom: any narrower layer is already
                        // covered by a real disc above it. Equal diameters
                        // don't create invented outlines or extra media.
                        let covered=front?.diameter ?? 0;
                        const visible=[];
                        const stack=deck.px7SeatedDiscs;
                        for (let i=stack.length-1;i>=0;--i) {
                            const rear=stack[i];
                            if (rear===front || !Number.isFinite(rear?.diameter)
                                    || rear.diameter<=covered+.25) continue;
                            visible.push(rear);
                            covered=rear.diameter;
                        }
                        return visible.reverse();
                    }
                    function paintPhysicalBacking(ctx,front,center) {
                        for (const rear of visiblePhysicalBacking(front)) {
                            const d=rear.diameter, r=d/2;
                            if (!isImageLoaded(rear.artwork)) continue;
                            ctx.save();
                            ctx.translate(center,center);
                            ctx.drawImage(rear.artwork,-r,-r,d,d);
                            // A quiet fixed lower rim. Only the top authorizes
                            // playback or turns; rear faces stay on the pin.
                            ctx.beginPath();
                            ctx.arc(0,0,r-.65,0,Math.PI*2);
                            ctx.fillStyle=Qt.rgba(.041,.019,.065,.25);
                            ctx.fill();
                            ctx.beginPath();
                            ctx.arc(0,0,r-1.25,.12,Math.PI-.12);
                            ctx.strokeStyle=Qt.rgba(.77,.72,.86,.34);
                            ctx.lineWidth=1;
                            ctx.stroke();
                            ctx.restore();
                        }
                    }
                    function disc(ctx, entry, x, y, tilt, brightness, rearLip) {
                        if (!entry || (entry===takeMenu.voiceStock && !takeMenu.voiceFits)) return;
                        if (takeMenu.cartridgeStock.includes(entry)) {
                            const image = takeMenu.cartridgeArtwork(entry);
                            if (isImageLoaded(image)) {
                                const size = takeMenu.cartridgeSize(entry);
                                ctx.drawImage(image,x-size.width/2,y+takeMenu.cartridgeShelfOffset(size)-size.height/2,size.width,size.height);
                            }
                            return; // A stored cartridge never spins on the round hub.
                        }
                        const example=takeMenu.exampleAt(entry);
                        const art=example ? takeMenu.exampleArt(example)
                            : entry===takeMenu.dataStock ? dataBlank : entry===takeMenu.miniStock ? miniBlank
                            : entry===takeMenu.voiceStock ? voiceBlank : artwork;
                        if (!isImageLoaded(art)) return;
                        const d=example || entry===takeMenu.dataStock ? takeMenu.fullDiameter
                            : entry===takeMenu.voiceStock ? takeMenu.voiceDiameter : takeMenu.discDiameter;
                        ctx.save();
                        ctx.translate(x,y);
                        ctx.fillStyle = "#08040d";
                        ctx.beginPath();
                        ctx.arc(1,d*.035,d/2,0,Math.PI*2);
                        ctx.fill();
                        ctx.rotate(tilt);
                        ctx.drawImage(art,-d/2,-d/2,d,d);
                        const number = takeMenu.discNumber(entry);
                        if (number > 0) {
                            // Write on the Mini CD-R's label line; the art itself has no take number.
                            ctx.fillStyle = "#303d3d";
                            ctx.font = "italic " + Math.max(7,Math.round(d*.089)) + "px serif";
                            ctx.textAlign = "center";
                            ctx.textBaseline = "alphabetic";
                            ctx.fillText(MediaFormats.takePrintLabel(number),0,d*(25/81));
                        }
                        ctx.fillStyle = Qt.rgba(0.032, 0.015, 0.05, brightness);
                        ctx.beginPath();
                        ctx.arc(0,0,d/2,0,Math.PI*2);
                        ctx.fill();
                        if (rearLip > 0) {
                            // Reflect from the real artwork's diameter after
                            // its depth wash, within the existing bore.
                            const lip=ctx.createLinearGradient(0,-d/2,0,d/2);
                            lip.addColorStop(0,Qt.alpha("#93889b",rearLip*.38));
                            lip.addColorStop(.58,Qt.alpha("#52485f",rearLip*.48));
                            lip.addColorStop(1,Qt.alpha("#b6a8bb",rearLip*.63));
                            ctx.beginPath();ctx.arc(0,0,d/2-1.35,0,Math.PI*2);
                            ctx.strokeStyle=lip;ctx.lineWidth=1.65;ctx.stroke();
                        }
                        ctx.restore();
                    }
                    function fitEngraving(ctx,label,size,radius,side,fit) {
                        let px=size;
                        const weight=side<0 ? "bold " : "";
                        const maxWidth=radius*1.13;
                        ctx.font=weight+px+"px sans-serif";
                        while (fit && px>7 && ctx.measureText(label).width>maxWidth) {
                            px--;
                            ctx.font=weight+px+"px sans-serif";
                        }
                        const glyphs=Array.from(label);
                        let clipped=false;
                        while (glyphs.length && ctx.measureText(glyphs.join("")+(clipped?"…":"")).width>maxWidth) {
                            glyphs.pop();
                            clipped=true;
                        }
                        if (clipped) glyphs.push("…");
                        return {glyphs,size:px};
                    }
                    function lensLabel(ctx,label,size,ink,center,radius,side,halo,fit=false) {
                        ctx.save();
                        const glyphs=fitEngraving(ctx,label,size,radius,side,fit).glyphs;
                        ctx.textAlign="left";
                        ctx.textBaseline="middle";
                        const advances=glyphs.map(glyph=>ctx.measureText(glyph).width);
                        let x=-advances.reduce((sum,advance)=>sum+advance,0)/2;
                        ctx.lineWidth=1.75;
                        ctx.strokeStyle="#210d29";
                        ctx.fillStyle=halo ? Qt.alpha(ink,.12) : ink;
                        if (halo) {
                            ctx.shadowColor=Qt.alpha(ink,.76);
                            ctx.shadowBlur=Math.max(4,radius*.10);
                        }
                        for (let i=0;i<glyphs.length;i++) {
                            const u=(x+advances[i]/2)/(radius*.57);
                            const y=center+side*radius*(.78-.10*u*u);
                            if (!halo) ctx.strokeText(glyphs[i],center+x,y);
                            ctx.fillText(glyphs[i],center+x,y);
                            x+=advances[i];
                        }
                        ctx.restore();
                    }
                    function glassDetailTicks(ctx,center,radius) {
                        ctx.save();
                        ctx.translate(center,center);
                        if (takeMenu.insideGlassFacesViewer) ctx.scale(1,-1);
                        ctx.rotate(takeMenu.lensAngle);
                        ctx.strokeStyle=Qt.alpha("#bdc7e4",.54);
                        ctx.lineWidth=Math.max(1,radius*.012);
                        for (let i=0;i<3;i++) {
                            const a=-.46+i*.045, end=radius*(i===0 ? .953 : .928);
                            ctx.beginPath();
                            ctx.moveTo(Math.cos(a)*radius*.87,Math.sin(a)*radius*.87);
                            ctx.lineTo(Math.cos(a)*end,Math.sin(a)*end);
                            ctx.stroke();
                        }
                        ctx.restore();
                    }
                    function glassDetailCenter(ctx,center) {
                        // This is an etched glass registration ring, not a
                        // second cap or an extra outer edge on either face.
                        const r=center*.27, y=center+takeReel.reelHubFaceOffset(center,false);
                        const down=takeMenu.menuHubPressed, hot=takeMenu.menuHubHovered;
                        const ink=reelHubFeedback.rimInk;
                        ctx.save();
                        if (down || hot) {
                            const reach=r+4.5, haze=ctx.createRadialGradient(center,y,r-1.5,center,y,reach);
                            haze.addColorStop(0,Qt.alpha(ink,0));
                            haze.addColorStop(.28,Qt.alpha(ink,down ? .43 : .34));
                            haze.addColorStop(1,Qt.alpha(ink,0));
                            ctx.beginPath();
                            ctx.arc(center,y,reach,0,Math.PI*2);
                            ctx.fillStyle=haze;
                            ctx.fill();
                        }
                        ctx.beginPath();
                        ctx.arc(center,y,r,0,Math.PI*2);
                        ctx.strokeStyle=Qt.alpha(ink,down ? .93 : hot ? .78 : .21);
                        ctx.lineWidth=1.1;
                        ctx.stroke();
                        ctx.restore();
                    }
                    function lensLabels(ctx,center,radius,halo) {
                        if (!halo) glassDetailTicks(ctx,center,radius);
                        // One engraving face: reverse it with the same
                        // carrier on both sides, but don't reverse its ink.
                        const reverse=deck.px7TapeRackView;
                        ctx.save();
                        ctx.translate(center,center);
                        if (takeMenu.insideGlassFacesViewer) ctx.scale(1,-1);
                        ctx.scale(1,takeMenu.carrierProjection);
                        ctx.translate(-center,-center);
                        takeMenu.applySurfacePose(ctx,center,takeMenu.glassProjection);
                        ctx.translate(center,center);
                        if (!reverse) ctx.rotate(takeMenu.lensAngle);
                        ctx.translate(-center,-center);
                        lensLabel(ctx,reverse ? tapeRackTitle.caption : takeCaptionInk.text,
                            takeCaptionInk.font.pixelSize,takeCaptionInk.color,center,radius,-1,halo,reverse);
                        if (!reverse)
                            lensLabel(ctx,takeTrashHint.text,takeTrashHint.font.pixelSize,takeTrashHint.color,center,radius,1,halo);
                        ctx.restore();
                    }
                    onPaint: {
                        const ctx = getContext("2d");
                        const center = width / 2;
                        const radius = takeReel.wellRadius;
                        ctx.reset();
                        if (center < 5 || takeMenu.hubRadius >= radius) return;
                        ctx.save();
                        ctx.beginPath();
                        ctx.arc(center,center,radius,0,Math.PI*2);
                        ctx.clip();
                        takeMenu.applySurfacePose(ctx,center,takeMenu.discProjection);
                        // At rest all layers share the spindle center.
                        // Equal Mini discs disappear behind their neighbor;
                        // the wider Data disc can show its real outer rim.
                        const exchange=deck.px7TopLanding?.disc ?? deck.px7TopHover?.disc ?? deck.px7TopSeat;
                        if (exchange) {
                            paintPhysicalBacking(ctx,exchange,center);
                            const d=exchange.diameter;
                            const lift=deck.px7TopLanding ? (1-deck.px7TopDepth)*4 : deck.px7TopHover ? 4 : 0;
                            if (isImageLoaded(exchange.artwork)) {
                                ctx.save();
                                ctx.translate(center,center-lift);
                                if (exchange === deck.px7TopSeat) {
                                    const playingFace = (exchange.kind === "take" || exchange.kind === "voice-o-graph-opus")
                                        && exchange.ref === takeMenu.takePort?.playbackTake;
                                    ctx.rotate(takeMenu.seatedHandAngle + (playingFace ? takeMenu.playbackAngle : 0));
                                }
                                ctx.drawImage(exchange.artwork,-d/2,-d/2,d,d);
                                if (exchange.number > 0) {
                                    ctx.fillStyle="#303d3d";
                                    ctx.font="italic " + Math.max(7,Math.round(d*.089)) + "px serif";
                                    ctx.textAlign="center";
                                    ctx.fillText(MediaFormats.takePrintLabel(exchange.number),0,d*(25/81));
                                }
                                ctx.restore();
                            }
                        } else if (!deck.px7TopEmpty || takeMenu.frontCartridge) {
                            const cy=takeMenu.discCenterY, entry=takeMenu.frontEntry;
                            const prior=takeMenu.departingEntry;
                            const travel=takeMenu.fullDiameter*.82, t=takeMenu.slide;
                            const returning=prior && t<1 && takeMenu.direction>0;
                            const base=returning ? prior : entry;
                            const sweeping=prior && t<1 ? (returning ? entry : prior) : "";
                            const bottom=takeMenu.physicalFloor;
                            if (bottom) {
                                // One fixed drawing of the real bottom disc. If
                                // it becomes the selected face, its wash eases
                                // rather than moving it out from under the stack.
                                const foreground=prior && t<1
                                    ? (entry===bottom ? t : prior===bottom ? 1-t : 0)
                                    : entry===bottom ? 1 : 0;
                                disc(ctx,bottom,center,cy,entry===bottom ? takeMenu.seatedDiscAngle : 0,
                                    .34-.26*foreground,.85-.65*foreground);
                            }
                            for (let i=1;i<takeMenu.backingStock.length;++i) {
                                const rear=takeMenu.backingStock[i];
                                if(rear!==base && rear!==sweeping)
                                    disc(ctx,rear,center,cy+Math.min(2.5,i*1.15),0,.41-i*.07,.60);
                            }
                            if (base!==bottom)
                                disc(ctx,base,center,cy,base===entry ? takeMenu.seatedDiscAngle : 0,
                                    base===entry ? .08 : .19,0);
                            if (sweeping && sweeping!==bottom) {
                                const lift=takeMenu.discDiameter*.10;
                                const q=returning ? 1-t : t;
                                disc(ctx,sweeping,center-travel*q,cy-lift*q,-.35*q,.08,0);
                            }
                        }
                        ctx.restore();
                        // Clear the cap and draw the spindle on the same
                        // projected carrier as the stacked media.
                        ctx.save();
                        takeMenu.applySurfacePose(ctx,center);
                        cutHub(ctx,center);
                        if (Math.abs(takeMenu.lidAngle) > .3) {
                            const seen=Math.min(1,Math.abs(takeMenu.lidAngle)/21);
                            ctx.save();
                            ctx.globalAlpha=seen;
                            const r=center*.136;
                            const pin=ctx.createLinearGradient(0,center-r,0,center+r);
                            pin.addColorStop(0,"#938b9c");
                            pin.addColorStop(.5,"#564b64");
                            pin.addColorStop(1,"#291f32");
                            ctx.beginPath();ctx.arc(center,center,r,0,Math.PI*2);
                            ctx.fillStyle=pin;ctx.fill();
                            ctx.strokeStyle="#21172b";ctx.lineWidth=1.35;ctx.stroke();
                            ctx.beginPath();ctx.arc(center,center,r*.35,0,Math.PI*2);
                            ctx.fillStyle="#160e20";ctx.fill();
                            ctx.restore();
                        }
                        ctx.restore();
                    }
                    function cutHub(ctx,center) {
                        ctx.beginPath();
                        ctx.arc(center,center,center*.27+.65,0,Math.PI*2);
                        ctx.globalCompositeOperation = "destination-out";
                        ctx.fill();
                        ctx.globalCompositeOperation = "source-over";
                    }
                    function paintGlass(ctx) {
                        const center=width/2, radius=takeReel.wellRadius;
                        ctx.reset();
                        if (center<5 || takeMenu.hubRadius>=radius) return;
                        ctx.save();
                        ctx.beginPath();
                        ctx.arc(center,center,radius,0,Math.PI*2);
                        ctx.clip();
                        lensLabels(ctx,center,radius,false);
                        // The glass highlights travel with the projected sheet,
                        // but its outer casing and recess stay fixed.
                        ctx.save();
                        takeMenu.applySurfacePose(ctx,center);
                        const glassView=takeMenu.insideGlassFacesViewer ? -1 : 1;
                        const domeX=center-radius*.37, domeY=center-radius*.47*glassView;
                        const dome=ctx.createRadialGradient(domeX,domeY,radius*.025,
                            domeX,domeY,radius*1.55);
                        dome.addColorStop(0,Qt.rgba(.75,.86,1,.37));
                        dome.addColorStop(.32,Qt.rgba(.63,.77,.96,.27));
                        dome.addColorStop(.56,Qt.rgba(.48,.63,.86,.105));
                        dome.addColorStop(.72,Qt.rgba(.28,.36,.64,.035));
                        dome.addColorStop(1,Qt.rgba(.047,.032,.10,.34));
                        ctx.fillStyle=dome;
                        ctx.fillRect(0,0,width,height);
                        if (takeMenu.insideGlassFacesViewer) {
                            // Inward glass reads as a shallow bowl: light
                            // rides the curved lower rim; the center well
                            // is smoked, not an opaque flat mirror.
                            const depth=Math.min(1,(takeMenu.lidOpenFraction-.5)*2);
                            const bowl=ctx.createRadialGradient(center,center-radius*.11,radius*.13,
                                center,center-radius*.11,radius*.98);
                            bowl.addColorStop(0,Qt.rgba(.035,.029,.086,.40*depth));
                            bowl.addColorStop(.65,Qt.rgba(.06,.059,.14,.31*depth));
                            bowl.addColorStop(.90,Qt.rgba(.64,.71,.88,.18*depth));
                            bowl.addColorStop(1,Qt.rgba(.13,.14,.24,.04*depth));
                            ctx.fillStyle=bowl;
                            ctx.fillRect(0,0,width,height);
                            ctx.beginPath();
                            ctx.arc(center,center,radius*.82,.17,Math.PI-.17);
                            ctx.strokeStyle=Qt.rgba(.75,.83,.99,.26*depth);
                            ctx.lineWidth=radius*.045;
                            ctx.stroke();
                        }

                        // Two reflected softboxes on the same curved surface.
                        // Feather in both directions, rather than drawing an
                        // opaque edge stripe that makes the cap read as metal.
                        ctx.restore();
                        function glassReflection(x,y,angle,longAxis,shortAxis,opacity) {
                            ctx.save();
                            const point=DomeTrackball.glassPoint(takeMenu.surfacePose,radius,x,y*glassView);
                            ctx.translate(center+point.x,center+point.y);
                            ctx.rotate(angle*glassView);
                            ctx.scale(radius*longAxis,radius*shortAxis);
                            const light=ctx.createRadialGradient(0,0,0,0,0,1);
                            light.addColorStop(0,Qt.rgba(.91,.96,1,opacity));
                            light.addColorStop(.32,Qt.rgba(.79,.89,1,opacity*.80));
                            light.addColorStop(.66,Qt.rgba(.64,.78,.99,opacity*.32));
                            light.addColorStop(1,Qt.rgba(.60,.76,.96,0));
                            ctx.fillStyle=light;
                            ctx.fillRect(-1,-1,2,2);
                            ctx.restore();
                        }
                        glassReflection(-.20,-.56,-.34,.75,.27,.48);
                        glassReflection(.30,-.65,.23,.39,.17,.25);
                        glassReflection(.53,.55,-.54,.42,.17,.36);

                        // The molded rim sits above a stepped inner wall.
                        // Let the existing top light cast into the well; the
                        // opposite edge only receives a faint reflected lip.
                        const wall=Math.min(11,Math.max(5,radius*.085));
                        const recess=ctx.createRadialGradient(center,center,radius-wall*1.45,
                            center,center,radius);
                        recess.addColorStop(0,"transparent");
                        recess.addColorStop(.50,Qt.rgba(.034,.018,.053,.13));
                        recess.addColorStop(.84,Qt.rgba(.034,.018,.053,.62));
                        recess.addColorStop(1,Qt.rgba(.025,.012,.04,.93));
                        ctx.fillStyle=recess;
                        ctx.fillRect(0,0,width,height);

                        const innerWall=ctx.createLinearGradient(0,center-radius*glassView,0,center+radius*glassView);
                        innerWall.addColorStop(0,Qt.rgba(.025,.014,.032,.89));
                        innerWall.addColorStop(.36,Qt.rgba(.032,.017,.047,.54));
                        innerWall.addColorStop(.68,Qt.rgba(.039,.025,.053,.16));
                        innerWall.addColorStop(1,Qt.rgba(.31,.25,.35,.25));
                        ctx.lineWidth=wall*.48;
                        ctx.strokeStyle=innerWall;
                        ctx.beginPath();
                        ctx.arc(center,center,radius-wall*.41,0,Math.PI*2);
                        ctx.stroke();

                        const ledge=ctx.createLinearGradient(0,center-radius*glassView,0,center+radius*glassView);
                        ledge.addColorStop(0,Qt.rgba(.045,.025,.075,.62));
                        ledge.addColorStop(.58,Qt.rgba(.09,.07,.115,.19));
                        ledge.addColorStop(1,Qt.rgba(.45,.38,.49,.41));
                        ctx.lineWidth=.8;
                        ctx.strokeStyle=ledge;
                        ctx.beginPath();
                        ctx.arc(center,center,radius-wall*.69,0,Math.PI*2);
                        ctx.stroke();
                        ctx.restore();
                        ctx.beginPath();
                        ctx.arc(center,center,radius,0,Math.PI*2);
                        const lensLit = frontDisc.pressed || frontDisc.containsMouse || lensCoast.running;
                        if (lensLit) {
                            ctx.strokeStyle = Qt.alpha(takeMenu.lensInk,.18);
                            ctx.lineWidth = 6;
                            ctx.stroke();
                            ctx.strokeStyle = Qt.alpha(takeMenu.lensInk,.34);
                            ctx.lineWidth = 3;
                            ctx.stroke();
                        }
                        ctx.strokeStyle = Qt.alpha(takeMenu.lensInk,lensLit ? .94 : .48);
                        ctx.lineWidth = 1;
                        ctx.stroke();
                        // Keep even the emitted halo inside the solid aperture.
                        ctx.save();
                        ctx.beginPath();
                        ctx.arc(center,center,radius,0,Math.PI*2);
                        ctx.clip();
                        lensLabels(ctx,center,radius,true);
                        ctx.restore();
                        // The reel cap owns its clearance. The separate
                        // reverse cap sits under the intact transmissive glass.
                        ctx.save();
                        takeMenu.applySurfacePose(ctx,center);
                        if (!deck.px7TapeRackView) cutHub(ctx,center);
                        glassDetailCenter(ctx,center);
                        ctx.restore();
                    }
                }
                // The old flat projection makes an upright glass lid
                // almost edge-on. Project the lens crown separately at
                // steep angles while keeping the actual hinge/rim fixed.
                Canvas {
                    id: domeProfile
                    objectName: "mediaDeckRecorderRaisedGlassProfile"
                    parent: takeMenu.counterLidOutside ? deck.contentItem : takeMenu
                    z: takeMenu.counterLidOutside ? 80 : 1
                    readonly property real headroom: takeMenu.counterLidOutside
                        ? Math.ceil(takeMenu.height)+6 : Math.ceil(Math.max(0,takeReel.y))
                    x: takeMenu.counterLidOutside ? takeMenu.counterLidOrigin.x : 0
                    y: (takeMenu.counterLidOutside ? takeMenu.counterLidOrigin.y : 0)-headroom
                    width: takeMenu.width
                    height: takeMenu.height+headroom
                    visible: Math.abs(takeMenu.lidAngle) > 36
                    onVisibleChanged: if (visible) requestPaint()
                    onWidthChanged: requestPaint()
                    onAvailableChanged: if (available) requestPaint()
                    onPaint: {
                        const ctx=getContext("2d"),c=width/2,r=c-5;
                        ctx.reset();
                        if (!visible || r<10) return;
                        const theta=Math.abs(takeMenu.lidAngle);
                        const blend=Math.min(1,Math.max(0,(theta-36)/29));
                        const crownZ=r*.215*Math.sin(theta*Math.PI/180)*blend;
                        if (crownZ<.2) return;
                        const center=hingedCover.mapToItem(domeProfile,c,c);
                        const free=hingedCover.mapToItem(domeProfile,c,c+r);
                        const hinged=hingedCover.mapToItem(domeProfile,c,c-r);
                        // The affine face and separately projected crown
                        // share the same hinge and free edge. Retain dome
                        // thickness when looking into the raised bowl.
                        const near=free.y>=hinged.y ? 1 : -1;
                        const lower=near===1 ? free : hinged;
                        const projectedRadius=Math.abs(free.y-hinged.y)/2;
                        const far=[], curved=[];
                        let floor=lower.y;
                        for (let i=0;i<=40;++i) {
                            const x=-1+i/20, span=Math.sqrt(Math.max(0,1-x*x));
                            const v=Math.min(span,projectedRadius/(2*crownZ));
                            const edge=hingedCover.mapToItem(domeProfile,c+x*r,c+near*span*r);
                            const ridge=hingedCover.mapToItem(domeProfile,c+x*r,c+near*v*r);
                            const y=Math.max(edge.y,ridge.y+crownZ*(span*span-v*v));
                            far.push(edge);
                            curved.push(Qt.point(ridge.x,y));
                            floor=Math.max(floor,y);
                        }
                        if (floor-lower.y<.4) return;
                        const glass=ctx.createLinearGradient(0,center.y,0,floor+1);
                        glass.addColorStop(0,Qt.rgba(.36,.47,.67,.10*blend));
                        glass.addColorStop(.55,Qt.rgba(.45,.55,.73,.34*blend));
                        glass.addColorStop(1,Qt.rgba(.16,.18,.30,.87*blend));
                        ctx.beginPath();ctx.moveTo(far[0].x,far[0].y);
                        for (const a of far) ctx.lineTo(a.x,a.y);
                        for(let i=curved.length-1;i>=0;--i)ctx.lineTo(curved[i].x,curved[i].y);
                        ctx.closePath();ctx.fillStyle=glass;ctx.fill();
                        const edgeTint=ctx.createLinearGradient(curved[0].x,0,curved[40].x,0);
                        edgeTint.addColorStop(0,Qt.rgba(.56,.69,.88,.12*blend));
                        edgeTint.addColorStop(.34,Qt.rgba(.75,.84,.98,.52*blend));
                        edgeTint.addColorStop(.72,Qt.rgba(.48,.63,.85,.28*blend));
                        edgeTint.addColorStop(1,Qt.rgba(.35,.45,.66,.1*blend));
                        ctx.beginPath();ctx.moveTo(curved[0].x,curved[0].y);
                        for (const a of curved)ctx.lineTo(a.x,a.y);
                        ctx.strokeStyle=edgeTint;ctx.lineWidth=1.3;ctx.stroke();
                    }
                }
                MediaDeckPx7DomeWaveform {
                    z: .1
                    anchors.horizontalCenter: parent.horizontalCenter
                    // In the exposed lower disc well, above the spindle.
                    // Geometry stays inside the circular chord, off the cap
                    // and independent of both lid transforms and hit masks.
                    y: takeMenu.height * .235
                    width: Math.min(takeMenu.width * .66, takeReel.wellRadius * 1.4)
                    height: takeMenu.height * .12
                    samples: sideRecorderCapture.domeWaveform
                    activeTrace: takeMenu.topHardwareReady && sideRecorderCapture.domeWaveformEnabled
                    traceInk: sideRecorderCapture.recording ? Colors.magenta : Colors.cyan
                }
                Item {
                    id: hingedCover
                    parent: takeMenu.counterLidOutside ? deck.contentItem : takeMenu
                    z: takeMenu.counterLidOutside ? 81 : 1
                    opacity: takeMenu.closeStackPending ? Math.min(1,takeReel.domeRise*2.1)
                        : .75 + .25*takeReel.domeRise
                    objectName: "mediaDeckRecorderHingedGlass"
                    x: takeMenu.counterLidOutside ? takeMenu.counterLidOrigin.x : 0
                    y: takeMenu.counterLidOutside ? takeMenu.counterLidOrigin.y : 0
                    width: takeMenu.width
                    height: takeMenu.height
                    transform: [
                        Scale {
                            origin.y: takeMenu.hingeY
                            yScale: takeMenu.lidProjectionY
                        },
                        Scale {
                            origin.x: hingedCover.width/2; origin.y: hingedCover.height/2
                            xScale: takeReel.enclosedDomeScale; yScale: xScale
                        },
                        Translate { y: takeReel.enclosedDomeDrop+takeMenu.lidOpenScreenDrop }
                    ]
                    Canvas {
                        id: glassSheet
                        objectName: "mediaDeckRecorderGlassSheet"
                        anchors.fill: parent
                        visible: !takeMenu.orbShowing
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onAvailableChanged: if (available) requestPaint()
                        onPaint: takeAnnulus.paintGlass(getContext("2d"))
                    }
                    Loader {
                        id: recorderMediaGlobe
                        anchors.fill: parent
                        active: takeMenu.orbPreviewEnabled
                        visible: takeMenu.orbShowing
                        enabled: takeMenu.orbSettingsMode && !orbReturn.running
                        sourceComponent: MediaDeckPx7MediaGlobe {
                            apertureRadius: takeReel.wellRadius
                            orientation: takeMenu.orbDisplayedRotation
                            outputMenu: outputPickerGeometry
                            outputMounted: recorderMediaGlobe.enabled && takeMenu.orbOutputMode
                                && !domeTrackball.rolling && !takeMenu.lidRaised
                            microphoneMenu: inputPickerGeometry
                            microphoneMounted: recorderMediaGlobe.enabled && takeMenu.orbMicMode
                                && !domeTrackball.rolling && !takeMenu.lidRaised && recorderTab.enabled
                            disc: deck.px7TopSeat ?? (deck.px7TopEmpty ? null : takeMenu.visibleTopReceipt)
                            backingDiscs: {
                                if (deck.px7TopSeat) return deck.px7SeatedDiscs.slice(0,-1);
                                if (deck.px7TopEmpty && !takeMenu.frontCartridge) return [];
                                return takeMenu.backingStock.filter(entry=>entry!==takeMenu.frontEntry)
                                    .map(entry=>{
                                        const example=takeMenu.exampleAt(entry);
                                        return {diameter:example || entry===takeMenu.dataStock ? takeMenu.fullDiameter
                                                : entry===takeMenu.voiceStock ? takeMenu.voiceDiameter : takeMenu.discDiameter,
                                            artwork:example ? takeMenu.exampleArt(example)
                                                : entry===takeMenu.dataStock ? takeAnnulus.dataBlank
                                                : entry===takeMenu.voiceStock ? takeAnnulus.voiceBlank : takeAnnulus.miniBlank};
                                    });
                            }
                            cartridge: {
                                const exact=takeMenu.frontCartridge;
                                if (!exact || deck.px7TopSeat) return null;
                                const size=takeMenu.cartridgeSize(exact);
                                return {artwork:takeMenu.cartridgeArtwork(exact),width:size.width,height:size.height,
                                    offset:takeMenu.cartridgeShelfOffset(size)};
                            }
                            cassette: deck.px7MagazineSelection
                            discTitle: takeCaptionInk.text
                            discHint: takeTrashHint.text
                            tapeTitle: tapeRackTitle.caption
                            glassInkSize: takeCaptionInk.font.pixelSize
                            glassInkColor: takeCaptionInk.color
                            capInk:reelHubFeedback.rimInk
                        }
                    }
                }
                Connections {
                    target: deck
                    function onPx7TapeRackViewChanged() { glassSheet.requestPaint(); }
                }
                Connections {
                    target: reelHubFeedback
                    function onRimInkChanged() { glassSheet.requestPaint(); }
                    function onHubHotChanged() { glassSheet.requestPaint(); }
                    function onHubDownChanged() { glassSheet.requestPaint(); }
                }
                    Item {
                        id: tapeRackAperture
                        anchors.fill: parent
                        visible: deck.px7TapeRackView && !takeMenu.orbShowing
                        layer.enabled: visible
                        layer.effect: DomeEffects.MultiEffect {
                            maskEnabled: true
                            maskSource: tapeRackMask
                        }
                        Item {
                            id: tapeRackMask
                            anchors.fill: parent
                            visible: false
                            layer.enabled: true
                            Rectangle {
                                anchors.centerIn: parent
                                width: takeReel.wellRadius*2
                                height: width
                                radius: width/2
                                color: "white"
                            }
                        }
                    Item {
                        id: tapeRack
                        objectName: "mediaDeckPx7TapeRack"
                        anchors.fill: parent
                        visible: deck.px7TapeRackView
                        enabled: !takeMenu.tapeRackTurning
                        transform: Matrix4x4 {
                            matrix: {
                                const m=takeMenu.surfaceProjection, x=tapeRack.width/2, y=tapeRack.height/2;
                                const projection=takeMenu.carrierProjection;
                                return Qt.matrix4x4(m.a,m.c,0,x+m.x-m.a*x-m.c*y,
                                    projection*m.b,projection*m.d,0,y+projection*(m.y-m.b*x-m.d*y),
                                    0,0,1,0, 0,0,0,1);
                            }
                        }
                        readonly property var selected: deck.px7MagazineSelection
                        readonly property var sideSpines: deck.px7MagazineTapes.filter(tape => tape!==selected)
                        MediaCassettePhysicalFace {
                            id: selectedRackCassette
                            objectName: "mediaDeckPx7RackSelectedCassette"
                            physicalCassette: tapeRack.selected
                            visible: !!physicalCassette
                            transformOrigin: Item.TopLeft
                            x: (parent.width-width*scale)/2
                            y: parent.height*.185
                            scale: width>0 ? parent.width*.45/width : 1
                        }
                        Rectangle {
                            width: selectedRackCassette.width*selectedRackCassette.scale+6
                            height: selectedRackCassette.height*selectedRackCassette.scale+6
                            // Selected cassette scales from its top-left, not its center.
                            x: selectedRackCassette.x-3
                            y: selectedRackCassette.y-3
                            visible: !!deck.px7PlaylistHover
                            color: "transparent"
                            border.color: Colors.cyan
                            radius: 3
                        }
                        Canvas {
                            id: reverseCap
                            objectName: "mediaDeckPx7TapeCarrierCap"
                            anchors.fill: parent
                            readonly property real phase: takeMenu.lensAngle
                            readonly property real rise: reelHubFeedback.hubFaceOffset
                            readonly property bool down: takeMenu.menuHubPressed
                            onPhaseChanged: requestPaint()
                            onRiseChanged: requestPaint()
                            onDownChanged: requestPaint()
                            onVisibleChanged: if (visible) requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onAvailableChanged: if (available) requestPaint()
                            onPaint: {
                                const ctx=getContext("2d");
                                ctx.reset();
                                if (width >= 15) takeReel.paintReelHub(ctx,width/2,phase,rise,down);
                            }
                        }
                        ListView {
                            id: tapeTrackList
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.height*.559
                            width: parent.width*.63
                            height: parent.height*.069
                            visible: !deck.px7PlaylistMessage
                            clip: true
                            model: deck.px7PlaylistRows
                            delegate: Text {
                                required property var modelData
                                width: ListView.view.width
                                height: Math.max(11,tapeRack.height*.061)
                                text: modelData.label+(modelData.available ? "" : " // UNAVAILABLE")
                                elide: Text.ElideRight
                                color: modelData.available ? Colors.cyan : "#c79caa"
                                font.pixelSize: Math.max(8,tapeRack.width*.047)
                            }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.height*.561
                            width: parent.width*.68
                            visible: !!tapeRack.selected && (!!deck.px7PlaylistMessage || deck.px7PlaylistRows.length===0)
                            text: deck.px7PlaylistMessage || (deck.px7PlaylistRows.length>0 ? "" : "DROP A SAVED WAV")
                            color: Colors.cyan
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            font.pixelSize: Math.max(8,parent.width*.046)
                        }
                        Row {
                            id: tapeSpineRow
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.height*.635
                            spacing: 3
                            Repeater {
                                model: tapeRack.sideSpines
                                delegate: ActionButton {
                                    required property var modelData
                                    width: Math.min(48,(tapeRack.width*.61-9)/Math.max(1,tapeRack.sideSpines.length))
                                    height: Math.max(12,Math.round(tapeRack.height*.075))
                                    label: modelData.label.length>8 ? modelData.label.slice(0,7)+"…" : modelData.label
                                    contentPadding: 0
                                    labelPixelSize: 8
                                    Accessible.name: "Show cassette "+modelData.label
                                    Accessible.role: Accessible.Button
                                    Accessible.onPressAction: deck.selectPx7MagazineTape(modelData.id)
                                    onLeftClicked: deck.selectPx7MagazineTape(modelData.id)
                                }
                            }
                        }
                        Item {
                            id: tapeRackTitle
                            objectName: "mediaDeckPx7RackCurvedTitle"
                            width: parent.width*.66
                            height: takeCaptionInk.font.pixelSize
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.height*.11
                            readonly property string caption: tapeRack.selected?.label ?? "NO CASSETTES STORED"
                            Accessible.role: Accessible.StaticText
                            Accessible.name: caption
                            onCaptionChanged: glassSheet.requestPaint()
                        }
                        ActionButton {
                            id: prepareLibraryCassette
                            objectName: "mediaDeckPx7PrepareLibraryCassette"
                            visible: deck.canPreparePx7LibraryTape()
                            width: parent.width*.52
                            height: Math.max(15,parent.height*.083)
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.height*.82
                            label: "LOAD LIBRARY TAPE"
                            labelPixelSize: Math.max(8,parent.width*.049)
                            contentPadding: 0
                            Accessible.role: Accessible.Button
                            Accessible.name: "Present verified current Library folder as a cassette to insert"
                            Accessible.onPressAction: deck.preparePx7LibraryTape()
                            onLeftClicked: deck.preparePx7LibraryTape()
                        }
                        WheelHandler {
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            // The orb owns wheel motion over its free glass
                            // on either face. Only the rack controls keep
                            // the old tape-selection wheel action.
                            blocking: !takeMenu.orbPreviewEnabled
                            onWheel: event => {
                                const at=domeTrackball.mapFromItem(tapeRack,point.position.x,point.position.y);
                                if (takeMenu.orbPreviewEnabled && !domeTrackball.rackControls(at)) {
                                    event.accepted=false;
                                    return;
                                }
                                event.accepted=deck.px7MagazineNext(event.angleDelta.y>0?-1:1);
                            }
                        }
                    }
                }
                // The carrier still has a thin edge at ninety degrees.
                // It stays behind the fixed dome and in front of the old
                // face; only the half-turn changes which side faces out.
                Rectangle {
                    objectName: "mediaDeckPx7RackCarrierSpine"
                    visible: takeMenu.tapeRackTurning && takeMenu.carrierProjection < .45
                    anchors.centerIn: parent
                    width: Math.max(0,parent.width*.87-2)
                    height: Math.max(1,4*(1-takeMenu.carrierProjection))
                    radius: height/2
                    opacity: Math.min(1,(.45-takeMenu.carrierProjection)*5)
                    color: "#3c3046"
                    border.color: "#6b5b75"
                }
                // Left/drag interactions still belong to their existing media
                // surfaces. Right/middle gestures belong to the closed glass,
                // with an exact visible disc taking priority over the carrier.
                MouseArea {
                    id: domeGestures
                    objectName: "mediaDeckRecorderDomeGestures"
                    parent: hingedCover
                    anchors.fill: parent
                    z: 1
                    enabled: (!takeMenu.orbShowing && !takeMenu.lidRaised && takeMenu.glassSettled
                        && !takeMenu.closeStackPending && !takeMenu.tapeReelBusy()) || pressed
                    acceptedButtons: Qt.RightButton | Qt.MiddleButton
                    property point start
                    property string pressedEntry: ""
                    property var pressedReceipt: null
                    property var pressedBrowseReceipt: null
                    property string pressedCartridge: ""
                    property bool startedOnDisc: false
                    property bool moved: false
                    function radial(point) { return Math.hypot(point.x-width/2, point.y-height/2); }
                    function onDisc() {
                        if (deck.px7TapeRackView) return false;
                        if (takeMenu.frontCartridge && !deck.px7TopSeat)
                            return takeMenu.cartridgeFaceHit(takeMenu.frontCartridge,start);
                        if (deck.px7TopEmpty) return false;
                        const disc=deck.px7TopSeat ?? takeMenu.visibleTopReceipt;
                        return !!disc && radial(start) <= disc.diameter/2;
                    }
                    containmentMask: QtObject {
                        function contains(point: point): bool {
                            const r=domeGestures.radial(point);
                            return r <= takeReel.wellRadius-.6;
                        }
                    }
                    onPressed: mouse => {
                        start=Qt.point(mouse.x,mouse.y);
                        moved=false;
                        startedOnDisc=onDisc();
                        pressedCartridge=startedOnDisc && !deck.px7TopSeat ? takeMenu.frontCartridge : "";
                        pressedReceipt=deck.px7TopSeat;
                        pressedBrowseReceipt=takeMenu.visibleTopReceipt;
                        pressedEntry=takeMenu.frontEntry;
                    }
                    onPositionChanged: mouse => {
                        if (pressed && Math.hypot(mouse.x-start.x,mouse.y-start.y)>5) moved=true;
                    }
                    onClicked: mouse => {
                        if (moved || !takeMenu.glassSettled || takeMenu.lidRaised || takeMenu.tapeReelBusy()) return;
                        if (mouse.button===Qt.MiddleButton) takeMenu.toggleLidFromCap();
                        else if (!startedOnDisc) takeMenu.rollCarrier();
                        else if (pressedCartridge) takeMenu.setOutCartridge(pressedCartridge);
                        else if (pressedReceipt) takeMenu.ejectSeatedExact(pressedReceipt);
                        else if (!deck.px7TopSeat) takeMenu.ejectFront(pressedEntry,pressedBrowseReceipt);
                    }
                }
                MouseArea {
                    id: domeTrackball
                    objectName: "mediaDeckRecorderDomeTrackball"
                    parent: hingedCover
                    anchors.fill: parent
                    z: 1.1
                    acceptedButtons: Qt.LeftButton
                    preventStealing: true
                    enabled: takeMenu.glassSettled && !takeMenu.closeStackPending
                        && !takeMenu.tapeReelBusy() && !orbReturn.running
                    property point origin
                    property point previous
                    property bool rolling: false
                    property bool orbGrab: false
                    function withinGlass(point) {
                        return Px7Orb.containsGlobePoint(point.x-width/2,point.y-height/2,
                            takeReel.wellRadius-.5);
                    }
                    function rackItemHit(item,point) {
                        if (!item.visible || !item.enabled || item.width<=0 || item.height<=0)
                            return false;
                        const hit=item.mapFromItem(domeTrackball,point.x,point.y);
                        return hit.x>=0 && hit.y>=0 && hit.x<item.width && hit.y<item.height;
                    }
                    function rackControls(point) {
                        if (takeMenu.orbSettingsMode) {
                            const menu=takeMenu.orbMicMode ? takeMenu.activeMicrophoneMenu : takeMenu.activeOutputMenu;
                            if (!menu || !menu.enabled) return false;
                            const at=menu.mapFromItem(domeTrackball,point.x,point.y);
                            return menu.controlAt(at);
                        }
                        if (!deck.px7TapeRackView) return false;
                        if (!takeMenu.orbPreviewEnabled)
                            return Math.abs(point.x-width/2)<width*.36 && point.y>height*.14;
                        // The cassette art and empty rack are valid grab
                        // surfaces. Protect only actual interactive targets.
                        return (tapeTrackList.count>0 && rackItemHit(tapeTrackList,point))
                            || (rackItemHit(tapeSpineRow,point)
                                && Array.from(tapeSpineRow.children).some(item=>rackItemHit(item,point)))
                            || rackItemHit(prepareLibraryCassette,point);
                    }
                    containmentMask: QtObject {
                        function contains(point: point): bool {
                            return domeTrackball.withinGlass(point) && !domeTrackball.rackControls(point);
                        }
                    }
                    onPressed: mouse => {
                        const at=Qt.point(mouse.x,mouse.y);
                        const disc=deck.px7TopSeat ?? takeMenu.visibleTopReceipt;
                        // A real top-disc grab always wins. Reserve no
                        // invisible expanded region beyond the actual rim.
                        if (!takeMenu.lidRaised && !takeMenu.orbSettingsMode && !deck.px7TapeRackView && !deck.px7TopEmpty
                                && disc && domeGestures.radial(at)<=disc.diameter/2) {
                            mouse.accepted=false;
                            return;
                        }
                        orbGrab=takeMenu.orbPreviewEnabled && !takeMenu.lidRaised
                            && !takeMenu.tapeRackTurning;
                        if (orbGrab) takeMenu.orbRotation=Px7Orb.faceHome(
                            takeMenu.orbSettingsMode ? takeMenu.orbRestFace : takeMenu.orbMediaFace);
                        takeMenu.beginSurfaceGrab();
                        origin=previous=at;
                        rolling=false;
                    }
                    onPositionChanged: mouse => {
                        if (!pressed) return;
                        const at=Qt.point(mouse.x,mouse.y);
                        if (!rolling && !DomeTrackball.legitimateDrag(origin.x,origin.y,at.x,at.y)) return;
                        rolling=true;
                        if (orbGrab) {
                            takeMenu.orbRotation=Px7Orb.rollMedia(takeMenu.orbRotation,
                                at.x-previous.x,at.y-previous.y,takeReel.wellRadius);
                            takeMenu.orbShowing=true;
                        } else takeMenu.rollSurface(previous,at);
                        previous=at;
                    }
                    function finishRoll(permitDetent) {
                        const maySwitch=permitDetent && rolling;
                        if (orbGrab && rolling) {
                            const allowed=maySwitch && !sideRecorderCapture.busy && !sideRecorderCapture.recording
                                && !sideRecorderCapture.capturedVoiceOGraphBlank;
                            const here=takeMenu.orbSettingsMode ? takeMenu.orbRestFace : takeMenu.orbMediaFace;
                            takeMenu.targetOrbFace(allowed
                                ? Px7Orb.nearestFace(takeMenu.orbRotation,here,true,true) : here);
                        } else if (!orbGrab) takeMenu.settleSurface(maySwitch);
                        orbGrab=false;
                        rolling=false;
                    }
                    onReleased: finishRoll(true)
                    onCanceled: finishRoll(false)
                    onWheel: wheel => {
                        const delta=wheel.pixelDelta.y!==0 ? wheel.pixelDelta.y*3 : wheel.angleDelta.y;
                        const receipt=deck.px7TopSeat;
                        if (receipt && !takeMenu.lidRaised && !takeMenu.orbSettingsMode
                                && Math.hypot(wheel.x-width/2,wheel.y-takeMenu.discCenterY)<=receipt.diameter/2
                                && deck.wheelSeatedPx7(takeMenu,receipt,wheel)) {
                            wheel.accepted=true;
                            return;
                        }
                        wheel.accepted=delta!==0;
                        if (wheel.accepted) takeMenu.wheelSurface(delta);
                    }
                }
                // Opening the lid moves the glass away from the well. While
                // playing we don't offer pickup, but the exposed disc still
                // accepts a wheel over its real face without grabbing clicks.
                MouseArea {
                    objectName: "mediaDeckPx7ExposedWheel"
                    readonly property var receipt: deck.px7TopSeat
                    width: receipt?.diameter ?? 0
                    height: width
                    x: takeMenu.width / 2 - width / 2
                    y: takeMenu.discCenterY - height / 2
                    z: .9
                    enabled: width > 0 && takeMenu.topHardwareReady
                        && !deck.px7TopLiftSurface?.mounted
                    acceptedButtons: Qt.NoButton
                    onWheel: wheel => {
                        wheel.accepted=DiscWheel.faceHit(wheel.x,wheel.y,width,height)
                            && deck.wheelSeatedPx7(takeMenu,receipt,wheel);
                    }
                }
                // Keep the same short-middle gesture reachable over the
                // well with the cover up, too. On compact layouts the
                // projected latch lands in a shallow strip by the top edge.
                MouseArea {
                    id: raisedDomeClose
                    objectName: "mediaDeckRecorderRaisedDomeClose"
                    anchors.fill: parent
                    enabled: takeMenu.lidRaised && takeMenu.glassSettled && !takeMenu.closeStackPending
                        && !takeMenu.tapeReelBusy()
                    acceptedButtons: Qt.MiddleButton
                    property point down
                    property bool moved: false
                    containmentMask: QtObject {
                        function contains(point: point): bool {
                            return Math.hypot(point.x-raisedDomeClose.width/2,
                                point.y-raisedDomeClose.height/2) <= takeReel.wellRadius;
                        }
                    }
                    onPressed: mouse => { down=Qt.point(mouse.x,mouse.y); moved=false; }
                    onPositionChanged: mouse => {
                        if (pressed && Math.hypot(mouse.x-down.x,mouse.y-down.y)>5) moved=true;
                    }
                    onClicked: if (!moved && enabled) takeMenu.toggleLidFromCap()
                }
                MouseArea {
                    id: frontDisc
                    objectName: "mediaDeckRecorderFrontDisc"
                    anchors.fill: parent
                    enabled: !takeMenu.tapeRackTurning && !deck.px7TapeRackView && !takeMenu.lidRaised && takeMenu.glassSettled
                        && !takeMenu.closeStackPending && !takeReel.presentationBusy && !deck.px7TopEmpty && !deck.px7TopSeat
                    hoverEnabled: true
                    preventStealing: true
                    acceptedButtons: Qt.LeftButton
                    activeFocusOnTab: !!takeMenu.frontTake && takeMenu.canBrowse
                    property string pressTake: ""
                    property point pressPoint
                    property real lastAngle: 0
                    property double lastTime: 0
                    property bool spun: false
                    readonly property string caption: takeMenu.caption(takeMenu.frontTake)
                    function radial(x,y) { return Math.hypot(x-width/2,y-height/2); }
                    function angle(x,y) { return Math.atan2(y-height/2,x-width/2); }
                    containmentMask: QtObject {
                        function contains(point: point): bool {
                            const r = frontDisc.radial(point.x,point.y);
                            return r > takeMenu.hubRadius && r <= takeMenu.fullDiameter/2 + 3;
                        }
                    }
                    onPressed: mouse => {
                        lensCoast.stop();
                        takeMenu.lensVelocity = 0;
                        pressTake = radial(mouse.x,mouse.y) <= takeMenu.discDiameter/2 ? takeMenu.frontTake : "";
                        pressPoint = Qt.point(mouse.x,mouse.y);
                        lastAngle = angle(mouse.x,mouse.y);
                        lastTime = Date.now();
                        spun = false;
                    }
                    onPositionChanged: mouse => {
                        if (!pressed) return;
                        const r = radial(mouse.x,mouse.y), now = Date.now();
                        if (r <= takeMenu.hubRadius) { lastTime = 0; return; }
                        const next = angle(mouse.x,mouse.y);
                        if (!spun && Math.hypot(mouse.x-pressPoint.x,mouse.y-pressPoint.y) < 6) return;
                        spun = true;
                        if (lastTime > 0) {
                            const raw = next-lastAngle;
                            const arc = Math.atan2(Math.sin(raw),Math.cos(raw));
                            takeMenu.lensHandOffset = (takeMenu.lensHandOffset+arc) % (2*Math.PI);
                            const speed = Math.max(-14,Math.min(14,arc*1000/Math.max(12,now-lastTime)));
                            takeMenu.lensVelocity = .4*takeMenu.lensVelocity+.6*speed;
                        }
                        lastAngle = next;
                        lastTime = now;
                    }
                    onReleased: mouse => {
                        if (spun) {
                            if (lastTime > 0 && Date.now()-lastTime < 110 && Math.abs(takeMenu.lensVelocity)>.30)
                                lensCoast.start();
                        } else if (radial(mouse.x,mouse.y)>takeMenu.hubRadius
                                   && radial(mouse.x,mouse.y)<=takeMenu.discDiameter/2) {
                            takeMenu.selectFront(pressTake);
                        }
                        pressTake = "";
                    }
                    onCanceled: { pressTake = ""; spun = false; takeMenu.lensVelocity = 0; }
                    Accessible.role: Accessible.Button
                    Accessible.name: takeMenu.frontTake ? "Load take " + caption : "Saved Takes glass"
                    Accessible.description: "Drag around the glass to turn it without moving the disc"
                    Accessible.onPressAction: takeMenu.selectFront(takeMenu.frontTake)
                    Keys.onReturnPressed: takeMenu.selectFront(takeMenu.frontTake)
                    Keys.onSpacePressed: takeMenu.selectFront(takeMenu.frontTake)
                }
                Column {
                    width: Math.floor(parent.width*.74)
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Math.floor(parent.height * .84)
                    spacing: 0
                    opacity: 0
                    Text {
                        id: takeCaptionInk
                        onTextChanged: glassSheet?.requestPaint()
                        width: parent.width
                        objectName: "mediaDeckRecorderTakeCaption"
                        text: deck.px7TopSeat ? (deck.px7TopSeat.kind === "take"
                            ? (sideRecorderCapture.savedTakeIdentities?.[deck.px7TopSeat.ref] === deck.px7TopSeat.identity
                                ? takeMenu.caption(deck.px7TopSeat.ref) : "SAVED TAKE")
                            : Px7DiscStack.seatedCaption(deck.px7TopSeat))
                            : takeMenu.frontTake ? takeMenu.caption(takeMenu.frontTake) : takeMenu.stockLabel
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        style: Text.Outline
                        styleColor: "#13091a"
                        color: Colors.cyan
                        font.pixelSize: Math.max(7,Math.min(11,Math.floor(takeMenu.width*.062)))
                        font.weight: Font.DemiBold
                    }
                    Text {
                        id: takeTrashHint
                        onTextChanged: glassSheet?.requestPaint()
                        onColorChanged: glassSheet?.requestPaint()
                        objectName: "mediaDeckRecorderTakeTrashHint"
                        width: parent.width
                        text: takeMenu.takePort?.canTrashBrowserSelection ? "STOP: TRASH SELECTED"
                            : ejectedTakeDisc.notice || desktopMedia.notice
                                || (Px7DiscStack.exampleFor(deck.px7TopSeat?.kind) ? "EXAMPLE / NO AUDIO"
                                    : takeMenu.exampleAt(takeMenu.frontEntry) && !deck.px7TopSeat
                                        ? "EXAMPLE / RIGHT-CLICK TO EJECT" : "") || (deck.px7TopSeat
                                ? deck.px7SeatedDiscs.length + (deck.px7SeatedDiscs.length === 1 ? " DISC SEATED" : " DISCS SEATED")
                                    + (deck.px7SeatedDiscs.length > 1 && !deck.px7TopIdle() ? " / STOP TO CYCLE" : "")
                                : sideRecorderCapture.trashStatus || (takeMenu.frontTake
                                ? (takeMenu.frontIndex+1) + "/" + takeMenu.newestFirst.length
                                    + (takeMenu.frontTake === String(takeMenu.takePort?.take || "") ? " LOADED" : " LOAD")
                                : takeMenu.frontEntry === takeMenu.voiceStock && !takeMenu.voiceFits ? "SIX-INCH DISC DOES NOT FIT THIS BAY"
                                : takeMenu.frontCartridge ? (takeMenu.canSetOutCartridge(takeMenu.frontCartridge)
                                    ? "RIGHT-CLICK TO SET OUT" : "CLEAR LOWER SLOT TO SET OUT")
                                : takeMenu.frontEntry ? "RIGHT-CLICK TO EJECT" : "NO DISCS IN THE STACK"))
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        style: Text.Outline
                        styleColor: "#13091a"
                        color: takeMenu.takePort?.canTrashBrowserSelection ? Colors.orange : "#d9cadf"
                        font.pixelSize: Math.max(6,Math.min(9,Math.floor(takeMenu.width*.049)))
                    }
                }
                RecorderLidCapPointer {
                    id: menuHub
                    lidOwner: takeMenu
                    objectName: "mediaDeckRecorderBackToReel"
                    parent: hingedCover
                    z: 2
                    enabled: ((!takeMenu.orbShowing || (takeMenu.orbSettingsMode && !orbReturn.running && !domeTrackball.rolling))
                        && !takeMenu.tapeRackTurning && !takeMenu.insideGlassFacesViewer && takeMenu.glassSettled
                        && !takeMenu.closeStackPending && !takeReel.presentationBusy) || pressed
                    width: takeMenu.width*.27
                    height: width
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: takeMenu.orbShowing ? 0 : takeMenu.surfaceProjection.x
                    anchors.verticalCenterOffset: takeMenu.orbShowing ? 0 : takeMenu.surfaceProjection.y*takeMenu.carrierProjection
                }
                RecorderLidCapPointer {
                    id: mirrorLatch
                    lidOwner: takeMenu
                    objectName: "mediaDeckRecorderMirrorLatch"
                    // For the full circle, map the same projected cap into
                    // the deck's upper paint space, not the clipped chassis.
                    parent: takeMenu.counterLidOutside ? deck.contentItem : moduleFace
                    z: takeMenu.counterLidOutside ? 83 : 3
                    visible: takeMenu.insideGlassFacesViewer || pressed
                    enabled: (visible && takeMenu.glassSettled && !takeMenu.closeStackPending
                        && !takeReel.presentationBusy) || pressed
                    readonly property rect projection: {
                        // Item map helpers do not observe changes in their
                        // transform automatically; sample actual geometry.
                        const pose=takeMenu.lidAngle+takeMenu.lidProjectionY+takeMenu.lidOpenScreenDrop+takeReel.x+takeReel.y
                            +takeReel.domeRise+menuHub.width+menuHub.x+menuHub.y
                            +takeMenu.counterLidOrigin.x+takeMenu.counterLidOrigin.y;
                        if (!Number.isFinite(pose)) return Qt.rect(0,0,0,0);
                        const r=menuHub.width/2;
                        const l=menuHub.mapToItem(mirrorLatch.parent,0,r), q=menuHub.mapToItem(mirrorLatch.parent,r*2,r);
                        const t=menuHub.mapToItem(mirrorLatch.parent,r,0), b=menuHub.mapToItem(mirrorLatch.parent,r,r*2);
                        return Qt.rect(Math.min(l.x,q.x),Math.min(t.y,b.y),Math.abs(q.x-l.x),Math.abs(t.y-b.y));
                    }
                    x: projection.x; y: projection.y
                    width: projection.width; height: projection.height
                }
            }
        }

        Canvas {
            id: pickerRing
            objectName: moduleFace.showsTransport ? "mediaDeckRecorderPickerAnnulus" : ""
            anchors.fill: takeReel
            visible: moduleFace.showsTransport && (deck.recorderInputPickerOpen || deck.recorderOutputPickerOpen)
            readonly property real hubRadius: width * 0.15 + 1
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            onAvailableChanged: if (available) requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const c = width / 2;
                if (c <= hubRadius + 4) return;
                ctx.beginPath();
                ctx.arc(c, c, c - 0.6, 0, Math.PI * 2);
                ctx.closePath();
                ctx.fillStyle = "#100617";
                ctx.fill();
                ctx.strokeStyle = "#7d6789";
                ctx.lineWidth = 1;
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(c, c, hubRadius, 0, Math.PI * 2);
                ctx.globalCompositeOperation = "destination-out";
                ctx.fill();
                ctx.globalCompositeOperation = "source-over";
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(c, c, c - 4, 0, Math.PI * 2);
                ctx.strokeStyle = Qt.alpha(Colors.cyan, 0.48);
                ctx.stroke();
            }
        }

        MouseArea {
            id: pickerHub
            objectName: moduleFace.showsTransport ? "mediaDeckRecorderBackFromPicker" : ""
            readonly property real radius: takeReel.width * 0.135
            width: radius * 2
            height: width
            anchors.centerIn: takeReel
            z: 1
            visible: pickerRing.visible
            enabled: visible && deck.recorderControlsReady
            containmentMask: QtObject {
                function contains(point: point): bool {
                    return Math.hypot(point.x - pickerHub.radius, point.y - pickerHub.radius) <= pickerHub.radius;
                }
            }
            hoverEnabled: enabled
            activeFocusOnTab: enabled
            Accessible.role: Accessible.Button
            Accessible.name: "Back to the PX-7 reel"
            Accessible.onPressAction: closePicker()
            Keys.onReturnPressed: closePicker()
            Keys.onEnterPressed: closePicker()
            Keys.onSpacePressed: closePicker()
            onClicked: closePicker()
            function closePicker() {
                deck.recorderInputPickerOpen = false;
                deck.recorderOutputPickerOpen = false;
            }
        }

        Loader {
            id: reelOutputScreen
            objectName: moduleFace.showsTransport ? "mediaDeckPx7RoundOutputScreen" : ""
            anchors.fill: takeReel
            active: moduleFace.showsTransport && deck.recorderOutputPickerOpen
            visible: active
            sourceComponent: outputPickerGeometry
        }
        Component {
            id: outputPickerGeometry
            Item {
                id: outputFace
                readonly property bool onOrb: !deck.recorderOutputPickerOpen
                readonly property real referenceSize: onOrb ? width : reelOutputScreen.width
                readonly property real hubClearance: onOrb ? height*.12 : pickerRing.hubRadius
                function finish() {
                    const menu=reelTakeScreen.item;
                    if (onOrb && menu?.orbOutputMode) menu.targetOrbFace(menu.orbMediaFace);
                    else deck.recorderOutputPickerOpen=false;
                }
                function controlAt(at) {
                    return [outputChoices,outputBack].some(row=>{
                        if (!row.visible || (row===outputChoices && !outputChoices.count)) return false;
                        const p=row.mapFromItem(outputFace,at.x,at.y);
                        return p.x>=0 && p.x<row.width && p.y>=0 && p.y<row.height;
                    });
                }
                Column {
                    y: Math.round(parent.height * (outputFace.onOrb ? .055 : .12))
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.floor(parent.width * (outputFace.onOrb ? .94 : .63))
                    height: Math.max(0, parent.height / 2 - outputFace.hubClearance - y - 2)
                    spacing: 2
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        id: outputTitle
                        text: "PX-7 OUTPUT"
                        color: Colors.cyan
                        font.pixelSize: Math.max(8, Math.min(13, Math.floor(outputFace.referenceSize * 0.063)))
                    }
                    ListView {
                        id: outputChoices
                        objectName: "mediaDeckPx7OutputChoices"
                        width: parent.width
                        height: Math.max(0, parent.height - outputTitle.height - parent.spacing)
                        clip: true
                        spacing: 2
                        boundsBehavior: Flickable.StopAtBounds
                        model: recorderControls.item?.playbackOutputChoices || []
                        delegate: Rectangle {
                            id: outputRow
                            required property var modelData
                            width: ListView.view ? ListView.view.width : 0
                            height: Math.max(outputFace.onOrb ? 13 : 16, Math.min(24, Math.floor(outputFace.referenceSize * 0.11)))
                            readonly property bool selected: deck.recorderOutputDeviceId === modelData.deviceId
                            radius: 2
                            color: selected ? "#492852" : outputClick.containsMouse ? "#362141" : "#211129"
                            border.color: selected ? Colors.cyan : "#574461"
                            activeFocusOnTab: true
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData.label
                            Accessible.onPressAction: deck.chooseRecorderOutput(modelData.deviceId)
                            Keys.onReturnPressed: deck.chooseRecorderOutput(modelData.deviceId)
                            Keys.onSpacePressed: deck.chooseRecorderOutput(modelData.deviceId)
                            Text {
                                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 4 }
                                text: (outputRow.selected ? "› " : "  ") + outputRow.modelData.label
                                color: outputRow.selected ? Colors.cyan : "#ded1e6"
                                elide: Text.ElideRight
                                font.pixelSize: Math.max(7, Math.min(11, Math.floor(outputFace.referenceSize * 0.053)))
                            }
                            MouseArea {
                                id: outputClick
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: deck.chooseRecorderOutput(outputRow.modelData.deviceId)
                            }
                        }
                    }
                }
                Text {
                    id: outputBack
                    objectName: "mediaDeckPx7OutputPickerBack"
                    width: Math.floor(parent.width * 0.62)
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Math.ceil(parent.height / 2 + outputFace.hubClearance + 4)
                    height: Math.max(14, paintedHeight + 2)
                    text: "‹ BACK"
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: Math.max(8, Math.min(11, Math.floor(outputFace.referenceSize * 0.053)))
                    color: Colors.cyan
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: "Close PX-7 output picker"
                    Accessible.onPressAction: outputFace.finish()
                    Keys.onReturnPressed: outputFace.finish()
                    Keys.onSpacePressed: outputFace.finish()
                    MouseArea {
                        anchors.fill: parent
                        onClicked: outputFace.finish()
                    }
                }
            }
        }

        Loader {
            id: reelInputScreen
            objectName: moduleFace.showsTransport ? "mediaDeckRecorderRoundInputScreen" : ""
            anchors.fill: takeReel
            active: moduleFace.showsTransport && deck.recorderInputPickerOpen
            visible: active
            sourceComponent: inputPickerGeometry
        }
        Component {
            id: inputPickerGeometry
            Item {
                function finish() {
                    const menu=reelTakeScreen.item;
                    if (menu?.orbMicMode) menu.targetOrbFace(menu.orbMediaFace);
                    else deck.recorderInputPickerOpen=false;
                }
                id: recorderInputFace
                readonly property bool onOrb: !deck.recorderInputPickerOpen
                readonly property bool liveView: onOrb && deck.recorderLiveMode
                readonly property alias liveControlsHost: microphoneLiveHost
                function controlAt(at) {
                    return (liveView ? [microphoneLiveHost,microphoneMode,microphoneBack]
                        : [inputRows.itemAt(0),inputRows.itemAt(1),inputRows.itemAt(2),inputBack,microphoneMode])
                        .some(row=>{
                            if (!row || !row.visible) return false;
                            const p=row.mapFromItem(recorderInputFace,at.x,at.y);
                            return p.x>=0 && p.x<row.width && p.y>=0 && p.y<row.height;
                        });
                }
                Item {
                    id: microphoneLiveHost
                    visible: recorderInputFace.liveView
                    width: parent.width*.89
                    height: parent.height*.56
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height*.24
                }
                ActionButton {
                    id: microphoneMode
                    visible: recorderInputFace.onOrb
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 0
                    width: parent.width*.65
                    height: Math.max(12,parent.height*.10)
                    label: recorderInputFace.liveView ? "LIVE" : "RECORD"
                    labelPixelSize: 8
                    available: recorderTab.enabled
                    Accessible.name: recorderInputFace.liveView
                        ? "Show record input" : "Show microphone live feed controls"
                    onTriggered: if (available) deck.recorderLiveMode = !deck.recorderLiveMode
                }
                ActionButton {
                    id: microphoneBack
                    visible: recorderInputFace.liveView
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height*.87
                    width: parent.width*.55
                    height: Math.max(12,parent.height*.10)
                    label: "BACK"
                    labelPixelSize: 8
                    onTriggered: recorderInputFace.finish()
                }
                Item {
                    id: inputChoices
                    visible: !recorderInputFace.liveView
                    width: Math.floor(parent.width * (deck.recorderInputPickerOpen ? .61 : .94))
                    height: parent.height
                    anchors.horizontalCenter: parent.horizontalCenter
                    readonly property int gap: 2
                    readonly property int titleTop: Math.floor(height * 0.11)
                    readonly property real referenceSize: deck.recorderInputPickerOpen ? reelInputScreen.width : parent.width
                    readonly property real hubClearance: deck.recorderInputPickerOpen ? pickerRing.hubRadius : height*.12
                    readonly property int belowHub: Math.ceil(height / 2 + hubClearance + 3)
                    readonly property int rowHeight: Math.max(9, Math.min(25, Math.floor(
                        (height / 2 - hubClearance - inputTitle.y - inputTitle.height - 3 * gap) / 2)))
                    Text {
                        width: parent.width
                        id: inputTitle
                        y: inputChoices.titleTop
                        text: "RECORD INPUT"
                        horizontalAlignment: Text.AlignHCenter
                        color: Colors.cyan
                        font.pixelSize: Math.max(8, Math.min(13, Math.floor(inputChoices.referenceSize * 0.063)))
                    }
                    Repeater {
                        id: inputRows
                        model: ["MICROPHONE", "HI-FI PLAYBACK", sideRecorderCapture.patchTicket ? "PATCH IN // READY" : "PATCH IN // NO SOURCE"]
                        delegate: Rectangle {
                            id: inputChoice
                            required property int index
                            required property string modelData
                            objectName: "mediaDeckRecorderInputChoice_" + index
                            width: inputChoices.width
                            height: inputChoices.rowHeight
                            y: index < 2
                                ? inputTitle.y + inputTitle.height + inputChoices.gap + index * (height + inputChoices.gap)
                                : inputChoices.belowHub
                            radius: 2
                            readonly property bool current: deck.recorderInputPosition === index
                            color: current ? "#492852" : inputClick.containsMouse ? "#362141" : "#211129"
                            border.color: current ? Colors.cyan : "#574461"
                            function choose() {
                                if (!recorderTab.enabled) return;
                                recorderTab.pick(index);
                                inputChoices.parent.finish();
                            }
                            activeFocusOnTab: recorderTab.enabled
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData
                            Accessible.onPressAction: choose()
                            Keys.onReturnPressed: choose()
                            Keys.onSpacePressed: choose()
                            Text {
                                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 4 }
                                text: (inputChoice.current ? "› " : "  ") + inputChoice.modelData
                                color: inputChoice.current ? Colors.cyan : "#ded1e6"
                                elide: Text.ElideRight
                                font.pixelSize: Math.max(7, Math.min(11, Math.floor(inputChoices.referenceSize * 0.053)))
                            }
                            MouseArea {
                                id: inputClick
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: recorderTab.enabled
                                onClicked: inputChoice.choose()
                            }
                        }
                    }
                    Text {
                        id: inputBack
                        objectName: "mediaDeckRecorderInputPickerBack"
                        y: inputChoices.belowHub + inputChoices.rowHeight + inputChoices.gap
                        width: parent.width
                        height: Math.max(16, paintedHeight + 3)
                        horizontalAlignment: Text.AlignHCenter
                        text: "‹ BACK"
                        color: Colors.cyan
                        font.pixelSize: Math.max(8, Math.min(11, Math.floor(inputChoices.referenceSize * 0.053)))
                        Accessible.role: Accessible.Button
                        Accessible.name: "Close memo input picker"
                        activeFocusOnTab: enabled
                        Accessible.onPressAction: inputChoices.parent.finish()
                        Keys.onReturnPressed: inputChoices.parent.finish()
                        Keys.onSpacePressed: inputChoices.parent.finish()
                        MouseArea {
                            anchors.fill: parent
                            onClicked: inputChoices.parent.finish()
                        }
                    }
                }
            }
        }

        // A held memo never borrows the main Record key or its stream.
        ActionButton {
            id: memoBadge
            objectName: moduleFace.showsTransport ? "mediaDeckRecorderMemoBadge" : ""
            visible: moduleFace.showsTransport
            width: Math.max(13, Math.min(22, Math.round(moduleFace.width * 0.083)))
            height: width
            x: moduleFace.width - width - 4
            y: Math.round(moduleFace.height * 0.21 - height / 2)
            property bool memoHeld: false
            property bool memoPointerHeld: false
            property bool physicalKeyHeld: false
            readonly property color orangeCap: Qt.tint(mixerFace.alloy, Qt.alpha(Colors.orange, 0.89))
            readonly property bool latched: deck.recorderMemoLatch
                && recorderControls.item?.recordPort?.memoActive === true
            readonly property bool capDown: pressed
            label: "M"
            labelPixelSize: Math.max(8, Math.round(width * 0.55))
            contentPadding: 0
            plasticMaterial: Object.assign({}, deckFrame.managedHeaderPlasticMaterial, {base: orangeCap})
            raisedUnavailableMoldedCap: true
            moldedStateRimOnly: deckFrame.managedHeaderPlasticStateRimOnly
            accentColor: Colors.orange
            idleForegroundColor: Colors.yellow
            hoverForegroundColor: Colors.yellow
            pressedForegroundColor: Colors.black
            selectedForegroundColor: Colors.yellow
            keyboardSelectedForegroundColor: Colors.yellow
            hoverBorderColor: Qt.alpha(deck.externalHoverOrange, 0.38)
            contentGlowEnabled: false
            ExternalHoverBleed {
                parent: memoBadge
                objectName: "mediaDeckMemoBadgeHoverBleed"
                corner: 2
                pressedPaint: memoBadge.memoPointerHeld || memoBadge.physicalKeyHeld
                visible: memoBadge.available && (memoBadge.hovered || pressedPaint)
            }
            idleContentGlowColor: Colors.orange
            hoverContentGlowColor: deck.externalHoverOrange
            pressedContentGlowColor: Colors.orange
            idleFillColor: orangeCap
            keyboardPressPaint: physicalKeyHeld || latched
            acceptedButtons: Qt.LeftButton
            available: memoHeld || latched || (recorderControls.item?.recordPort?.canMemo === true
                && !recorderControls.item.scrubbing)
            activeFocusOnTab: available
            Accessible.role: Accessible.Button
            Accessible.name: deck.recorderMemoLatch
                ? (latched ? "Stop and save microphone memo" : "Start microphone memo")
                : "Hold to record a microphone memo"
            function handlePhysical(down) {
                if (deck.recorderMemoLatch) return;
                if (down) {
                    if (!available || memoHeld) return;
                    memoHeld = true;
                    if (!recorderControls.item?.beginMemo()) memoHeld = false;
                } else if (memoHeld) {
                    memoHeld = false;
                    recorderControls.item?.endMemo();
                }
            }
            function toggleLatched() {
                if (!deck.recorderMemoLatch || !available) return;
                if (latched) recorderControls.item?.endMemo();
                else recorderControls.item?.beginMemo();
            }
            onPressStateChanged: down => {
                memoPointerHeld = down;
                handlePhysical(down);
            }
            onLeftClicked: toggleLatched()
            Accessible.onPressAction: toggleLatched()
            onActiveFocusChanged: if (!activeFocus && physicalKeyHeld) {
                physicalKeyHeld = false;
                handlePhysical(false);
            }
            Keys.onPressed: event => {
                if (![Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key) || !available)
                    return;
                if (!event.isAutoRepeat && !physicalKeyHeld) {
                    physicalKeyHeld = true;
                    handlePhysical(true);
                }
                event.accepted = true;
            }
            Keys.onReleased: event => {
                if (![Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key) || !physicalKeyHeld)
                    return;
                if (!event.isAutoRepeat) {
                    physicalKeyHeld = false;
                    handlePhysical(false);
                    toggleLatched();
                }
                event.accepted = true;
            }
        }

        ActionButton {
            id: cassetteEjectKey
            objectName: moduleFace.showsTransport ? "mediaDeckPx7CassetteEject" : ""
            visible: moduleFace.showsTransport
            width: memoBadge.width
            height: Math.max(12,Math.round(width*.72))
            x: memoBadge.x
            y: memoBadge.y+memoBadge.height+4
            label: "⏏"
            labelPixelSize: Math.max(9,Math.floor(width*.58))
            contentPadding: 0
            plasticMaterial: deckFrame.managedHeaderPlasticMaterial
            readonly property var ejectTarget: deck.px7PhysicalEjectTicket()
            property var pressedTarget: null
            available: !!ejectTarget
            Accessible.role: Accessible.Button
            Accessible.name: ejectTarget?.mode === "cassette"
                ? "Eject cassette " + ejectTarget.receipt.label
                : ejectTarget ? "Eject current CD" : "Eject"
            Accessible.onPressAction: deck.executePx7PhysicalEject(ejectTarget)
            onPressStateChanged: down => { if (down) pressedTarget = ejectTarget; }
            onLeftClicked: {
                const exact=pressedTarget;
                pressedTarget=null;
                deck.executePx7PhysicalEject(exact);
            }
        }

        Canvas {
            id: takeSkipSeat
            objectName: moduleFace.showsTransport ? "mediaDeckRecorderTakeSkipSeat" : ""
            visible: moduleFace.showsTransport
            readonly property int keyDiameter: Math.max(13, Math.min(24, Math.round(takeReel.width * 0.102)))
            readonly property real arm: takeReel.width / 2 + keyDiameter * 0.59
            readonly property int gapFromReel: 5
            function keyCenter(direction) {
                const angle = direction > 0 ? 0.68 : 0.97;
                const x = takeReel.x + takeReel.width / 2 + Math.cos(angle) * arm;
                const y = takeReel.y + takeReel.height / 2 + Math.sin(angle) * arm + gapFromReel;
                if (direction > 0) return Qt.point(x, y);
                // Include the full rotated seat, not just the circular minus cap.
                const clearance = Math.ceil(seatWidth * 0.72) + 6;
                const stopRight = recorderControls.item?.keyRowEnd ?? 3 * (Math.floor(recorderControls.width / 4) + 2);
                const stopEdge = recorderControls.x + stopRight;
                const gapCenter = (stopEdge + px7LevelMeters.x) / 2;
                return Qt.point(Math.min(gapCenter, moduleFace.width - clearance),
                    recorderControls.y - clearance + 4);
            }
            readonly property point upperCenter: keyCenter(1)
            readonly property point lowerCenter: keyCenter(-1)
            readonly property real seatWidth: keyDiameter + 8
            readonly property real seatLength: Math.hypot(lowerCenter.x-upperCenter.x, lowerCenter.y-upperCenter.y) + seatWidth
            readonly property real angle: Math.atan2(lowerCenter.y-upperCenter.y, lowerCenter.x-upperCenter.x) - Math.PI / 2
            width: Math.ceil(Math.abs(Math.cos(angle))*seatWidth + Math.abs(Math.sin(angle))*seatLength) + 2
            height: Math.ceil(Math.abs(Math.sin(angle))*seatWidth + Math.abs(Math.cos(angle))*seatLength) + 2
            x: (upperCenter.x + lowerCenter.x - width) / 2
            y: (upperCenter.y + lowerCenter.y - height) / 2
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onAngleChanged: requestPaint()
            onAvailableChanged: if (available) requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const w = seatWidth, h = seatLength;
                // Rotate the contour before rasterizing, not a painted
                // texture afterward. The bevel is one plane around both caps.
                ctx.save();
                ctx.translate(width / 2, height / 2);
                ctx.rotate(angle);
                ctx.translate(-w / 2, -h / 2);
                function outline(inset, cut) {
                    const r = w - inset, b = h - inset;
                    ctx.beginPath();
                    ctx.moveTo(inset + cut, inset);
                    ctx.lineTo(r - cut, inset);
                    ctx.lineTo(r, inset + cut);
                    ctx.lineTo(r, b - cut);
                    ctx.lineTo(r - cut, b);
                    ctx.lineTo(inset + cut, b);
                    ctx.lineTo(inset, b - cut);
                    ctx.lineTo(inset, inset + cut);
                    ctx.closePath();
                }
                const cut = w * 0.28;
                outline(0.7, cut);
                const bevel = ctx.createLinearGradient(0, 0, w, h * 0.70);
                bevel.addColorStop(0, "#1c1024");
                bevel.addColorStop(0.46, "#3e2e48");
                bevel.addColorStop(1, "#7e6c89");
                ctx.fillStyle = bevel;
                ctx.fill();
                outline(2.45, cut - 1.03);
                ctx.fillStyle = "#130a1a";
                ctx.fill();
                ctx.restore();
            }
        }

        Repeater {
            model: moduleFace.showsTransport ? [1, -1] : []
            DeckButton {
                id: takeSkip
                required property int modelData
                readonly property point seatCenter: modelData > 0 ? takeSkipSeat.upperCenter : takeSkipSeat.lowerCenter
                readonly property var browser: reelTakeScreen.active ? reelTakeScreen.item : null
                readonly property var seatedNext: browser?.seatedTarget(modelData) ?? null
                readonly property string targetTake: deck.px7TopSeat ? ""
                    : browser ? browser.browseTarget(modelData) : recorderControls.item?.skipTarget(modelData) || ""
                objectName: modelData > 0 ? "mediaDeckRecorderTakeNext" : "mediaDeckRecorderTakePrevious"
                x: Math.round(seatCenter.x - width / 2)
                y: Math.round(seatCenter.y - height / 2)
                width: takeSkipSeat.keyDiameter
                height: width
                available: !!seatedNext || targetTake !== ""
                enabled: available
                accessibleLabel: deck.px7TopSeat ? (modelData > 0 ? "Next seated PX-7 disc" : "Previous seated PX-7 disc")
                    : modelData > 0 ? "Newer PX-7 take" : "Older PX-7 take"
                pinActivation: true
                activationContext: available ? Object.freeze({
                    browser: browser, stack: seatedNext ? deck.px7SeatedDiscs : null,
                    from: seatedNext ? deck.px7TopSeat
                        : browser ? browser.frontEntry : String(recorderControls.item?.take || ""),
                    to: seatedNext || targetTake
                }) : null
                onContextTriggered: context => {
                    if (!context || context !== activationContext) return;
                    if (context.stack) context.browser.cycleSeated(modelData,context.stack,context.from,context.to);
                    else if (context.browser) context.browser.browse(modelData,context.from,context.to);
                    else recorderControls.item?.skipTake(modelData,context.to);
                }
                alternateFace: Component {
                    Item {
                        anchors.fill: parent
                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: "#110918"
                            border.color: "#65566e"
                        }
                        Rectangle {
                            id: skipCap
                            objectName: takeSkip.modelData > 0 ? "mediaDeckPx7PlusCap" : "mediaDeckPx7MinusCap"
                            x: 2
                            y: takeSkip.pressed ? 4 : 1
                            width: parent.width - 4
                            height: width
                            radius: width / 2
                            MediaDeckControlLight {
                                id: skipLight
                                available: takeSkip.available
                                hovered: takeSkip.hovered
                                held: takeSkip.pressed
                            }
                            readonly property color rimInk: skipLight.rim("#887892")
                            border.color: rimInk
                            gradient: Gradient {
                                GradientStop { position: 0; color: takeSkip.pressed ? "#8a7c94" : deck.recorderSkipCapLight }
                                GradientStop { position: 1; color: takeSkip.pressed ? "#51445b" : deck.recorderSkipCapShade }
                            }
                            ExternalHoverBleed {
                                corner: skipCap.radius
                                fillFace: false
                                hoverTint: Colors.yellow
                                pressedPaint: takeSkip.pressed
                                visible: skipLight.engaged
                            }
                            Canvas {
                                id: skipEngraving
                                anchors.fill: parent
                                readonly property bool held: takeSkip.pressed
                                readonly property bool plus: takeSkip.modelData > 0
                                readonly property color haloInk: held ? Colors.magenta
                                    : takeSkip.hovered ? deck.externalHoverOrange : "transparent"
                                readonly property color grooveInk: held ? Colors.black
                                    : takeSkip.available ? "#24172b" : "#54495e"
                                onHaloInkChanged: requestPaint()
                                onGrooveInkChanged: requestPaint()
                                onWidthChanged: requestPaint()
                                onAvailableChanged: if (available) requestPaint()

                                function trace(ctx, x, y, reach) {
                                    ctx.beginPath();
                                    ctx.moveTo(x - reach, y);
                                    ctx.lineTo(x + reach, y);
                                    if (plus) {
                                        ctx.moveTo(x, y - reach);
                                        ctx.lineTo(x, y + reach);
                                    }
                                }

                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.reset();
                                    const x = width / 2, y = height / 2;
                                    const reach = Math.max(2, width * 0.21);
                                    ctx.lineCap = "round";
                                    if (haloInk.a > 0) {
                                        trace(ctx, x, y, reach);
                                        ctx.strokeStyle = haloInk;
                                        ctx.lineWidth = 5;
                                        ctx.globalAlpha = 0.19;
                                        ctx.stroke();
                                        ctx.lineWidth = 3;
                                        ctx.globalAlpha = 0.74;
                                        ctx.stroke();
                                    } else {
                                        // Light catches the lower lip of the carved channel.
                                        trace(ctx, x, y + 0.65, reach);
                                        ctx.strokeStyle = "#b09eba";
                                        ctx.lineWidth = 1.4;
                                        ctx.globalAlpha = 0.65;
                                        ctx.stroke();
                                    }
                                    trace(ctx, x, y, reach);
                                    ctx.strokeStyle = grooveInk;
                                    ctx.lineWidth = 1.4;
                                    ctx.globalAlpha = 1;
                                    ctx.stroke();
                                }
                            }
                        }
                    }
                }
            }
        }

        // The fixed front grille is the Record Source control, not an output.
        Canvas {
            id: recorderGrille
            objectName: moduleFace.showsTransport ? "mediaDeckRecorderMicrophoneGrille" : ""
            visible: moduleFace.showsTransport
            // Keep the physical mic in front when a round menu covers this edge.
            z: Math.max(reelTakeScreen.z, reelInputScreen.z, reelOutputScreen.z) + 1
            width: Math.max(16, Math.min(31, Math.round(moduleFace.width * 0.108)))
            height: width
            x: Math.round(Math.min(moduleFace.width * .20,
                moduleFace.width * .12 + Math.min(8, moduleFace.width * .039)) - width / 2)
            y: Math.round(moduleFace.height * 0.69 - height / 2)
            readonly property bool inset: recorderMicPicker.pressed
            readonly property bool engaged: inset || deck.recorderInputPickerOpen
            readonly property bool hovering: recorderMicPicker.enabled && recorderMicPicker.containsMouse
            readonly property bool signalReady: liveMic.micReady
            readonly property bool signalActive: liveMic.micActive
            readonly property bool readyHashActive: signalReady && !signalActive && !engaged && !hovering
            readonly property bool lit: engaged || hovering || signalReady
            readonly property color ink: engaged ? Colors.magenta : hovering ? Colors.orange : Colors.green
            readonly property color raisedFace: engaged
                ? Qt.tint("#3b2d42", Qt.alpha(Colors.magenta, .08)) : "#3b2d42"
            readonly property color face: inset ? Qt.darker(raisedFace, 1.22) : raisedFace
            onWidthChanged: requestPaint()
            onInkChanged: requestPaint()
            onLitChanged: requestPaint()
            onSignalActiveChanged: requestPaint()
            onFaceChanged: requestPaint()
            onInsetChanged: requestPaint()
            onAvailableChanged: if (available) requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const r = width / 2;
                const center = r + (inset ? 1.25 : 0);
                const litRadius = r - (inset ? 2.2 : 1.75);
                function circle(x, y, radius) {
                    ctx.beginPath();
                    ctx.arc(x, y, radius, 0, Math.PI * 2);
                }

                // The shell seat remains fixed; the grille drops deeper into it.
                const lip = ctx.createLinearGradient(0, 0, 0, height);
                lip.addColorStop(0, "#100616");
                lip.addColorStop(1, "#5e4a69");
                circle(r, r, r - 0.5);
                ctx.fillStyle = lip;
                ctx.fill();

                circle(r, center, litRadius);
                ctx.fillStyle = face;
                ctx.fill();

                // The unlit grille has only its material and recessed pinholes.
                if (lit) {
                    const spill = ctx.createRadialGradient(r, center, litRadius - 2.5,
                                                           r, center, litRadius + 1.4);
                    spill.addColorStop(0, Qt.alpha(ink, 0));
                    spill.addColorStop(0.65, Qt.alpha(ink, inset ? 0.39 : !engaged && !hovering ? 0.24 : 0.38));
                    spill.addColorStop(1, Qt.alpha(ink, 0));
                    circle(r, center, litRadius + 1.4);
                    ctx.fillStyle = spill;
                    ctx.fill();
                    circle(r, center, litRadius);
                    ctx.strokeStyle = Qt.alpha(ink, inset ? 0.90 : !engaged && !hovering ? 0.55 : 0.78);
                    ctx.lineWidth = 0.85;
                    ctx.stroke();
                }

                if (signalActive) {
                    const activeHalo = ctx.createRadialGradient(r, center, Math.max(0, litRadius - 3.8),
                                                                 r, center, litRadius + 2.4);
                    activeHalo.addColorStop(0, "transparent");
                    activeHalo.addColorStop(0.63, Qt.alpha(Colors.omnitrix, .70));
                    activeHalo.addColorStop(1, "transparent");
                    circle(r, center, litRadius + 2.4);
                    ctx.fillStyle = activeHalo;
                    ctx.fill();
                }

                const pitch = Math.max(2.4, width / 6.8);
                const hole = Math.max(0.55, width * 0.036);
                let row = 0;
                for (let y = -pitch * 3; y <= pitch * 3; y += pitch, ++row) {
                    for (let x = -pitch * 3 + (row % 2) * pitch / 2; x <= pitch * 3; x += pitch) {
                        if (Math.hypot(x, y) > litRadius - 1.1) continue;
                        // Leave each pinhole hollow, catching light only on its lip.
                        circle(r + x, center + y + 0.48, hole + 0.22);
                        ctx.fillStyle = lit ? Qt.alpha(ink, inset ? 0.74 : 0.85) : "#58485f";
                        ctx.fill();
                        circle(r + x, center + y, hole);
                        ctx.fillStyle = "#100713";
                        ctx.fill();
                    }
                }
            }
        }

        // Sample only the ready rim, not the metal face or pinholes.
        Loader {
            id: readyMicHash
            objectName: moduleFace.showsTransport ? "mediaDeckPx7MicReadyHash" : ""
            active: recorderGrille.visible && recorderGrille.readyHashActive
            visible: active
            anchors.fill: recorderGrille
            z: recorderGrille.z
            sourceComponent: Item {
                Canvas {
                    id: readyMicInk
                    anchors.fill: parent
                    onAvailableChanged: if (available) requestPaint()
                    onWidthChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        const r = width / 2;
                        if (r < 3) return;
                        ctx.beginPath();
                        ctx.arc(r, height / 2, r - 1.75, 0, Math.PI * 2);
                        ctx.lineWidth = 0.7;
                        ctx.strokeStyle = Qt.alpha(Colors.green, .24);
                        ctx.stroke();
                    }
                }
                TextHashGlow {
                    objectName: "mediaDeckPx7MicReadyHashEffect"
                    safeSource: readyMicInk
                    foregroundColor: Colors.green
                    preferredGlowColor: Colors.green
                    radius: 2.7
                    samples: 5
                    opacity: 0.38
                }
            }
        }

        GohuText {
            visible: recorderGrille.visible
            z: recorderGrille.z
            anchors.top: recorderGrille.bottom
            anchors.topMargin: 2
            anchors.horizontalCenter: recorderGrille.horizontalCenter
            text: "MIC"
            color: "#ac9db2"
            font.pixelSize: 8
        }

        MouseArea {
            id: recorderMicPicker
            anchors.fill: recorderGrille
            objectName: moduleFace.showsTransport ? "mediaDeckRecorderMicPickerButton" : ""
            visible: recorderGrille.visible
            z: recorderGrille.z
            enabled: deck.recorderControlsReady
                && ((recorderTab.enabled && !moduleFace.takeTransport?.scrubbing)
                    || deck.recorderInputPickerOpen)
            hoverEnabled: enabled
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            activeFocusOnTab: enabled
            Accessible.role: Accessible.Button
            Accessible.name: "PX-7 microphone: choose the Record source"
            Accessible.description: recorderGrille.signalActive ? "Microphone in use"
                : recorderGrille.signalReady ? "Microphone available" : "No verified microphone signal"
            Accessible.onPressAction: openRecordSource()
            Keys.onReturnPressed: openRecordSource()
            Keys.onEnterPressed: openRecordSource()
            Keys.onSpacePressed: openRecordSource()
            onClicked: openRecordSource()

            function openRecordSource() {
                if (!enabled) return;
                if (deck.recorderOrbFeature) {
                    deck.requestRecorderOrbInput();
                    return;
                }
                deck.recorderTakeBrowserOpen = false;
                deck.recorderOutputPickerOpen = false;
                deck.recorderInputPickerOpen = !deck.recorderInputPickerOpen;
            }
        }

        Item {
            id: px7LevelMeters
            objectName: moduleFace.showsTransport ? "mediaDeckPx7StereoMeters" : ""
            visible: moduleFace.showsTransport
            // The fourth piano slot has no key. Keep the meters in that
            // clear column instead of hiding them when the space above folds.
            readonly property real keysRight: 3 * (Math.floor(recorderControls.width / 4) + 2)
            width: Math.min(29, Math.max(1, parent.width - keysRight - 8))
            readonly property real meterBottom: recorderControls.y + recorderControls.height - 13
            readonly property real minusClearance: Math.max(takeSkipSeat.y + takeSkipSeat.height,
                takeSkipSeat.lowerCenter.y + takeSkipSeat.keyDiameter / 2)
            height: Math.max(0, meterBottom - y)
            x: Math.round((keysRight + parent.width - width) / 2)
            y: Math.ceil(minusClearance) + 4
            readonly property int segmentCount: Math.max(9, Math.min(32, Math.round(height / 5)))
            readonly property real pitch: height / segmentCount
            readonly property real channelSpacing: Math.max(0, Math.min(width - 7, width / 3 + 6))
            Accessible.name: "PX-7 left and right audio peaks"

            function litSegments(peak) {
                if (!Number.isFinite(peak) || peak <= 0) return 0;
                return Math.round(segmentCount * Math.max(0, Math.min(1, (42 + 20 * Math.log10(peak)) / 42)));
            }
            Repeater {
                model: 2
                Item {
                    id: meterChannel
                    required property int index
                    readonly property real peak: index === 0 ? sideRecorderCapture.meterLeft : sideRecorderCapture.meterRight
                    readonly property int lit: px7LevelMeters.litSegments(peak)
                    objectName: index === 0 ? "mediaDeckPx7LeftMeterFill" : "mediaDeckPx7RightMeterFill"
                    x: Math.round((px7LevelMeters.width - width) / 2
                        + (index === 0 ? -1 : 1) * px7LevelMeters.channelSpacing / 2)
                    width: Math.min(5, Math.max(3, Math.floor(px7LevelMeters.width / 5)))
                    height: parent.height

                    function segmentBox(index) {
                        const bottom = Math.round(height - index * px7LevelMeters.pitch);
                        const top = Math.round(height - (index + 1) * px7LevelMeters.pitch) + 1;
                        return Qt.rect(0, top, width, Math.max(1, bottom - top - 1));
                    }

                    // Each channel is a separate cut into the chassis.
                    Rectangle {
                        objectName: meterChannel.index === 0
                            ? "mediaDeckPx7LeftMeterCut" : "mediaDeckPx7RightMeterCut"
                        anchors.fill: parent
                        anchors.leftMargin: -1
                        anchors.rightMargin: -1
                        anchors.topMargin: -2
                        anchors.bottomMargin: -2
                        radius: 1.5
                        color: "#695772"
                        Rectangle {
                            anchors.fill: parent
                            anchors.leftMargin: 1
                            anchors.topMargin: 1
                            anchors.rightMargin: 0.5
                            anchors.bottomMargin: 1
                            radius: 0.8
                            color: "#160a1c"
                        }
                        Rectangle {
                            anchors { top: parent.top; left: parent.left; right: parent.right }
                            anchors.margins: 1
                            height: 1
                            color: "#0e0513"
                        }
                    }
                    MediaDeckMeterHash {
                        id: segmentHash
                        objectName: "mediaDeckPx7PeakHashLayer"
                        anchors.fill: meterChannel
                        z: 1
                        segmentCount: px7LevelMeters.segmentCount
                        litCount: meterChannel.lit
                        signalVisible: sideRecorderCapture.panelOpen
                        segmentBox: index => meterChannel.segmentBox(index)
                    }

                    Repeater {
                        model: px7LevelMeters.segmentCount
                        Rectangle {
                            required property int index
                            objectName: "mediaDeckPx7MeterSegment_" + index
                            readonly property bool lit: index < meterChannel.lit
                            readonly property rect box: meterChannel.segmentBox(index)
                            z: 2
                            x: box.x
                            y: box.y
                            width: box.width
                            height: box.height
                            radius: 0.5
                            color: !lit ? "#302239" : segmentHash.inkFor(index)
                            Rectangle {
                                anchors { left: parent.left; right: parent.right; top: parent.top }
                                height: 1
                                color: "#180d20"
                                opacity: parent.lit ? 0.26 : 0.78
                            }
                        }
                    }
                }
            }
            Rectangle {
                objectName: "mediaDeckPx7MeterCrossLine"
                // Keep the extended ends, but register the groove to the
                // first LED division at or below the original reference.
                readonly property real leftEnd: Math.max(px7LevelMeters.keysRight + 1,
                    px7LevelMeters.x - 6)
                readonly property real rightEnd: Math.min(moduleFace.width - 4,
                    px7LevelMeters.x + px7LevelMeters.width + 6)
                x: leftEnd - px7LevelMeters.x
                readonly property int divisionFromTop: Math.ceil(px7LevelMeters.segmentCount * 2 / 9)
                y: Math.round(divisionFromTop * px7LevelMeters.pitch)
                width: Math.max(0, rightEnd - leftEnd)
                z: -1
                height: 2
                gradient: Gradient {
                    GradientStop { position: 0; color: "#180d20" }
                    GradientStop { position: 1; color: "#695772" }
                }
            }
        }

        Loader {
            id: recorderPiano
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 2 }
            height: deck.recorderTransportHeight
            active: moduleFace.showsTransport
            sourceComponent: MediaDeckRecorderPianoRow {
                transport: recorderControls.item
                miniDisc: px7MiniDisc
                specialMediaConflict: deck.px7SpecialMediaConflict
                capColor: mixerFace.alloy
                panelFaceHeight: moduleFace.height
            }
        }

        Loader {
            id: recorderControls
            anchors.fill: recorderPiano
            // Tucking the face does not destroy the existing take or player.
            // The native face continues owning the same player while Hi-Fi is closed.
            active: moduleFace.showsTransport && (deck.rightSidePanelCanOpen || deck.px7Detached)
            asynchronous: true
            sourceComponent: MediaDeckRecorderTransport {
                id: takeControls
                objectName: "mediaDeckSideRecorder"
                panelOpen: deck.rightSidePanelCanOpen || deck.px7Detached
                faceOpen: deck.rightSidePanelOpen
                pianoOwner: recorderPiano.item
                takeBrowserOpen: deck.recorderTakeBrowserOpen && !deck.recorderInputPickerOpen && !deck.recorderOutputPickerOpen
                requestedOutputId: deck.recorderOutputDeviceId
                socketOutputRequired: receiverReplayPatch.requiresSocket
                socketOutputId: receiverReplayPatch.resolvedDeviceId
                socketPatchAttached: receiverReplayPatch.attached
                mixerGainPercent: deck.recorderMixerGain
                mixerMuted: deck.recorderMixerMuted
                onMixerGainRequested: percent => deck.recorderMixerGain = percent
                onMixerMuteRequested: muted => deck.recorderMixerMuted = muted
                recordPort: sideRecorderCapture
                physicalTop: deck.px7TopSeat
                voiceDiscMode: deck.px7VoiceDiscMode
                specialMediaConflict: deck.px7SpecialMediaConflict
                voiceRecordClaim: deck.px7VoiceRecordClaim
                // Changing the face of the dome never changes the seated
                // disc or interrupts previously approved local playback.
                voicePlaybackReceipt: deck.px7TopSeat===deck.px7VoiceRecordedDisc
                    && Math.abs((deck.px7TopSeat?.diameter || 0)-deck.px7VoiceDiameter)<.6
                    ? deck.px7VoiceRecordedDisc : null
                material: deck.plasticMaterial
                capColor: mixerFace.alloy
                panelFaceHeight: moduleFace.height
            }
        }
    }

    // The Hi-Fi sidewall casts across the caps from the right. Keep this
    // on the face, separate from the existing shadow cast by each cap.
    // Molded rim finish shared with the PX-7 mode switch, independent of glow.
    readonly property color sideKeyMoldedRim: "#776382"

    component SidecarOpenerFaceShadow: Canvas {
        anchors.fill: parent
        required property real seamX
        required property real corner
        onSeamXChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onAvailableChanged: if (available) requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            if (width < 2 || height < 2) return;
            const edge = Math.max(2, Math.min(width, seamX + 1));
            const shade = ctx.createLinearGradient(edge - 8, 0, edge, 0);
            shade.addColorStop(0, "transparent");
            shade.addColorStop(0.45, Qt.rgba(0.045, 0.023, 0.063, 0.13));
            shade.addColorStop(0.78, Qt.rgba(0.037, 0.019, 0.055, 0.45));
            shade.addColorStop(1, Qt.rgba(0.027, 0.012, 0.041, 0.74));
            ctx.beginPath();
            ctx.roundedRect(0.5, 0.5, width - 1, height - 1, corner, corner);
            ctx.fillStyle = shade;
            ctx.fill();
        }
    }

    // A latched-open key retains its physical travel. Yellow is molded
    // into the plastic; only the seam and notch emit magenta.
    Component {
        id: closeTopTabArt
        Item {
            id: tab
            readonly property bool actionHovered: !!parent?.actionHovered
            readonly property bool actionPressed: !!parent?.actionPressed
            Item {
                width: tab.height
                height: Math.min(38, tab.width)
                anchors.centerIn: parent
                rotation: 90
                Item {
                    id: openerState
                    anchors.fill: parent
                    readonly property bool pressed: tab.actionPressed
                    readonly property bool containsMouse: tab.actionHovered
                    readonly property bool capInset: pressed
                }
                SidecarOpenerCap {
                    opener: openerState
                    faceId: "mediaDeckTopCloseOpener"
                    overhang: deck.closeTopTabDepth
                    travelInset: 4
                    latched: false
                    powerCloseStyle: true
                }
            }
        }
    }

    component SidecarOpenerCap: Rectangle {
        id: cap
        required property Item opener
        required property string faceId
        required property real overhang
        required property bool latched
        property bool bottomMounted: false
        property bool powerCloseStyle: false
        property real travelInset: 5
        readonly property bool openInk: opener.enabled && (opener.pressed || latched)
        readonly property bool hoverAccent: opener.enabled && opener.containsMouse && !opener.pressed
        width: bottomMounted ? opener.height + 4 : opener.width
        height: bottomMounted ? opener.width : opener.height
        x: opener.capInset ? Math.min(travelInset, overhang) : 0
        radius: 3
        // Use the same semantic red blend as ActionButton mediaBackCapFill.
        // Keep the separate top-tab material gradient and mechanical behavior.
        readonly property color powerCloseBase: Qt.tint(deck.housingMaterial.base, Qt.alpha(Colors.red, .89))
        color: powerCloseStyle ? (openInk ? Colors.black : powerCloseBase)
            : openInk ? deck.heldOpenerYellow(deck.recorderPlatterMid, .88) : deck.recorderPlatterMid
        border.color: powerCloseStyle && (openInk || hoverAccent) ? Qt.alpha(Colors.red, .68)
            : openInk ? Qt.tint(deck.sideKeyMoldedRim, Qt.alpha(Colors.magenta, .78)) : deck.sideKeyMoldedRim
        gradient: Gradient {
            GradientStop {
                position: 0
                color: cap.powerCloseStyle ? (cap.openInk ? Colors.black : Qt.lighter(cap.powerCloseBase, 1.15))
                    : cap.openInk ? deck.heldOpenerYellow(deck.recorderPlatterLight, .85)
                                   : deck.recorderPlatterLight
            }
            GradientStop { position: .55; color: cap.color }
            GradientStop {
                position: 1
                color: cap.powerCloseStyle ? (cap.openInk ? Colors.black : Qt.darker(cap.powerCloseBase, 1.35))
                    : cap.openInk ? deck.heldOpenerYellow(deck.recorderPlatterShade, .70)
                                   : deck.recorderPlatterShade
            }
        }
        ExternalContactShadow {
            objectName: cap.faceId + "ContactShadow"
            corner: cap.radius
            offsetX: .65
            offsetY: 1.6
            opacity: .58
        }
        ExternalHoverBleed {
            objectName: cap.faceId + "HoverBleed"
            corner: cap.radius
            pressedPaint: cap.openInk || cap.opener.pressed
            fillFace: !cap.powerCloseStyle && !cap.openInk
            hoverTint: cap.powerCloseStyle ? Colors.red : deck.externalHoverOrange
            pressTint: cap.powerCloseStyle ? Colors.red : Colors.magenta
            opacity: cap.powerCloseStyle ? .8 : cap.openInk ? .42 : 1
            visible: cap.opener.enabled && (cap.hoverAccent || pressedPaint)
        }
        SidecarOpenerFaceShadow {
            objectName: cap.faceId + "FaceShadow"
            seamX: cap.overhang - cap.x
            corner: cap.radius
        }
        Behavior on x { NumberAnimation { duration: 75; easing.type: Easing.OutCubic } }
        Rectangle {
            id: notch
            objectName: cap.faceId + "Notch"
            x: 2
            y: cap.bottomMounted || cap.powerCloseStyle ? (parent.height - height) / 2 : 4
            width: 1
            height: cap.powerCloseStyle ? Math.max(0,parent.height - 14)
                : cap.bottomMounted ? Math.min(48, parent.height - 8) : parent.height - 8
            radius: .5
            color: cap.powerCloseStyle ? (cap.openInk ? "#131013" : "#350e15")
                : !cap.opener.enabled ? deck.recorderPlatterLip
                : cap.opener.capInset ? Colors.magenta
                : cap.opener.containsMouse ? deck.externalHoverOrange : Colors.cyan
            opacity: !cap.opener.enabled ? .4 : cap.openInk ? 1 : .95
            HeldOpenerNotchGlow {
                objectName: cap.faceId + "NotchGlow"
                pressTint: cap.powerCloseStyle ? Colors.red : Colors.magenta
                visible: !cap.powerCloseStyle && cap.openInk
            }
        }
    }

    Item {
        id: opticalReveal
        objectName: "mediaDeckOpticalSidecar"
        x: deckFrame.x + deckFrame.width + deck.opticalRevealGap
        y: deck.opticalTop - deck.usbReceptacleHeight
        width: Math.round(deck.opticalTuckedEdge + (deck.opticalWidth - deck.opticalTuckedEdge)
            * opticalMotion.progress) + deck.opticalRevealCableRoom
        height: deck.opticalHeight + deck.usbReceptacleHeight
        visible: deck.opticalCanOpen || deck.opticalDetached
        clip: true

        Item {
            id: opticalBoard
            x: opticalReveal.width - deck.opticalWidth - deck.opticalRevealCableRoom
            width: deck.opticalWidth
            height: opticalReveal.height

            Item {
                y: deck.usbReceptacleHeight
                width: opticalBoard.width
                height: deck.opticalHeight
                NativeSidecarDockReturn { nativeHost: opticalNativeHost.item }
            }

            Item {
                id: opticalHousing
                objectName: "mediaDeckOpticalSidecarHousing"
                // Unlike smaller discs this stock really projects past the
                // chassis. Its already-reserved outer gutter remains visible.
                clip: deck.opticalBlankDisc?.kind !== "voice-o-graph"
                    && opticalDiscPickup.presentedMedia?.kind !== "voice-o-graph"
                    && opticalDiscPickup.settlingReceipt?.kind !== "voice-o-graph"
                readonly property rect nativeMoveGrip: Qt.rect(opticalEngraving.x, 12,
                    Math.max(0, Math.min(58, opticalEngraving.implicitWidth)),
                    Math.max(0, Math.min(17, opticalEngraving.height)))
                parent: deck.opticalDetached && opticalNativeHost.item
                    ? opticalNativeHost.item.faceHost : opticalBoard
                x: 0; y: parent === opticalBoard ? deck.usbReceptacleHeight : 0
                width: opticalBoard.width; height: deck.opticalHeight
                readonly property bool opticalControlsReady: (deck.menuOpen || deck.opticalDetached) && deck.opticalOpen && opticalMotion.ready
                readonly property string dvdElapsed: {
                    const elapsed = Math.floor(opticalSpindle.indicatedPosition/1000);
                    return Math.floor(elapsed/60) + ":" + String(elapsed%60).padStart(2,"0");
                }
                readonly property bool chassisPressed: opticalKey.pressed
                    || opticalFacePress.active || opticalDvdKey.pressed
                readonly property bool chassisHovered: opticalFaceHover.hovered || opticalKey.containsMouse
                    || opticalDvdKey.hovered
                readonly property bool chassisLit: chassisPressed || chassisHovered
                readonly property color chassisInk: chassisPressed ? Colors.magenta
                    : chassisHovered ? deck.externalHoverOrange : Colors.cyan
                readonly property bool faceMediaBusy: !!deck.opticalEjectStage || !!deck.opticalAudioIntent
                    || opticalDiscPickup.landing || !opticalControlsReady
                function faceIntent(action) {
                    if (faceMediaBusy || deck.opticalBlankDisc) return null;
                    if (opticalTakePort.media)
                        return opticalTakePort.canRun(action) ? opticalTakePort.media : null;
                    if (tinyVideo.selected)
                        return (action==="rewind5" || action==="forward5"
                            ? !!tinyVideo.scrubTicket && tinyVideo.scrubDuration>0 : tinyVideo.canRun(action))
                            ? tinyVideo.media : null;
                    return opticalTransport.canRun(action) ? opticalTransport.seat : null;
                }
                function runFaceIntent(action, exact) {
                    if (!exact || exact!==faceIntent(action)) return false;
                    if (exact===opticalTakePort.media) return opticalTakePort.invoke(action);
                    if (tinyVideo.selected && exact===tinyVideo.media) {
                        if (action==="rewind5" || action==="forward5") {
                            const delta=action==="rewind5" ? -5000 : 5000;
                            const fraction=(tinyVideo.scrubPosition+delta)/tinyVideo.scrubDuration;
                            return tinyVideo.seekOwnedDvd(tinyVideo.scrubTicket,
                                Math.max(0,Math.min(1,fraction)));
                        }
                        return tinyVideo.run(action);
                    }
                    return opticalTransport.run(action);
                }
                HoverHandler {
                    id: opticalFaceHover
                    enabled: opticalHousing.opticalControlsReady
                    blocking: false
                }
                PointHandler {
                    id: opticalFacePress
                    enabled: opticalHousing.opticalControlsReady
                    acceptedButtons: Qt.LeftButton
                }
                MediaDeckAnodizedFace {
                    id: opticalMetal
                    objectName: "mediaDeckOpticalAluminum"
                    anchors.fill: parent
                }
                Loader {
                    anchors.fill: parent
                    active: opticalHousing.visible && deck.opticalOpen
                    sourceComponent: MediaDeckAnodizedRim {
                        metalFace: opticalMetal
                        ink: opticalHousing.chassisInk
                        lit: opticalHousing.chassisLit
                        rimName: "mediaDeckOpticalHashRimSource"
                        glowName: "mediaDeckOpticalChassisHashGlow"
                    }
                }
                MediaDeckAnodizedTitle {
                    id: opticalEngraving
                    objectName: "mediaDeckOpticalEngraving"
                    x: 13; y: 7
                    width: Math.max(0, Math.min(parent.width-x-8, Math.ceil(implicitWidth)+16))
                    text: "PX//9"
                    ink: opticalHousing.chassisInk
                    lit: opticalHousing.chassisLit
                    recess: deck.housingMaterial.recess
                    highlight: deck.housingMaterial.highlight
                    // Same width-dependent badge scale as the PX//6 engraving.
                    pixelSize: Math.max(10, Math.min(24,
                        Math.floor((deck.sideMixerWidth-deck.mixerScreenWidth-26)/2.6)))
                }
                MediaDeckAnodizedTitle {
                    id: opticalRoleEngraving
                    x: opticalEngraving.x; y: opticalEngraving.y + opticalEngraving.height - 2
                    width: Math.max(0, Math.min(parent.width-x-8, Math.ceil(implicitWidth)+10))
                    text: "OPTICAL"
                    ink: opticalEngraving.ink
                    lit: opticalEngraving.lit
                    recess: opticalEngraving.recess
                    highlight: opticalEngraving.highlight
                    pixelSize: 14
                }
                MediaDeckOpticalNumpad {
                    id: opticalFaceNumpad
                    mounted: true
                    readonly property var lane: Px9Numeric.mountedLane(opticalHousing.width,
                        opticalHousing.height-34-(opticalUsbReceiptRow.visible ? opticalUsbReceiptRow.height+2 : 0),opticalSpindle.pickupLowerEdge,
                        opticalSpindle.x+opticalSpindle.spindleCenter.x,
                        opticalSpindle.y+opticalSpindle.spindleCenter.y,
                        opticalSpindle.fullDiameter,opticalSpindle.fullDiameter*1.27)
                    visible: opticalHousing.opticalControlsReady && lane.fits
                    enabled: visible
                    x: lane.x ?? 0; y: lane.y ?? 0
                    width: lane.width ?? 0; height: lane.height ?? 0
                    onVisibleChanged: if (!visible) { digits=""; feedback=""; }
                }
                MediaDeckOpticalSpindle {
                    id: opticalSpindle
                    nominalRulerWidth: deck.opticalCoreWidth
                    x: 8; y: 30
                    width: Math.max(0,parent.width-16)
                    height: Math.max(0,parent.height-40)
                    discKind: deck.opticalBlankDisc ? deck.opticalBlankDisc.kind : opticalTakePort.media ? (opticalTakePort.media.shelfSource ? "cd" : "mini-cd") : tinyVideo.selected ? "dvd" : opticalTransport.seat
                        ? MediaFormats.spindleKind(MediaFormats.formatFor(opticalTransport.seat.ref.id))
                        : deck.opticalDiscKind
                    portableDiameter: deck.opticalBlankDisc?.diameter ?? opticalTakePort.media?.diameter ?? 0
                    hubRetract: deck.opticalBlankDisc?.kind === "voice-o-graph" ? 1
                        : opticalDiscPickup.landing && opticalDiscPickup.settlingReceipt?.kind === "voice-o-graph"
                            ? opticalDiscPickup.depth : 0
                    discArtwork: deck.opticalBlankDisc ? seatedBlankArtwork : opticalTakePort.media ? seatedRecordedArtwork
                        : tinyVideo.selected || opticalTransport.seat ? seatedOpticalArtwork : deck.opticalDiscArtwork
                    Component {
                        id: seatedBlankArtwork
                        Image {
                            objectName: "mediaDeckOpticalSeatedBlank"
                            source: deck.opticalBlankDisc?.artwork ?? ""
                            sourceSize: Qt.size(360,360)
                            mipmap: true
                        }
                    }
                    Component {
                        id: seatedRecordedArtwork
                        MediaDeckRecordedDiscFace {
                            objectName: "mediaDeckOpticalSeatedTakeFace"
                            disc: opticalTakePort.media
                        }
                    }
                    spindleAngle: deck.opticalSpindleAngle + deck.mountedHandAngle(deck.opticalMountedReceipt)
                    scrubTicket: opticalHousing.opticalControlsReady && !deck.opticalEjectStage
                        ? tinyVideo.scrubTicket : ""
                    scrubDuration: tinyVideo.scrubDuration
                    scrubPosition: tinyVideo.scrubPosition
                    onScrubRequested: (ticket, fraction) => tinyVideo.seekOwnedDvd(ticket,fraction)
                    motorOnscreen: opticalHousing.opticalControlsReady
                    motorSeatKey: opticalTakePort.media ? JSON.stringify(opticalTakePort.ticket) : tinyVideo.selected ? tinyVideo.media.identity : opticalTransport.seat
                        ? JSON.stringify([opticalTransport.seat.route, opticalTransport.seat.epoch,
                            opticalTransport.seat.queueId, opticalTransport.seat.ref.id]) : ""
                    motorMode: opticalTakePort.media ? opticalTakePort.state : tinyVideo.selected ? (tinyVideo.playing ? "play" : tinyVideo.paused ? "pause" : "stop")
                        : opticalTransport.ejecting ? "eject"
                        : opticalTransport.activeSeat ? opticalMpd.playbackState : "stop"
                    Component {
                        id: seatedOpticalArtwork
                        MediaFormatIcon {
                            detailed: true
                            fileName: tinyVideo.media?.name ?? opticalTransport.seat?.ref.id ?? ""
                            fileSizeBytes: tinyVideo.media?.fileSizeBytes ?? -1
                            coverPng: tinyVideo.selected ? tinyVideo.media?.coverPng ?? ""
                                : opticalTransport.seat?.coverPng ?? ""
                        }
                    }
                    plastic: deck.housingMaterial.base
                    edge: deck.housingMaterial.edge
                    highlight: deck.housingMaterial.highlight
                    recess: deck.housingMaterial.recess
                    ink: Colors.cyan
                }
                Loader {
                    id: opticalCompositePreview
                    objectName: "mediaDeckOpticalCompositeInput"
                    // Receive only while the local optical stage is empty.
                    // This surface owns no spindle, transport or pointer input.
                    width: Math.min(120,Math.max(0,opticalHousing.width - 32))
                    height: width * .5625
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    z: 2
                    active: deck.menuOpen && deck.opticalOpen && opticalMotion.ready
                        && digitalCordBank.weatherOpticalCompositeLinked
                        && !deck.opticalBlankDisc && !opticalTakePort.media && !opticalTakePort.busy
                        && !opticalTransport.seat && !opticalTransport.pending && !tinyVideo.media
                        && !deck.opticalCartridgePacket && !opticalDiscPickup.externalMedia
                    source: "MediaDeckOpticalCompositePreview.qml"
                }
                MediaDeckOpticalDiscPickup {
                    id: opticalDiscPickup
                    objectName: "mediaDeckOpticalDiscPickup"
                    anchors.fill: parent
                    visible: (!!media || !!externalMedia) && !deck.opticalBlankDisc && !tinyVideo.selected && !opticalTakePort.media && !opticalTransport.seat
                        && !opticalTransport.pending && opticalMotion.ready
                    media: tinyVideo.media
                    canSeatMedia: disc => disc === externalMedia || disc?.kind === "library"
                        ? deck.canDropOpticalDisc(disc) : true
                    commitWaiting: disc => disc?.kind === "library" && opticalMpd.activeRequest?.action === "snapshot"
                    onSeatTimedOut: opticalTransport.notice = "OPTICAL STATUS STILL PENDING / DRAG AGAIN"
                    onSeatAborted: expected => {
                        // Only roll back this exact pending desktop object.
                        // Local chooser cards did not transfer any custody.
                        if (expected === externalMedia && deck.opticalTransferOrigin?.disc === expected)
                            deck.finishOpticalDiscDrop(expected,false);
                    }
                    spindle: opticalSpindle
                    canSeat: opticalHousing.opticalControlsReady && !deck.opticalBlankDisc && !tinyVideo.starting && !opticalTakePort.media
                        && !opticalTransport.seat && !opticalTransport.pending && !opticalTransport.ejecting
                    onSeatRequested: expected => {
                        if (!canSeat) return;
                        const external = expected === externalMedia;
                        if (external && MediaFormats.isBlankDiscKind(expected.kind)) {
                            const accepted = deck.canSeatOpticalBlankDisc(expected);
                            deck.finishOpticalDiscDrop(expected,accepted);
                            if (accepted) deck.opticalBlankDisc = expected;
                        } else if ((external && expected.kind === "take") || expected.kind === "library") {
                            if (!deck.requestOpticalAudioDrop(expected,external ? deck.opticalTransferOrigin : null)) {
                                if (external) deck.finishOpticalDiscDrop(expected,false);
                                opticalTransport.notice = "OPTICAL NOT READY / DISC NOT SEATED";
                            }
                        } else if (external && expected.kind === "dvd") {
                            deck.finishOpticalDiscDrop(expected,tinyVideo.seatParkedDvd(expected.video));
                        } else tinyVideo.seatLocalDvd(expected);
                    }
                    onCanSeatChanged: if (!canSeat && !awaitingSeat && externalMedia
                            && !deck.awaitingParkedLibrary) deck.resetOpticalDiscPreview()
                }
                HiFiScreenText {
                    x: deck.opticalBlankDisc?.kind === "voice-o-graph" ? 76
                        : Math.max(76,opticalEngraving.x+opticalEngraving.width+2)
                    y: deck.opticalBlankDisc?.kind === "voice-o-graph" ? opticalHousing.height - 54 : 14
                    width: Math.max(0,parent.width-x-10)
                    text: deck.opticalBlankDisc ? deck.opticalBlankDisc.caption + " / NO PLAYBACK" : opticalTakePort.notice || (opticalTakePort.media
                        ? (opticalTakePort.state === "play" ? "OPTICAL DISC PLAYING" : "OPTICAL DISC SEATED / PRESS PLAY")
                        : opticalTakePort.busy ? "CHECKING EXACT OPTICAL DISC" : "") || tinyVideo.feedback || (tinyVideo.selected
                        ? ((tinyVideo.playing ? "DVD PLAYING / SILENT" : tinyVideo.paused ? "DVD PAUSED"
                            : "DVD SEATED / PRESS PLAY") + (opticalSpindle.scrubTicket
                                ? "  " + opticalHousing.dvdElapsed : ""))
                        : tinyVideo.starting ? "CHOOSING LOCAL MP4"
                        : tinyVideo.media ? "DRAG DVD TO SPINDLE"
                        : deck.opticalAudioIntent ? "PREPARING OPTICAL / NO AUTOPLAY"
                        : deck.opticalCartridgePacket && !opticalTransport.seat
                            ? deck.opticalCartridgePacket.label + (deck.opticalCartridgePacket.blank
                                ? " / BLANK SOURCE" : " / SOURCE ONLY")
                        : opticalTransport.notice || (deck.opticalLibraryDisc && !opticalTransport.seat && !opticalTransport.pending
                            ? "SELECT TO SET OUT LIBRARY DISC" : opticalTransport.status))
                    font.pixelSize: 9
                    color: Colors.cyan
                    elide: Text.ElideRight
                }
                Item {
                    id: opticalFaceKeys
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8; bottomMargin: 4 }
                    // Four permanent square transport caps, even on compact
                    // hardware. Source/receipt tools do not own this bank.
                    readonly property real keyGap: 4
                    readonly property real dvdWidth: 38
                    readonly property real keySize: Math.max(1, Math.min(30,
                        Math.floor((width-dvdWidth-6-3*keyGap)/4)))
                    height: keySize
                    readonly property var capMaterial: Object.assign(Colors.forestPlastic("post-apollo-black"), {deepIconCut:true})
                    ActionButton {
                        id: opticalDvdKey
                        objectName: "mediaDeckOpticalSeatDvd"
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: opticalFaceKeys.dvdWidth; height: parent.height
                        label: "DVD"; labelPixelSize: 9; contentPadding: 2
                        Accessible.name: "Choose a local MP4 to drag onto the Optical spindle"
                        interactive: !deck.opticalBlankDisc && !opticalTakePort.media && !opticalTakePort.busy && tinyVideo.deckOpen && !tinyVideo.selected && !tinyVideo.starting
                            && !opticalTransport.seat && !opticalTransport.pending && !opticalTransport.ejecting && !deck.opticalAudioIntent
                        onTriggered: if (interactive) tinyVideo.choose()
                    }
                    Row {
                        id: opticalTransportBank
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        spacing: opticalFaceKeys.keyGap
                        Repeater {
                            model: ["rewind5","forward5","stop","toggle"]
                            ActionButton {
                                id: px9TransportKey
                                required property string modelData
                                readonly property string action: modelData==="toggle"
                                    ? (opticalHousing.faceIntent("pause") ? "pause" : "play") : modelData
                                readonly property var receipt: opticalHousing.faceIntent(action)
                                property var pressedReceipt: null
                                property string pressedAction: ""
                                objectName: "mediaDeckOpticalFaceKey_" + modelData
                                readonly property string actionName: action==="rewind5" ? "Jog back 5 seconds"
                                    : action==="forward5" ? "Jog forward 5 seconds"
                                    : action==="pause" ? "Pause" : action==="play" ? "Play" : "Stop"
                                width: opticalFaceKeys.keySize; height: width
                                available: !!receipt
                                interactive: available
                                acceptedButtons: Qt.LeftButton
                                label: action==="rewind5" ? "⏮" : action==="forward5" ? "⏭"
                                    : action==="pause" ? "Ⅱ" : action==="play" ? "▶" : "■"
                                labelPixelSize: Math.max(8, Math.floor(width*.43))
                                contentPadding: 1
                                plasticMaterial: opticalFaceKeys.capMaterial
                                raisedUnavailableMoldedCap: true
                                moldedStateRimOnly: true
                                accentColor: Colors.cyan
                                idleFillColor: opticalFaceKeys.capMaterial.base
                                idleBorderColor: opticalFaceKeys.capMaterial.edge
                                idleForegroundColor: Colors.cyan
                                hoverForegroundColor: Colors.yellow
                                hoverBorderColor: opticalFaceKeys.capMaterial.edge
                                hoverContentGlowColor: Colors.yellow
                                pressedBorderColor: opticalFaceKeys.capMaterial.edge
                                pressedForegroundColor: Colors.magenta
                                selectedForegroundColor: Colors.magenta
                                contentGlowEnabled: true
                                contentGlowRadius: 2
                                contentGlowSamples: 5
                                trackLabelGlowLocally: true
                                // Preserve exact press-time media ownership;
                                // a changed action/receipt cancels activation.
                                onPressStateChanged: down => {
                                    if (down) { pressedReceipt=receipt; pressedAction=action; }
                                }
                                onReceiptChanged: pressedReceipt=null
                                onActionChanged: pressedReceipt=null
                                Accessible.role: Accessible.Button
                                Accessible.name: "PX-9 " + actionName
                                Accessible.onPressAction: if (available) opticalHousing.runFaceIntent(action,receipt)
                                onTriggered: {
                                    if (pressedReceipt && pressedReceipt===receipt && pressedAction===action)
                                        opticalHousing.runFaceIntent(pressedAction,pressedReceipt);
                                    pressedReceipt=null;
                                }
                            }
                        }
                    }
                    GohuText {
                        anchors { left: opticalDvdKey.right; leftMargin: 4 }
                        width: Math.max(0,opticalTransportBank.x-opticalDvdKey.width-8)
                        height: parent.height
                        text: opticalUsbInbox.notice
                        textFormat: Text.PlainText
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        font.pixelSize: 8
                        color: Colors.cyan
                        visible: !opticalUsbInbox.receipt && width > 8
                    }
                }
                // A received file exposes its own operations above the
                // permanent transport row, never replacing any of its keys.
                Row {
                    id: opticalUsbReceiptRow
                    visible: !!opticalUsbInbox.receipt
                    anchors { left: parent.left; right: parent.right; bottom: opticalFaceKeys.top; margins: 8; bottomMargin: 2 }
                    height: visible ? 20 : 0
                    spacing: 4
                    GohuText {
                        width: Math.max(0,parent.width-45-42-2*parent.spacing)
                        height: parent.height
                        text: opticalUsbInbox.receipt ? opticalUsbInbox.notice + " / " + opticalUsbInbox.receipt.name
                            + " / " + opticalUsbInbox.receipt.bytes + " B" : ""
                        textFormat: Text.PlainText
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        font.pixelSize: 8
                        color: Colors.cyan
                    }
                    ActionButton {
                        objectName: "opticalUsbVerifyReceipt"
                        width: 45; height: parent.height; label: "VERIFY"
                        contentPadding: 2; labelPixelSize: 8
                        Accessible.name: "Verify the received USB-C MP4 without seating or playing"
                        onTriggered: opticalUsbInbox.verify()
                    }
                    ActionButton {
                        objectName: "opticalUsbClearReceipt"
                        width: 42; height: parent.height; label: "CLEAR"
                        contentPadding: 2; labelPixelSize: 8
                        Accessible.name: "Remove the private received USB-C copy"
                        onTriggered: opticalUsbInbox.clear()
                    }
                }
            }

            MediaDeckUsbCReceptacle {
                id: opticalUsbC
                parent: opticalSignalMount
                objectName: "mediaDeckOpticalUsbC"
                visible: opticalMotion.ready
                deviceLabel: "Optical sidecar"
                x: deck.opticalFlatBottom.usbCenter - width/2
                y: opticalSignalMount.height - .15
                rotation: 180
                useLabel: "data input connector"
            }

        }
    }

    // The media reveal clips its content at the chassis. Mount the two
    // bottom fittings on the real exterior hardware frame instead.
    Item {
        id: opticalSignalMount
        parent: deck.opticalNativeHardware ?? deck.contentItem
        x: deck.opticalNativeHardware ? opticalNativeHost.item.leftBand
            : opticalReveal.x + opticalBoard.x
        y: deck.opticalNativeHardware ? opticalNativeHost.item.faceTop
            : opticalReveal.y + deck.usbReceptacleHeight
        width: deck.opticalWidth
        height: deck.opticalHeight
        visible: opticalMotion.ready && (opticalReveal.visible || deck.opticalDetached)
        z: 2
        MediaDeckJackSocket {
            id: opticalLineOut
            objectName: "mediaDeckOpticalLineOut"
            horizontal: true
            acquisitionPoint: Qt.point(width/2,0)
            portScale: deck.sharedJackScale
            x: deck.opticalFlatBottom.lineCenter - width/2
            y: opticalSignalMount.height - .25
        }
        MediaDeckHdmiReceptacle {
            id: opticalHdmiOut
            objectName: "mediaDeckOpticalHdmiOut"
            width: contextTrayHdmiBottom.width
            height: contextTrayHdmiBottom.height
            x: OpticalPorts.hdmiLeft
            y: -height + .15
            rotation: 180
            visible: opticalSignalMount.visible
            fillMode: Image.PreserveAspectFit
            source: contextTrayHdmiBottom.source
            sourceSize: contextTrayHdmiBottom.sourceSize
            Accessible.role: Accessible.Graphic
            Accessible.name: "PX-9 HDMI video output"
        }
        MediaDeckEthernetSocket {
            id: opticalEthernet
            objectName: "mediaDeckPx9Ethernet"
            portScale: deck.baseJackScale
            x: parent.width - 13 - width
            y: -height + .15
            rotation: 180
            visible: opticalSignalMount.visible && x >= opticalHdmiOut.x + opticalHdmiOut.width + 5
                && (!!deck.opticalNativeHardware || opticalSignalMount.y + y + deck.dragScreenTop >= 0)
            Accessible.name: "PX-9 Ethernet connector (physical fit only)"
        }
        // One narrow turned wall behind the socket bank; leave the
        // contact faces and their existing seat points on the outside.
        Rectangle {
            visible: deck.opticalFixedPorts
            x: opticalSignalMount.width-1.6
            y: deck.opticalPortCoordinates.speaker-10
            width: 3.0
            height: deck.opticalPortCoordinates.red-deck.opticalPortCoordinates.speaker+20
            radius: 1.4
            color: Qt.darker(opticalMetal.alloy,1.16)
            border.width: .6
            border.color: Qt.lighter(opticalMetal.alloy,1.40)
            z: -.1
        }
        MediaDeckJackSocket {
            id: opticalSpeakerOut
            objectName: "mediaDeckOpticalSpeakerOut"
            horizontal: true
            portScale: deck.sharedJackScale
            x: opticalSignalMount.width + height/2 - 1 - width/2
            y: deck.opticalPortCoordinates.speaker - height/2
            rotation: -90
            visible: deck.opticalFixedPorts && opticalSignalMount.visible
            Accessible.role: Accessible.Graphic
            Accessible.name: "PX-9 Speaker Out"
            Accessible.description: "Physical speaker connector only; no signal route"
        }
        Repeater {
            id: opticalRcaSockets
            model: deck.opticalRcaChannels
            delegate: MediaDeckRcaConnector {
                required property int index
                required property string modelData
                channel: modelData
                objectName: "mediaDeckOpticalRca-" + channel
                width: JackDimensions.collarSpan * deck.sharedJackScale
                height: JackDimensions.collarDepth * deck.sharedJackScale
                readonly property int fittingAngle: -90
                readonly property real sideCenterY: channel === "right" ? deck.opticalPortCoordinates.red
                    : channel === "video" ? deck.opticalPortCoordinates.yellow : deck.opticalPortCoordinates.white
                x: opticalSignalMount.width + height/2 - 1 - width/2
                y: sideCenterY - height/2
                rotation: fittingAngle
                visible: opticalSignalMount.visible && !deck.opticalDetached
                Accessible.description: channel === "video" ? "PX-9 composite video RCA input; visual fit only"
                    : "PX-9 audio RCA input; visual fit only"
            }
        }
    }

    MediaDeckOpticalSourceCartridge {
        id: opticalSourceCartridge
        objectName: "mediaDeckOpticalUndersideCartridge"
        fusedLips: true
        x: opticalReveal.x+opticalBoard.x+(opticalHousing.width-width)/2
        // Like PX-7's loading rail, the mouth straddles the lower chassis edge.
        y: opticalReveal.y+opticalHousing.y+opticalHousing.height-chassisInset
        sideClearance: deck.recorderMouthSideClearance
        bedHeight: px7CassetteMouth.bedHeight
        // The current full disc sets the nominal throat; wider existing
        // physical receipts on this output and fed pieces retain their fit.
        width: Math.max(0,Math.min(deck.opticalMouthWidthLimit,Math.max(
            32,deck.physicalDiscFullDiameter,
            ejectedTakeDisc.parkedOutput === deck.screen && deck.opticalCartridgeCdLabel(ejectedTakeDisc.disc)
                ? ejectedTakeDisc.disc.diameter : 0,
            px7LooseTape.parkedOutput === deck.screen ? px7LooseTape.token?.height ?? 0 : 0,
            feedWidth(packet),feedWidth(stagedPacket)) + 2*sideClearance))
        z: 3
        visible: deck.opticalCartridgeReady
        packet: deck.opticalCartridgeDisplayed
        stagedPacket:deck.opticalCartridgeStaged
        inserting:!!deck.opticalCartridgeInserting
        cycleAvailable:!deck.opticalCartridgePacket && deck.opticalCassetteMagazine.length>1
        mediaStandbyLabel:deck.opticalCartridgeActionLabel
        onInsertRequested: exact => deck.insertOpticalCartridge(exact)
        onCycleRequested: exact => deck.cycleOpticalCassette(exact)
        preview: !!deck.opticalCartridgeCdHover || px7MiniDisc.opticalPreview || deck.bayCassettePreview?.which==="OPTICAL"
        onEjectRequested: exact => deck.ejectOpticalCartridge(exact)
    }

    MouseArea {
        id: opticalKey
        objectName: "mediaDeckOpticalOpener"
        // One physical cap at the outer edge of either mounted chassis.
        // Reparent the hit area with its paint; the dock no longer owns it.
        readonly property var nativeOwner: deck.opticalDetached ? opticalNativeHost.item : null
        readonly property bool carried: !!nativeOwner?.shadowHost
        readonly property int underlap: 4
        parent: carried ? nativeOwner.shadowHost : deck.contentItem
        x: carried ? nativeOwner.leftBand + nativeOwner.panelWidth
            : opticalReveal.x + opticalBoard.x + opticalBoard.width
        z: carried ? -.1 : opticalReveal.z - .1
        y: (carried ? nativeOwner.faceTop : deck.opticalTop) + deck.opticalPortCoordinates.openerTop
        width: deck.opticalOpenerOutset; height: deck.opticalOpenerHeight
        visible: carried || (deck.menuOpen && deck.opticalCanOpen)
        enabled: visible
        activeFocusOnTab: enabled
        hoverEnabled: enabled
        acceptedButtons: Qt.LeftButton | (deck.pxNativeDetachAvailable ? Qt.RightButton : Qt.NoButton)
        cursorShape: Qt.PointingHandCursor
        readonly property bool capInset: pressed || deck.opticalOpen
        Accessible.role: Accessible.Button
        Accessible.checkable: true
        Accessible.checked: deck.opticalOpen
        Accessible.name: deck.opticalOpen ? "Close optical sidecar" : "Open optical sidecar"
        Accessible.description: deck.opticalFixedPorts ? "" : "Compact port layout; not enough room for expanded PX-9 dock"
        Accessible.onPressAction: if (enabled) deck.toggleOpticalBay()
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) deck.toggleOpticalBay() }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) deck.toggleOpticalBay() }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) deck.toggleOpticalBay() }
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) deck.toggleNativeOpticalDetach();
            else deck.toggleOpticalBay();
        }
        // The molded overlap is paint only, not part of the pointer region.
        Item {
            id: opticalCapArt
            x: -opticalKey.underlap
            width: opticalKey.width + opticalKey.underlap
            height: opticalKey.height
            transform: Scale { origin.x: opticalCapArt.width / 2; xScale: -1 }
            SidecarOpenerCap {
                width: parent.width
                opener: opticalKey
                objectName: "mediaDeckOpticalOpenerCap"
                faceId: "mediaDeckOpticalSideKey"
                overhang: deck.opticalOpenerOutset
                latched: deck.opticalOpen
            }
        }
    }

    MouseArea {
        id: rightSidePanelKey
        objectName: "mediaDeckRightPanelKey"
        parent: deck.contextNativeOwner?.shadowHost ?? deck.contentItem
        x: deck.contextNativeOwner ? deck.contextNativeOwner.leftBand - deck.sideKeyOverhang
            : deck.contextTraySwitchEdge - deck.sideKeyOverhang
        y: deck.contextSwitchY(0)
        width: deck.sideKeyOverhang + 4
        height: deck.contextSwitchCapHeight
        z: deck.contextNativeOwner ? -.1 : deckFrame.z - .2
        containmentMask: Item { width: deck.sideKeyOverhang; height: rightSidePanelKey.height }
        visible: deck.menuOpen && deck.sideKeyOverhang > 0 && deck.contextSwitchRailFits
        enabled: deck.rightSidePanelCanOpen
        activeFocusOnTab: enabled
        hoverEnabled: enabled
        acceptedButtons: Qt.LeftButton | (deck.pxNativeDetachAvailable ? Qt.RightButton : Qt.NoButton)
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        readonly property bool capInset: pressed || deck.rightSidePanelOpen
        Accessible.role: Accessible.Button
        Accessible.checkable: true
        Accessible.checked: deck.rightSidePanelOpen
        Accessible.name: deck.rightSidePanelOpen ? "Close Hi-Fi recorder panel" : "Open Hi-Fi recorder panel"
        Accessible.onPressAction: if (enabled) deck.toggleRightSidePanel()
        Keys.onReturnPressed: event => { if (enabled && !event.isAutoRepeat) deck.toggleRightSidePanel() }
        Keys.onEnterPressed: event => { if (enabled && !event.isAutoRepeat) deck.toggleRightSidePanel() }
        Keys.onSpacePressed: event => { if (enabled && !event.isAutoRepeat) deck.toggleRightSidePanel() }
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) deck.toggleNativeSidecarDetach(true);
            else deck.toggleRightSidePanel();
        }

        SidecarOpenerCap {
            objectName: "mediaDeckRightPanelKeyCap"
            opener: rightSidePanelKey
            faceId: "mediaDeckPx7SideKey"
            overhang: deck.sideKeyOverhang
            latched: deck.rightSidePanelOpen
        }
    }

    MouseArea {
        id: receiverBayKey
        objectName: "mediaDeckReceiverBayKey"
        parent: deck.contextNativeOwner?.shadowHost ?? deck.contentItem
        x: deck.contextNativeOwner ? deck.contextNativeOwner.leftBand - deck.sideKeyOverhang
            : deck.contextTraySwitchEdge - deck.sideKeyOverhang
        y: deck.contextSwitchY(1)
        width: deck.sideKeyOverhang + 4
        height: deck.contextSwitchCapHeight
        z: deck.contextNativeOwner ? -.1 : deckFrame.z - .2
        containmentMask: Item { width: deck.sideKeyOverhang; height: receiverBayKey.height }
        visible: deck.menuOpen && deck.sideKeyOverhang > 0 && deck.contextSwitchRailFits
        enabled: visible && deck.receiverPreferredHeight > 0
        activeFocusOnTab: enabled
        hoverEnabled: enabled
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            | (deck.pxNativeDetachAvailable ? Qt.RightButton : Qt.NoButton)
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        readonly property bool capInset: pressed || deck.receiverBayOpen
        Accessible.role: Accessible.Button
        Accessible.checkable: true
        Accessible.checked: deck.receiverBayOpen
        Accessible.name: (deck.receiverBayOpen ? "Close " : "Open ") + deck.receiverModelName + " receiver bay"
        Accessible.onPressAction: if (enabled) deck.toggleReceiverBay()
        Keys.onReturnPressed: event => { if (enabled && !event.isAutoRepeat) deck.toggleReceiverBay() }
        Keys.onEnterPressed: event => { if (enabled && !event.isAutoRepeat) deck.toggleReceiverBay() }
        Keys.onSpacePressed: event => { if (enabled && !event.isAutoRepeat) deck.toggleReceiverBay() }
        onClicked: event => {
            if (event.button===Qt.RightButton) deck.toggleNativeReceiver();
            else deck.toggleReceiverBay();
        }

        SidecarOpenerCap {
            objectName: "mediaDeckReceiverBayKeyCap"
            opener: receiverBayKey
            faceId: "mediaDeckReceiverBayKey"
            overhang: deck.sideKeyOverhang
            latched: deck.receiverBayOpen
        }
    }

    MouseArea {
        id: sideMixerKey
        objectName: "mediaDeckSideMixerKey"
        parent: deck.contextNativeOwner?.shadowHost ?? deck.contentItem
        x: deck.contextNativeOwner ? deck.contextNativeOwner.leftBand - deck.sideKeyOverhang
            : deck.contextTraySwitchEdge - deck.sideKeyOverhang
        y: deck.contextSwitchY(2)
        width: deck.sideKeyOverhang + 4
        height: deck.contextSwitchCapHeight
        z: deck.contextNativeOwner ? -.1 : deckFrame.z - .2
        containmentMask: Item { width: deck.sideKeyOverhang; height: sideMixerKey.height }
        visible: deck.menuOpen && deck.sideKeyOverhang > 0 && deck.contextSwitchRailFits
        enabled: visible && deck.sideMixerCanOpen
        activeFocusOnTab: enabled
        hoverEnabled: enabled
        acceptedButtons: Qt.LeftButton | (deck.pxNativeDetachAvailable ? Qt.RightButton : Qt.NoButton)
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        readonly property bool capInset: pressed || deck.sideMixerOpen
        Accessible.role: Accessible.Button
        Accessible.checkable: true
        Accessible.checked: deck.sideMixerOpen
        Accessible.name: deck.sideMixerOpen ? "Close Hi-Fi mixer panel" : "Open Hi-Fi mixer panel"
        Accessible.onPressAction: if (enabled) deck.toggleSideMixer()
        Keys.onReturnPressed: event => { if (enabled && !event.isAutoRepeat) deck.toggleSideMixer() }
        Keys.onEnterPressed: event => { if (enabled && !event.isAutoRepeat) deck.toggleSideMixer() }
        Keys.onSpacePressed: event => { if (enabled && !event.isAutoRepeat) deck.toggleSideMixer() }
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) deck.toggleNativeSidecarDetach(false);
            else deck.toggleSideMixer();
        }

        SidecarOpenerCap {
            objectName: "mediaDeckSideMixerKeyCap"
            opener: sideMixerKey
            faceId: "mediaDeckPx6SideKey"
            overhang: deck.sideKeyOverhang
            latched: deck.sideMixerOpen
        }
    }

    // Existing Receiver flange geometry. The bank owns metal; the
    // stock ApolloSong instances own the detachable heads and cord state.
    Item {
        id: receiverSendRail
        objectName: "mediaDeckReceiverSendRail"
        readonly property real plugScale: receiverSocketBank.socketScale
        function socketRow(link, head) {
            const index=deck.receiverInputSocketCount+link.seat;
            const pose=receiverSocketBank.socketPose(index);
            const lip=pose?.lip;
            const painted=!!lip && receiverSocketBank.socketPainted(index)
                && (deck.receiverDetached || deck.receiverSendOverhang >= 6 + 40 * plugScale);
            return {id:link.from,home:head,point:pose?.sendPoint ?? Qt.point(-1,-1),
                jointPoint:lip,angle:pose?.angle ?? -90,painted,visible:painted && deck.receiverHardwareReady,
                launcherOwner:deck.receiverDetached ? null : deck.internalCordLauncherOwner,
                closedLauncherRect:deck.receiverDetached ? null : deck.programLauncherLane(link.seat,false),
                role:link.source === "emp" ? "control" : "out"};
        }
    }

    // Metal receptacles are mounted on the receiver wall, not the face.
    // Clip their fixed row with the moving receiver instead of resizing it.
    Item {
        id: receiverSocketBank
        objectName: "mediaDeckReceiverSocketBank"
        parent: deck.receiverNativeOwner?.accessoryHost ?? deck.contentItem
        x: deck.receiverNativeOwner ? deck.receiverNativeOwner.leftBand + deck.receiverNativeWidth - 1
            : deckFrame.x + deckFrame.width - 1
        y: deck.receiverNativeOwner ? deck.receiverNativeOwner.faceTop
            : deckFrame.y + deckSections.y + receiverSection.y
        width: deck.receiverNativeOwner ? deck.receiverNativeOwner.rightBand : deck.receiverSocketEdgeRoom + 1
        height: deck.receiverDetached ? deck.receiverNativeHeight : receiverSection.height
        visible: (deck.receiverDetached || (deck.menuOpen && deck.receiverSocketOverhang >= 3))
            && height > 0 && width >= deck.receiverSocketNativeWidth * socketScale
        clip: true
        enabled: false
        readonly property int sockets: deck.receiverSocketCount
        readonly property real socketScale: deck.receiverDetached ? deck.receiverNativeSocketScale : deck.sharedJackScale
        readonly property real socketHeight: deck.receiverSocketNativeHeight * socketScale
        // Try a clear seven-pixel gap first, then use the widest even gap
        // that fits the open rail. Both mirrored banks consume this pitch;
        // the metal itself keeps the same scale as every other jack.
        readonly property real socketGap: Math.max(deck.receiverSocketMinGap * socketScale,
            Math.min(deck.receiverSocketTargetGap, (deck.receiverHardwareHeight
                - 2 * (deck.receiverSocketEndClearance + deck.receiverSocketDownshift)
                - sockets * socketHeight) / (sockets - 1)))
        readonly property real railMargin: (deck.receiverHardwareHeight
            - sockets * socketHeight - (sockets - 1) * socketGap) / 2
        readonly property real bankTop: railMargin + Math.min(deck.receiverSocketDownshift,
            Math.max(0, railMargin - deck.receiverSocketEndClearance))
        // The first four positions accept replay drops; the remaining three are sends.
        readonly property real socketPitch: socketHeight + socketGap
        function localCenterY(index) { return bankTop + socketHeight/2 + index*socketPitch; }
        property int collarRevision: 0
        function socketPose(index) {
            return deck.receiverCollarPose(collarRevision,receiverRightCollars,index);
        }
        function socketPainted(index) {
            const at=localCenterY(index);
            return visible && at-socketHeight/2>=-.01 && at+socketHeight/2<=height+.01;
        }
        function socketCenter(index) {
            return Qt.point(x + deck.receiverSocketNativeWidth * socketScale / 2,
                y + bankTop + socketHeight / 2 + index * socketPitch);
        }
        function dropIndex(point) {
            if (socketPitch <= 0 || !Number.isFinite(point.x) || !Number.isFinite(point.y)
                    || Math.abs(point.x - socketCenter(0).x) > 14) return -1;
            const index = Math.round((point.y - socketCenter(0).y) / socketPitch);
            if (index < 0 || index >= deck.receiverInputSocketCount) return -1;
            return Math.abs(point.y - socketCenter(index).y) <= Math.min(16, socketPitch * 0.46) ? index : -1;
        }

        Repeater {
            id: receiverRightCollars
            model: receiverSocketBank.sockets
            onItemAdded: receiverSocketBank.collarRevision++
            onItemRemoved: receiverSocketBank.collarRevision++
            MediaDeckJackSocket {
                required property int index
                objectName: "mediaDeckReceiverFixedSocket_" + index
                portScale: receiverSocketBank.socketScale
                contactCenter: Qt.point(4.7*portScale,height/2)
                contactOutward: Qt.point(1,0)
                property point sendAcquisition: Qt.point(contactCenter.x-portScale,height/2)
                y: receiverSocketBank.bankTop + index * receiverSocketBank.socketPitch
                levelLight: receiverReplayPatch.requiresSocket && receiverReplayPatch.slot === index
                    && receiverReplayPatch.replay?.outputRouteReady === true
                    ? deck.px7PlaybackSocketLevel : "idle"
                Rectangle {
                    anchors.fill: parent
                    radius: 2
                    color: "transparent"
                    border.width: 1
                    border.color: Colors.cyan
                    opacity: receiverReplayPatch.replay?.outputRouteReady ? 0.8 : 0.3
                    visible: receiverReplayPatch.slot === index && receiverReplayPatch.requiresSocket
                }
            }
        }
    }

    function receiverCollarPose(revision, repeater, index) {
        const collar=revision > 0 ? repeater.itemAt(index) : null;
        if (!collar) return null;
        const frame=CordGeometry.mountedSocketFrame(collar,collar.contactCenter,
            (socket,x,y) => deck.receiverOutputPoint(socket,x,y));
        const point=frame ? deck.receiverOutputPoint(collar,collar.acquisitionPoint.x,collar.acquisitionPoint.y) : null;
        const sendPoint=frame && collar.sendAcquisition
            ? deck.receiverOutputPoint(collar,collar.sendAcquisition.x,collar.sendAcquisition.y) : null;
        return frame && point ? {point,lip:frame.point,angle:frame.angle,sendPoint} : null;
    }

    readonly property int receiverEmpressInputIndex: receiverSocketCount - 1
    readonly property string receiverEmpressSocketId: "receiver:empress-in"
    property string receiverEmpressPatchOccupant: ""
    property bool empressCableKeepsSelection: false
    readonly property var empressCableStream: empressPatchSourceId ? empressStream.chosen : null
    readonly property string empressPatchSourceId: transportMode === "mpris"
        && empressStream?.ticket && empressStream?.chosen && empressStream?.audio
        ? String(empressStream.chosen.properties?.["object.serial"] ?? "") : ""
    // Overlay coordinates must not read the occupant they help determine.
    readonly property var receiverEmpressPatchRow: receiverLeftSocketBank.patchRow(receiverEmpressInputIndex, false)
    readonly property point receiverEmpressInputPort: receiverEmpressPatchRow.visible
        ? receiverEmpressPatchRow.point : Qt.point(-1, -1)
    readonly property real receiverEmpressInputLipX: receiverEmpressPatchRow.visible
        ? receiverEmpressPatchRow.jointPoint.x : -1
    readonly property rect receiverEmpressRecorderBody: recorderControlsReady
        ? Qt.rect(margins.left + rightSidePanel.x, dragScreenTop + rightSidePanel.y,
            rightSidePanel.width, rightSidePanel.height) : Qt.rect(0,0,0,0)

    // The mirrored wall is also a visual patch bank. A seat does not
    // bind audio: only the existing bottom EMP position has a named purpose.
    Item {
        id: receiverLeftSocketBank
        objectName: "mediaDeckReceiverLeftSocketBank"
        parent: receiverSocketBank.parent
        width: deck.receiverNativeOwner ? deck.receiverNativeOwner.leftBand
            : Math.min(receiverSocketBank.width, deckFrame.x + 1)
        x: (deck.receiverNativeOwner ? deck.receiverNativeOwner.leftBand : deckFrame.x) + 1 - width
        y: receiverSocketBank.y
        height: receiverSocketBank.height
        visible: receiverSocketBank.visible && width >= Math.max(3, collarWidth)
        clip: true
        enabled: false
        readonly property real collarWidth: deck.receiverSocketNativeWidth * receiverSocketBank.socketScale
        property int collarRevision: 0
        function patchRow(index, includeOccupant) {
            const emp = index === deck.receiverEmpressInputIndex;
            const pose=deck.receiverCollarPose(collarRevision,receiverLeftCollars,index);
            const point=pose?.point;
            const lip=pose?.lip;
            const painted=!!point && !!lip && visible && collarWidth>0 && receiverSocketBank.socketPainted(index);
            return {id: emp ? deck.receiverEmpressSocketId : "receiver:left-" + (index + 1),
                home: emp ? "app-control:receiver-empress-plug" : "",
                point:point ?? Qt.point(-1,-1), jointPoint:lip,
                angle:pose?.angle ?? 90, visible:painted && deck.receiverHardwareReady, painted,
                role: emp ? "control" : "unassigned", speakerClear: false,
                occupant: emp && includeOccupant !== false ? deck.receiverEmpressPatchOccupant : ""};
        }

        Repeater {
            id: receiverLeftCollars
            model: receiverSocketBank.sockets
            onItemAdded: receiverLeftSocketBank.collarRevision++
            onItemRemoved: receiverLeftSocketBank.collarRevision++
            MediaDeckJackSocket {
                required property int index
                objectName: "mediaDeckReceiverLeftFixedSocket_" + index
                portScale: receiverSocketBank.socketScale
                contactCenter: Qt.point(width-paintedLeftLip,height/2)
                contactOutward: Qt.point(1,0)
                x: receiverLeftSocketBank.width - width
                y: receiverSocketBank.bankTop + index * receiverSocketBank.socketPitch
                Accessible.role: index === deck.receiverEmpressInputIndex ? Accessible.Graphic : Accessible.NoRole
                Accessible.name: index === deck.receiverEmpressInputIndex ? deck.receiverModelName + " EMP IN, visual audio patch" : ""
                // Reflect the artwork as well as its placement: the
                // chamfered opening still points away from the chassis.
                transform: Scale { origin.x: width / 2; xScale: -1 }
            }
        }
    }

    component ContextRoundActionBand: Region {
        required property Item key
        required property real from
        required property real until
        readonly property bool active: contextTrayMotion.ready && !deck.contextTrayDetached
            && key?.visible === true && key?.available === true
        readonly property real inner: Math.max(Math.abs(from - .5), Math.abs(until - .5))
        readonly property real half: Math.sqrt(Math.max(0, .25 - inner * inner))
        x: contextTray.x + (key?.parent?.x ?? 0) + (key?.x ?? 0) + Math.ceil((key?.width ?? 0) * (.5 - half))
        y: contextTray.y + (key?.parent?.y ?? 0) + (key?.y ?? 0) + Math.ceil((key?.height ?? 0) * from)
        width: active ? Math.floor(key.width * 2 * half) : 0
        height: active ? Math.max(0,Math.floor(key.height * until) - Math.ceil(key.height * from) + 1) : 0
        intersection: Intersection.Combine
    }
    component ContextRoundActionHit: Region {
        id: actionHit
        required property int index
        readonly property Item cap: deckFrame.managedChrome.item?.contextualActionCaps[index] ?? null
        width: 0; height: 0
        intersection: Intersection.Combine
        ContextRoundActionBand { key: actionHit.cap; from: .03; until: .15 }
        ContextRoundActionBand { key: actionHit.cap; from: .15; until: .30 }
        ContextRoundActionBand { key: actionHit.cap; from: .30; until: .70 }
        ContextRoundActionBand { key: actionHit.cap; from: .70; until: .85 }
        ContextRoundActionBand { key: actionHit.cap; from: .85; until: .97 }
    }
    component ContextNavHit: Region {
        required property int index
        readonly property rect bounds: contextTrayNav.inputRects[index] ?? Qt.rect(0,0,0,0)
        readonly property bool active: contextTrayMotion.ready && !deck.contextTrayDetached && contextTrayNav.visible
        x: contextTray.x + contextTrayNav.x + bounds.x
        y: contextTray.y + contextTrayNav.y + bounds.y
        width: active ? bounds.width : 0
        height: active ? bounds.height : 0
        intersection: Intersection.Combine
    }
    Item {
        id: contextTray
        objectName: "mediaDeckContextTray"
        x: deck.contextTrayOutside ? deckFrame.x - width - deck.contextTrayGuideGap
            : Math.round(deckFrame.x - deck.contextTrayTuckedEdge
                + (deck.contentInset + deck.contextTrayTuckedEdge) * contextTrayMotion.progress)
        y: deck.contextTrayOutside ? deck.contextTrayOuterTop
            : Math.max(deck.opticalTop, deckFrame.y + deckFrame.managedBodyTop)
        width: Math.round(deck.contextTrayTuckedEdge
            + (deck.contextTrayShellWidth - deck.contextTrayTuckedEdge) * contextTrayMotion.progress)
        // Keep the body format in the in-deck fallback too, unless the
        // usable window is even shorter. Only the viewport clips in motion.
        height: deck.contextTrayOutside ? deck.contextTrayOuterHeight
            : Math.max(0, Math.min(deck.sidecarChassisHeight, deckFrame.y + deckFrame.height - deck.contentInset - y))
        visible: deck.menuOpen && width > 0 && height > 0
        enabled: contextTrayMotion.ready
        clip: true
        // The side-entry case and guide overlap sit under the deck lip.
        // Only the genuinely constrained in-deck fallback needs foreground.
        z: !deck.contextTrayOutside && contextTrayMotion.progress > 0 ? 50 : deckFrame.z - .1
        NativeSidecarDockReturn { nativeHost: contextNativeHost.item }
        PlasticTopDeck {
            id: contextTrayChassis
            parent: deck.contextNativeOwner?.faceHost ?? contextTray
            objectName: "mediaDeckContextTrayChassis"
            width: deck.contextTrayShellWidth
            height: deck.contextTrayShellHeight
            straightCornerCut: deck.contextTrayCornerCut
            stableGrainHeight: height
            plastic: deck.housingMaterial.base
            plasticEdge: deck.housingMaterial.edge
            plasticHighlight: deck.housingMaterial.highlight
            recessShadow: deck.housingMaterial.recess
            sceneLight: deck.plasticSceneLight
            readonly property bool rimHovered: trayHover.hovered || contextTrayOpener.containsMouse
                || rightSidePanelKey.containsMouse || sideMixerKey.containsMouse || receiverBayKey.containsMouse
            readonly property bool rimPressed: trayFacePress.active || contextTrayOpener.pressed
                || rightSidePanelKey.pressed || sideMixerKey.pressed || receiverBayKey.pressed
            readonly property color rimInk: rimPressed ? Colors.magenta : rimHovered ? deck.externalHoverOrange : Colors.cyan
            HoverHandler {
                id: trayHover
                enabled: contextTrayMotion.ready
                blocking: false
            }
            PointHandler {
                id: trayFacePress
                enabled: contextTrayMotion.ready
                acceptedButtons: Qt.LeftButton
            }
            Canvas {
                id: trayRim
                objectName: "mediaDeckContextTrayRim"
                anchors.fill: parent
                readonly property color ink: contextTrayChassis.rimInk
                readonly property real inkStrength: contextTrayChassis.rimHovered || contextTrayChassis.rimPressed ? .86 : .58
                onInkChanged: requestPaint()
                onInkStrengthChanged: requestPaint()
                onAvailableChanged: if (available) requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const e = 1.25, c = contextTrayChassis.cut - (2 - Math.SQRT2) * e;
                    if (c < e || width <= 2 * c || height <= 2 * c) return;
                    ctx.beginPath();
                    ctx.moveTo(c, e);
                    ctx.lineTo(width-c, e); ctx.lineTo(width-e, c);
                    ctx.lineTo(width-e, height-c); ctx.lineTo(width-c, height-e);
                    ctx.lineTo(c, height-e); ctx.lineTo(e, height-c);
                    ctx.lineTo(e, c); ctx.closePath();
                    ctx.strokeStyle = Qt.alpha(ink, inkStrength);
                    ctx.lineWidth = 1.35;
                    ctx.stroke();
                }
            }
            TextHashGlow {
                safeSource: trayRim
                foregroundColor: trayRim.ink
                opacity: contextTrayChassis.rimHovered || contextTrayChassis.rimPressed
                    ? VisualLanguage.textHashOpacity : .42
            }
        }
        Item {
            id: trayDisplaySelector
            objectName: "mediaDeckTrayDisplaySelector"
            // Mount at the same outer top seam as the PX-7 source selector.
            // A two-pixel underlap locates the thumb against the actual case.
            parent: deck.contextNativeOwner?.shadowHost ?? deck.contentItem
            readonly property int mountInset: deck.contextTrayCornerCut + 4
            width: 46
            height: 20
            x: (deck.contextNativeOwner ? deck.contextNativeOwner.leftBand : contextTray.x) + mountInset
            y: (deck.contextNativeOwner ? deck.contextNativeOwner.faceTop : contextTray.y) - height + 2
            visible: (deck.contextNativeOwner || (deck.menuOpen && contextTray.visible))
                && contextTrayMotion.ready && deck.contextTrayShellWidth >= mountInset + width + 12
                && (deck.contextNativeOwner || (contextTray.width >= mountInset + width && y >= 0))
            enabled: visible
            z: deck.contextNativeOwner ? -.1 : contextTray.z + .01
            readonly property int thumbWidth: 9
            readonly property int firstStop: 8
            readonly property int stopSpacing: 15
            readonly property int thumbLeft: firstStop + stopSpacing * deck.contextTrayDisplayPosition - Math.floor(thumbWidth / 2)
            activeFocusOnTab: enabled
            Accessible.role: Accessible.Button
            Accessible.name: "PX-3 picture display: " + (deck.contextTrayDisplayPosition === 0 ? "Linked" : "Solo")
            Accessible.description: "Linked or Solo. Third notch reserved."
            Accessible.onPressAction: cycle()

            function pick(position) {
                if (!enabled) return;
                if (position === 0 || position === 1) deck.contextTrayDisplayPosition = position;
            }
            function pickAt(x) { pick(Math.round((x - firstStop) / stopSpacing)); }
            // The tab has no in-between position. Require a small extra push
            // across the midpoint when dragging, so a detent does not chatter.
            function dragAt(x) {
                const current = deck.contextTrayDisplayPosition;
                const stop = firstStop + current * stopSpacing;
                const offset = x - stop;
                if (Math.abs(offset) >= stopSpacing / 2 + 2)
                    pickAt(x);
            }
            function cycle() { pick(1 - deck.contextTrayDisplayPosition); }
            Keys.onPressed: event => {
                switch (event.key) {
                case Qt.Key_Left: pick(deck.contextTrayDisplayPosition - 1); break;
                case Qt.Key_Right: pick(deck.contextTrayDisplayPosition + 1); break;
                case Qt.Key_Home: pick(0); break;
                case Qt.Key_End: pick(1); break;
                case Qt.Key_Space:
                case Qt.Key_Enter:
                case Qt.Key_Return: if (!event.isAutoRepeat) cycle(); break;
                default: return;
                }
                event.accepted = true;
            }

            Repeater {
                model: 3
                delegate: Item {
                    required property int index
                    objectName: "mediaDeckTrayDisplayDetent" + index
                    x: trayDisplaySelector.firstStop + index * trayDisplaySelector.stopSpacing - 1.5
                    y: trayDisplaySelector.height - 1
                    width: 3
                    height: 2
                    Rectangle {
                        width: parent.width
                        height: 1
                        color: "#3b2f43"
                    }
                    Rectangle {
                        y: 1
                        width: parent.width
                        height: 1
                        color: index === 2 ? "#433647" : "#85758f"
                        opacity: 0.58
                    }
                }
            }
            Shape {
                id: trayDisplaySelectorThumb
                objectName: "mediaDeckTrayDisplaySelectorThumb"
                ExternalContactShadow {
                    objectName: "mediaDeckPx3SelectorContactShadow"
                    corner: 2.5
                    offsetX: 0.85
                    offsetY: 1.55
                    opacity: 0.56
                }
                x: trayDisplaySelector.thumbLeft
                y: trayDisplayThumbPointer.pressed ? 2 : 0
                width: trayDisplaySelector.thumbWidth
                height: parent.height - y
                readonly property real rightChamfer: 2.5
                readonly property bool hoverAccent: trayDisplaySelector.enabled && trayDisplayThumbPointer.containsMouse && !trayDisplayThumbPointer.pressed
                readonly property string frontShapePath: "M 1 .5 H " + (width - rightChamfer - .5)
                    + " L " + (width - .5) + " 3 V " + (height - .5) + " H .5 V 1 Z"
                preferredRendererType: Shape.CurveRenderer
                ExternalHoverBleed {
                    objectName: "mediaDeckTrayDisplayHoverBleed"
                    corner: trayDisplaySelectorThumb.rightChamfer
                    topRightChamfer: true
                    pressedPaint: trayDisplayThumbPointer.pressed
                    visible: trayDisplaySelector.enabled && (trayDisplaySelectorThumb.hoverAccent || pressedPaint)
                }
                ShapePath {
                    strokeWidth: 0.7
                    strokeColor: trayDisplaySelector.activeFocus ? "#b0a4bd" : "#82748d"
                    fillGradient: LinearGradient {
                        x1: 0; y1: 0; x2: 0; y2: trayDisplaySelectorThumb.height
                        GradientStop { position: 0; color: "#aaa1b3" }
                        GradientStop { position: 0.31; color: "#71677d" }
                        GradientStop { position: 0.8; color: "#4a4058" }
                        GradientStop { position: 1; color: "#2a1f32" }
                    }
                    PathSvg { path: trayDisplaySelectorThumb.frontShapePath }
                }
                ShapePath {
                    strokeWidth: 0
                    fillColor: "#605469"
                    PathSvg {
                        path: "M " + (trayDisplaySelectorThumb.width - trayDisplaySelectorThumb.rightChamfer - .5)
                            + " .8 L " + (trayDisplaySelectorThumb.width - .85) + " 3.1 V " + (trayDisplaySelectorThumb.height - .85)
                            + " H " + (trayDisplaySelectorThumb.width - trayDisplaySelectorThumb.rightChamfer - .5) + " Z"
                    }
                }
                Rectangle {
                    x: 2
                    y: 2
                    width: 1
                    height: parent.height - 5
                    color: "#a08eab"
                }
            }
            MouseArea {
                id: trayDisplayThumbPointer
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: true
                onPressed: mouse => {
                    trayDisplaySelector.forceActiveFocus();
                    trayDisplaySelector.pickAt(mouse.x);
                }
                onPositionChanged: mouse => {
                    if (pressed) trayDisplaySelector.dragAt(mouse.x);
                }
            }
        }

        GohuText {
            id: contextTrayTitle
            objectName: "mediaDeckContextTrayGrip"
            parent: contextTrayChassis
            x: 8; y: 4
            width: Math.max(0, Math.min(120, parent.width - x - 8)); height: 19
            text: "PX//3  CONTROL TRAY"
            color: Colors.cyan
            font.pixelSize: 11
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 9
            elide: Text.ElideRight
        }
        GohuText {
            parent: contextTrayChassis
            x: Math.max(contextTrayTitle.x + contextTrayTitle.width + 5, parent.width - width - 11)
            y: 4
            width: 59
            height: 19
            visible: x + width <= parent.width - 7
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignRight
            text: contextWifiAntenna.label
            font.pixelSize: 8
            color: contextWifiAntenna.enforcementReady && contextWifiAntenna.internetIntentEnabled
                ? Colors.cyan : "#898390"
        }
        HiFiJackFixedCollar {
            id: trayPatchIn
            parent: deck.trayFittingParent
            objectName: "mediaDeckTrayAudioIn"
            // The fixed bottom collar sits outside the clip of the moving
            // tray. Its painted lip remains the authoritative snap position.
            readonly property real mountX: contextSourceKey.volumeLeft + (contextSourceKey.originalFaderSpan - width) / 2
            // Leave a shallow 10% seam overlap so the collar reads as a mounted fitting.
            readonly property real mountY: contextTrayChassis.height - height * .10
            x: deck.trayFittingLeft + mountX
            y: deck.trayFittingTop + mountY
            z: contextTray.z + .01
            width: JackDimensions.collarSpan * deck.sharedJackScale
            portScale: deck.sharedJackScale
            levelLight: trayAudio.muted ? "muted" : trayAudio.active ? "live" : "idle"
            visible: deck.trayPortRevealed(mountX,width) && trayVolume.visible
                && mountX >= deck.contextTrayCornerCut
                && mountY >= trayVolume.y + trayVolume.height
            Accessible.role: Accessible.Graphic
            Accessible.name: "Tray stereo audio input (PX-6 Main Mix)"
        }
        // The collars admit only their exact passive RCA channel profile.
        // The original 3.5 mm input remains a separate audio owner.
        Item {
            id: contextTrayRcaMount
            objectName: "mediaDeckContextTrayRcaMount"
            parent: deck.trayFittingParent
            x: deck.trayFittingLeft
            y: trayPatchIn.y
            z: contextTray.z + .01
            width: deck.contextTrayShellWidth
            height: rcaBank.height
            visible: deck.trayHardwarePainted && !!rcaBank.placement
                && !!deck.screen && (!!deck.contextNativeOwner || y + height + deck.dragScreenTop <= deck.screen.height)
            MediaDeckRcaBank {
                id: rcaBank
                objectName: "mediaDeckContextTrayRcaBank"
                analogRight: trayPatchIn.x + trayPatchIn.width - deck.trayFittingLeft
                nextHardwareLeft: Math.min(contextTrayUsbCBottom.x,contextTrayHdmiBottom.x) - deck.trayFittingLeft
                chassisWidth: deck.contextTrayShellWidth
                exposedWidth: deck.trayHardwareExposedWidth
                socketWidth: trayPatchIn.width
                socketHeight: trayPatchIn.height
            }
        }
        Item {
            id: trayRhythm
            parent: contextTrayChassis
            x:contextTrayGlass.x; y:contextTrayGlass.y
            width:contextTrayGlass.width; height:contextTrayGlass.height
            z:100
            clip:true
            visible:active
            readonly property bool allowed: deck.menuOpen && deck.contextTrayOutside && contextTrayMotion.ready
                && !deck.contextTrayCompassOpen && !(deckFrame.managedChrome.item?.contextualMenuOpen ?? false)
                && contextTrayNav.visible && contextSelectorRow.beamContextTools && contextSoulActionDock.visible
                && width>=135 && height>=70
            property bool active:false
            property double started:0
            property int elapsed:0
            property var game:TrayRhythm.start()
            onAllowedChanged: if (!allowed) active=false
            function toggle() {
                if (active) { active=false; return; }
                if (!allowed) return;
                game=TrayRhythm.start();
                elapsed=0;
                started=Date.now();
                active=true;
            }
            function press(key) {
                if (!active || !allowed) return;
                game=TrayRhythm.click(game,key,Math.max(elapsed,Date.now()-started));
            }
            Timer {
                interval:20; repeat:true
                running:trayRhythm.active && trayRhythm.game.index<TrayRhythm.beats.length
                onTriggered: {
                    trayRhythm.elapsed=Math.max(trayRhythm.elapsed,Date.now()-trayRhythm.started);
                    trayRhythm.game=TrayRhythm.advance(trayRhythm.game,trayRhythm.elapsed);
                }
            }
            Rectangle { anchors.fill:parent; color:"#100d21" }
            Text {
                anchors.horizontalCenter:parent.horizontalCenter; y:5
                text:"CLICK PRACTICE / "+trayRhythm.game.score+" OF "+TrayRhythm.beats.length
                color:"white"; font.pixelSize:10
            }
            Rectangle { id:rhythmLine; x:8; width:parent.width-16; y:parent.height-29; height:2; color:"#ec94e8" }
            Repeater {
                model:TrayRhythm.beats
                delegate:Text {
                    required property string modelData
                    required property int index
                    readonly property real lead:TrayRhythm.when(index)-trayRhythm.elapsed
                    visible:index>=trayRhythm.game.index && lead>=-TrayRhythm.windowMs && lead<=850
                    x:(trayRhythm.width-width)/2
                    y:rhythmLine.y-height/2-lead*Math.max(0,rhythmLine.y-23)/850
                    text:modelData; color:"#e1f1ff"; font.pixelSize:14; font.bold:true
                }
            }
            Text {
                anchors.horizontalCenter:parent.horizontalCenter; anchors.bottom:parent.bottom
                anchors.bottomMargin:4
                text:(trayRhythm.game.index>=TrayRhythm.beats.length ? "Done" : trayRhythm.game.notice)
                    +" / Right-click SOURCE to exit"
                font.pixelSize:10; color:"white"
            }
        }
        ActionButton {
            id: contextSourceKey
            objectName: "mediaDeckContextTraySource"
            parent: contextTrayChassis
            readonly property int footerGap: 7
            readonly property int footerMargin: 10
            // Restore equal room for the two footer banks around SOURCE.
            readonly property int bandHeight: 36
            readonly property int bandTop: contextTrayNav.y + contextTrayNav.height + footerGap
            readonly property int reservedDepth: bandHeight + footerGap + footerMargin
                + (contextSelectorRow.beamContextTools ? 0 : contextSelectorRow.height + 4)
            readonly property int buttonGap: 4
            readonly property int volumeGap: parent.width < 216 ? 4 : 5
            readonly property int footerMarginX: parent.width < 216 ? 8 : volumeLeft
            x: Math.round((parent.width - width) / 2)
            readonly property int volumeLeft: 11
            readonly property int muteDiameter: Math.max(20, Math.min(24,Math.floor(parent.width * .092)))
            readonly property int volumeMuteLane: muteDiameter + 4
            // Preserve the existing physical audio-in mount independently
            // of the footer reflow (its point is also a cord anchor).
            readonly property int legacyCapWidth: Math.min(42,Math.max(36,Math.floor((parent.width - 121) / 2)))
            readonly property int legacySetLeft: Math.round((parent.width - (2 * legacyCapWidth + buttonGap)) / 2)
            readonly property real originalFaderSpan: Math.max(0, Math.min(76,
                legacySetLeft - volumeLeft - 5,
                parent.width - (legacySetLeft + 2 * legacyCapWidth + buttonGap + 6) - 9 - 12))
            readonly property real faderSpan: Math.max(0, Math.min(76,
                x - footerMarginX - volumeMuteLane - volumeGap,
                parent.width - footerMarginX - volumeMuteLane - (x + width) - volumeGap))
            readonly property real footerBankWidth: volumeMuteLane + faderSpan
            readonly property real faderLead: parent.width - footerMarginX - footerBankWidth
            // Center the resting molded face on the Volume track itself.
            y: trayVolume.y + trayVolumeFader.y + (trayVolumeFader.height - artworkFaceHeight) / 2 - 2
            width: Math.min(42, Math.max(32, Math.floor((parent.width - 127) / 2)))
            height: trayVolumeFader.height + 10 // 3 px taller visible molded face.
            capsuleMoldedFace: true
            shadeRoundMoldedFace: true
            showLabel: false
            contentPadding: 2
            plasticMaterial: deck.plasticMaterial
            accentColor: Colors.cyan
            interactive: deck.menuOpen && contextTrayMotion.ready
            activeFocusOnTab: interactive
            acceptedButtons: Qt.LeftButton | (trayRhythm.allowed || trayRhythm.active ? Qt.RightButton : Qt.NoButton)
            Accessible.role: Accessible.Button
            Accessible.name: "Control Tray source: " + (deck.contextTraySource === "HI-FI"
                ? "Hi-Fi linked display." : deck.contextTrayOpticalOnly ? "Optical video input."
                : deck.contextTrayVisualizer ? "Saved PX-7 WAV visualizer."
                : deck.contextTrayUsbStatusReady ? "USB-C, PX-9 status: " + deck.contextTrayUsbStatus
                : deck.contextTrayNoSignal ? deck.contextTraySource + " input, no signal."
                : deck.contextTrayHdmiLinked ? "HDMI input from PX-9." : deck.contextTraySource + " tool.")
            Accessible.description: "Switch to the next source; right-click for click practice"
            Accessible.onPressAction: if (interactive && !trayRhythm.active) deck.cycleContextTraySource()
            Keys.onReturnPressed: event => { if (interactive && !trayRhythm.active && !event.isAutoRepeat) deck.cycleContextTraySource(); }
            Keys.onSpacePressed: event => { if (interactive && !trayRhythm.active && !event.isAutoRepeat) deck.cycleContextTraySource(); }
            onTriggered: if (!trayRhythm.active) deck.cycleContextTraySource()
            onRightClicked: trayRhythm.toggle()
            Image {
                objectName: "mediaDeckContextSourceRootIcon"
                width: 21; height: 21
                anchors.centerIn: parent
                visible: deck.contextTraySource === "SOUL" || deck.contextTraySource === "TESSERACT"
                source: deck.contextTraySource === "SOUL"
                    ? "../assets/prism/soul-kudo-compact.svg"
                    : "../assets/resize/cube-v14a.svg"
                fillMode: Image.PreserveAspectFit
            }
            Canvas {
                width: 15; height: 15
                scale: 1.4
                anchors.centerIn: parent
                readonly property string sourceMode: deck.contextTraySource
                visible: sourceMode !== "SOUL" && sourceMode !== "TESSERACT"
                readonly property color ink: contextSourceKey.foregroundColor
                onSourceModeChanged: requestPaint()
                onInkChanged: requestPaint()
                onAvailableChanged: if (available) requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.strokeStyle = ink;
                    ctx.lineWidth = 1.20;
                    ctx.lineJoin = "round";
                    ctx.lineCap = "round";
                    ctx.beginPath();
                    if (sourceMode === "PRISM") {
                        TrayPrismArtwork.paintHardwareLine(ctx,width,height,contextTrayNav.prismPalette);
                        return;
                    } else if (sourceMode === "OPTICAL") {
                        ctx.arc(7.5,7.5,5.2,0,Math.PI*2);
                        ctx.moveTo(9,7.5); ctx.arc(7.5,7.5,1.5,0,Math.PI*2);
                    } else if (sourceMode === "VISUALIZER") {
                        ctx.moveTo(1.6,7.5); ctx.lineTo(3.6,7.5); ctx.lineTo(4.8,4);
                        ctx.lineTo(6.6,11); ctx.lineTo(8.2,3); ctx.lineTo(9.8,10);
                        ctx.lineTo(11.4,7.5); ctx.lineTo(13.4,7.5);
                    } else if (sourceMode === "HDMI") {
                        ctx.moveTo(1.6,4.7); ctx.lineTo(13.4,4.7);
                        ctx.lineTo(13.4,9.0); ctx.lineTo(10.9,11.0);
                        ctx.lineTo(4.1,11.0); ctx.lineTo(1.6,9.0); ctx.closePath();
                        ctx.moveTo(4.2,7.5); ctx.lineTo(10.8,7.5);
                    } else if (sourceMode === "USB-C") {
                        ctx.roundedRect(1.55,4.6,11.9,6.2,3.1,3.1);
                        ctx.moveTo(4.9,7.7); ctx.lineTo(10.1,7.7);
                    } else {
                        ctx.rect(1.55,3.75,11.9,7.65);
                        ctx.moveTo(3.8,7.85); ctx.lineTo(5.6,7.85);
                        ctx.lineTo(6.8,6); ctx.lineTo(8.5,9.25);
                        ctx.lineTo(9.65,7.85); ctx.lineTo(11.25,7.85);
                    }
                    ctx.stroke();
                }
            }
        }
        Item {
            id: trayVolume
            objectName: "mediaDeckTrayVolume"
            parent: contextTrayChassis
            x: contextSourceKey.footerMarginX + contextSourceKey.volumeMuteLane
            y: contextSourceKey.bandTop + 2
            width: contextSourceKey.faderSpan; height: 30
            visible: width >= 16
            readonly property bool hdmi: deck.contextTrayHdmiSelected
            readonly property bool monitorActive: hdmi ? !!tinyVideo.hdmiMonitorDeviceId : trayAudio.active
            readonly property bool monitorMuted: hdmi ? tinyVideo.hdmiMonitorMuted : trayAudio.muted
            readonly property string monitorRequest: hdmi ? tinyVideo.hdmiMonitorTicket : trayAudio.request
            readonly property string monitorStatus: hdmi ? tinyVideo.hdmiMonitorStatus : trayAudio.status
            function togglePicker() {
                if (hdmi) {
                    trayAudio.choosing=false;
                    tinyVideo.toggleHdmiMonitorPicker();
                } else trayAudio.togglePicker();
            }
            function setMonitorMuted(mute) {
                if (hdmi) tinyVideo.hdmiMonitorMuted=mute;
                else trayAudio.setMuted(mute);
            }
            MouseArea {
                id: trayVolumeOutput
                objectName: "mediaDeckTrayVolumeOutputPicker"
                anchors.fill: trayVolumeFader
                z: 2
                enabled: (trayVolume.hdmi ? tinyVideo.hdmiMonitorCanChoose : !!trayAudio.eligibleSource) && !deck.contextTrayCompassOpen
                acceptedButtons: Qt.RightButton
                activeFocusOnTab: enabled
                Accessible.role: Accessible.Button
                Accessible.name: "Tray volume: choose separate audio output"
                Accessible.description: trayVolume.monitorStatus
                Accessible.onPressAction: if (enabled) trayVolume.togglePicker()
                Keys.onReturnPressed: event => { if (!event.isAutoRepeat) trayVolume.togglePicker(); }
                Keys.onSpacePressed: event => { if (!event.isAutoRepeat) trayVolume.togglePicker(); }
                onClicked: trayVolume.togglePicker()
            }
            MediaDeckHushMuteKey {
                objectName: "mediaDeckTrayMute"
                width: contextSourceKey.muteDiameter
                x: -contextSourceKey.volumeMuteLane
                y: trayVolumeFader.y + (trayVolumeFader.height - height) / 2
                mediaRoundHardware: true
                muteKeyPlastic: deck.plasticMaterial.base
                volumeActionPlastic: deck.plasticMaterial
                target: trayVolume.monitorActive ? trayVolume.monitorRequest : null
                targetLabel: "Tray audio"
                muted: trayVolume.monitorMuted
                canMute: trayVolume.monitorActive
                acceptedButtons: Qt.LeftButton
                function activateCurrent() {
                    if (interactive && target && target === trayVolume.monitorRequest) trayVolume.setMonitorMuted(!trayVolume.monitorMuted);
                }
                Accessible.description: "Changes only the Control Tray monitor"
                Accessible.onPressAction: activateCurrent()
                Keys.onSpacePressed: event => { if (!event.isAutoRepeat) activateCurrent(); }
                Keys.onReturnPressed: event => { if (!event.isAutoRepeat) activateCurrent(); }
                onToggleRequested: (request, previousMuted) => {
                    if (canMute && request === trayVolume.monitorRequest && previousMuted === trayVolume.monitorMuted)
                        trayVolume.setMonitorMuted(!previousMuted);
                }
            }
            SelectorSlider {
                id: trayVolumeFader
                objectName: "mediaDeckTrayAudioVolumeFader"
                y: Math.round((contextSourceKey.bandHeight - height) / 2) - 2
                width: parent.width; height: 17
                selectorProfile: "step"; horizontalLayout: true; horizontalTrackInset: 1
                insetPlastic: deck.sliderPlastic
                facetedJoystickGrip: true
                handleColor: Colors.joystickFaceGray
                handleGlowColor: Colors.magenta
                horizontalHandleHoverGlowColor: Colors.orange
                handlePressedGlowColor: Colors.magenta
                enabledSlider: trayVolume.monitorActive; currentValue: trayVolume.hdmi ? tinyVideo.hdmiMonitorGain : trayAudio.gain
                onValueRequested: level => {
                    if (trayVolume.hdmi) tinyVideo.hdmiMonitorGain=level;
                    else trayAudio.setGain(level);
                }
                minimumValue: 0; maximumValue: 100; valueStep: 5
                showIndexReadout: false
                Accessible.name: "Tray volume"
                Accessible.description: trayVolume.monitorStatus
            }
        }
        MediaDeckTrayPictureFaders {
            id: trayPictureFaders
            parent: contextTrayChassis
            x: contextSourceKey.faderLead
            y: contextSourceKey.bandTop
            width: contextSourceKey.footerBankWidth
            height: contextSourceKey.bandHeight
            // Keep the molded H/S/B hardware in place when the signal is
            // absent, bypassed, or behind the audio picker.
            visible: width >= 31
            adjustmentAvailable: !deck.contextTrayGradeBypass && !deck.contextTrayAudioPickerOpen
                && contextTrayCanPresentVideo && width >= 31 && tinyVideo.pictureGradeSupported
                && (tinyVideo.trayOnlyPresenting || tinyVideo.traySpanning)
            solo: deck.contextTrayDisplaySolo
            grade: deck.contextTrayActiveGrade
            material: deck.sliderPlastic
            onAdjust: (channel,value) => deck.setTrayPictureGrade(channel,value)
        }
        RecessedScreenPocket {
            id: contextTrayGlass
            objectName: "mediaDeckContextTrayScreen"
            parent: contextTrayChassis
            // Let the real molded chassis show through two extra pixels
            // on each horizontal side; leave the top/bottom geometry alone.
            readonly property int sidePlastic: 2
            x: Math.round((contextTrayChassis.width - width) / 2)
            y: 25
            width: Math.max(0, Math.min(displaySection.width, contextTrayChassis.width - 2 * deck.contextTrayGlassSideMargin)
                - 2 * sidePlastic)
            height: Math.max(0, Math.min(displaySection.height, contextTrayChassis.height - y - (5 + 113 + contextTrayNav.addedSizeTrackDepth) - contextSourceKey.reservedDepth))
            housingPalette: deck.housingMaterial
            inset: 14
            fillColor: Colors.dark
            fillOpacity: 1
            borderColor: Colors.cyan
            borderOpacity: .68
            Item {
                id: contextMenuMount
                anchors.fill: parent
                anchors.bottomMargin: contextMenuActionHint.height
                clip: true
            }
            HiFiScreenText {
                id: contextMenuActionHint
                objectName: "mediaDeckContextMenuActionHint"
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 7; bottomMargin: 0 }
                height: 14
                z: 1
                visible: !deck.contextTrayCompassOpen && (deckFrame.managedChrome.item?.contextualMenuOpen ?? false)
                    && text.length > 0
                clip: true
                text: contextTrayNav.actionHint
                color: Colors.cyan
                font.pixelSize: 7
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }
            Item {
                id: contextVideoAperture
                objectName: "mediaDeckTrayVideoAperture"
                anchors.fill: parent
                clip: true
                anchors.topMargin: 22
                anchors.bottomMargin: 20
                Loader {
                    anchors.fill: parent
                    active: tinyVideo.traySpanning
                    sourceComponent: ShaderEffectSource {
                        sourceItem: tinyVideo.spanSource
                        sourceRect: tinyVideo.traySourceRect
                        hideSource: true
                    }
                }
            }
            HiFiScreenText {
                anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                visible: !deck.contextTrayVisualizer && !tinyVideo.traySpanning && !tinyVideo.trayOnlyPresenting
                    && !(deckFrame.managedChrome.item?.contextualMenuOpen ?? false)
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
                objectName: "mediaDeckContextTrayIdleLabel"
                text: deck.contextTraySignalReadout()
                wrapMode: Text.Wrap
                color: deck.contextTrayNoSignal ? Colors.orange : Colors.cyan
                font.pixelSize: 11
            }
            Column {
                objectName: "mediaDeckTrayVisualizerPage"
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 7 }
                spacing: 3
                visible: deck.contextTrayVisualizer && !deck.contextTrayCompassOpen
                HiFiScreenText {
                    width: parent.width
                    text: "VISUALIZER / SAVED WAV"
                    color: Colors.cyan
                    font.pixelSize: 10
                }
                Canvas {
                    width: parent.width
                    height: Math.max(0, Math.min(90, contextTrayGlass.height - 96))
                    visible: height > 8 && !!report
                    readonly property var report: trayVisualizer.result
                    onReportChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        if (!report) return;
                        if (report.bands.length) {
                            const step = width / report.bands.length;
                            for (let i = 0; i < report.bands.length; ++i) {
                                const level = (report.bands[i].dbfs + 72) / 72;
                                const barHeight = Math.max(0, height - 3) * level;
                                ctx.fillStyle = "#345e69";
                                ctx.fillRect(i * step + 2,height - 1,Math.max(1,step - 4),1);
                                ctx.fillStyle = Colors.cyan;
                                ctx.fillRect(i * step + 2,height - 2 - barHeight,Math.max(1,step - 4),barHeight);
                            }
                            return;
                        }
                        const mid = height / 2, edge = mid - 1;
                        ctx.strokeStyle = "#345e69";
                        ctx.beginPath(); ctx.moveTo(0,mid); ctx.lineTo(width,mid); ctx.stroke();
                        ctx.strokeStyle = Colors.cyan;
                        ctx.lineWidth = Math.max(1, width / report.peaks.length * .68);
                        ctx.beginPath();
                        for (let i = 0; i < report.peaks.length; ++i) {
                            const x = (i + .5) * width / report.peaks.length;
                            ctx.moveTo(x,mid - edge * report.peaks[i][1] / 32768);
                            ctx.lineTo(x,mid - edge * report.peaks[i][0] / 32768);
                        }
                        ctx.stroke();
                    }
                }
                HiFiScreenText {
                    width: parent.width
                    text: trayVisualizer.notice || (trayVisualizer.result
                        ? (trayVisualizer.result.bands.length ? "AVERAGED SPECTRUM / " : "WAVEFORM / ")
                            + (trayVisualizer.result.frames / trayVisualizer.result.sampleRate).toFixed(1) + " S"
                        : deck.contextTrayWavSelection?.caption || "SELECT AND STOP ONE PX-7 WAV")
                    elide: Text.ElideRight
                    color: Colors.white
                    font.pixelSize: 8
                }
                ActionButton {
                    objectName: "mediaDeckTrayAnalyzeSelectedWav"
                    label: "ANALYZE SELECTED WAV"
                    width: Math.min(parent.width, 117)
                    height: 20
                    labelPixelSize: 8; contentPadding: 2
                    plasticMaterial: deck.plasticMaterial
                    interactive: trayVisualizer.ready
                    onTriggered: trayVisualizer.analyze()
                }
            }
            Rectangle {
                id: trayOutputPage
                objectName: "mediaDeckTrayAudioOutputPage"
                anchors.fill: parent
                readonly property bool hdmi: tinyVideo.hdmiMonitorChoosing
                readonly property var outputs: hdmi ? tinyVideo.hdmiMonitorOutputs : trayAudio.outputs
                visible: deck.contextTrayAudioPickerOpen
                z: 9
                color: "#100b19"
                MouseArea { anchors.fill: parent }
                Column {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 4
                    HiFiScreenText {
                        width: parent.width
                        text: trayOutputPage.hdmi ? "HDMI AUDIO / CHOOSE OUTPUT" : "TRAY AUDIO / SEPARATE OUTPUT"
                        color: Colors.cyan; font.pixelSize: 8
                    }
                    ListView {
                        width: parent.width
                        height: Math.max(0,parent.height - 43)
                        clip: true
                        model: trayOutputPage.outputs
                        delegate: ActionButton {
                            required property var modelData
                            label: trayOutputPage.hdmi ? modelData.description : modelData.name
                            width: ListView.view.width
                            height: 20
                            onTriggered: trayOutputPage.hdmi ? tinyVideo.chooseHdmiMonitor(modelData.id) : trayAudio.choose(modelData)
                        }
                        HiFiScreenText {
                            visible: !trayOutputPage.outputs.length
                            text: "NO SEPARATE OUTPUT AVAILABLE"
                            font.pixelSize: 8; color: Colors.orange
                        }
                    }
                    ActionButton {
                        label: "DISCONNECT"
                        width: parent.width; height: 18
                        interactive: trayOutputPage.hdmi ? !!tinyVideo.hdmiMonitorDeviceId : !!trayAudio.outputSerial
                        onTriggered: {
                            if (trayOutputPage.hdmi) tinyVideo.disconnectHdmiMonitor();
                            else { trayAudio.disconnect(); trayAudio.choosing = false; }
                        }
                    }
                }
            }
            Rectangle {
                objectName: "mediaDeckContextTrayCompass"
                anchors.fill: parent
                visible: deck.contextTrayCompassOpen
                color: "#100b19"
                Accessible.name: "Tray shortcuts. Up Source, left Tesseract, down Prism, right Soul."
                Repeater {
                    model: ["SOURCE","TESSERACT","PRISM","SOUL"]
                    Rectangle {
                        required property int index
                        required property string modelData
                        readonly property bool marked: deck.contextTrayCompassIndex === index
                        x: Math.round((parent.width-width) * (index === 1 ? .075 : index === 3 ? .925 : .5))
                        y: Math.round((parent.height-height) * (index === 0 ? .11 : index === 2 ? .89 : .5))
                        width: Math.min(82, Math.max(38,parent.width*.28))
                        height: Math.min(22,Math.max(12,parent.height*.21))
                        radius: 3
                        color: marked ? "#362452" : "#1c1230"
                        border.color: marked ? Colors.magenta : "#556b83"
                        HiFiScreenText {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: parent.modelData
                            color: parent.marked ? Colors.magenta : Colors.cyan
                            font.pixelSize: Math.min(9,Math.floor(parent.width/6.15))
                        }
                    }
                }
            }
        }
        MediaDeckContextTrayNavigation {
            id: contextTrayNav
            rhythmActive: trayRhythm.active
            onRhythmHit: key => trayRhythm.press(key)
            parent: contextTrayChassis
            x: Math.round((contextTrayChassis.width - width) / 2)
            y: contextTrayGlass.y + contextTrayGlass.height + 5
            width: Math.max(0, Math.min(218 + sizeLane, contextTrayChassis.width - 18))
            height: Math.max(0, Math.min(113 + addedSizeTrackDepth, contextTrayChassis.height - y - contextSourceKey.reservedDepth))
            visible: width >= minimumWidth && height >= 82
            enabled: contextTrayMotion.ready
            material: deck.plasticMaterial
            selectCapBase: deckFrame.managedHeaderPlasticMaterial.base
            preferredTuneCenter: trayPictureFaders.x + (trayPictureFaders.width - trayPictureFaders.labelGutter) / 2 - x
            page: deckFrame.managedChrome.item?.contextualNavigationPage ?? null
            beamContextTools: contextSelectorRow.beamContextTools
            beamPrismAvailable: deckFrame.managedChrome.item?.trayToolAvailable("prism") ?? false
            beamTesseractAvailable: deckFrame.managedChrome.item?.trayToolAvailable("tesseract") ?? false
            onBeamToolRequested: kind => deckFrame.managedChrome.item?.activateTrayTool(kind)
            backAvailable: deck.contextTrayCompassOpen || deck.contextTrayCanBack
            compassOpen: deck.contextTrayCompassOpen
            compassSelection: deck.contextTrayCompassIndex
            onToggleCompass: deck.toggleContextTrayCompass()
            onCompassDirection: (horizontal,vertical) => deck.contextTrayCompassMove(horizontal,vertical)
            onCompassConfirm: deck.contextTrayCompassConfirm()
            readonly property var sizeOwner: deckFrame.managedChrome.item
            traySizeTick: deck.contextTraySizeTick
            traySizeAvailable: deck.contextTrayOwnSizeAvailable
            onTraySizeTickRequested: tick => deck.requestContextTraySize(tick)
            ownerSizeTick: sizeOwner?.tesseractResizeProgress ?? -1
            ownerSizeAvailable: !!sizeOwner && sizeOwner.contextActive && sizeOwner.geometryReady
                && sizeOwner.tesseractResizeParent && !sizeOwner.dimensionLocked
                && Number.isInteger(ownerSizeTick) && ownerSizeTick >= 0 && ownerSizeTick <= 100
            onSizeTickRequested: tick => {
                if (enabled && ownerSizeAvailable) sizeOwner.requestResizeProgress(tick);
            }
            onBack: deck.contextTrayBack()
        }
        Item {
            id: contextSoulActionDock
            objectName: "mediaDeckContextTraySoulActionDock"
            parent: contextTrayChassis
            x: contextTrayNav.x + Math.max(contextTrayNav.sizeTrackRight + 4,
                contextTrayNav.selectCapBounds.x - 6)
            y: contextTrayNav.y + contextTrayNav.selectCapBounds.y + contextTrayNav.selectCapBounds.height + 4
            width: 33; height: 33
            visible: contextTrayNav.visible && y + height <= contextTrayChassis.height - 8
        }
        Row {
            id: contextSelectorRow
            objectName: "mediaDeckContextSelectorRow"
            parent: contextTrayChassis
            x: Math.max(deck.contextTrayGlassSideMargin, Math.round((contextTrayChassis.width - width) / 2))
            y: contextSourceKey.bandTop + contextSourceKey.bandHeight + 4
            spacing: 7
            readonly property bool localPopupActions: true
            readonly property bool roundActionCaps: true
            // Reversible experiment: restore the original two round caps
            // by disabling the Beam tool mapping. Keep the footer clearance.
            property bool beamContextTools: true
            width: beamContextTools ? 113 : implicitWidth
            height: beamContextTools ? contextSoulActionDock.height : implicitHeight
            readonly property Item soulActionHost: contextSoulActionDock
            readonly property bool rhythmActive: trayRhythm.active
            function rhythmHit(key) { trayRhythm.press(key); }
            // Reserve Soul's old slot without adding artwork or input.
            leftPadding: contextSoulActionDock.width + spacing
            readonly property bool scopeCovered: deck.contextTrayCompassOpen
        }
    }

    // Native housing carries the exact same #5288 full-width socket layout.
    readonly property Item trayFittingParent: contextNativeOwner?.accessoryHost ?? contextTray.parent
    readonly property real trayFittingLeft: contextNativeOwner?.leftBand ?? contextTray.x
    readonly property real trayFittingTop: contextNativeOwner?.faceTop ?? contextTray.y
    readonly property real trayFittingHeight: contextNativeOwner?.panelHeight ?? contextTray.height
    readonly property var trayTopDigitalRail: TrayHdmiRail.place(contextTrayShellWidth,
        contextTrayCornerCut,usbReceptacleWidth,contextTrayHdmiBottom.width,trayDisplaySelector.width)

    // A top-edge fitting sits outside the clipped tray face.
    MediaDeckUsbCReceptacle {
        id: contextTrayUsbC
        objectName: "mediaDeckContextTrayUsbCOut"
        parent: deck.trayFittingParent
        x: deck.trayFittingLeft + deck.trayTopDigitalRail.usbX
        y: deck.trayFittingTop - height + .15
        z: contextTray.z + .01
        visible: deck.trayPortRevealed(deck.trayTopDigitalRail.usbX,width)
            && (!!deck.contextNativeOwner || y + deck.dragScreenTop >= 0)
        deviceLabel: "Control Tray"
        useLabel: "output connector"
    }

    MediaDeckUsbCReceptacle {
        id: contextTrayUsbCMicIn
        objectName: "mediaDeckContextTrayUsbCMicIn"
        parent: deck.trayFittingParent
        x: deck.trayFittingLeft + deck.trayTopDigitalRail.micX
        y: contextTrayUsbC.y
        z: contextTray.z + .01
        visible: deck.trayPortRevealed(deck.trayTopDigitalRail.micX,width)
            && (!!deck.contextNativeOwner || y + deck.dragScreenTop >= 0)
        deviceLabel: "Control Tray"
        useLabel: "USB-C microphone input (physical fit only)"
    }

    // Separate HDMI fitting; an exact PX-9 OUT link can feed the same Tray
    // display and explicitly chosen audio monitor as the bottom socket.
    MediaDeckHdmiReceptacle {
        id: contextTrayHdmiTop
        objectName: "mediaDeckContextTrayHdmiTop"
        parent: deck.trayFittingParent
        width: contextTrayHdmiBottom.width
        height: contextTrayHdmiBottom.height
        x: deck.trayFittingLeft + deck.trayTopDigitalRail.hdmiX
        y: deck.trayFittingTop - height + .15
        rotation: 180
        z: contextTray.z + .01
        visible: deck.trayTopDigitalRail.fits && deck.trayPortRevealed(deck.trayTopDigitalRail.hdmiX,width)
            && (!!deck.contextNativeOwner || y + deck.dragScreenTop >= 0)
        fillMode: Image.PreserveAspectFit
        source: contextTrayHdmiBottom.source
        sourceSize: contextTrayHdmiBottom.sourceSize
        Accessible.role: Accessible.Graphic
        Accessible.name: "Control Tray top HDMI port"
        Accessible.description: "Receives PX-9 video with HDMI selected. Audio requires choosing a listening output."
    }

    MediaDeckUsbCReceptacle {
        id: contextTrayUsbCBottom
        objectName: "mediaDeckContextTrayUsbCOutBottom"
        parent: deck.trayFittingParent
        x: contextTrayHdmiBottom.x - 10 - width
        y: deck.trayFittingTop + deck.trayFittingHeight - .15
        rotation: 180
        z: contextTray.z + .01
        visible: deck.trayPortRevealed(x-deck.trayFittingLeft,width)
            && deck.screen && (!!deck.contextNativeOwner
                || y + Math.max(height, contextTrayHdmiBottom.height) + deck.dragScreenTop <= deck.screen.height)
        deviceLabel: "Control Tray"
        useLabel: "bottom output connector"
    }

    function trayEthernetPosition(whiteRight,usbLeft,socketWidth) {
        const available=usbLeft-whiteRight;
        return [whiteRight,usbLeft,socketWidth].every(Number.isFinite)
            && socketWidth>0 && available>=socketWidth+8 ? whiteRight+(available-socketWidth)/2 : -1;
    }
    MediaDeckEthernetSocket {
        id: trayEthernet
        objectName: "mediaDeckPx3Ethernet"
        parent: deck.trayFittingParent
        portScale: deck.baseJackScale
        readonly property real fittingX: rcaBank.placement
            ? deck.trayEthernetPosition(rcaBank.paintedRight,contextTrayUsbCBottom.x-deck.trayFittingLeft,width) : -1
        x: deck.trayFittingLeft + fittingX
        y: deck.trayFittingTop + deck.trayFittingHeight - .15
        z: contextTray.z + .01
        visible: fittingX>=0 && deck.trayPortRevealed(fittingX,width) && !!deck.screen
            && (!!deck.contextNativeOwner || y+height+deck.dragScreenTop<=deck.screen.height)
        Accessible.name: "PX-3 Ethernet connector (physical fit only)"
    }

    // HDMI proof is independent of USB and the analog Tray monitor.
    MediaDeckHdmiReceptacle {
        id: contextTrayHdmiBottom
        objectName: "mediaDeckContextTrayHdmiBottom"
        parent: deck.trayFittingParent
        width: Math.max(18, deck.usbReceptacleWidth * 1.15)
        height: Math.max(5, deck.usbReceptacleHeight * 1.20)
        x: deck.trayFittingLeft + deck.contextTrayShellWidth - deck.contextTrayCornerCut - 4 - width
        y: deck.trayFittingTop + deck.trayFittingHeight - .15
        z: contextTray.z + .01
        visible: deck.trayPortRevealed(x-deck.trayFittingLeft,width)
            && deck.screen && (!!deck.contextNativeOwner || y + height + deck.dragScreenTop <= deck.screen.height)
        fillMode: Image.PreserveAspectFit
        source: "../assets/icons/hifi-hdmi-receptacle.svg"
        sourceSize: Qt.size(Math.ceil(width * 2), Math.ceil(height * 2))
        Accessible.role: Accessible.Graphic
        Accessible.name: "Control Tray HDMI video input"
    }

    MediaDeckTrayWifiAntenna {
        id: contextWifiAntenna
        desktopGear: deck.desktopGearWorkspace
        workScreen: deck.screen
        projectSocketPoint: (socket,x,y) => deck.outputSocketPoint(socket,x,y)
        workOpener: {
            const p = contextTrayOpener.visible && contextTrayOpener.enabled
                ? (deck.contextNativeOwner
                    ? deck.contextNativeOwner.pointOnOutput(Qt.point(contextTrayOpener.x,contextTrayOpener.y),deck.screen)
                    : deck.outputSocketPoint(contextTrayOpener,0,0)) : null;
            return p ? Qt.rect(p.x,p.y,deck.contextTrayOpenerExposed,contextTrayOpener.height) : Qt.rect(0,0,0,0);
        }
        workOpenerArt: Component {
            Item {
                Item {
                    width: deck.contextTrayOpenerExposed
                    height: contextTrayOpener.height
                    clip: true
                    SidecarOpenerCap {
                        opener: contextTrayOpener
                        faceId: "mediaDeckContextTrayOpenerOverlayCap"
                        overhang: deck.contextTrayOpenerExposed
                        latched: deck.contextTrayMenuOpen
                    }
                }
            }
        }
        enforcementReady: true
        ownedAccessReady: deck.hifiInternetReady
        readonly property var nativeOwner: deck.contextNativeOwner
        readonly property bool parked: !nativeOwner && !deck.contextTrayDetached
            && !deck.contextTrayMenuOpen && contextTrayMotion.progress <= 0
        readonly property real physicalWall: nativeOwner ? nativeOwner.leftBand : contextTray.x
        // Where no outer left room exists, visibly seat the collar on a
        // small support on the fixed left tray pocket instead of clipping.
        readonly property real wall: !nativeOwner && !deck.contextTrayDetached
            ? Math.max(32,physicalWall) : physicalWall
        readonly property real hostTop: nativeOwner ? nativeOwner.faceTop : contextTray.y
        // End the mast lane above the first module cap. The collar and
        // artwork keep their common station and retain their hit mapping.
        readonly property real railRoom: deck.contextSwitchAntennaRoom
        readonly property real station: deck.contextSwitchModulesTop - deck.contextSwitchGap - height
        parent: nativeOwner?.shadowHost ?? deck.contentItem
        x: wall - width
        y: hostTop + station
        width: Math.max(0, Math.min(deck.contextTrayAntennaWidth, wall))
        height: Math.min(deck.contextTrayAntennaHeight, railRoom)
        visible: (!!nativeOwner || (deck.menuOpen && (parked || contextTray.visible)))
            && width >= 20 && height >= 38 && station + height <= deck.contextTrayShellHeight
        supportDepth: Math.max(0,wall - physicalWall)
        controlsHost: parked ? deck.contentItem : contextTrayChassis
        controlsLeft: parked ? deckFrame.x + 13 : -1
        controlsTop: parked ? deckFrame.y + 32 : 27
        attachedToHiFi: !deck.contextTrayDetached
        material: deck.plasticMaterial
        controlsReady: visible && (parked || contextTrayMotion.ready)
            && (nativeOwner || !deck.contextTrayDetached)
        z: nativeOwner ? -.1 : deckFrame.z + .1
    }
    MediaDeckEdgeRocker {
        id: trayPictureBypass
        objectName: "mediaDeckTrayPictureBypassRocker"
        parent: deck.contextNativeOwner?.shadowHost ?? deck.contentItem
        x: deck.contextSwitchBypassWall - deck.contextSwitchBypassOutset
        y: deck.contextSwitchHostTop + deck.contextSwitchBypassTop
        width: deck.contextSwitchBypassOutset + deck.sideRockerUnderlap
        height: deck.contextSwitchBypassHeight
        visible: deck.menuOpen && deck.contextSwitchRailFits && deck.contextSwitchBypassOutset >= 6
        enabled: visible && contextTrayMotion.ready
        z: deck.contextNativeOwner ? -.1 : deckFrame.z - .2
        containmentMask: Item { width: deck.contextSwitchBypassOutset; height: trayPictureBypass.height }
        bypassed: deck.contextTrayGradeBypass
        leftMounted: true
        artNamePrefix: "mediaDeckPx3Bypass"
        hoverInk: deck.externalHoverOrange
        pressInk: Colors.magenta
        Accessible.name: "Bypass PX-3 picture adjustments"
        Accessible.description: "Keeps the input, display output and picture settings."
        onBypassRequested: next => deck.contextTrayGradeBypass = next
    }
    MouseArea {
        id: contextTrayOpener
        objectName: "mediaDeckContextTrayOpener"
        parent: deck.contextNativeOwner?.shadowHost ?? deck.contentItem
        width: deck.contextTrayOpenerExposed + 4
        height: deck.contextSwitchCtlHeight
        x: deck.contextTrayOpenerAlignedX
        y: deck.contextTrayOpenerY
        z: deck.contextNativeOwner ? -.1 : contextTray.z - .1
        containmentMask: Item { width: deck.contextTrayOpenerExposed; height: contextTrayOpener.height }
        visible: (deck.contextNativeOwner || (deck.menuOpen && deck.contextSwitchRailFits)) && deck.contextTrayOpenerExposed > 0
        hoverEnabled: enabled
        acceptedButtons: Qt.LeftButton | (deck.contextTrayDetachAvailable || deck.contextTrayDetached ? Qt.RightButton : Qt.NoButton)
        cursorShape: Qt.PointingHandCursor
        activeFocusOnTab: enabled
        readonly property bool capInset: pressed || deck.contextTrayMenuOpen
        Accessible.role: Accessible.Button
        Accessible.name: "Hi-Fi control tray"
        Accessible.description: deck.contextTrayDetachAvailable ? "Open or close. Right-click to detach or redock." : "Open or close."
        Accessible.onPressAction: deck.toggleContextTray()
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) deck.toggleContextTray(); }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) deck.toggleContextTray(); }
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) deck.toggleNativeContextTray();
            else deck.toggleContextTray();
        }
        SidecarOpenerCap {
            objectName: "mediaDeckContextTrayOpenerCap"
            opener: contextTrayOpener
            faceId: "mediaDeckContextTrayOpenerCap"
            overhang: deck.contextTrayOpenerExposed
            latched: deck.contextTrayMenuOpen
        }
    }

    MouseArea {
        id: keyboardTab
        objectName: "mediaDeckKeyboardTab"
        z: deckFrame.z - .1
        x: Math.round(deckFrame.x + deckFrame.width / 3 - width / 2)
        y: deckFrame.y + deckFrame.height
        width: 73
        height: 17
        visible: deck.keyboardPreviewFits || deck.px1Detached
        enabled: visible && !plugDragLayer.owner
        hoverEnabled: enabled
        readonly property bool capInset: pressed || deck.keyboardShowing
        acceptedButtons: Qt.LeftButton | (deck.pxNativeDetachAvailable && deck.keyboardShowing ? Qt.RightButton : Qt.NoButton)
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        activeFocusOnTab: enabled
        Accessible.role: Accessible.Button
        Accessible.name: deck.keyboardShowing ? "Tuck keyboard preview" : "Open keyboard preview"
        Accessible.description: deck.pxNativeDetachAvailable && deck.keyboardShowing
            ? "Right click to detach or restore PX-1 and its two mounts." : ""
        Accessible.onPressAction: if (enabled) deck.toggleLowerInstrument("px1")
        Keys.onReturnPressed: if (enabled) deck.toggleLowerInstrument("px1")
        Keys.onSpacePressed: if (enabled) deck.toggleLowerInstrument("px1")
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) deck.toggleLowerNativeDetach("px1");
            else deck.toggleLowerInstrument("px1");
        }
        Item {
            width: keyboardTab.height + 4
            height: keyboardTab.width
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -2
            rotation: -90
            SidecarOpenerCap {
                objectName: "mediaDeckKeyboardTabCap"
                opener: keyboardTab
                faceId: "mediaDeckKeyboardOpener"
                overhang: keyboardTab.height
                latched: deck.keyboardShowing
                bottomMounted: true
            }
        }
    }
    MouseArea {
        id: px2Tab
        objectName: "mediaDeckPx2Tab"
        z: deckFrame.z - .1
        x: Math.round(deckFrame.x + deckFrame.width * 2 / 3 - width / 2)
        y: deckFrame.y + deckFrame.height
        width: 60; height: 17
        visible: deck.px2BodyFits || deck.px2Detached
        enabled: visible && !plugDragLayer.owner
        hoverEnabled: enabled
        readonly property bool capInset: pressed || deck.px2Showing
        acceptedButtons: Qt.LeftButton | (deck.pxNativeDetachAvailable && deck.px2Showing ? Qt.RightButton : Qt.NoButton)
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        activeFocusOnTab: enabled
        Accessible.role: Accessible.Button
        Accessible.name: deck.px2Showing ? "Tuck PX-2 sequencer controls" : "Open PX-2 sequencer controls"
        Accessible.description: deck.pxNativeDetachAvailable && deck.px2Showing
            ? "Right click to detach or restore PX-2 and its two mounts." : ""
        function toggle() { if (enabled) deck.toggleLowerInstrument("px2"); }
        Accessible.onPressAction: toggle()
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) toggle(); }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) toggle(); }
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) deck.toggleLowerNativeDetach("px2");
            else toggle();
        }
        Item {
            width: px2Tab.height + 4
            height: px2Tab.width
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -2
            rotation: -90
            SidecarOpenerCap {
                opener: px2Tab
                faceId: "mediaDeckPx2Opener"
                overhang: px2Tab.height
                latched: deck.px2Showing
                bottomMounted: true
            }
        }
    }
    // Same instrument as PX-1; this remains a visual controller preview.
    MediaDeckPx2Preview {
        id: px2Panel
        material: deck.housingMaterial
        lighting: deck.plasticSceneLight
        z: 13
        visible: deck.px2Showing
        enabled: visible
        parent: deck.px2NativeOwner?.faceHost ?? deck.contentItem
        x: deck.px2Detached ? 0 : deck.px2PanelLeft
        y: deck.px2Detached ? 0 : deck.px2DockY
        width: Math.max(0, deck.px2Detached ? deck.px2NativeWidth : deck.px2PanelWidth)
        height: deck.px2Detached ? deck.px2NativeHeight : deck.px2PanelHeight
    }
    // Turn the existing brushed slide-guide finish vertically. Both rail
    // roots are on the Hi-Fi chassis; PX-6 does not own a keyboard mount.
    // Both lower controllers mate directly at the Hi-Fi case seam.
    // These guides are passive paint, not a second input or a detachment
    // control. Their roots remain on Hi-Fi when either upper sidecar moves.
    component LowerInstrumentDock: MediaDeckDockArm {
        id: joint
        required property Item controller
        required property real rootCenter
        required property bool dockedOpen
        property real entrance: deckFrame.y + deckFrame.height
        property real side: 0
        readonly property real socketBottom: controller.y + 4
        property real receivingWidth: controller.width
        property bool followSeat: false
        readonly property real targetPinX: followSeat
            ? Math.max(controller.x + width/2 + 3, Math.min(pinX + side, controllerRight - width/2 - 3))
            : pinX + side
        readonly property real controllerRight: controller.x + receivingWidth
        readonly property bool seats: targetPinX - width/2 >= controller.x + 3
            && targetPinX + width/2 <= controllerRight - 3
        z: deckFrame.z - .2
        readonly property real pinX: Math.round(rootCenter - groupWidth / 2) + groupWidth / 2
        dockPoint: Qt.point(pinX, entrance - deck.nativeDockGuideProfile.contact)
        modulePoint: Qt.point(targetPinX, socketBottom)
        visible: dockedOpen && seats && socketBottom > entrance
    }
    LowerInstrumentDock {
        id: px1PrimaryDock
        followSeat: true
        objectName: "mediaDeckPx1PrimaryHiFiDock"
        extension: px1RailGrip.travel
        side: -px1RailGrip.side
        controller: keyboardPreview
        receivingWidth: deck.keyboardPaintedCaseWidth
        // PX-1's wide bed extends left; its inward shoulder faces the deck.
        rootCenter: deckFrame.x + deckFrame.width / 2 - 38
        dockedOpen: deck.keyboardShowing && !deck.px1Detached
    }
    LowerInstrumentDock {
        id: px2PrimaryDock
        followSeat: true
        objectName: "mediaDeckPx2PrimaryHiFiDock"
        extension: px2RailGrip.travel
        side: px2RailGrip.side
        controller: px2Panel
        // Outside the Hi-Fi speaker, but inside the chassis wall.
        rootCenter: deckFrame.x + deckFrame.width / 2 + 38
        dockedOpen: deck.px2Showing && !deck.px2Detached
    }
    // Secondary joints seat strictly between both attached identities.
    // They cannot carry either controller in place of its Hi-Fi primary dock.
    LowerInstrumentDock {
        objectName: "mediaDeckPx1SecondaryPx7Dock"
        mainSpan: 6; smallSpan: 2; rodGap: 2
        controller: keyboardPreview
        receivingWidth: deck.keyboardPaintedCaseWidth
        entrance: rightSidePanel.y + rightSidePanel.height
        readonly property real leftEdge: deck.recorderCaseOrigin + 8
        readonly property real rightEdge: px7Cassette.x - 3
        rootCenter: (leftEdge + rightEdge) / 2
        dockedOpen: deck.keyboardShowing && !deck.px1Detached && px1RailGrip.travel === 0 && px1RailGrip.side === 0 && deck.recorderControlsReady
            && !deck.px7Detached && rightEdge - leftEdge >= width + 2
    }
    LowerInstrumentDock {
        objectName: "mediaDeckPx2SecondaryPx6Dock"
        controller: px2Panel
        entrance: mixerHangingSpeaker.mountY
        readonly property real leftEdge: mixerHangingSpeaker.x + mixerHangingSpeaker.width + 4
        readonly property real rightEdge: mixerAuxOut.x - 3
        rootCenter: (leftEdge + rightEdge) / 2
        dockedOpen: deck.px2Showing && !deck.px2Detached && px2RailGrip.travel === 0 && px2RailGrip.side === 0 && deck.mixerControlsReady
            && !deck.px6Detached && rightEdge - leftEdge >= width + 2
    }
    SidecarTelescopingGrip {
        id: px1RailGrip
        objectName: "mediaDeckPx1TelescopingGrip"
        moduleName: "PX-1"
        readonly property rect nameplate: keyboardPreview.item?.nativeMoveGrip ?? Qt.rect(0,0,0,0)
        // Extend only along the blank nameplate rail, not onto the keys or lever.
        x: keyboardPreview.x + nameplate.x
        y: (keyboardPreview.y + nameplate.y) - 4
        width: nameplate.width
        height: nameplate.height + 8
        activationDistance: 2
        z: keyboardPreview.z + .2
        showGripArt: false
        sideDirection: -1
        sideLimit: deck.px1ConnectedSideLimit
        travelLimit: deck.lowerRailTravelLimit(deck.px1HomeDockY,deck.keyboardInstrumentHeight,
            deck.px2HomeDockY,deck.px2BodyFits)
        visible: px1PrimaryDock.visible && (travelLimit > 0 || sideLimit > 0)
            && width > 0 && height > 0
        enabled: visible && !plugDragLayer.owner && !(keyboardPreview.item?.heldNote ?? false)
    }
    SidecarTelescopingGrip {
        id: px2RailGrip
        objectName: "mediaDeckPx2TelescopingGrip"
        moduleName: "PX-2"
        readonly property rect nameplate: px2Panel.nativeMoveGrip
        // Extend only along the blank nameplate rail, not onto the keys or lever.
        x: px2Panel.x + nameplate.x
        y: (px2Panel.y + nameplate.y) - 4
        width: nameplate.width
        height: nameplate.height + 8
        activationDistance: 2
        z: px2Panel.z + .2
        showGripArt: false
        sideLimit: deck.px2ConnectedSideLimit
        travelLimit: deck.lowerRailTravelLimit(deck.px2HomeDockY,deck.px2PanelHeight,
            deck.px1HomeDockY,deck.keyboardPreviewFits)
        visible: px2PrimaryDock.visible && (travelLimit > 0 || sideLimit > 0)
            && width > 0 && height > 0
        enabled: visible && !plugDragLayer.owner
    }
    Item {
        x: deck.keyboardInstrumentLeft; y: deck.px1DockY
        NativeSidecarDockReturn { nativeHost: px1NativeHost.item }
    }
    Item {
        x: deck.px2PanelLeft; y: deck.px2DockY
        NativeSidecarDockReturn { nativeHost: px2NativeHost.item }
    }
    Loader {
        id: keyboardPreview
        parent: deck.px1NativeOwner?.faceHost ?? deck.contentItem
        z: 13
        active: deck.keyboardShowing
        x: deck.px1Detached ? 0 : deck.keyboardInstrumentLeft
        y: deck.px1Detached ? 0 : deck.px1DockY
        width: deck.px1Detached ? deck.px1NativeWidth : deck.keyboardInstrumentWidth
        height: deck.px1Detached ? deck.px1NativeHeight : deck.keyboardInstrumentHeight
        sourceComponent: MediaDeckKeyboardPreview {
            mirroredLayout: true
            material: deck.housingMaterial
            lighting: deck.plasticSceneLight
            cyan: Colors.cyan
        }
    }
    // Outboard hit area is a sibling: a visual child outside the bed's
    // bounding rectangle is painted by Qt but does not receive pointer hits.
    component LowerInstrumentLever: MouseArea {
        required property Item instrument
        required property Item dockedPanel
        required property bool showing
        z: 14
        x: dockedPanel.x + (instrument?.sideTabInput.x ?? 0)
        y: dockedPanel.y + (instrument?.sideTabInput.y ?? 0)
        width: instrument?.sideTabInput.width ?? 0
        height: instrument?.sideTabInput.height ?? 0
        enabled: showing && !!instrument
        visible: enabled
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        activeFocusOnTab: true
        Accessible.role: Accessible.CheckBox
        Accessible.name: "Keyboard side lever, visual preview"
        Accessible.checked: instrument?.sideLeverDown ?? false
        function toggle() {
            if (enabled) instrument.sideLeverDown = !instrument.sideLeverDown;
        }
        Accessible.onPressAction: toggle()
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) toggle(); }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) toggle(); }
        onClicked: toggle()
    }
    LowerInstrumentLever {
        id: keyboardLeverInput
        parent: deck.px1NativeOwner?.accessoryHost ?? deck.contentItem
        instrument: keyboardPreview.item
        dockedPanel: keyboardPreview
        showing: deck.keyboardShowing
    }
    LowerInstrumentLever {
        id: px2LeverInput
        parent: deck.px2NativeOwner?.accessoryHost ?? deck.contentItem
        instrument: px2Panel
        dockedPanel: px2Panel
        showing: deck.px2Showing
    }
    WindowPanelFrame {
        id: deckFrame
        objectName: "mediaDeckHousingFrame"
        HoverHandler {
            id: deckChassisHover
            enabled: deck.menuOpen
            blocking: false
        }
        PointHandler {
            id: deckChassisPress
            enabled: deck.menuOpen
            acceptedButtons: Qt.LeftButton
        }
        readonly property bool chassisRimLit: deckChassisPress.active || deckChassisHover.hovered
        readonly property color chassisRimInk: deckChassisPress.active ? Colors.magenta
            : deckChassisHover.hovered ? deck.externalHoverOrange : Colors.cyan
        anchors { left: parent.left; top: parent.top }
        anchors.leftMargin: deck.framePaintLeft
        anchors.topMargin: deck.castTop
        width: deck.panelWidth
        height: deck.chassisHeight
        // The plastic hull owns both fill and rim, including corner alpha.
        fillOpacity: 0
        borderColor: deck.housingMaterial.edge
        borderWidth: 0
        glowVisible: false
        managed: true
        managedChrome.z: 20
        managedHeaderPlasticMaterial: Object.assign({}, deck.housingMaterial, {deepIconCut: true, closeLegendOnChassis: true, closeTopOverhang: deck.closeTopTabDepth, closeTopHost: deck.contentItem, closeTopOpenerArt: closeTopTabArt, closeTopPowerInk: true, closeTopArtZ: deckFrame.z - 0.1, closeTopOrigin: Qt.point(deck.framePaintLeft, deck.castTop)})
        managedHeaderPlasticKeepsGeometry: true
        managedHeaderPlasticStateRimOnly: true
        managedCloseBlackBacking: true
        widgetName: "Media Deck"
        widgetHeading: deck.deckModelName + " // HI-FI"
        managedHeadingColor: Colors.cyan
        managedHeaderTitle: ShelfEngravedText {
            objectName: "mediaDeckEngravedTitle"
            sharpDeepCut: true
            text: deckFrame.widgetHeading
            ink: deckFrame.managedHeadingColor
            recess: deck.housingMaterial.recess
            highlight: deck.housingMaterial.highlight
            pixelSize: 16
            luminousCut: true
        }
        managedDividerColor: "transparent"
        managedDividerDecoration: EngravedPlasticDivider {
            objectName: "mediaDeckEngravedHeaderDivider"
            material: deck.housingMaterial
            ink: deckFrame.managedHeadingColor
            glowActive: deck.menuOpen
        }
        managedContextMenuHost: contextMenuMount
        managedContextBackOwnsClose: true
        managedContextControlsHost: contextSelectorRow
        managedCloseAccessibleName: "Close Media Deck"
        soulExplanation: "The media deck separates source browsing, selection, loading and playback. External player controls act only on the selected player."
        prismExplanation: "Cyan identifies the deck's structural display and controls. Playback and audio evidence retain their existing state colors."
        positionSupported: deck.resizePreferencesEnabled
        geometryOutputName: deck.screen?.name || ""
        geometryOutput: deck.screen ? Qt.rect(0,0,deck.screen.width,deck.screen.height) : null
        geometryArea: deck.screen ? Qt.rect(8, Math.round(deck.desktopTopReservation),
            deck.screen.width - 16, deck.deckUsableHeight) : null
        geometryFootprint: deck.layoutCanMove ? ({width: deck.implicitWidth, height: deck.implicitHeight}) : null
        positionCustom: deck.layoutPositionInUse
        positionReadout: "HI-FI COMPOSITION"
        onManagedPositionResetRequested: {
            if (!deck.layoutCanMove || deck.layoutPositionLocked || !deckFrame.managedManagementOwnerActive) return;
            deck.layoutRecoveryArmed = false;
            deck.layoutPositionOutput = "";
            deck.panelLeftMargin = deck.layoutDefaultLeft;
            deck.panelTopMargin = 9;
        }
        onManagedPositionRequested: (output,x,y) => deck.requestLayoutPosition(output,x,y)
        lockSupported: deck.resizePreferencesEnabled && !deck.layoutHasDetached
        positionLocked: deck.layoutPositionLocked
        dimensionLocked: deck.layoutDimensionLocked
        onManagedLocksRequested: (position,dimension) => {
            if (!deck.layoutReady || !deckFrame.managedManagementOwnerActive) return;
            deck.layoutRecoveryArmed = false;
            deck.layoutPositionLocked = position;
            deck.layoutDimensionLocked = dimension;
        }
        persistenceSupported: deck.resizePreferencesEnabled
        persistenceAvailable: deck.layoutReady && dockedLayout.writable && !!deck.currentDockedLayout()
        persistenceDeferred: !!dockedLayout.saved && !deck.layoutSameViewport
        persistenceReadout: deck.layoutStatus
        onManagedGeometrySaveRequested: dockedLayout.save(deck.currentDockedLayout())
        tesseractResizeParent: true
        tesseractResizeProgress: deck.resizeWidthAvailable ? deck.sizeTick : -1
        tesseractResizeStops: deck.sizeStops
        onManagedResizeProgressRequested: tick => deck.requestSizeTick(tick)
        currentSize: "fixed"
        sizeOptions: [{ id: "fixed", label: "STANDARD" }]
        onManagedCloseRequested: deck.closeRequested()

        OutsideTextFocus {
            parent: deckFrame
            editor: browserControls.searchFocusEditor
            protectedItems: [browserControls.searchFocusRegion]
        }

        // Keep the original molded paint above and below the exposed joint.
        // The section spacers still own layout; only the upper Receiver seam
        // becomes a real transparent opening.
        Item {
            id: housing
            objectName: "mediaDeckPlasticHousing"
            parent: deckFrame.contentItem
            anchors.fill: parent
            z: -1
            readonly property real cut: topHousing.item?.cut ?? 0
            readonly property real straightCornerCut: topHousing.item?.straightCornerCut ?? deck.housingCornerCut
            readonly property real topRise: topHousing.item?.topRise ?? 0
            readonly property real receiverSectionTop: deckSections.y + receiverSection.y
            readonly property real receiverSeamDepth: deck.menuOpen
                ? Math.max(0, Math.min(deck.sectionSpacing, deck.receiverBayHeight)) : 0
            readonly property real apertureTop: receiverSectionTop - receiverSeamDepth
            // While detached, open the whole vacated slot and its lower seam.
            // Use the animated section height so tucking closes the gap continuously.
            readonly property real apertureBottom: receiverSectionTop
                + (deck.receiverDetached && receiverSeamDepth > 0
                    ? receiverSection.height + deck.receiverBayGap : 0)
            readonly property real apertureDepth: apertureBottom - apertureTop

            Item {
                width: housing.width
                height: housing.apertureDepth > 0 ? housing.apertureTop : housing.height
                clip: housing.apertureDepth > 0
                Loader {
                    id: topHousing
                    width: housing.width
                    height: housing.height
                    sourceComponent: receiverSplitHousingPaint
                }
            }
            Item {
                y: housing.apertureBottom
                width: housing.width
                height: Math.max(0, housing.height - y)
                visible: housing.apertureDepth > 0
                clip: true
                Loader {
                    active: parent.visible
                    y: -parent.y
                    width: housing.width
                    height: housing.height
                    sourceComponent: receiverSplitHousingPaint
                }
            }
            Item {
                id: receiverJoint
                objectName: "mediaDeckReceiverOpenRailJoint"
                anchors.fill: parent
                z: -1
                visible: housing.apertureDepth > 0
                readonly property real inset: 18
                Repeater {
                    model: 2
                    MediaDeckDockArm {
                        id: guide
                        required property int index
                        objectName: index ? "mediaDeckReceiverRightRailPair" : "mediaDeckReceiverLeftRailPair"
                        readonly property real axisX: index
                            ? receiverJoint.width - receiverJoint.inset - groupWidth / 2
                            : receiverJoint.inset + groupWidth / 2
                        dockPoint: Qt.point(axisX, housing.apertureTop - seatOverlap)
                        modulePoint: Qt.point(axisX, housing.apertureBottom + seatOverlap)
                        extension: housing.receiverSeamDepth
                        // The broad pair is outside, thin pair is inside.
                        transform: Scale {
                            origin.x: guide.groupWidth / 2
                            xScale: guide.index ? -1 : 1
                        }
                    }
                }
            }
        }

        Component {
            id: receiverSplitHousingPaint
        PlasticTopDeck {
            id: paintedHousing
            stableGrainHeight: deck.fullyOpenReceiverChassisHeight
            sceneLight: deck.plasticSceneLight
            straightCornerCut: deck.housingCornerCut
            straightTopCornerRise: deckFrame.managedChrome.item?.closeCapTop ?? deckFrame.managedHeaderTop
            plastic: deck.housingMaterial.base
            plasticEdge: deck.housingMaterial.edge
            plasticHighlight: deck.housingMaterial.highlight
            recessShadow: deck.housingMaterial.recess

            // Only the hull rim reacts; the screens and individual controls keep their own ink.
            Loader {
                anchors.fill: parent
                active: deck.menuOpen && paintedHousing.cut > 0
                sourceComponent: Item {
                    component HiFiRimCut: Shape {
                        id: cutEdge
                        anchors.fill: parent
                        required property color ink
                        required property real inset
                        required property real lineWeight
                        readonly property real lipCorner: Math.max(inset, paintedHousing.cut - (2 - Math.SQRT2) * inset)
                        function intercept(run, rise) {
                            if (rise <= 0) return inset;
                            const slope = run / rise;
                            return Math.max(inset, run + inset * (1 - 1 / Math.SQRT2)
                                * Math.sqrt(1 + slope * slope) - inset * slope);
                        }
                        readonly property real capX: intercept(paintedHousing.cut, paintedHousing.topRise)
                        readonly property real capY: intercept(paintedHousing.topRise, paintedHousing.cut)
                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: cutEdge.ink
                            strokeWidth: cutEdge.lineWeight
                            joinStyle: ShapePath.MiterJoin
                            startX: cutEdge.capX
                            startY: cutEdge.inset
                            PathLine { x: cutEdge.width - cutEdge.capX; y: cutEdge.inset }
                            PathLine { x: cutEdge.width - cutEdge.inset; y: cutEdge.capY }
                            PathLine { x: cutEdge.width - cutEdge.inset; y: cutEdge.height - cutEdge.lipCorner }
                            PathLine { x: cutEdge.width - cutEdge.lipCorner; y: cutEdge.height - cutEdge.inset }
                            PathLine { x: cutEdge.lipCorner; y: cutEdge.height - cutEdge.inset }
                            PathLine { x: cutEdge.inset; y: cutEdge.height - cutEdge.lipCorner }
                            PathLine { x: cutEdge.inset; y: cutEdge.capY }
                            PathLine { x: cutEdge.capX; y: cutEdge.inset }
                        }
                    }
                    // A dark trough then a reflected inner wall; color lives
                    // inside the cut rather than defining the outside edge.
                    HiFiRimCut {
                        objectName: "mediaDeckChassisRimRecess"
                        inset: 2.6
                        lineWeight: 3.9
                        ink: Qt.tint(deck.housingMaterial.base, Qt.alpha(deck.housingMaterial.recess, 0.78))
                    }
                    HiFiRimCut {
                        objectName: "mediaDeckChassisRimInnerLip"
                        inset: 4.2
                        lineWeight: 0.9
                        ink: Qt.tint(Qt.alpha(deck.housingMaterial.highlight, 0.56),
                            Qt.alpha(deckFrame.chassisRimInk, 0.22))
                    }
                    HiFiRimCut {
                        id: hiFiRim
                        objectName: "mediaDeckChassisHashRimSource"
                        inset: 2.65
                        lineWeight: 0.95
                        ink: Qt.alpha(deckFrame.chassisRimInk, deckFrame.chassisRimLit ? 0.87 : 0.64)
                    }
                    TextHashGlow {
                        objectName: "mediaDeckChassisHashGlow"
                        safeSource: hiFiRim
                        foregroundColor: deckFrame.chassisRimInk
                        opacity: deckFrame.chassisRimLit ? VisualLanguage.textHashOpacity : 0.42
                    }
                }
            }

            // Closed shells retain the original engraved cassette crease.
            component BayCrease: EngravedPlasticDivider {
                width: paintedHousing.width
                height: 4
                visible: y >= paintedHousing.topRise && y + height <= paintedHousing.height - paintedHousing.cut
                enabled: false
                material: deck.housingMaterial
                ink: deckFrame.chassisRimInk
                glowActive: deck.menuOpen && visible
            }
            BayCrease {
                objectName: "mediaDeckCassetteCrease"
                visible: housing.apertureDepth === 0
                    && y >= paintedHousing.topRise && y + height <= paintedHousing.height - paintedHousing.cut
                y: deckSections.y + cassetteSection.y + cassetteSection.height + deck.sectionSpacing
            }

        }
        }

        Column {
            id: deckSections

            anchors.fill: parent
            anchors.margins: deck.contentInset
            anchors.topMargin: deck.contentInset + deck.managedHeaderHeight
            // Keep the classic display, cassette and controls in their own budget.
            // Compute the media budget directly, not via independently
            // updated child heights. A full outside reveal leaves it stable.
            readonly property real sectionHeightBudget: Math.max(0, deck.baseChassisHeight
                - deck.managedHeaderHeight - 2 * deck.contentInset - 2 * deck.sectionSpacing
                - deck.extraScreenGap - deck.receiverInteriorSpend)
            // Only shorten the display and cassette if the fixed-size controls
            // physically need that space. Never let the footer overlap gain or
            // leave the right-side picker outside the input surface.
            readonly property real naturalMediaHeight: sectionHeightBudget
                * (deck.displayHeightShare + deck.cassetteHeightShare)
            readonly property real mediaHeightScale: naturalMediaHeight > 0 ? Math.min(1,
                Math.max(0, sectionHeightBudget - controlSection.minimumControlHeight) / naturalMediaHeight) : 1

            // Status stays on the left; MPRIS stream experiments get their own right rail.
            RecessedScreenPocket {
                id: displaySection
                housingPalette: deck.housingMaterial
                objectName: "mediaDeckMainScreenPocket"
                width: parent.width
                height: Math.round(
                    deckSections.sectionHeightBudget
                    * deck.displayHeightShare * deckSections.mediaHeightScale
                )
                inset: 14
                fillColor: Colors.dark
                // Opaque screen pocket: do not show housing grain through the display.
                fillOpacity: 1
                borderColor: Colors.cyan
                borderOpacity: 0.68

                Item {
                    anchors.fill: parent
                    visible: !modeRow.discovering

                HiFiScreenText {
                    anchors { left: parent.left; top: parent.top }
                    text: deck.transportMode === "mpd"
                        ? (deck.weatherBrowserVisible ? "HI-FI / WEATHER RADIO"
                            : deck.hifiOutputOpen ? "HI-FI / OUTPUT"
                            : deck.deckQueueOpen ? (deck.stationQueueMode ? "HI-FI / STATION QUEUE" : "HI-FI / MUSIC QUEUE") : deck.libraryFoldersOpen ? "HI-FI / LIBRARY FOLDERS" : "HI-FI / MUSIC BROWSER")
                        : "DISPLAY / EXTERNAL PLAYER"
                    color: Colors.cyan
                    font.pixelSize: 16
                }
                HiFiScreenText {
                    objectName: "mediaDeckDisplayTrack"
                    visible: !deck.weatherBrowserVisible
                    anchors { top: parent.top; topMargin: 27; left: parent.left
                              right: deck.hifiOutputOpen ? parent.right : hifiSetup.visible ? hifiSetup.left : empressAudioRail.visible ? empressAudioRail.left : parent.right
                              rightMargin: !deck.hifiOutputOpen && (hifiSetup.visible || empressAudioRail.visible) ? 8 : 0 }
                    text: deck.transportMode === "mpd"
                        ? (deck.hifiOutputOpen ? "SELECTED HI-FI OUTPUT // " + hifiSetup.outputName(hifiSetup.output)
                           : (deck.weatherBrowserVisible ? "HI-FI NOW: " : "NOW: ") + (deck.playbackController.loaded
                            ? String(deck.playbackController.loaded.item.title || "LOADED")
                            : "NO CASSETTE LOADED"))
                        : (mediaAdapter.connected
                            ? String(mediaAdapter.activePlayer.trackTitle || "NO TRACK")
                            : "NO EXTERNAL PLAYER")
                    color: Colors.white
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
                HiFiScreenText {
                    visible: !deck.weatherBrowserVisible
                    anchors { top: parent.top; topMargin: 49; left: parent.left
                              right: deck.hifiOutputOpen ? parent.right : hifiSetup.visible ? hifiSetup.left : empressAudioRail.visible ? empressAudioRail.left : parent.right
                              rightMargin: !deck.hifiOutputOpen && (hifiSetup.visible || empressAudioRail.visible) ? 8 : 0 }
                    text: deck.transportMode === "mpd"
                        ? (deck.hifiOutputOpen ? ((deck.hifiOutputHighlight === deck.hifiDeckOutChoice || deck.hifiOutputHighlight === deck.librarySpeakerChoice
                            || deck.hifiOutputHighlight === deck.radioDeckOutChoice)
                           ? "SILENT UNTIL PATCHED TO RECEIVER" : "THIS DOES NOT CHANGE SYSTEM SOUND")
                           : (deck.weatherBrowserVisible ? "HI-FI STATE: " : "STATE: ") + deck.playbackController.playbackState.toUpperCase()
                           + " / " + (deck.playbackController.ownsPlayback ? "OWNED" : "NOT OWNED"))
                        : ("MPRIS / " + deck.empressAudioStatus)
                    color: Colors.orange
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
                HiFiScreenText {
                    objectName: "mediaDeckResultsHeader"
                    visible: !deck.weatherBrowserVisible
                    anchors { top: parent.top; topMargin: 71; left: parent.left
                              right: deck.hifiOutputOpen || deck.deckQueueOpen ? parent.right : hifiSetup.visible ? hifiSetup.left : empressAudioRail.visible ? empressAudioRail.left : parent.right
                              rightMargin: !deck.hifiOutputOpen && !deck.deckQueueOpen && (hifiSetup.visible || empressAudioRail.visible) ? 8 : 0 }
                    text: deck.transportMode === "mpd"
                        ? (deck.weatherBrowserVisible ? "LOWER KEYS / WEATHER PLAY · PAUSE · STOP"
                           : deck.hifiOutputOpen ? "OUTPUTS / " + deck.hifiOutputRows.length
                           : deck.libraryFoldersOpen ? "LIBRARY / CHOOSE A FOLDER"
                           : deck.deckQueueOpen ? (deck.stationQueueMode ? "RESULTS / RADIO QUEUE" : "RESULTS / LIBRARY QUEUE")
                               + (deck.listQueueCount >= 0 ? " / " + deck.listQueueCount : "")
                           : "RESULTS / " + deck.catalogSource.toUpperCase()
                           + " / " + deck.browseItems.length)
                        : "CONTROLS THE CHOSEN STREAM"
                    color: Colors.cyan
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }

                MediaDeckHifiSetup {
                    id: hifiSetup
                    objectName: "mediaDeckHifiSetup"
                    anchors { top: parent.top; topMargin: 27; right: parent.right }
                    width: Math.min(118, Math.floor(parent.width * 0.40))
                    visible: !!owner && deck.transportMode === "mpd" && deck.catalogSource === "local-mpd"
                    active: visible && deck.menuOpen
                    owner: deck.dedicatedSetupOwner
                    material: deck.plasticMaterial
                    managedMode: deck.splitHifiPlayers
                    indexedFolder: deck.splitLibraryView ? (deck.libraryFolderState?.activeFolder ?? "") : ""
                    outputView: deck.hifiOutputOpen
                    onFolderPickerFailed: reason => {
                        deck.browserStatus = reason;
                        if (libraryFolders.opened) libraryFolders.pickerError = reason;
                    }
                    onFolderSelected: path => {
                        if (!deck.splitLibraryView) return;
                        deck.libraryDirectoryRoot = path;
                        libraryFolders.opened = false;
                        if (deck.switchLibraryFolder(path)) return;
                        browserControls.queryText = "";
                        deck.searchLibrary();
                    }
                }

                Column {
                    id: empressAudioRail
                    objectName: "mediaDeckEmpressAudioRail"
                    anchors { top: parent.top; topMargin: 27; right: parent.right }
                    width: Math.min(118, Math.floor(parent.width * 0.40))
                    spacing: 4
                    visible: deck.transportMode === "mpris" || (deck.weatherBrowserVisible
                        && px9RcaAudio.eligible && px9RcaAudio.sourceKind==="weather")
                    enabled: visible

                    HiFiScreenText {
                        width: parent.width
                        font.pixelSize: 9
                        color: Colors.cyan
                        horizontalAlignment: Text.AlignHCenter
                        text: px9RcaAudio.sourceKind==="weather" ? "WEATHER RADIO" : "EMPRESS STREAM"
                    }
                    ActionButton {
                        objectName: "mediaDeckPx9RcaListen"
                        visible: px9RcaAudio.eligible
                        width: parent.width; height: 18
                        label: "PX-9 RCA MONITOR"
                        onTriggered: px9RcaAudio.togglePicker()
                    }
                    HiFiScreenText {
                        visible: !!px9RcaAudio.displayStatus
                        width: parent.width
                        wrapMode:Text.Wrap
                        font.pixelSize:8
                        text:px9RcaAudio.displayStatus
                    }
                    ListView {
                        visible:px9RcaAudio.pickerOpen
                        width:parent.width
                        height:Math.min(56,Math.max(16,contentHeight))
                        clip:true
                        model:px9RcaAudio.outputs
                        delegate:ActionButton {
                            required property var modelData
                            width:ListView.view.width
                            height:17
                            label:modelData.name
                            onTriggered:px9RcaAudio.choose(modelData)
                        }
                        HiFiScreenText {
                            visible:!px9RcaAudio.outputs.length
                            text:"NO SEPARATE OUTPUT"
                            font.pixelSize:7
                        }
                    }
                    ActionButton {
                        visible:!!px9RcaAudio.outputSerial
                        width:parent.width; height:16
                        label:"STOP MONITOR"
                        onTriggered:px9RcaAudio.stop()
                    }
                }

                MediaDeckWeatherTuner {
                    id: weatherTuner
                    anchors {
                        top: parent.top; topMargin: 22
                        left: parent.left; right: empressAudioRail.visible ? empressAudioRail.left : parent.right
                        rightMargin: empressAudioRail.visible ? 8 : 0
                        bottom: parent.bottom; bottomMargin: 1
                    }
                    visible: deck.weatherBrowserVisible
                    rows: deck.weatherTuneRows
                    selectedKey: deck.weatherRadioTransport?.selectedStationKey ?? ""
                    observation: deck.weatherRadioStatus
                }
                Flickable {
                    id: resultViewport
                    anchors {
                        top: parent.top; topMargin: 91
                        left: parent.left; right: parent.right
                        bottom: parent.bottom; bottomMargin: 26
                    }
                    visible: deck.transportMode === "mpd" && !deck.weatherBrowserVisible
                    clip: true
                    readonly property int activeIndex: deck.hifiOutputOpen ? deck.hifiOutputIndex
                        : deck.deckQueueOpen ? deck.deckQueueIndex
                        : deck.libraryFoldersOpen ? deck.libraryFolderIndex : deck.browseIndex
                    onActiveIndexChanged: scrollToActive()
                    function scrollToActive() {
                        if (!visible || activeIndex < 0) return;
                        const rowY = activeIndex * 24;
                        contentY = Math.min(Math.max(0, contentHeight - height),
                                           Math.max(0, rowY - height / 2));
                    }
                    contentWidth: width
                    contentHeight: resultList.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: resultList
                        width: resultViewport.width
                        spacing: 2
                        Repeater {
                            model: deck.hifiOutputOpen ? deck.hifiOutputRows
                                : deck.deckQueueOpen ? deck.deckQueueRows
                                : deck.libraryFoldersOpen ? deck.libraryFolderRows : deck.browseItems
                            Rectangle {
                                id: resultRow
                                objectName: (deck.hifiOutputOpen ? "mediaDeckHifiOutputRow_" : "mediaDeckResultRow_") + index
                                required property int index
                                required property var modelData
                                width: resultList.width
                                height: 22
                                radius: 2
                                color: index === resultViewport.activeIndex ? "#34233D" : "transparent"
                                readonly property bool streamItem: String(modelData.ref?.id || "").includes("://")
                                readonly property bool radioStationRow: !deck.hifiOutputOpen && !deck.deckQueueOpen
                                    && modelData.ref?.source === "radio-browser" && modelData.ref?.kind === "station"
                                readonly property bool savedStation: modelData.ref?.source === "radio-browser"
                                    && modelData.ref?.kind === "station"
                                    && deck.favoriteStationIds.has(modelData.ref.id.toLowerCase())
                                readonly property var libraryFavorite: !deck.hifiOutputOpen && !deck.libraryFoldersOpen
                                    ? (deck.libraryFavoritesView && !deck.deckQueueOpen ? modelData
                                      : libraryFavoriteStore.fromHighlight(modelData, deck.libraryFolderState?.activeFolder)) : null
                                readonly property bool savedTrack: !!libraryFavorite
                                    && libraryFavoriteStore.tracks.some(track => track.path === libraryFavorite.path)
                                readonly property bool saved: savedStation || savedTrack
                                readonly property int queuePosition: deck.deckQueueOpen && !deck.hifiOutputOpen
                                    ? index + 1 : deck.browserQueuePosition(modelData.ref)
                                readonly property bool rightAlignedStation: radioStationRow
                                    && resultInk.effectiveHorizontalAlignment === Text.AlignRight
                                readonly property real markerGutter: (saved ? 16 : 0)
                                    + (queuePosition > 0 ? queuePositionInk.implicitWidth + 6 : 0)
                                MediaTransportGlyph {
                                    objectName: "mediaDeckSavedStationMark"
                                    visible: resultRow.saved
                                    symbol: "four-point-star"
                                    ink: Colors.magenta
                                    width: 12; height: 12
                                    x: resultRow.rightAlignedStation ? 4 : parent.width - width - 4
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                HiFiScreenText {
                                    id: queuePositionInk
                                    objectName: "mediaDeckQueuePosition"
                                    visible: resultRow.queuePosition > 0
                                    text: visible ? String(resultRow.queuePosition) : ""
                                    glowInViewport: resultInk.glowInViewport
                                    color: Colors.cyan
                                    font.pixelSize: 11
                                    readonly property int edgeInset: resultRow.saved ? 20 : 4
                                    x: resultRow.rightAlignedStation ? edgeInset : parent.width - width - edgeInset
                                    y: 0; height: parent.height
                                    verticalAlignment: Text.AlignVCenter
                                    Accessible.role: Accessible.StaticText
                                    Accessible.name: "Queue position " + text
                                }
                                HiFiScreenText {
                                    objectName: "mediaDeckStationSelectionArrow"
                                    visible: resultRow.radioStationRow && resultRow.index === resultViewport.activeIndex
                                    glowInViewport: resultInk.glowInViewport
                                    width: 12
                                    y: 0; height: parent.height
                                    x: resultRow.rightAlignedStation ? parent.width - width - 4 : 4
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: resultRow.rightAlignedStation ? "◀" : "▶"
                                    color: Colors.orange
                                    font.pixelSize: 11
                                }
                                TapHandler {
                                    enabled: deck.deckQueueOpen || deck.hifiOutputOpen || deck.libraryFoldersOpen
                                    onTapped: {
                                        if (deck.hifiOutputOpen) {
                                            deck.highlightHifiOutput(resultRow.index);
                                            deck.chooseHifiOutput(resultRow.modelData);
                                        } else if (deck.libraryFoldersOpen) {
                                            deck.highlightLibraryFolder(resultRow.index);
                                            deck.openLibraryFolderRow();
                                        } else deck.highlightDeckQueue(resultRow.index);
                                    }
                                }
                                HiFiScreenText {
                                    id: resultInk
                                    objectName: "mediaDeckResultInk"
                                    glowInViewport: resultRow.y + resultRow.height > resultViewport.contentY
                                        && resultRow.y < resultViewport.contentY + resultViewport.height
                                    anchors {
                                        fill: parent
                                        leftMargin: resultRow.rightAlignedStation ? 5 + resultRow.markerGutter
                                            : resultRow.radioStationRow ? 20 : 5
                                        rightMargin: resultRow.rightAlignedStation ? 20 : 4 + resultRow.markerGutter
                                    }
                                    verticalAlignment: Text.AlignVCenter
                                    font.pixelSize: 11
                                    text: (resultRow.radioStationRow ? ""
                                        : resultRow.index === resultViewport.activeIndex ? "▶ " : "  ")
                                        + (deck.hifiOutputOpen
                                            ? hifiSetup.outputName(resultRow.modelData)
                                              + (resultRow.modelData === hifiSetup.output ? " / SELECTED"
                                                  : !resultRow.modelData.ready || !resultRow.modelData.audio ? " / UNAVAILABLE" : "")
                                            : (deck.deckQueueOpen && resultRow.streamItem
                                                  ? "LIVE STREAM" : String(resultRow.modelData.title || "(UNTITLED)"))
                                              + (deck.libraryFoldersOpen && resultRow.modelData.kind === "dir" ? "  ›" : "")
                                              + (resultRow.modelData.artist ? " / " + String(resultRow.modelData.artist) : ""))
                                    color: resultRow.radioStationRow && resultRow.savedStation ? Colors.magenta
                                        : resultRow.index === resultViewport.activeIndex ? Colors.orange : Colors.white
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
                HiFiScreenText {
                    objectName: "mediaDeckScreenSeekReadout"
                    visible: !deck.weatherBrowserVisible
                    anchors { left: parent.left; right: parent.right; bottom: browserFooter.top }
                    height: 12
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: seekBar.readout
                    color: seekBar.hasProgress ? Colors.cyan : Colors.white
                    font.pixelSize: 10
                }
                HiFiScreenText {
                    id: browserFooter
                    visible: !deck.weatherBrowserVisible
                    objectName: "mediaDeckDeferredBrowserStatus"
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    text: (deck.hifiOutputShortcutAvailable && !deck.hifiOutputOpen ? "ALT+O OUTPUT / " : "")
                        + (deck.transportMode === "mpd"
                        ? (deck.weatherBrowserVisible ? "WEATHER VOLUME IN WEATHER STATION"
                           : deck.hifiOutputOpen ? (deck.hifiOutputRows.length
                               ? "B BACK / CHOOSE HI-FI OUTPUT" : "B BACK / NO PHYSICAL OUTPUTS FOUND")
                           : deck.libraryFoldersOpen ? libraryFolders.status
                           : deck.radioRecoveryHint ? deck.radioRecoveryHint
                           : deck.libraryEjectQueuedHint ? deck.libraryEjectQueuedHint
                           : deck.stationQueueMode ? (deck.pendingStationQueuePlay ? deck.browserStatus
                               : deck.deckQueueRows.length ? "PLAY STATION / X OR MINUS REMOVES" : "NO STATIONS / ADD FROM BROWSER")
                           : deck.deckQueueOpen ? (deck.playbackController.errorText || (deck.deckQueueRows.length
                               ? "MINUS REMOVES SELECTED TRACK" : "EMPTY QUEUE"))
                           : deck.libraryUpdateRunning ? "UPDATING IDLE LIBRARY PLAYER"
                           : deck.libraryPlayerNeedsUpdate
                             ? (deck.hifiEjectTicket ? "LIBRARY UPDATE READY / PRESS EJECT"
                                 : ["play", "pause"].includes(ownedMpd.playbackState)
                                   ? "LIBRARY UPDATE WAITING / PLAYBACK PROTECTED"
                                   : deck.hifiEjectStatus || "LIBRARY UPDATE / CHECKING FOR EMPTY QUEUE")
                           : deck.hifiEjectCheckAllowed && deck.hifiEjectStatus
                           ? deck.hifiEjectStatus
                           : deck.browserRouteUnavailable
                           ? deck.browserRouteUnavailable
                           : deck.deferredBrowserStatus
                           ? deck.deferredBrowserStatus
                           : headless.errorText
                           ? "ERROR: " + headless.errorText
                           : hifiSetup.visible && deck.dedicatedSetupOwner?.failure
                             ? deck.dedicatedSetupOwner.failure
                             : deck.libraryFavoritesView && libraryFavoriteStore.errorText ? libraryFavoriteStore.errorText
                             : deck.favoritesView && deck.favoriteStoreStatus ? deck.favoriteStoreStatus
                           : deck.browserStatus + " / " + headless.message)
                        : deck.empressAudioStatus)
                    color: (headless.errorText || (deck.transportMode === "mpd" && deck.browserRouteUnavailable))
                        ? Colors.orange : Colors.cyan
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }

                }

                MediaDeckDiscoveryPane {
                    id: discoveryPane
                    internetReady: deck.hifiInternetReady
                    anchors.fill: parent
                    active: modeRow.discovering && deck.menuOpen
                    onDismiss: modeRow.discovering = false
                }

                MediaDeckVideoScreen {
                    id: tinyVideo
                    objectName: "mediaDeckTinyVideo"
                    anchors.fill: parent
                    visible: deck.menuOpen && !trayOnly && !modeRow.discovering && tinyVideo.showing && deckOpen
                    deckOpen: (deck.menuOpen && width >= 72 && height >= 65)
                        || (deck.opticalDetached && opticalHousing.opticalControlsReady)
                    trayOnly: deck.contextTrayDisplaySolo
                    displayGrade: deck.contextTrayActiveGrade
                    hdmiMonitorAvailable: deck.contextTrayHdmiLinked && deck.contextTrayCanPresentVideo
                    trayOnlyAperture: trayOnly && deck.contextTrayCanPresentVideo ? contextVideoAperture : null
                    adjacentAperture: deck.contextTrayHasPictureInput && !trayOnly && deck.contextTrayCanPresentVideo
                        ? contextVideoAperture : null
                    lowerAperture: !deck.pendingLoadController && !deck.pendingLoadRef
                        ? loadedMp3Cassette.item?.closedPaneDisplay ?? null : null
                    secondLowerAperture: tapeB.bay.closedPaneDisplay
                    lowerReference: loadedMp3Cassette.item?.closedPaneReference ?? null
                    secondLowerReference: tapeB.bay.closedPaneReference
                    z: 12
                }
            }

            Item { width: 1; height: deck.sectionSpacing + deck.extraScreenGap }

            // Middle zone: two cassette seats. Source status stays in the display above.
            RecessedScreenPocket {
                id: cassetteSection
                objectName: "mediaDeckCassetteScreenPocket"
                mechanicalPocket: deck.mechanicalCassetteBay
                // The open lid is physically in front of the upper screen.
                z: 2
                balancedSidewalls: true
                sceneLight: deck.plasticSceneLight
                housingPalette: deck.housingMaterial
                width: parent.width
                height: Math.round(
                    deckSections.sectionHeightBudget
                    * deck.cassetteHeightShare * deckSections.mediaHeightScale
                )
                inset: 14
                fillColor: Colors.dark
                // Opaque screen pocket: do not show housing grain through the display.
                fillOpacity: 1
                borderColor: Colors.cyan
                borderOpacity: 0.68

                MediaCassetteFixedSurround {
                    id: cassetteSurround
                    // Fit inside the original black crease, below both
                    // moving doors and over only the exposed outer trench.
                    x: -cassetteSection.leftInset + 2
                    y: -cassetteSection.topInset + 2
                    width: Math.max(0,cassetteSection.width - 4)
                    height: Math.max(0,cassetteSection.height - 4)
                    leftCover: loadedMp3Cassette.item?.closedCoverReference ?? null
                    rightCover: tapeB.bay.closedCoverReference
                    plastic: deck.housingMaterial.base
                }

                // Each bay gets the same physical footprint and clearance.
                // Preserve the original recess height and rear edge; no new
                // deck-size calculation or second status lane is needed.
                Loader {
                    id: loadedMp3Cassette
                    objectName: "mediaDeckLoadedMp3Cassette"
                    readonly property real bayGap: 16
                    // Use the flat pocket up to its narrow sidewalls. The
                    // glass is independent of the real, unstretched tape
                    // geometry beneath it.
                    readonly property real paneOverhang: 10
                    readonly property real laneWidth: Math.max(0,
                        (parent.width + 2 * paneOverhang - bayGap) / 2)
                    readonly property real cassetteRearEdge: cassetteSection.inner - cassetteSection.topInset - y
                    x: -paneOverhang + (laneWidth - width) / 2
                    y: -14
                    width: laneWidth
                    height: parent.height + 28
                    active: deck.menuOpen
                    visible: active
                    sourceComponent: MediaCassetteBay {
                        flatPane: true
                        flatPaneWidth: loadedMp3Cassette.laneWidth
                        squarePane: true
                        panePresentingScreen: tinyVideo.visible && tinyVideo.lowerSpanning
                        squareCoverSeal: cassetteSurround.seal
                        lidName: "Tape A"
                        rearEdgeY: loadedMp3Cassette.cassetteRearEdge
                        physicalCassette: deck.physicalTapeA
                        onSecondaryRequested: exact => deck.ejectBayCassette("A",exact)
                        media: deck.physicalTapeA ? deck.physicalTapeAMedia : deck.cassetteView
                        plastic: deck.housingMaterial.base
                        edge: deck.housingMaterial.edge
                        highlight: deck.housingMaterial.highlight
                        recess: deck.housingMaterial.recess
                        ink: Colors.cyan
                    }
                }

                MediaDeckTapeB {
                    id: tapeB
                    objectName: "mediaDeckTapeB"
                    x: loadedMp3Cassette.x + loadedMp3Cassette.laneWidth + loadedMp3Cassette.bayGap
                    width: loadedMp3Cassette.width
                    y: loadedMp3Cassette.y
                    height: loadedMp3Cassette.height
                    visible: loadedMp3Cassette.visible
                    rearEdgeY: loadedMp3Cassette.cassetteRearEdge
                    flatPaneWidth: loadedMp3Cassette.laneWidth
                    squarePane: true
                    panePresentingScreen: tinyVideo.visible && tinyVideo.secondLowerSpanning
                    squareCoverSeal: cassetteSurround.seal
                    material: deck.housingMaterial
                    ink: Colors.cyan
                    onEjectPhysicalCassette: exact => deck.ejectBayCassette("B",exact)
                }


            }

            Item { width: 1; height: deck.sectionSpacing }

            // Permanent chassis space for the receiver and its patch status.
            SectionFrame {
                id: receiverSection
                objectName: "mediaDeckReceiverBay"
                width: parent.width
                height: deck.receiverBayHeight
                visible: height > 0
                inset: 14
                fillVisible: false
                borderVisible: false
                clip: true

                NativeSidecarDockReturn { nativeHost: receiverNativeHost.item }
                Item {
                    id: receiverDeviceFace
                    objectName: "mediaDeckReceiverDeviceFace"
                    parent: deck.receiverNativeOwner?.faceHost ?? receiverSection.surfaceItem
                    width: parent.width
                    height: deck.receiverDetached ? deck.receiverNativeHeight : receiverSection.height
                    visible: deck.receiverDetached || (deck.menuOpen && deck.receiverSurfaceReserved)
                    Loader {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        // Paint the full plate once. The existing receiver
                        // clip exposes it without stretching grain each frame.
                        height: deck.receiverHardwareHeight
                        active: deck.receiverDetached || (deck.menuOpen && deck.receiverSurfaceReserved)
                        sourceComponent: MediaDeckAnodizedFace {
                            objectName: "mediaDeckReceiverAluminum"
                            cornerCut: 2
                        }
                    }

                    ShelfEngravedText {
                        objectName: "mediaDeckReceiverBayLabel"
                        anchors { left: parent.left; top: parent.top }
                        text: deck.receiverModelName
                        ink: Colors.cyan
                        recess: deck.housingMaterial.recess
                        highlight: deck.housingMaterial.highlight
                        pixelSize: 16
                        luminousCut: true
                    }

                    ActionButton {
                        objectName: "mediaDeckReceiverNativeTuck"
                        anchors { right: parent.right; bottom: parent.bottom; margins: 4 }
                        width: 21; height: 16
                        visible: deck.receiverDetached
                        available: visible
                        label: "×"
                        plasticMaterial: deck.plasticMaterial
                        Accessible.name: "Close and tuck " + deck.receiverModelName + " into " + deck.deckModelName
                        onTriggered: deck.closeDetachedModule("receiver")
                    }

                    MediaDeckReceiverTraceControls {
                        anchors { top: parent.top; right: parent.right }
                        width: Math.min(178, Math.max(0, parent.width - 105))
                        height: Math.min(21, parent.height)
                        visible: width >= 132 && height >= 18
                        ready: deck.receiverHardwareReady
                        registry: deck.patchRegistry
                        output: deck.screen
                    }

                    GohuText {
                        objectName: "mediaDeckReceiverPatchStatus"
                        anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 25 }
                        visible: libraryDeckOut.status !== "" || radioDeckOut.status !== "" || ((receiverReplayPatch.armed || receiverReplayPatch.recorderRoute
                            || deck.px6ChannelSurface?.exactRecorderInput) && receiverReplayPatch.message !== "")
                        text: libraryDeckOut.status || radioDeckOut.status || (receiverReplayPatch.slot >= 0
                            && receiverReplayPatch.replay?.outputRouteReady !== true
                            ? "RECEIVER INPUT LOST / PLAYBACK PAUSED" : receiverReplayPatch.message)
                        color: Colors.cyan
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }
            }

            Item { width: 1; height: deck.receiverBayGap }

            // Main player transport lives in the molded control bay.
            SectionFrame {
                id: controlSection
                width: parent.width
                height: deckSections.sectionHeightBudget - displaySection.height - cassetteSection.height
                // The gain control is top-anchored through the fixed transport
                // rows, so this floor is independent of the section's height.
                readonly property real minimumControlHeight: Math.ceil(topInset + bottomInset
                    + ownedGain.y + ownedGain.height + streamFooter.implicitHeight + 1)
                inset: 14
                // The control layout is inset for clearance, not a separate
                // panel. The continuous housing is visible through this slot.
                fillVisible: false
                borderVisible: false

                FocusScope {
                    id: controlKeys
                    anchors.fill: parent
                    focus: true
                    property bool shiftCandidate: false
                    property var heldArrows: ({})
                    readonly property bool arrowContext: deck.menuOpen && deck.transportMode === "mpd"
                        && !browserControls.searchEditing
                        && !ownedGain.sliderHasFocus && !seekBar.sliderHasFocus
                    readonly property bool windowFocused: Window.active
                    readonly property point arrowDirection: Qt.point(
                        (heldArrows[Qt.Key_Right] ? 1 : 0) - (heldArrows[Qt.Key_Left] ? 1 : 0),
                        (heldArrows[Qt.Key_Down] ? 1 : 0) - (heldArrows[Qt.Key_Up] ? 1 : 0))
                    onArrowContextChanged: if (!arrowContext) heldArrows = ({})
                    onWindowFocusedChanged: if (!windowFocused) heldArrows = ({})
                    function isArrow(key) {
                        return key === Qt.Key_Left || key === Qt.Key_Right || key === Qt.Key_Down || key === Qt.Key_Up;
                    }

                    // Fail closed until modifier-only events and cross-widget
                    // ownership have been verified on the compositor.
                    property bool standaloneShiftVerified: false
                    Keys.priority: Keys.BeforeItem
                    Keys.onPressed: function(event) {
                        if (!deck.menuOpen)
                            return;
                        // Esc works in MPD and MPRIS. Only navigation below
                        // remains MPD-specific and search-edit guarded.
                        if (event.key === Qt.Key_Escape) {
                            if (modeRow.discovering) discoveryPane.back();
                            else if (!deck.dismissHifiScreenOrMenus()) deck.closeRequested();
                            event.accepted = true;
                            return;
                        }
                        if (modeRow.discovering) {
                            if (browserControls.searchEditing || event.modifiers !== Qt.NoModifier) return;
                            if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                                discoveryPane.highlight(Math.max(0, Math.min(discoveryPane.rows.length - 1,
                                    discoveryPane.selectedIndex + (event.key === Qt.Key_Down ? 1 : -1))));
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                if (!event.isAutoRepeat) discoveryPane.activate();
                            } else return;
                            event.accepted = true;
                            return;
                        }
                        if (deck.transportMode !== "mpd") return;
                        if (event.key === Qt.Key_Shift) {
                            shiftCandidate = standaloneShiftVerified
                                && !browserControls.searchEditing
                                && !event.isAutoRepeat
                                && (event.modifiers === Qt.ShiftModifier);
                            return;
                        }
                        shiftCandidate = false;
                        if (browserControls.searchEditing || ownedGain.sliderHasFocus || seekBar.sliderHasFocus
                                || event.modifiers !== Qt.NoModifier)
                            return;
                        if (arrowContext && isArrow(event.key)) {
                            if (!event.isAutoRepeat)
                                heldArrows = Object.assign({}, heldArrows, {[event.key]: true});
                            if (deck.deckQueueOpen && (event.key === Qt.Key_Left || event.key === Qt.Key_Right)) {
                                deck.deckQueueViewZone = Math.max(0, Math.min(2, deck.deckQueueViewZone
                                    + (event.key === Qt.Key_Right ? 1 : -1)));
                                event.accepted = true;
                                return;
                            }
                        }
                        if (deck.weatherBrowserVisible) {
                            if (isArrow(event.key)) {
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                if (!event.isAutoRepeat) browserControls.activateFaceKey("X");
                                event.accepted = true;
                            }
                            return;
                        }
                        if (deck.hifiOutputOpen) {
                            if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                                deck.highlightHifiOutput(Math.max(0, Math.min(deck.hifiOutputRows.length - 1,
                                    deck.hifiOutputIndex + (event.key === Qt.Key_Down ? 1 : -1))));
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                deck.chooseHifiOutput(deck.hifiOutputHighlight);
                                event.accepted = true;
                            }
                            return;
                        }
                        if (deck.deckQueueOpen) {
                            if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                                const step = event.key === Qt.Key_Down ? 1 : -1;
                                deck.highlightDeckQueue(Math.max(0, deck.deckQueueIndex + step));
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                browserControls.activateFaceKey("A");
                                event.accepted = true;
                            }
                            return;
                        }
                        if (deck.libraryFoldersOpen) {
                            if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                                const step = event.key === Qt.Key_Down ? 1 : -1;
                                deck.highlightLibraryFolder(Math.max(0, Math.min(deck.libraryFolderRows.length - 1,
                                    deck.libraryFolderIndex + step)));
                            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backspace) {
                                deck.backLibraryFolder();
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Right) {
                                deck.openLibraryFolderRow();
                            } else return;
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                            deck.highlightRow(deck.browseIndex
                                + (event.key === Qt.Key_Down ? 1 : -1));
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
                            deck.navigationZone = Math.max(0, Math.min(2,
                                deck.navigationZone + (event.key === Qt.Key_Right ? 1 : -1)));
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            browserControls.activateFaceKey(browserControls.combinedBrowserKeys ? "A" : "X");
                            event.accepted = true;
                        }
                    }
                    Keys.onReleased: function(event) {
                        if (isArrow(event.key) && heldArrows[event.key]) {
                            if (!event.isAutoRepeat)
                                heldArrows = Object.assign({}, heldArrows, {[event.key]: false});
                            event.accepted = true;
                            return;
                        }
                        if (event.key !== Qt.Key_Shift) return;
                        const selectNow = shiftCandidate
                            && standaloneShiftVerified
                            && deck.menuOpen && !browserControls.searchEditing;
                        shiftCandidate = false;
                        if (selectNow) {
                            deck.selectHighlighted();
                            event.accepted = true;
                        }
                    }
                    TapHandler {
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onPressedChanged: if (pressed) controlKeys.shiftCandidate = false
                    }

                    // Both deck transports show continuous molded housing below.
                    // Unrecognized modes retain the original mounting wells.
                    Repeater {
                        model: [modeRow, browserControls, transportGrid]
                        delegate: Rectangle {
                            required property var modelData
                            objectName: "mediaDeckControlMountingWell"
                            readonly property bool backingEnabled: !deck.moldedTransportControls
                            visible: backingEnabled && modelData.visible
                            x: modelData.x - 3
                            y: modelData.y - 2
                            width: modelData.width + 6
                            height: modelData.height + 4
                            color: deck.plasticMaterial.recess
                            border.color: deck.plasticMaterial.edge
                            z: -1
                        }
                    }
                    Row {
                        id: browserViewLamps
                        objectName: "mediaDeckBrowserViewLamps"
                        anchors {
                            left: modeRow.left
                            // The left lamp leads the screen edge,
                            // with clearance from the chassis edge.
                            leftMargin: -19
                            bottom: modeRow.top
                            bottomMargin: 2
                        }
                        height: 15
                        spacing: 4
                        Repeater {
                            model: ["Source", "Results", "Now"]
                            Shape {
                                id: lamp
                                required property int index
                                required property string modelData
                                objectName: "mediaDeckBrowserLamp_" + modelData
                                width: 7
                                height: browserViewLamps.height
                                readonly property bool lit: deck.menuOpen && deck.transportMode === "mpd"
                                    && (deck.deckQueueOpen ? deck.deckQueueViewZone : deck.navigationZone) === index
                                Accessible.role: Accessible.StaticText
                                Accessible.name: modelData
                                Accessible.description: lit ? "Current browser view" : "Inactive browser view"
                                ShapePath {
                                    fillColor: deck.housingMaterial.recess
                                    strokeColor: Qt.alpha(deck.housingMaterial.highlight, .66)
                                    strokeWidth: 1
                                    PathSvg { path: "M 2 1 H 5 L 6 2 V 13 L 5 14 H 2 L 1 13 V 2 Z" }
                                }
                                // Sample only the luminous inset, never the black socket.
                                Loader {
                                    anchors.fill: lampInk
                                    active: lamp.lit
                                    sourceComponent: SafeDropShadow {
                                        objectName: "mediaDeckBrowserLampGlow"
                                        safeSource: lampInk
                                        horizontalOffset: 0
                                        verticalOffset: 0
                                        radius: VisualLanguage.actionContentGlowRadius
                                        samples: VisualLanguage.actionContentGlowSamples
                                        color: Colors.yellow
                                        opacity: VisualLanguage.actionContentSelectedOpacity
                                        transparentBorder: true
                                    }
                                }
                                Shape {
                                    id: lampInk
                                    objectName: "mediaDeckBrowserLampInk"
                                    anchors.fill: parent
                                    ShapePath {
                                        strokeWidth: 1
                                        strokeColor: lamp.lit ? Qt.alpha(Colors.yellow, .58) : "transparent"
                                        fillColor: lamp.lit ? Colors.yellow : Qt.darker(deck.housingMaterial.recess, 1.4)
                                        PathSvg { path: "M 3 2.4 H 4 L 4.7 3.1 V 11.9 L 4 12.6 H 3 L 2.3 11.9 V 3.1 Z" }
                                    }
                                }
                            }
                        }
                    }
                    Row {
                        id: modeRow
                        objectName: "mediaDeckModeRow"
                        anchors {
                            top: parent.top; topMargin: 11
                            left: parent.left; right: parent.right
                        }
                        spacing: 7
                        height: 30
                        property bool discovering: false

                        ActionButton {
                            idleFillColor: deck.plasticMaterial.base
                            raisedUnavailableMoldedCap: true
                            moldedInkStates: deck.moldedTransportControls
                            plasticMaterial: deck.moldedTransportControls ? ({
                                base: idleFillColor, edge: idleBorderColor,
                                highlight: deck.plasticMaterial.highlight, recess: deck.plasticMaterial.recess
                            }) : null
                            idleBorderColor: deck.plasticMaterial.edge
                            width: (modeRow.width - 2 * modeRow.spacing) / 3
                            height: parent.height
                            label: width >= 102 ? "HI-FI / MPD" : "HI-FI"
                            labelPixelSize: 11
                            selected: !modeRow.discovering && deck.transportMode === "mpd"
                            onClicked: { modeRow.discovering = false; deck.transportMode = "mpd"; }
                        }
                        ActionButton {
                            idleFillColor: deck.plasticMaterial.base
                            raisedUnavailableMoldedCap: true
                            moldedInkStates: deck.moldedTransportControls
                            plasticMaterial: deck.moldedTransportControls ? ({
                                base: idleFillColor, edge: idleBorderColor,
                                highlight: deck.plasticMaterial.highlight, recess: deck.plasticMaterial.recess
                            }) : null
                            idleBorderColor: deck.plasticMaterial.edge
                            width: (modeRow.width - 2 * modeRow.spacing) / 3
                            height: parent.height
                            label: "EMP / REMOTE / IS"
                            objectName: "mediaDeckChooseEmpress"
                            Accessible.name: "Use Empress to control an MPRIS player"
                            labelFontSizeMode: Text.HorizontalFit
                            labelMinimumPixelSize: 8
                            moldedLeftSocketLip: Qt.tint(deck.plasticMaterial.edge, Qt.alpha(deck.plasticMaterial.highlight, 0.76))
                            moldedLeftSocketHoverFollowsRim: true
                            labelPixelSize: 11
                            selected: !modeRow.discovering && deck.transportMode === "mpris"
                            onClicked: {
                                modeRow.discovering = false;
                                if (deck.transportMode !== "mpris" && !mediaAdapter.connected)
                                    mediaAdapter.selectNextPlayer();
                                deck.transportMode = "mpris";
                            }
                        }
                        ActionButton {
                            objectName: "mediaDeckChooseDiscovery"
                            width: (modeRow.width - 2 * modeRow.spacing) / 3
                            height: parent.height
                            label: discoveryPane.displayName.toUpperCase()
                            Accessible.name: discoveryPane.displayName
                            labelFontSizeMode: Text.HorizontalFit
                            labelMinimumPixelSize: 8
                            labelPixelSize: 10
                            selected: modeRow.discovering
                            idleFillColor: deck.plasticMaterial.base
                            idleBorderColor: deck.plasticMaterial.edge
                            raisedUnavailableMoldedCap: true
                            moldedInkStates: deck.moldedTransportControls
                            plasticMaterial: deck.moldedTransportControls ? ({
                                base: idleFillColor, edge: idleBorderColor,
                                highlight: deck.plasticMaterial.highlight, recess: deck.plasticMaterial.recess
                            }) : null
                            onClicked: modeRow.discovering = true
                        }
                    }

                    MediaDeckBrowserControls {
                        id: browserControls
                        objectName: "mediaDeckBrowserControls"
                        arrowKeyDirection: controlKeys.arrowDirection
                        roundFaceCapColor: deckFrame.managedHeaderPlasticMaterial.base
                        searchGlassTexture: HiFiGlassFace { backing: Colors.dark }
                        navigationOffset: 8
                        // Both items share the bank. The Results lamp's
                        // recess is the reference; give the cap 2px more left clearance.
                        searchKeyCenterX: browserViewLamps.x + browserViewLamps.width / 2 - browserControls.x
                        listKeyBankTop: modeRow.y - browserControls.y
                        anchors {
                            top: modeRow.bottom; topMargin: 8
                            left: parent.left; right: parent.right
                        }
                        height: 194
                        deckHost: deck
                        controller: headless
                        moldedKeys: deck.moldedTransportControls
                        unavailableDecorationOpacity: 0.30
                        discovery: modeRow.discovering ? discoveryPane : null
                        enabled: modeRow.discovering || deck.transportMode === "mpd"
                    }

                    SoulButton {
                        objectName: "mediaDeckBodySoulShortcut"
                        yellowHoverBlackPress: true
                        moldedStateGlowUsesConfiguredColors: true
                        readonly property rect seat: browserControls.soulShortcutSeat
                        x: browserControls.x + seat.x
                        y: browserControls.y + seat.y
                        width: seat.width
                        height: seat.height
                        z: 2
                        visible: deck.menuOpen && width > 0
                        available: visible
                        contextId: "Hi-Fi control tray shortcut"
                        informationEnabled: false
                        selected: deckFrame.managedChrome.item?.contextualSoulOpen ?? false
                        idleFillColor: Qt.tint(deck.plasticMaterial.base, Qt.alpha(Colors.magenta, .16))
                        idleBorderColor: deck.plasticMaterial.edge
                        plasticMaterial: ({
                            base: idleFillColor, edge: idleBorderColor,
                            highlight: deck.plasticMaterial.highlight, recess: deck.plasticMaterial.recess
                        })
                        mediaRoundHardware: true
                        moldedInkStates: true
                        activeFocusOnTab: available
                        Accessible.name: "Soul"
                        Accessible.description: "Open or close Soul information in the Hi-Fi control tray"
                        onLeftClicked: deck.toggleContextSoulShortcut()
                    }

                    component ControlBayCrease: EngravedPlasticDivider {
                        // Both cuts end six pixels in from the chassis edge,
                        // outside the horizontal limit of the control row.
                        readonly property real railReach: Math.max(0, deck.contentInset - 6)
                        x: -controlSection.leftInset - railReach
                        width: controlKeys.width + controlSection.leftInset + controlSection.rightInset + 2 * railReach
                        height: 1
                        z: -.5
                        visible: deck.moldedTransportControls
                        enabled: false
                        Accessible.ignored: true
                        material: deck.housingMaterial
                        ink: deck.housingMaterial.highlight
                        glowActive: false
                    }
                    ControlBayCrease {
                        objectName: "mediaDeckSearchNavigationDivider"
                        // Clear the bottom of the painted Search surround,
                        // not just the text field's 30 px layout rectangle.
                        y: browserControls.y + browserControls.searchControlsBottom + 9
                    }
                    ControlBayCrease {
                        objectName: "mediaDeckSelectPlaybackDivider"
                        y: transportGrid.y - 5
                    }

                    Item {
                        id: transportGrid
                        objectName: "mediaDeckTransportGrid"
                        readonly property int columnCount: 5
                        readonly property int keyHeight: 38
                        readonly property int spacing: 6
                        readonly property real keyWidth: Math.max(0, (width - (columnCount - 1) * spacing) / columnCount)
                        anchors {
                            top: browserControls.bottom; topMargin: 13
                            left: parent.left; right: parent.right
                        }
                        height: 2 * keyHeight + spacing

                        MediaDeckSeekBar {
                            gripColor: Colors.joystickFaceGray
                            facetedGrip: true
                            id: seekBar
                            showStripReadout: false
                            insetPlastic: deck.sliderPlastic
                            objectName: "mediaDeckSeekBar"
                            x: transportGrid.keyWidth + transportGrid.spacing
                            // The strip itself is 12 px shorter than this item and top-anchored.
                            // Align its center with the adjacent resting molded caps.
                            y: transportGrid.keyHeight + transportGrid.spacing + 5
                            width: 3 * transportGrid.keyWidth + 2 * transportGrid.spacing
                            height: transportGrid.keyHeight
                            exposed: deck.menuOpen && !deck.weatherBrowserVisible
                            externalMode: deck.transportMode === "mpris"
                            player: externalMode && exposed ? mediaAdapter.activePlayer : null
                            localSession: !externalMode && exposed && deck.playbackController.loaded?.ref?.source === "local-mpd"
                                && deck.playbackController.snapshot
                                && (!deck.opticalTransportFocus || opticalTransport.activeSeat)
                                ? deck.playbackController.snapshot.session : null
                        }

                        Repeater {
                            model: [
                                { action: "previous", symbol: "previous", name: "Previous track", column: 0, row: 0 },
                                { action: "play", symbol: "play", name: "Play or resume", column: 1, row: 0 },
                                { action: "stop", symbol: "stop", name: "Stop", column: 2, row: 0 },
                                { action: "pause", symbol: "pause", name: "Pause", column: 3, row: 0 },
                                { action: "next", symbol: "next", name: "Next track", column: 4, row: 0 },
                                { action: "rewind5", symbol: "rewind", name: "Rewind 5 seconds", badge: "5s", column: 0, row: 1 },
                                { action: "forward5", symbol: "forward", name: "Fast-forward 5 seconds", badge: "5s", column: 4, row: 1 }
                            ]
                            PlaybackTransportKey {
                                required property var modelData
                                readonly property bool localCanControl:
                                    !!deck.playbackController.loaded && !deck.playbackController.busy && !deck.pendingLoadController
                                    && (modelData.action === "play"
                                        || (deck.playbackController.ownsPlayback
                                            && (modelData.action === "pause"
                                                || modelData.action === "stop"
                                                || (!deck.playbackController.loaded.item.live
                                                    && ["previous", "next", "rewind5",
                                                        "forward5"].indexOf(modelData.action) !== -1))))
                                readonly property var weatherTicket:
                                    deck.weatherBrowserVisible && ["play", "pause", "stop"].includes(modelData.action)
                                    ? (deck.weatherRadioTransport?.tickets?.[modelData.action] ?? null) : null
                                readonly property bool canControl: deck.opticalEjectStage || (deck.opticalOpen && deck.opticalBlankDisc) ? false
                                    : opticalTakePort.media ? opticalTakePort.canRun(modelData.action)
                                    : tinyVideo.selected ? tinyVideo.canRun(modelData.action)
                                    : deck.weatherBrowserVisible ? !!weatherTicket
                                    : deck.transportMode === "mpris" ? mediaAdapter.supports(modelData.action)
                                    : deck.opticalTransportFocus ? opticalTransport.canRun(modelData.action)
                                    : modelData.action === "play" && deck.tapeAPlaybackBlocked ? false
                                    : modelData.action === "play" && deck.tapeAOwnsLibraryPlay ? !!deck.tapeAPlayTicket
                                    : deck.deckQueueOpen && modelData.action === "play" ? deck.deckQueueCanPlay
                                    : deck.libraryFavoritesView && modelData.action === "play" ? !!deck.libraryFavoritePlayTicket
                                    : localCanControl
                                pinActivation: true
                                activationContext: !deck.menuOpen || !canControl ? null : Object.freeze({
                                    source:deck.catalogSource,
                                    mode:deck.transportMode,
                                    target:deck.weatherBrowserVisible ? deck.weatherRadioTransport
                                        : deck.transportMode === "mpris" ? mediaAdapter.activePlayer : deck.playbackController.routeKey,
                                    video:tinyVideo.ticket,
                                    recorderOptical:opticalTakePort.ticket,
                                    weather:!opticalTakePort.media && !tinyVideo.selected && deck.weatherBrowserVisible,
                                    queue:deck.deckQueueOpen,
                                    queuePlay:modelData.action === "play" ? deck.deckQueuePlayTicket : "",
                                    libraryFavorite:modelData.action === "play" ? deck.libraryFavoritePlayTicket : "",
                                    cassette:modelData.action === "play" ? deck.tapeAPlayTicket : null,
                                    optical:deck.opticalTransportFocus ? opticalTransport.seat?.queueId ?? "empty" : "",
                                    ticket:weatherTicket
                                })
                                x: modelData.column * (transportGrid.keyWidth + transportGrid.spacing)
                                y: modelData.row * (transportGrid.keyHeight + transportGrid.spacing)
                                width: transportGrid.keyWidth
                                height: transportGrid.keyHeight
                                objectName: "mediaDeckTransportKey_" + modelData.action
                                compactReadyCue: modelData.action === "play" && deck.seatedPlayReadyCue
                                compactMaterial: deck.plasticMaterial
                                compactCapColor: deckFrame.managedHeaderPlasticMaterial.base
                                compactSceneLight: modelData.action === "play" ? deck.plasticSceneLight : null
                                compactInnerEdgeHighlight: deckFrame.managedHeaderPlasticMaterial.highlight
                                deeperCompactGlyph: deck.moldedTransportControls
                                compactSeekBadge: modelData.badge || ""
                                compactSeekBadgeLeading: modelData.action === "forward5"
                                compactSeekAccentInk: modelData.action === "forward5" ? Colors.green
                                    : modelData.action === "rewind5" ? Colors.yellow : "transparent"
                                compactSeekAccentGlow: modelData.action === "forward5" ? Colors.omnitrix
                                    : modelData.action === "rewind5" ? Colors.yellow : "transparent"
                                accessibleLabel: opticalTakePort.media ? modelData.name + " // Optical disc"
                                    : tinyVideo.selected ? modelData.name + " // Video (silent)"
                                    : deck.weatherBrowserVisible ? (modelData.name + " // Weather Radio") : modelData.name
                                symbol: modelData.symbol
                                enabled: canControl
                                available: canControl
                                compactStateSpill: true
                                onContextTriggered: function(context) {
                                    if (!canControl || !deck.menuOpen || context !== activationContext) return;
                                    if (context.weather) {
                                        if (context.target === deck.weatherRadioTransport && context.ticket === weatherTicket)
                                            context.target.request(modelData.action, context.ticket);
                                    } else deck.runTransport(modelData.action);
                                }
                            }
                        }
                    }

                    ApolloMixerHifiFader {
                        deckVolumeLighting: true
                        deckPointerInside: deckChassisHover.hovered
                        levelLightColor: Colors.omnitrix
                        gripColor: Colors.joystickFaceGray
                        facetedGrip: true
                        id: ownedGain
                        muteKeyPlastic: deckFrame.managedHeaderPlasticMaterial.base
                        muteRoute: {
                            if (!deck.menuOpen || deck.transportMode !== "mpd") return "";
                            if (deck.weatherBrowserVisible)
                                return deck.weatherRadioStatus?.attached === true
                                    ? "mpd.post-apollo-weather-radio-owned" : "";
                            if (deck.splitRadioView)
                                return splitRadioMpd.permittedRoute && !!splitRadioMpd.ownedHifiPeer
                                    ? "mpd.post-apollo-hifi-radio-owned" : "";
                            if (deck.playbackController === ownedMpd && ownedMpd.permittedRoute
                                    && !!ownedMpd.ownedHifiPeer
                                    && (deck.catalogSource === "local-mpd" || deck.guardedRadioGainReady))
                                return "mpd.post-apollo-hifi-owned";
                            return "";
                        }
                        muteRouteLabel: deck.weatherBrowserVisible ? "Weather Radio"
                            : deck.splitRadioView ? "Hi-Fi Radio" : "Hi-Fi Library"
                        volumeActionPlastic: deck.plasticMaterial
                        insetPlastic: deck.sliderPlastic
                        objectName: "mediaDeckOwnedGain"
                        rightActionVisible: deck.weatherBrowserVisible || hifiSetup.visible
                        rightActionAvailable: deck.menuOpen && !deck.hifiOutputOpen && !hifiSetup.pickerPending
                            && (deck.weatherBrowserVisible || deck.splitLibraryView || hifiSetup.canChooseFolder)
                        rightActionObjectName: deck.weatherBrowserVisible ? "mediaDeckOpenWeatherRadio" : "hifi-select-folder"
                        rightActionLabel: deck.weatherBrowserVisible ? "OPEN WEATHER RADIO" : deck.libraryFoldersOpen ? "TRACKS" : "FOLDER"
                        rightActionAccessibleName: deck.weatherBrowserVisible ? "Open Weather Radio"
                            : deck.splitLibraryView ? "Browse Hi-Fi Library folders" : "Choose the Hi-Fi Library folder"
                        rightActionPreferredWidth: deck.weatherBrowserVisible ? 120 : 0
                        onRightActionRequested: {
                            if (deck.weatherBrowserVisible) deck.openWeatherRadio();
                            else if (deck.splitLibraryView) deck.toggleLibraryFolders();
                            else hifiSetup.chooseFolder();
                        }
                        anchors {
                            top: transportGrid.bottom; topMargin: 5
                            left: parent.left; right: parent.right
                        }
                        height: 32
                        visible: deck.transportMode === "mpd"
                        monitoring: deck.menuOpen && visible && !deck.weatherBrowserVisible
                            && (deck.splitRadioView ? splitRadioMpd.permittedRoute
                                : deck.playbackController === ownedMpd && ownedMpd.permittedRoute
                                    && (!ownedMpd.loaded || ownedMpd.loaded.ref?.source === "local-mpd"
                                        || deck.guardedRadioGainReady))
                        horizontalPresentation: true
                        dedicatedRouteOnly: true
                        dedicatedRouteSelected: deck.splitRadioView || deck.playbackController === ownedMpd
                        dedicatedDeckRadioRoute: deck.splitRadioView
                        dedicatedOwnerPeer: deck.splitRadioView ? splitRadioMpd.ownedHifiPeer : ownedMpd.ownedHifiPeer
                        requireDedicatedPeer: deck.splitHifiPlayers || deck.inDeckDedicated
                    }

                    Loader {
                        id: externalStreamGain
                        anchors.fill: ownedGain
                        active: (deck.menuOpen || deck.empressCableKeepsSelection) && deck.transportMode === "mpris"
                        sourceComponent: MediaDeckMprisStreamGain {
                            deckVolumeLighting: true
                            deckPointerInside: deckChassisHover.hovered
                            levelLightColor: Colors.omnitrix
                            gripColor: Colors.joystickFaceGray
                            facetedGrip: true
                            objectName: "mediaDeckEmpressStreamGain"
                            volumeActionPlastic: deck.plasticMaterial
                            insetPlastic: deck.sliderPlastic
                            player: mediaAdapter.activePlayer
                            playerPickerEnabled: true
                            audioAppPickerEnabled: true
                            devicePickerEnabled: deck.menuOpen && deck.transportMode === "mpris"
                            muteKeyEnabled: true
                            muteKeyPlastic: deckFrame.managedHeaderPlasticMaterial.base
                            players: mediaAdapter.availablePlayers
                            onPlayerRequested: target => mediaAdapter.selectPlayer(target)
                            onAudioOnlyRequested: mediaAdapter.selectedBusName = ""
                        }
                    }

                    ShelfEngravedText {
                        objectName: "mediaDeckEngravedLoadReminder"
                        anchors { bottom: parent.bottom; bottomMargin: -3; left: parent.left; right: parent.right }
                        visible: deck.transportMode === "mpd" && !deck.deckQueueOpen
                            && !deck.hifiOutputOpen && !deck.libraryFoldersOpen
                        height: streamFooter.implicitHeight
                        text: deck.weatherBrowserVisible ? "TUNE / X SELECT / A LOAD / PLAY SEPARATELY"
                                                         : browserControls.combinedBrowserKeys ? "A SELECT + LOAD  /  X SELECT"
                                                                                         : "SELECT ≠ LOAD ≠ PLAY"
                        pixelSize: 10
                        ink: Colors.orange
                        recess: deck.housingMaterial.recess
                        highlight: deck.housingMaterial.highlight
                        sharpDeepCut: true
                        outerStrength: 0
                    }
                    GohuText {
                        id: streamFooter
                        objectName: "mediaDeckStreamFooter"
                        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                        visible: deck.transportMode !== "mpd"
                        font.pixelSize: 10
                        color: Colors.orange
                        text: "CHOSEN STREAM VOLUME / NOT PER TAB"
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
