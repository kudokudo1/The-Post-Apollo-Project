import QtQuick
import QtQuick.Shapes
import QtQuick.Window
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../services/audio"
import "../services/media"
import "../services/media/MediaAudioTargetResolver.js" as AudioTarget
import "../components/MediaCassetteDeckState.js" as CassetteState
import "../components"

// Initial Hi-Fi deck chassis. Adapted from MenuTemplate.qml.template:
// a transparent PanelWindow, explicit open state, screen-edge anchors and
// three structural sections. Hardware artwork/controls come later.
PanelWindow {
    id: deck

    property bool menuOpen: false
    // Shared material; keep the original CRT and Apollo Purple finishes selectable in source.
    property string plasticPreset: "post-apollo-black"
    readonly property var plasticMaterial: Colors.forestPlastic(plasticPreset)
    readonly property var housingMaterial: plasticPreset === "post-apollo-black"
        ? Colors.shelfPlastic : plasticMaterial
    // The divider's engraved lip wraps over the adjacent plastic while
    // the independently shaded pocket still starts at the original screen edge.
    component RecessedScreenPocket: SectionFrame {
        id: pocket
        required property var housingPalette
        borderVisible: false
        readonly property real inner: Math.min(10, width / 4, height / 4)
        readonly property real outerLipOffset: 2
        readonly property color shadow: Qt.darker(housingPalette.recess, 2.35)
        readonly property color plasticHighlight: housingPalette.highlight
        readonly property color reflection: Qt.rgba(plasticHighlight.r,
            plasticHighlight.g, plasticHighlight.b, 0.44)

        function cyan(alpha) {
            return Qt.rgba(borderColor.r, borderColor.g, borderColor.b,
                           borderColor.a * borderOpacity * alpha);
        }

        Shape {
            parent: pocket.surfaceItem
            anchors.fill: parent
            visible: pocket.inner > 2
            z: 0.5  // above the dark fill, below the screen contents

            // Keep the mitered inner walls and the directional material reflection.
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
                    GradientStop { position: 0; color: pocket.shadow }
                    GradientStop { position: 0.12; color: pocket.shadow }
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
                    GradientStop { position: 0; color: Qt.alpha(pocket.reflection, 0.27) }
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
                    GradientStop { position: 0; color: pocket.reflection }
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

        // The secondary cyan reflection lives in the glass, not on the
        // plastic walls. Sample one soft face mask with the same hash as
        // engraved lines and screen text; clip it to the glass plane.
        Loader {
            parent: pocket.surfaceItem
            anchors.fill: parent
            anchors.margins: pocket.inner
            active: deck.menuOpen && deck.visible && width > 0 && height > 0
            z: 0.6
            sourceComponent: Item {
                objectName: "mediaDeckGlassWash"
                clip: true

                Rectangle {
                    id: faceEmission
                    anchors.fill: parent
                    // Source for the hash, not a second visible coat of ink.
                    visible: false
                    gradient: Gradient {
                        GradientStop { position: 0; color: pocket.cyan(0.21) }
                        GradientStop { position: 0.34; color: pocket.cyan(0.075) }
                        GradientStop { position: 0.66; color: pocket.cyan(0.058) }
                        GradientStop { position: 1; color: pocket.cyan(0.13) }
                    }
                }
                TextHashGlow {
                    objectName: "mediaDeckGlassWashHash"
                    safeSource: requestedVisible ? faceEmission : null
                    foregroundColor: pocket.borderColor
                    opacity: 0.62
                }
            }
        }

        // Rotate the existing title divider into four sides. Its one-pixel
        // lit cut is at local y=1, so the cut is now one pixel OUTSIDE the
        // screen. The shading straddles the bevel without moving anything.
        Repeater {
            parent: pocket.surfaceItem
            model: [
                { side: "top", x: -2, y: -pocket.outerLipOffset, angle: 0, span: pocket.width + 4, strength: 0.83 },
                { side: "right", x: pocket.width + pocket.outerLipOffset, y: -2, angle: 90, span: pocket.height + 4, strength: 1 },
                { side: "bottom", x: pocket.width + 2, y: pocket.height + pocket.outerLipOffset, angle: 180, span: pocket.width + 4, strength: 1 },
                { side: "left", x: -pocket.outerLipOffset, y: pocket.height + 2, angle: -90, span: pocket.height + 4, strength: 0.83 }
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

    // Keep the first pass easy to resize/reposition during the design phase.
    property int panelWidth: 520
    property int panelHeight: 850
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
    readonly property bool inDeckDedicated: !!dedicatedSetupOwner?.dedicatedRequested
    readonly property bool dedicatedConfigured: inDeckDedicated || manualDedicated
    readonly property bool requestedGuardedRadio: dedicatedSetupOwner?.guardedRadioRequested === true
    readonly property bool verifiedGuardedRadio: dedicatedSetupOwner?.guardedRadioReady === true
    readonly property bool guardedRadioGainReady: {
        const loaded=ownedMpd.loaded;
        const session=ownedMpd.snapshot?.session;
        const kind=loaded?.ref?.source;
        return verifiedGuardedRadio && !!session?.observed && !!session.ownedByController
            && (session.state === "play" || session.state === "pause")
            && String(session.current?.queueId || "") === String(loaded?.queueId || "--")
            && ownedMpd.snapshot?.radioHealth?.state === "streaming"
            && (kind === "radio-browser" || (kind === "direct-stream" && loaded.ref.id === radioStreamUrl));
    }
    readonly property var headless: (catalogSource === "local-mpd" && dedicatedConfigured
        || requestedGuardedRadio && (catalogSource === "radio-browser" || catalogSource === "direct-stream"))
        ? ownedMpd : sharedMpd
    property string loadedMpdRoute: ""
    readonly property var playbackController: loadedMpdRoute === "shared" ? sharedMpd
        : loadedMpdRoute === "owned" || dedicatedConfigured ? ownedMpd : sharedMpd
    // Display only: never adopt another MPD queue entry or send a transport command.
    readonly property var cassetteView: CassetteState.project(
        playbackController.loaded, playbackController.snapshot?.session,
        menuOpen && transportMode === "mpd" && playbackController.permittedRoute
            && playbackController.errorText === "",
        playbackController.routeKey)
    property var pendingLoadController: null
    property var pendingLoadRef: null
    onDedicatedConfiguredChanged: {
        if (!dedicatedConfigured && loadedMpdRoute === "owned")
            loadedMpdRoute = ""
    }

    function queueFromBrowser(controller, ref) {
        if (pendingLoadController || !controller || !ref || ref.source === "youtube"
                || (controller === ownedMpd && ref.source !== "local-mpd"
                    && !(verifiedGuardedRadio && (ref.source === "radio-browser"
                        || (ref.source === "direct-stream" && ref.id === radioStreamUrl)))))
            return false;
        if (controller !== playbackController) {
            const current = playbackController.snapshot?.session;
            // Loading another route is explicit, but cannot silently strand an
            // active/unobserved cassette behind the newly selected transport.
            if (!current?.observed || (current.state !== "stop" && current.state !== "unloaded")) {
                browserStatus = "STOP CURRENT PLAYBACK BEFORE LOADING ANOTHER SOURCE";
                return false;
            }
        }
        const started = ref.source === "direct-stream" ? controller.loadRadio(ref.id) : controller.loadMedia(ref);
        if (!started)
            return false;
        pendingLoadController=controller;
        pendingLoadRef=ref;
        return true;
    }

    function finishBrowserLoad(controller, acknowledged) {
        if (pendingLoadController !== controller)
            return;
        const expected=pendingLoadRef;
        pendingLoadController=null;
        pendingLoadRef=null;
        if (acknowledged && expected && acknowledged.source === expected.source && acknowledged.id === expected.id)
            loadedMpdRoute=controller === ownedMpd ? "owned" : "shared";
    }
    readonly property bool manualDedicated: Quickshell.env("POST_APOLLO_HIFI_DECK_OWNED") === "1"
    readonly property bool moldedTransportControls: transportMode === "mpd" || transportMode === "mpris"
    property string catalogSource: "local-mpd"
    property int browseIndex: 0
    property int navigationZone: 1 // SOURCE / RESULTS / NOW
    property string browserStatus: "SEARCH LIBRARY, RADIO OR YOUTUBE"
    readonly property var browseItems:
        catalogSource === "direct-stream"
        ? [{ref: {source: "direct-stream", kind: "stream", id: radioStreamUrl},
            title: "Groove Salad", artist: "SomaFM"}]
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
        catalogSource = catalogSource === "local-mpd" ? "radio-browser"
            : catalogSource === "radio-browser" ? "youtube"
            : catalogSource === "youtube" ? "direct-stream" : "local-mpd";
        navigationZone = 0;
        browseIndex = 0;
        browserStatus = catalogSource === "youtube"
            ? "YOUTUBE CATALOG / REQUIRES API KEY / NO PLAYBACK"
            : catalogSource === "radio-browser"
              ? "RADIO DIRECTORY / SELECT THEN LOAD THEN PLAY"
              : catalogSource === "direct-stream"
                ? "RADIO PRESET / SELECT THEN LOAD / NO AUTOPLAY"
                : "LOCAL MPD LIBRARY";
        if (catalogSource === "local-mpd") hifiSetup.activateLibrary();
        if (requestedGuardedRadio && !verifiedGuardedRadio &&
                (catalogSource === "radio-browser" || catalogSource === "direct-stream"))
            browserStatus = "START THE INDEPENDENT LIBRARY PLAYER FOR GUARDED RADIO";
    }

    function searchLibrary() {
        if (catalogSource === "direct-stream") {
            browserStatus = "RADIO / USE SELECT THEN LOAD";
            return;
        }
        if (catalogSource === "local-mpd") hifiSetup.activateLibrary();
        const query = browserControls.queryText;
        if (!query.trim() && catalogSource !== "radio-browser") {
            browserStatus = "ENTER A SEARCH QUERY";
            return;
        }
        if (headless.searchMedia(catalogSource, query)) {
            browseIndex = 0;
            navigationZone = 1;
            browserStatus = catalogSource === "radio-browser"
                ? "RADIO DIRECTORY / SELECT THEN LOAD THEN PLAY"
                : "SEARCH REQUESTED / " + catalogSource.toUpperCase();
        } else {
            browserStatus = "SEARCH UNAVAILABLE / CONTROLLER BUSY";
        }
    }

    function nextRadioPage() {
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
        const item = highlightedItem;
        if (!item || !item.ref) {
            browserStatus = "NO RESULT TO SELECT";
            return;
        }
        if (headless.selectMedia(item.ref))
            browserStatus = item.ref.source === "radio-browser"
                ? "STATION SELECTED / PRESS LOAD THEN PLAY"
                : "SELECT REQUESTED / NOT LOADED";
        else
            browserStatus = "SELECT UNAVAILABLE";
    }

    function loadStaged() {
        if (!headless.selection
                || (headless.selection.source !== "local-mpd"
                    && headless.selection.source !== "direct-stream"
                    && headless.selection.source !== "radio-browser")) {
            browserStatus = "STAGED SOURCE CANNOT LOAD INTO MPD";
            return;
        }
        if (queueFromBrowser(headless,headless.selection))
            browserStatus = "LOAD REQUESTED / PLAY SEPARATELY";
        else if (!browserStatus.startsWith("STOP CURRENT"))
            browserStatus = "LOAD UNAVAILABLE";
    }

    function enterHighlighted() {
        if (navigationZone === 0) {
            toggleCatalogSource();
            return;
        }
        if (navigationZone === 2) {
            navigationZone = 1;
            return;
        }
        const item = highlightedItem;
        if (!item || !item.ref) {
            browserStatus = "NO RESULT TO OPEN";
            return;
        }
        if (item.ref.source === "youtube") {
            browserStatus = "YOUTUBE IS CATALOG-ONLY / NO PLAYBACK";
            return;
        }
        const requested = queueFromBrowser(headless,item.ref);
        if (requested)
            browserStatus = "ENTER / LOAD REQUESTED / PRESS PLAY";
        else if (!browserStatus.startsWith("STOP CURRENT"))
            browserStatus = "ENTER / LOAD UNAVAILABLE";
    }

    // Operator-selected initial radio station, not a searchable catalog.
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
        property alias horizontalAlignment: ink.horizontalAlignment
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

    HeadlessMediaController {
        id: ownedMpd
        ownedHifiRoute: true
        requireOwnedPeer: deck.inDeckDedicated
        ownedHifiPeer: deck.inDeckDedicated ? (deck.dedicatedSetupOwner.peer || "") : ""
        routeReady: deck.dedicatedConfigured && (!deck.inDeckDedicated || deck.dedicatedSetupOwner.ready)
        polling: deck.menuOpen && deck.transportMode === "mpd" && routeReady && deck.playbackController === ownedMpd
        onLoadFinished: ref => deck.finishBrowserLoad(ownedMpd,ref)
    }

    HeadlessMediaController {
        id: sharedMpd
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

    // Read-only use of the existing AppControl-extracted audio physiology.
    // Discovery is application/stream evidence, NOT per-browser-tab ownership.
    ApplicationAudioService {
        id: audioProbe
    }

    function playerAudioDescriptor() {
        const p = mediaAdapter.activePlayer;
        if (!p)
            return null;

        const blocked = [
            "browser", "stable", "beta", "dev", "bin", "app",
            "desktop", "player", "media", "org", "com", "chromium",
            "application", "electron"
        ];
        const tokens = [];
        const names = [String(p.desktopEntry || ""), String(p.identity || "")];
        for (let i = 0; i < names.length; i++) {
            const parts = [names[i]].concat(names[i].split(/[^a-zA-Z0-9]+/));
            for (let j = 0; j < parts.length; j++) {
                const token = String(parts[j]).toLowerCase().replace(/[^a-z0-9]/g, "");
                if (token.length >= 3 && blocked.indexOf(token) === -1
                        && tokens.indexOf(token) === -1)
                    tokens.push(token);
            }
        }
        return { pids: [], tokens: tokens, strictTokens: true };
    }

    readonly property var browserAudioDescriptor: playerAudioDescriptor()
    readonly property var browserAudioEvidence:
        browserAudioDescriptor
        ? audioProbe.resolve(browserAudioDescriptor, audioProbe.sinkInputs)
        : null

    readonly property var audioCandidateInputs:
        browserAudioEvidence ? browserAudioEvidence.inputs : []

    // Exact-title evidence can select a stream automatically. Otherwise a
    // stream must be selected manually; disappearance never picks a neighbor.
    // Neither route establishes general browser-tab identity.
    readonly property string playerAudioBusName:
        mediaAdapter.activePlayer
        ? String(mediaAdapter.activePlayer.dbusName || "") : ""
    readonly property string playerAudioTitle:
        mediaAdapter.activePlayer
        ? String(mediaAdapter.activePlayer.trackTitle || "") : ""

    // AUTO FOLLOW stays active across tracks; NEXT STREAM is a manual
    // override for *this* MPRIS media title only.
    property bool autoFollowEnabled: true
    property var manualAudioBinding: null
    readonly property var audioTargetResolution:
        AudioTarget.resolve(playerAudioBusName, playerAudioTitle,
                            audioCandidateInputs,
                            autoFollowEnabled ? null : manualAudioBinding)
    readonly property var selectedAudioCandidate: audioTargetResolution.input
    readonly property int selectedAudioCandidatePosition:
        selectedAudioCandidate
        ? audioCandidateInputs.findIndex(function(input) {
            return Number(input.index) === Number(selectedAudioCandidate.index);
        }) : -1

    readonly property string audioSelectionLabel:
        selectedAudioCandidate
        ? ((audioTargetResolution.mode === "AUTO_TITLE" ? "AUTO" : "MANUAL")
           + " STREAM #" + selectedAudioCandidate.index
           + " (" + (selectedAudioCandidatePosition + 1)
           + "/" + audioCandidateInputs.length + ")")
        : "NO AUDIO TARGET"

    // A manual stream choice applies to one media session, not to every
    // browser tab the player may subsequently represent. On a new track,
    // expire the override and resume evidence-gated automatic following.
    readonly property string playerAudioSessionKey:
        playerAudioBusName + "|" + playerAudioTitle
    onPlayerAudioSessionKeyChanged: {
        audioTestArmed = false;
        armedAudioFingerprint = null;
        manualAudioBinding = null;
        autoFollowEnabled = true;
        audioTestStatus = "MEDIA CHANGED / AUTO FOLLOW";
        if (menuOpen && transportMode === "mpris")
            audioProbe.refresh();
    }

    // This is an explicitly armed *stream-level* experiment, not per-tab
    // targeting. A browser stream may contain multiple tabs.
    property bool audioTestArmed: false
    property var armedAudioFingerprint: null
    property string audioTestStatus: "NO EXPERIMENT RUN YET"

    function handleAudioExperiment(action) {
        if (action === "arm") {
            if (!selectedAudioCandidate) {
                audioTestArmed = false;
                armedAudioFingerprint = null;
                audioTestStatus = "NO TARGET / " + audioTargetResolution.status;
                return;
            }
            audioTestArmed = !audioTestArmed;
            armedAudioFingerprint = audioTestArmed
                ? AudioTarget.fingerprint(selectedAudioCandidate) : null;
            audioTestStatus = audioTestArmed
                ? "ARMED " + audioSelectionLabel : "EXPERIMENT DISARMED";
            return;
        }

        if (action === "auto") {
            audioTestArmed = false;
            armedAudioFingerprint = null;
            manualAudioBinding = null;
            autoFollowEnabled = true;
            audioTestStatus = "AUTO FOLLOW ON / " + audioTargetResolution.status;
            audioProbe.refresh();
            return;
        }

        if (action === "next") {
            audioTestArmed = false;
            armedAudioFingerprint = null;
            const inputs = audioCandidateInputs;
            if (inputs.length === 0) {
                audioTestStatus = "NO AUDIO STREAMS TO SELECT";
                return;
            }

            const nextPosition = selectedAudioCandidatePosition < 0
                ? 0 : (selectedAudioCandidatePosition + 1) % inputs.length;
            const next = inputs[nextPosition];
            const binding = AudioTarget.bindManual(playerAudioBusName,
                                                   playerAudioTitle, next);
            if (!binding) {
                audioTestStatus = "NO PROCESS EVIDENCE / NOT SELECTED";
                return;
            }

            manualAudioBinding = binding;
            autoFollowEnabled = false;
            audioTestStatus = "MANUAL SELECTED " + (nextPosition + 1)
                              + "/" + inputs.length + " • #" + next.index;
            console.log("MediaDeck: manually selected PipeWire stream",
                        next.index, "of", inputs.length, "candidates");
            return;
        }

        if (!audioTestArmed || audioExperimentProcess.running
                || transportMode !== "mpris")
            return;

        // A target can disappear or be replaced after ARM, particularly when
        // temporary TTS streams come and go. Never mutate the replacement.
        if (!selectedAudioCandidate
                || !AudioTarget.sameFingerprint(selectedAudioCandidate,
                                                armedAudioFingerprint)) {
            audioTestArmed = false;
            armedAudioFingerprint = null;
            audioTestStatus = "TARGET CHANGED / RE-ARM REQUIRED";
            return;
        }

        const input = selectedAudioCandidate;
        const props = input.properties || {};
        const pid = String(props["application.process.id"] || "");
        const binary = String(props["application.process.binary"] || "");
        if (!pid && !binary) {
            audioTestStatus = "CANNOT VERIFY STREAM IDENTITY";
            audioTestArmed = false;
            return;
        }

        audioTestArmed = false;
        armedAudioFingerprint = null;
        audioTestStatus = "TESTING STREAM " + input.index + " / 3 SEC";
        audioExperimentProcess.exec([
            "/usr/bin/python3",
            Quickshell.shellPath("scripts/media/temporary_audio_test.py"),
            String(input.index), action, pid, binary
        ]);
    }

    Process {
        id: audioExperimentProcess

        stdout: StdioCollector {
            onStreamFinished: {
                const response = String(text || "").trim();
                if (response)
                    deck.audioTestStatus = response;
                audioProbe.refresh();
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const message = String(text || "").trim();
                if (message)
                    deck.audioTestStatus = "TEST ERROR: " + message;
            }
        }
    }

    Timer {
        interval: 2000
        repeat: true
        running: deck.menuOpen && deck.transportMode === "mpris"
        onTriggered: audioProbe.refresh()
    }

    onMenuOpenChanged: {
        if (menuOpen && transportMode === "mpris")
            audioProbe.refresh();
        if (menuOpen && transportMode === "mpd")
            playbackController.refresh();
    }

    function runTransport(action) {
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
    readonly property int chassisHeight: panelHeight + managedHeaderHeight
    readonly property int shadowOutputWidth: selectedOutput?.width ?? deckFrame.Screen.width
    readonly property int shadowOutputHeight: selectedOutput?.height ?? deckFrame.Screen.height
    readonly property int castLeft: Math.max(0, Math.min(18, panelLeftMargin))
    readonly property int castTop: Math.max(0, Math.min(6, panelTopMargin))
    readonly property int castRight: Math.max(0, Math.min(10, shadowOutputWidth - panelLeftMargin - panelWidth))
    readonly property int castBottom: Math.max(0, Math.min(21, shadowOutputHeight - panelTopMargin - chassisHeight))

    visible: menuOpen
    implicitWidth: panelWidth + castLeft + castRight
    implicitHeight: chassisHeight + castTop + castBottom
    mask: Region {
        x: deck.castLeft
        y: deck.castTop
        width: deck.menuOpen ? deckFrame.width : 0
        height: deck.menuOpen ? deckFrame.height : 0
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
        onActivated: if (!deckFrame.dismissMenus()) deck.closeRequested()
    }

    anchors {
        top: true
        left: true
        right: false
        bottom: false
    }

    margins {
        top: panelTopMargin - castTop
        left: panelLeftMargin - castLeft
        right: 0
        bottom: 0
    }

    // Sample a plain silhouette, never the textured chassis. The physical
    // hardware stays painted independently of its low, leftward cast shadow.
    Loader {
        id: castShadow
        objectName: "mediaDeckCastShadow"
        anchors.fill: parent
        active: deck.menuOpen && (deck.castLeft || deck.castTop || deck.castRight || deck.castBottom)
        sourceComponent: Item {
            anchors.fill: parent
            clip: true
            Shape {
                id: shadowCaster
                objectName: "mediaDeckSampledShadow"
                x: deckFrame.x
                y: deckFrame.y
                width: deckFrame.width
                height: deckFrame.height
                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    blurMax: 20
                    shadowBlur: 0.80
                    shadowHorizontalOffset: -1
                    shadowVerticalOffset: 6
                    shadowColor: deck.housingMaterial.recess
                    shadowOpacity: 0.94
                }
                ShapePath {
                    id: castOutline
                    fillColor: deck.housingMaterial.recess
                    strokeWidth: -1
                    readonly property real c: housing.cut
                    readonly property real rise: housing.topRise
                    readonly property real w: shadowCaster.width
                    readonly property real h: shadowCaster.height
                    startX: c
                    startY: 0
                    PathPolyline {
                        path: [
                            Qt.point(castOutline.c, 0),
                            Qt.point(castOutline.w - castOutline.c, 0),
                            Qt.point(castOutline.w, castOutline.rise),
                            Qt.point(castOutline.w, castOutline.h - castOutline.c),
                            Qt.point(castOutline.w - castOutline.c, castOutline.h),
                            Qt.point(castOutline.c, castOutline.h),
                            Qt.point(0, castOutline.h - castOutline.c),
                            Qt.point(0, castOutline.rise),
                            Qt.point(castOutline.c, 0)
                        ]
                    }
                }
            }

            // A little extra contact weight only where the chassis is lower.
            // Each texture is a narrow edge strip, not a second deck-sized
            // blur. The bottom band has smooth tails, no new hard outline.
            component ShadowWeightStrip: Canvas {
                id: strip
                required property int edge // -1 left, 0 bottom, 1 right, 2 top
                property color ink: deck.housingMaterial.recess
                property real corner: housing.cut
                readonly property real cornerRise: housing.topRise
                readonly property real castWidth: parent.width
                objectName: "mediaDeckCastWeight_" + edge
                visible: width > 0 && height > 0
                onInkChanged: requestPaint()
                onCornerChanged: requestPaint()
                onCornerRiseChanged: requestPaint()
                onCastWidthChanged: requestPaint()
                onXChanged: requestPaint()
                onYChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    const w=width, h=height
                    if (w<=0 || h<=0) return
                    const ctx=getContext("2d")
                    ctx.save()
                    ctx.clearRect(0,0,w,h)
                    const color=alpha => Qt.rgba(ink.r,ink.g,ink.b,alpha)
                    const opacity=alpha => Qt.rgba(0,0,0,alpha)
                    let falloff, taper
                    if (edge===0) {
                        // Keep the lobe's depth fixed when the output clips it.
                        falloff=ctx.createLinearGradient(0,0,0,20);
                        [[0,0.08],[0.20,0.21],[0.40,0.48],[0.55,0.38],
                         [0.72,0.12],[0.88,0.03],[1,0]].forEach(stop =>
                            falloff.addColorStop(stop[0],color(stop[1])))
                        taper=ctx.createLinearGradient(0,0,w,0);
                        const shoulder=Math.min(0.44,(corner+38)/w)
                        const end=Math.min(shoulder,(corner+1)/w);
                        [[0,0],[end,0.08],[shoulder,1],[1-shoulder,1],
                         [1-end,0.08],[1,0]].forEach(stop =>
                            taper.addColorStop(stop[0],opacity(stop[1])))
                    } else if (edge===2) {
                        // Carry the side weight along both shoulders, then
                        // keep a lighter continuous trace through the upper lip.
                        const top=deck.castTop
                        falloff=ctx.createLinearGradient(0,0,0,Math.max(1,h));
                        [[0,0.06],[Math.min(0.45,(top+1)/h),0.26],[0.63,0.19],[1,0]].forEach(stop =>
                            falloff.addColorStop(stop[0],color(stop[1])))
                        taper=ctx.createLinearGradient(0,0,w,0);
                        const shoulder=Math.min(0.13,(corner+deck.castLeft)/w);
                        [[0,0.68],[shoulder,1],[0.22,0.74],[0.39,0.53],[0.50,0.46],
                         [0.61,0.53],[0.78,0.74],[1-shoulder,1],[1,0.68]].forEach(stop =>
                            taper.addColorStop(stop[0],opacity(stop[1])))
                    } else {
                        const start=edge<0 ? w : 0
                        falloff=ctx.createLinearGradient(start,0,start+(edge<0 ? -14 : 14),0);
                        [[0,0.34],[0.30,0.28],[0.58,0.13],[0.82,0.03],[1,0]].forEach(stop =>
                            falloff.addColorStop(stop[0],color(stop[1])))
                        taper=ctx.createLinearGradient(0,0,0,h);
                        [[0,0.49],[0.27,0.43],[0.56,0.65],[0.82,0.95],
                         [0.96,1],[1,0.04]].forEach(stop =>
                            taper.addColorStop(stop[0],opacity(stop[1])))
                    }
                    if (edge !== 0) {
                        // Translate the chassis' straight cut to the cast
                        // envelope without squaring off its top shoulders.
                        // The diffuse shadow and lower weight stay as painted.
                        const cut = Math.min(corner, castWidth / 2)
                        const left = -strip.x, right = castWidth - strip.x
                        const top = -strip.y
                        const bottom = Math.max(h, top + cornerRise)
                        ctx.beginPath()
                        ctx.moveTo(left + cut, top)
                        ctx.lineTo(right - cut, top)
                        ctx.lineTo(right, top + cornerRise)
                        ctx.lineTo(right, bottom)
                        ctx.lineTo(left, bottom)
                        ctx.lineTo(left, top + cornerRise)
                        ctx.closePath()
                        ctx.clip()
                    }
                    ctx.fillStyle=falloff
                    ctx.fillRect(0,0,w,h)
                    ctx.globalCompositeOperation="destination-in"
                    ctx.fillStyle=taper
                    ctx.fillRect(0,0,w,h)
                    ctx.restore()
                }
            }
            ShadowWeightStrip {
                edge: -1
                x: 0; y: deckFrame.y
                width: deck.castLeft; height: deckFrame.height
            }
            ShadowWeightStrip {
                edge: 1
                x: deckFrame.x + deckFrame.width; y: deckFrame.y
                width: deck.castRight; height: deckFrame.height
            }
            ShadowWeightStrip {
                edge: 2
                x: 0; y: 0
                width: parent.width
                height: deck.castTop > 0 ? deck.castTop + housing.topRise + 3 : 0
            }
            ShadowWeightStrip {
                edge: 0
                x: deckFrame.x; y: deckFrame.y + deckFrame.height
                width: deckFrame.width; height: deck.castBottom
            }
        }
    }

    WindowPanelFrame {
        id: deckFrame
        objectName: "mediaDeckHousingFrame"
        anchors.fill: parent
        anchors.leftMargin: deck.castLeft
        anchors.topMargin: deck.castTop
        anchors.rightMargin: deck.castRight
        anchors.bottomMargin: deck.castBottom
        // The plastic hull owns both fill and rim, including corner alpha.
        fillOpacity: 0
        borderColor: deck.housingMaterial.edge
        borderWidth: 0
        glowVisible: false
        managed: true
        managedChrome.z: 20
        managedHeaderPlasticMaterial: Object.assign({}, deck.housingMaterial, {deepIconCut: true})
        managedHeaderPlasticKeepsGeometry: true
        managedHeaderPlasticStateRimOnly: true
        managedCloseBlackBacking: true
        widgetName: "Media Deck"
        widgetHeading: "HI-FI // MEDIA DECK"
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
        managedCloseAccessibleName: "Close Media Deck"
        soulExplanation: "The media deck separates source browsing, selection, loading and playback. External player controls act only on the selected player."
        prismExplanation: "Cyan identifies the deck's structural display and controls. Playback and audio evidence retain their existing state colors."
        currentSize: "fixed"
        sizeOptions: [{ id: "fixed", label: "STANDARD" }]
        onManagedCloseRequested: deck.closeRequested()

        // One continuous molded housing: header, side rails, lower bay and
        // bottom edge are the same surface, with no seams between them.
        PlasticTopDeck {
            id: housing
            objectName: "mediaDeckPlasticHousing"
            parent: deckFrame.contentItem
            anchors.fill: parent
            straightCornerCut: deck.housingCornerCut
            straightTopCornerRise: deckFrame.managedChrome.item?.closeCapTop ?? deckFrame.managedHeaderTop
            plastic: deck.housingMaterial.base
            plasticEdge: deck.housingMaterial.edge
            plasticHighlight: deck.housingMaterial.highlight
            recessShadow: deck.housingMaterial.recess
            z: -1
        }

        Column {
            id: deckSections

            anchors.fill: parent
            anchors.margins: deck.contentInset
            anchors.topMargin: deck.contentInset + deck.managedHeaderHeight
            spacing: deck.sectionSpacing

            // Status stays on the left; MPRIS stream experiments get their own right rail.
            RecessedScreenPocket {
                id: displaySection
                housingPalette: deck.housingMaterial
                objectName: "mediaDeckMainScreenPocket"
                width: parent.width
                height: Math.round(
                    (deckSections.height - 2 * deckSections.spacing)
                    * deck.displayHeightShare
                )
                inset: 14
                fillColor: Colors.dark
                // Opaque screen pocket: do not show housing grain through the display.
                fillOpacity: 1
                borderColor: Colors.cyan
                borderOpacity: 0.68

                HiFiScreenText {
                    anchors { left: parent.left; top: parent.top }
                    text: deck.transportMode === "mpd"
                        ? "HI-FI / MUSIC BROWSER" : "DISPLAY / EXTERNAL PLAYER"
                    color: Colors.cyan
                    font.pixelSize: 16
                }
                HiFiScreenText {
                    objectName: "mediaDeckDisplayTrack"
                    anchors { top: parent.top; topMargin: 27; left: parent.left
                              right: hifiSetup.visible ? hifiSetup.left : audioExperimentRail.visible ? audioExperimentRail.left : parent.right
                              rightMargin: hifiSetup.visible || audioExperimentRail.visible ? 8 : 0 }
                    text: deck.transportMode === "mpd"
                        ? ("NOW: " + (deck.playbackController.loaded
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
                    anchors { top: parent.top; topMargin: 49; left: parent.left
                              right: hifiSetup.visible ? hifiSetup.left : audioExperimentRail.visible ? audioExperimentRail.left : parent.right
                              rightMargin: hifiSetup.visible || audioExperimentRail.visible ? 8 : 0 }
                    text: deck.transportMode === "mpd"
                        ? ("STATE: " + deck.playbackController.playbackState.toUpperCase()
                           + " / " + (deck.playbackController.ownsPlayback ? "OWNED" : "NOT OWNED"))
                        : ("MPRIS / " + deck.audioSelectionLabel)
                    color: Colors.orange
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
                HiFiScreenText {
                    anchors { top: parent.top; topMargin: 71; left: parent.left
                              right: hifiSetup.visible ? hifiSetup.left : audioExperimentRail.visible ? audioExperimentRail.left : parent.right
                              rightMargin: hifiSetup.visible || audioExperimentRail.visible ? 8 : 0 }
                    text: deck.transportMode === "mpd"
                        ? ("RESULTS / " + deck.catalogSource.toUpperCase()
                           + " / " + deck.browseItems.length)
                        : ("AUDIO STREAM EVIDENCE / "
                           + deck.audioCandidateInputs.length + " CANDIDATES")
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
                }

                Column {
                    id: audioExperimentRail
                    objectName: "mediaDeckMprisExperimentRail"
                    anchors { top: parent.top; topMargin: 27; right: parent.right }
                    width: Math.min(118, Math.floor(parent.width * 0.40))
                    spacing: 4
                    visible: deck.transportMode === "mpris"
                    enabled: visible

                    HiFiScreenText {
                        width: parent.width
                        font.pixelSize: 9
                        color: Colors.cyan
                        horizontalAlignment: Text.AlignHCenter
                        text: "STREAM TESTS"
                    }
                    Repeater {
                        model: [
                            { label: deck.audioTestArmed ? "ARMED" : "ARM TEST", action: "arm" },
                            { label: "NEXT STREAM", action: "next" },
                            { label: "MUTE / 3S", action: "mute" },
                            { label: "VOLUME / 3S", action: "volume" }
                        ]
                        ActionButton {
                            required property var modelData
                            objectName: "mediaDeckMprisExperiment_" + modelData.action
                            width: audioExperimentRail.width
                            height: 24
                            idleFillColor: deck.plasticMaterial.base
                            idleBorderColor: deck.plasticMaterial.edge
                            label: modelData.label
                            labelPixelSize: 10
                            moldedInkStates: true
                            plasticMaterial: ({
                                base: idleFillColor, edge: idleBorderColor,
                                highlight: deck.plasticMaterial.highlight, recess: deck.plasticMaterial.recess
                            })
                            available: audioExperimentRail.enabled
                            onClicked: deck.handleAudioExperiment(modelData.action)
                        }
                    }
                }

                Flickable {
                    id: resultViewport
                    anchors {
                        top: parent.top; topMargin: 91
                        left: parent.left; right: parent.right
                        bottom: parent.bottom; bottomMargin: 26
                    }
                    visible: deck.transportMode === "mpd"
                    clip: true
                    contentWidth: width
                    contentHeight: resultList.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: resultList
                        width: resultViewport.width
                        spacing: 2
                        Repeater {
                            model: deck.browseItems
                            Rectangle {
                                id: resultRow
                                required property int index
                                required property var modelData
                                width: resultList.width
                                height: 22
                                radius: 2
                                color: index === deck.browseIndex
                                    ? "#34233D" : "transparent"
                                HiFiScreenText {
                                    glowInViewport: resultRow.y + resultRow.height > resultViewport.contentY
                                        && resultRow.y < resultViewport.contentY + resultViewport.height
                                    anchors { fill: parent; leftMargin: 5; rightMargin: 4 }
                                    verticalAlignment: Text.AlignVCenter
                                    font.pixelSize: 11
                                    text: (resultRow.index === deck.browseIndex ? "▶ " : "  ")
                                        + String(resultRow.modelData.title || "(UNTITLED)")
                                        + " / " + String(resultRow.modelData.artist || "")
                                    color: resultRow.index === deck.browseIndex
                                        ? Colors.orange : Colors.white
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
                Connections {
                    target: deck
                    function onBrowseIndexChanged() {
                        if (!resultViewport.visible) return;
                        const rowY = deck.browseIndex * 24;
                        resultViewport.contentY = Math.min(
                            Math.max(0, resultViewport.contentHeight - resultViewport.height),
                            Math.max(0, rowY - resultViewport.height / 2)
                        );
                    }
                }
                HiFiScreenText {
                    objectName: "mediaDeckScreenSeekReadout"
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
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    text: deck.transportMode === "mpd"
                        ? (headless.errorText
                           ? "ERROR: " + headless.errorText
                           : hifiSetup.visible && deck.dedicatedSetupOwner?.failure
                             ? deck.dedicatedSetupOwner.failure
                             : deck.browserStatus + " / " + headless.message)
                        : (audioProbe.errorText || deck.audioTestStatus)
                    color: headless.errorText ? Colors.orange : Colors.cyan
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }

            // Middle zone: loaded MP3 cassette or alternate source evidence.
            RecessedScreenPocket {
                id: cassetteSection
                objectName: "mediaDeckCassetteScreenPocket"
                housingPalette: deck.housingMaterial
                width: parent.width
                height: Math.round(
                    (deckSections.height - 2 * deckSections.spacing)
                    * deck.cassetteHeightShare
                )
                inset: 14
                fillColor: Colors.dark
                // Opaque screen pocket: do not show housing grain through the display.
                fillOpacity: 1
                borderColor: Colors.cyan
                borderOpacity: 0.68

                HiFiScreenText {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    text: deck.transportMode === "mpd" && deck.cassetteView ? "CASSETTE BAY / MP3" : "CASSETTE BAY"
                    color: Colors.cyan
                    font.pixelSize: 16
                }

                // The existing player owns playback. This Loader only creates
                // hardware artwork while the MP3 bay is exposed.
                Loader {
                    id: loadedMp3Cassette
                    objectName: "mediaDeckLoadedMp3Cassette"
                    anchors.fill: parent
                    anchors.topMargin: 24
                    active: deck.menuOpen && deck.transportMode === "mpd" && !!deck.cassetteView
                    visible: active
                    sourceComponent: MediaCassetteArtwork {
                        cassettePalette: "apollo"
                        mediaIdentity: deck.cassetteView?.identity || ""
                        trackTitle: deck.cassetteView?.title || ""
                        artist: deck.cassetteView?.artist || ""
                        album: deck.cassetteView?.album || ""
                        positionSeconds: deck.cassetteView?.positionSeconds ?? -1
                        durationSeconds: deck.cassetteView?.durationSeconds ?? -1
                        playing: deck.cassetteView?.playing === true
                    }
                }

                // Independent radio cassette. A station click queues the URL;
                // it never autoplays, and PLAY is handled by the controller.
                Column {
                    id: radioCassette
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: 28
                    spacing: 4
                    visible: deck.transportMode === "mpd" && !deck.cassetteView
                    readonly property bool localOther: deck.playbackController.loaded?.ref?.source === "local-mpd"

                    HiFiScreenText {
                        text: radioCassette.localOther ? "LOCAL MUSIC" : "INTERNET RADIO / NO LOCAL LIBRARY REQUIRED"
                        font.pixelSize: 11
                        color: Colors.orange
                    }

                    Rectangle {
                        id: grooveCassette
                        width: radioCassette.width
                        height: 38
                        radius: 3
                        color: "#29252E"
                        border.width: 1
                        border.color: Colors.cyan
                        HiFiScreenText {
                            anchors.centerIn: parent
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: radioCassette.localOther
                                ? String(deck.playbackController.loaded.item.title || "LOCAL TRACK") + " / INSERTED"
                                : deck.playbackController.loaded && deck.playbackController.loaded.ref.source === "radio-browser"
                                ? String(deck.playbackController.loaded.item.title || "RADIO") + " / INSERTED"
                                : deck.playbackController.loaded && deck.playbackController.loaded.ref.source === "direct-stream"
                                  ? "GROOVE SALAD / INSERTED" : "CASSETTE BAY / NOT INSERTED"
                            color: Colors.white
                            font.pixelSize: 12
                        }
                    }

                    HiFiScreenText {
                        width: parent.width
                        text: radioCassette.localOther ? "LOCAL MEDIA / QUEUED"
                              : deck.playbackController.loaded && (deck.playbackController.loaded.ref.source === "direct-stream"
                                             || deck.playbackController.loaded.ref.source === "radio-browser")
                              ? "CASSETTE: RADIO / QUEUED"
                              : "CASSETTE: EMPTY / SELECT STATION"
                        font.pixelSize: 11
                        color: Colors.cyan
                        elide: Text.ElideRight
                    }

                    HiFiScreenText {
                        text: "LOAD DOES NOT AUTOPLAY / PRESS PLAY BELOW"
                        font.pixelSize: 10
                        color: Colors.white
                    }
                }

                // Temporary read-only evidence bench. PipeWire media.name
                // often differs from an MPRIS track title, which must be
                // inspected before attempting any more automatic matching.
                // Do not infer browser-tab ownership from these observations.
                Column {
                    id: audioEvidenceRows
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: 32
                    spacing: 4
                    visible: deck.transportMode === "mpris"
                             && deck.audioTargetResolution.mode !== "AUTO_TITLE"

                    HiFiScreenText {
                        text: "STREAM EVIDENCE / READ ONLY"
                              + (deck.audioCandidateInputs.length > 3
                                 ? " / FIRST 3 OF " + deck.audioCandidateInputs.length
                                 : "")
                        color: Colors.orange
                        font.pixelSize: 10
                    }

                    Repeater {
                        model: deck.audioCandidateInputs.slice(0, 3)

                        Column {
                            id: candidateEvidenceRow
                            required property var modelData
                            width: audioEvidenceRows.width
                            spacing: 0

                            HiFiScreenText {
                                width: parent.width
                                text: "#" + candidateEvidenceRow.modelData.index
                                      + "  MEDIA: "
                                      + String((candidateEvidenceRow.modelData.properties || {})
                                               ["media.name"] || "(none)")
                                color: Colors.cyan
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }

                            HiFiScreenText {
                                width: parent.width
                                text: "APP: "
                                      + String((candidateEvidenceRow.modelData.properties || {})
                                               ["application.name"] || "(none)")
                                      + "  /  BIN: "
                                      + String((candidateEvidenceRow.modelData.properties || {})
                                               ["application.process.binary"] || "(none)")
                                      + "  /  PID: "
                                      + String((candidateEvidenceRow.modelData.properties || {})
                                               ["application.process.id"] || "(none)")
                                color: Colors.white
                                opacity: 0.75
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }

            // Main player transport lives in the molded control bay.
            SectionFrame {
                id: controlSection
                width: parent.width
                height: deckSections.height - displaySection.height
                        - cassetteSection.height - 2 * deckSections.spacing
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
                            if (!deckFrame.dismissMenus()) deck.closeRequested();
                            event.accepted = true;
                            return;
                        }
                        if (deck.transportMode !== "mpd")
                            return;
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
                        if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                            deck.highlightRow(deck.browseIndex
                                + (event.key === Qt.Key_Down ? 1 : -1));
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
                            deck.navigationZone = Math.max(0, Math.min(2,
                                deck.navigationZone + (event.key === Qt.Key_Right ? 1 : -1)));
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            deck.enterHighlighted();
                            event.accepted = true;
                        }
                    }
                    Keys.onReleased: function(event) {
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
                        id: modeRow
                        objectName: "mediaDeckModeRow"
                        anchors {
                            top: parent.top; topMargin: 11
                            left: parent.left; right: parent.right
                        }
                        spacing: 7
                        height: 30

                        ActionButton {
                            idleFillColor: deck.plasticMaterial.base
                            moldedInkStates: deck.moldedTransportControls
                            plasticMaterial: deck.moldedTransportControls ? ({
                                base: idleFillColor, edge: idleBorderColor,
                                highlight: deck.plasticMaterial.highlight, recess: deck.plasticMaterial.recess
                            }) : null
                            idleBorderColor: deck.plasticMaterial.edge
                            width: (modeRow.width - 2 * modeRow.spacing) / 3
                            height: parent.height
                            label: "HI-FI / MPD"
                            labelPixelSize: 11
                            selected: deck.transportMode === "mpd"
                            onClicked: deck.transportMode = "mpd"
                        }
                        ActionButton {
                            idleFillColor: deck.plasticMaterial.base
                            moldedInkStates: deck.moldedTransportControls
                            plasticMaterial: deck.moldedTransportControls ? ({
                                base: idleFillColor, edge: idleBorderColor,
                                highlight: deck.plasticMaterial.highlight, recess: deck.plasticMaterial.recess
                            }) : null
                            idleBorderColor: deck.plasticMaterial.edge
                            width: (modeRow.width - 2 * modeRow.spacing) / 3
                            height: parent.height
                            label: "USE MPRIS"
                            labelPixelSize: 11
                            selected: deck.transportMode === "mpris"
                            onClicked: {
                                if (!mediaAdapter.connected && !mediaAdapter.selectNextPlayer())
                                    return;
                                deck.transportMode = "mpris";
                                audioProbe.refresh();
                            }
                        }
                        ActionButton {
                            idleFillColor: deck.plasticMaterial.base
                            moldedInkStates: deck.moldedTransportControls
                            plasticMaterial: deck.moldedTransportControls ? ({
                                base: idleFillColor, edge: idleBorderColor,
                                highlight: deck.plasticMaterial.highlight, recess: deck.plasticMaterial.recess
                            }) : null
                            idleBorderColor: deck.plasticMaterial.edge
                            width: (modeRow.width - 2 * modeRow.spacing) / 3
                            height: parent.height
                            label: "NEXT PLAYER"
                            labelPixelSize: 11
                            available: mediaAdapter.availablePlayers.length > 0
                            onClicked: {
                                if (mediaAdapter.selectNextPlayer()) {
                                    deck.transportMode = "mpris";
                                    audioProbe.refresh();
                                }
                            }
                        }
                    }

                    MediaDeckBrowserControls {
                        id: browserControls
                        navigationOffset: 8
                        anchors {
                            top: modeRow.bottom; topMargin: 8
                            left: parent.left; right: parent.right
                        }
                        height: 194
                        deckHost: deck
                        controller: headless
                        moldedKeys: deck.moldedTransportControls
                        unavailableDecorationOpacity: 0.30
                        enabled: deck.transportMode === "mpd"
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
                            id: seekBar
                            showStripReadout: false
                            insetPlastic: deck.plasticMaterial
                            objectName: "mediaDeckSeekBar"
                            x: transportGrid.keyWidth + transportGrid.spacing
                            y: transportGrid.keyHeight + transportGrid.spacing
                            width: 3 * transportGrid.keyWidth + 2 * transportGrid.spacing
                            height: transportGrid.keyHeight
                            exposed: deck.menuOpen
                            externalMode: deck.transportMode === "mpris"
                            player: externalMode && exposed ? mediaAdapter.activePlayer : null
                            localSession: !externalMode && exposed && deck.playbackController.loaded?.ref?.source === "local-mpd"
                                && deck.playbackController.snapshot ? deck.playbackController.snapshot.session : null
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
                                readonly property bool canControl:
                                    deck.transportMode === "mpris"
                                    ? mediaAdapter.supports(modelData.action)
                                    : localCanControl
                                x: modelData.column * (transportGrid.keyWidth + transportGrid.spacing)
                                y: modelData.row * (transportGrid.keyHeight + transportGrid.spacing)
                                width: transportGrid.keyWidth
                                height: transportGrid.keyHeight
                                objectName: "mediaDeckTransportKey_" + modelData.action
                                compactMaterial: deck.plasticMaterial
                                deeperCompactGlyph: deck.moldedTransportControls
                                compactSeekBadge: modelData.badge || ""
                                accessibleLabel: modelData.name
                                symbol: modelData.symbol
                                enabled: canControl
                                available: canControl
                                compactStateSpill: true
                                onTriggered: if (canControl) deck.runTransport(modelData.action)
                            }
                        }
                    }

                    ApolloMixerHifiFader {
                        id: ownedGain
                        insetPlastic: deck.plasticMaterial
                        objectName: "mediaDeckOwnedGain"
                        anchors {
                            top: transportGrid.bottom; topMargin: 5
                            left: parent.left; right: parent.right
                        }
                        height: 32
                        visible: deck.transportMode === "mpd"
                        monitoring: deck.menuOpen && visible && deck.playbackController === ownedMpd && ownedMpd.permittedRoute
                            && (!ownedMpd.loaded || ownedMpd.loaded.ref?.source === "local-mpd"
                                || deck.guardedRadioGainReady)
                        horizontalPresentation: true
                        dedicatedRouteOnly: true
                        dedicatedRouteSelected: deck.playbackController === ownedMpd
                        dedicatedOwnerPeer: ownedMpd.ownedHifiPeer
                        requireDedicatedPeer: deck.inDeckDedicated
                    }

                    Loader {
                        id: externalStreamGain
                        anchors.fill: ownedGain
                        active: deck.menuOpen && deck.transportMode === "mpris"
                            && Quickshell.env("POST_APOLLO_MPRIS_EXPLICIT_GAIN_UI") === "1"
                        sourceComponent: MediaDeckMprisStreamGain {
                            insetPlastic: deck.plasticMaterial
                            player: mediaAdapter.activePlayer
                        }
                    }

                    GohuText {
                        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                        font.pixelSize: 10
                        color: Colors.orange
                        text: deck.transportMode === "mpd"
                            ? "SELECT ≠ LOAD ≠ PLAY"
                            : "3S AUDIO EXPERIMENT / STREAM MAY COVER MANY TABS"
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
