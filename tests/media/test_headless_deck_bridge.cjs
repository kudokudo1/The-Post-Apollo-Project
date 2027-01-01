#!/usr/bin/env node
// Static safety contracts for the QML headless-controller bridge.
// Runtime Quickshell and a real MPD service still require on-device testing.
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const base = path.resolve(__dirname, "../..");
const deck = fs.readFileSync(path.join(base, "widgets/MediaDeckW.qml"), "utf8");
const mediaDock = fs.readFileSync(path.join(base, "modules/Mediaplayer.qml"), "utf8");
const bridge = fs.readFileSync(path.join(base, "services/media/HeadlessMediaController.qml"), "utf8");

test("deck uses persistent CLI bridge, never detached mpc for MPD", () => {
    assert.match(deck, /HeadlessMediaController\s*\{\s*id:\s*ownedMpd/);
    assert.match(deck, /HeadlessMediaController\s*\{\s*id:\s*sharedMpd/);
    assert.match(deck, /playbackController\.transport\(action\)/);
    assert.doesNotMatch(deck, /Quickshell\.execDetached/);
    assert.doesNotMatch(deck, /\[\s*["']mpc["']/);
});

test("MPRIS transport is kept explicitly separate", () => {
    assert.match(deck, /if\s*\(transportMode\s*===\s*"mpris"\)/);
    assert.match(deck, /mediaAdapter\.run\(action\)/);
    assert.match(deck, /transportMode:\s*"mpd"/);
});

test("radio station load is explicit and does not autoplay", () => {
    assert.match(deck, /controller\.loadRadio\(ref\.id\)/);
    assert.match(deck, /controller\.loadMedia\(ref, favorite\)/);
    assert.match(deck, /catalogSource === "direct-stream"/);
    assert.doesNotMatch(deck, /onClicked:\s*headless\.loadRadio/);
    assert.match(bridge, /issue\("load",\s*\["--source",\s*"direct-stream",\s*"--uri",\s*url\]\)/);
    assert.doesNotMatch(bridge, /--autoplay/);
    assert.match(deck, /LOAD REQUESTED \/ PLAY SEPARATELY/);
    assert.match(bridge, /Quickshell\.shellPath\("scripts\/media\/media_controller_cli\.py"\)/);
});

test("controller response determines UI status, not command launch", () => {
    assert.match(bridge, /JSON\.parse\(String\(raw\s*\|\|\s*""\)\)/);
    assert.match(bridge, /if\s*\(!payload\.ok\)/);
    assert.match(bridge, /snapshot\s*=\s*payload\.result/);
    assert.match(bridge, /ownsPlayback:/);
    assert.match(deck, /playbackController\.ownsPlayback/);
});

test("UI polling follows deck visibility; backend survives closure", () => {
    assert.match(deck, /polling:\s*deck\.menuOpen\s*&&\s*deck\.transportMode\s*===\s*"mpd"/);
    assert.match(bridge, /running:\s*bridge\.polling/);
    assert.doesNotMatch(bridge, /systemctl|pkill|killall|set-volume|wpctl|pactl|cava/i);
    assert.doesNotMatch(bridge.replace(/\bfollowup\.stop\(\);/g, ""), /\.stop\(\)/);
});

test("live streams disallow seek/next and transport requires ownership", () => {
    assert.match(deck, /!deck\.playbackController\.loaded\.item\.live/);
    assert.match(deck, /playbackController\.ownsPlayback/);
    assert.match(deck, /enabled:\s*canControl\s+available:\s*canControl/);
    assert.match(deck, /!deck\.playbackController\.busy/);
});

test("Empress exposes persistent audio controls only for a pinned exact stream", () => {
    assert.match(deck, /id: empressAudioRail[\s\S]*?visible: deck\.transportMode === "mpris" \|\| \(deck\.weatherBrowserVisible\s*&& px9RcaAudio\.eligible && px9RcaAudio\.sourceKind==="weather"\)\s+enabled: visible/);
    assert.match(deck, /id: externalStreamGain[\s\S]*?active: \(deck\.menuOpen \|\| deck\.empressCableKeepsSelection\) && deck\.transportMode === "mpris"/);
    assert.doesNotMatch(deck, /temporary_audio_test|audioProbe|AUTO_TITLE|set-sink-input|\/ 3S/);
    const stream = fs.readFileSync(path.join(base, "widgets/MediaDeckMprisStreamGain.qml"), "utf8");
    assert.match(stream, /directAttribution: false/);
    assert.match(stream, /GetNameOwner[\s\S]*?Exact\.revalidate\(snapshot, request\.ticket\)/);
    assert.match(stream, /node\.audio\.muted = !request\.wasMuted/);
    assert.match(stream, /node\.audio\.volume = request\.amount \/ 100/);
    assert.doesNotMatch(stream, /player\.volume|pactl|wpctl/);
});

test("background snapshot polling never flashes or disables radio cassette controls", () => {
    assert.match(bridge, /readonly property bool busy:\s*commandProcess\.running\s*&&\s*pendingAction\s*!==\s*"snapshot"/);
    assert.match(bridge, /onTriggered:\s*bridge\.refresh\(\)/);
    assert.match(bridge, /issue\("snapshot",\s*\[\]\)/);
    // Cassette mechanical seating stays mounted independently of snapshot polling.
    assert.match(deck, /id:\s*cassetteSection\s*objectName: "mediaDeckCassetteScreenPocket"/);
    assert.doesNotMatch(deck, /id:\s*grooveMouse/);
    assert.match(deck, /id: loadedMp3Cassette[\s\S]*?active: deck\.menuOpen\s*visible: active\s*sourceComponent: MediaCassetteBay/);
    assert.match(deck, /id: loadedMp3Cassette[\s\S]*?height: parent.height \+ 28\s*active: deck.menuOpen/);
});

test("search and explicit staged selection are controller-only operations", () => {
    assert.match(bridge, /function searchMedia\(source, query, cursor\)/);
    assert.match(bridge, /return issue\("search", args\)/);
    assert.match(bridge, /function selectMedia\(ref\)/);
    assert.match(bridge, /return args !== null && issue\("select", args\)/);
    assert.match(bridge, /function loadSelectedMedia\(\)/);
    assert.match(bridge, /return issue\("load", \[\]\)/);
    assert.doesNotMatch(bridge, /--autoplay/);
});

test("catalog responses update browsing without clobbering loaded media", () => {
    assert.match(bridge, /pendingAction === "search" && payload\.result\.browse/);
    assert.match(bridge, /Object\.assign\(\{\}, snapshot \|\| \{\},/);
    assert.match(bridge, /browse: payload\.result\.browse/);
    assert.match(bridge, /selection: payload\.result\.selection/);
    assert.match(bridge, /pendingAction === "inspect" && payload\.result\.item/);
    assert.match(bridge, /readonly property var loaded:/);
    assert.match(bridge, /snapshot = payload\.result;/);
});

test("control bay exposes four explicit browser actions beside the track and thumbstick", () => {
    const ui = fs.readFileSync(path.join(base, "widgets/MediaDeckBrowserControls.qml"), "utf8");
    assert.match(deck, /MediaDeckBrowserControls\s*\{/);
    assert.match(ui, /id:\s*resultSlider/);
    assert.match(ui, /id:\s*tuningJoystick/);
    assert.doesNotMatch(ui, /SelectorDial/);
    const keys = [...ui.matchAll(/\{ key: "([ABXY])", name: "([^"]+)", object: "(mediaDeckBrowser[^"]+Key)" \}/g)];
    assert.deepEqual(keys.map(([, key, name, object]) => [key, name, object]), [
        ["A", "Select highlighted item", "mediaDeckBrowserSelectKey"],
        ["B", "Back one view", "mediaDeckBrowserBackKey"],
        ["X", "Load selection", "mediaDeckBrowserLoadKey"],
        ["Y", "Cycle browser view", "mediaDeckBrowserViewKey"]
    ]);
    assert.match(ui, /available: bay\.canActivateFaceKey\(modelData\.key\)/);
    assert.match(ui, /onClicked: \{\s*if \(weatherOnPress !== bay\.weatherTune\) return;\s*if \(weatherOnPress\) bay\.activateFaceKey\(modelData\.key, weatherPressTicket\);\s*else bay\.activateFaceKey\(modelData\.key\);/);
    assert.match(ui, /if \(combinedBrowserKeys && letter === "A"\) return deckHost\.selectAndLoadHighlighted\(\)/);
    assert.match(ui, /if \(combinedBrowserKeys && letter === "X"\) \{\s*deckHost\.selectHighlighted\(\)/);
    assert.match(deck, /highlightedLoadCandidate: navigationZone === 1\s*&& isLoadableBrowserRef\(highlightedItem\?\.ref\) \? highlightedItem\.ref : null/);
    assert.match(deck, /function selectAndLoadHighlighted\(\) \{\s*return enterHighlighted\(highlightedLoadCandidate\)/);
    assert.match(ui, /case "Y": deckHost\.navigationZone = \(deckHost\.navigationZone \+ 1\) % 3/);
    const lamps = deck.slice(deck.indexOf("id: browserViewLamps"), deck.indexOf("id: modeRow"));
    assert.match(lamps, /model: \["Source", "Results", "Now"\]/);
    assert.match(lamps, /readonly property bool lit: deck\.menuOpen && deck\.transportMode === "mpd"\s*&& \(deck\.deckQueueOpen \? deck\.deckQueueViewZone : deck\.navigationZone\) === index/);
    assert.match(lamps, /Accessible\.name: modelData/);
    const hiddenMetrics = ui.slice(ui.indexOf("id: viewMetrics"), ui.indexOf("id: resultsPrefix"));
    assert.match(hiddenMetrics, /visible: false/);
    assert.match(hiddenMetrics, /Accessible\.ignored: true/);
    assert.match(hiddenMetrics, /sourceMetric[\s\S]+resultsMetric[\s\S]+nowMetric/);
    assert.match(ui, /top: viewMetrics\.bottom/);
    assert.match(ui, /case "A": deckHost\.selectHighlighted\(\)/);
    assert.match(ui, /case "B": deckHost\.navigationZone--/);
    assert.match(ui, /case "X": deckHost\.enterHighlighted\(\)/);
    assert.match(deck, /browserLoadCandidate: navigationZone !== 1 \? null/);
    assert.match(deck, /queueFromBrowser\(headless, ref, favoritesView \|\| directoryRef\)/);
    assert.doesNotMatch(ui, /issue\("play"/);
});

test("search is in the control bay and display results remain read-only", () => {
    assert.match(deck, /function searchLibrary\(\)/);
    assert.match(deck, /headless\.searchMedia\(catalogSource, query\)/);
    assert.match(deck, /readonly property var browseItems:/);
    assert.match(deck, /Flickable\s*\{/);
    assert.match(deck, /resultViewport/);
    assert.match(deck, /function tuneToGroup\(index\)/);
    assert.match(deck, /function highlightRow\(index\)/);
    const load = deck.slice(deck.indexOf("function enterHighlighted("), deck.indexOf("readonly property string radioStreamUrl:"));
    assert.match(load, /function enterHighlighted\(exactRef\)\s*\{\s*const ref = exactRef === undefined \? browserLoadCandidate : exactRef/);
    assert.match(load, /if \(!ref \|\| !menuOpen \|\| transportMode !== "mpd" \|\| headless\.busy \|\| pendingLoadController/);
    assert.match(load, /queueFromBrowser\(headless, ref, favoritesView \|\| directoryRef\)/);
    assert.match(load, /LOAD REQUESTED \/ PLAY SEPARATELY/);
    assert.doesNotMatch(load, /\b(runTransport|playLoaded|setGain)\s*\(|issue\("play"/);
    assert.match(bridge, /function loadMedia\(ref, favorite\)/);
    assert.match(bridge, /issue\("load", \["--uri", ref\.id, "--source", ref\.source\]\)/);
    assert.doesNotMatch(deck, /WlrKeyboardFocus\.Exclusive/);
});

test("Escape notifies the owning dock without severing the panel's binding", () => {
    // The dock must remain the sole writer of deckOpen; the panel is a
    // bound consumer. Direct deck.menuOpen assignment broke re-opening.
    assert.match(mediaDock, /property bool deckOpen:\s*false/);
    assert.match(mediaDock, /open:\s*mediaRoot\.deckOpen/);
    assert.match(mediaDock, /mediaRoot\.deckOpen\s*=\s*!mediaRoot\.deckOpen/);
    assert.match(mediaDock, /MediaDeckW\s*\{\s*pxNativeDetachAvailable: true\s*id:\s*deckPanel\b[\s\S]*?menuOpen:\s*mediaRoot\.deckOpen\s*onCloseRequested:\s*mediaRoot\.deckOpen\s*=\s*false/);
    assert.match(deck, /signal closeRequested\(\)/);
    assert.match(deck, /Shortcut\s*\{\s*sequence:\s*"Esc"\s*context:\s*Qt\.WindowShortcut\s*enabled:\s*deck\.menuOpen\s*onActivated:\s*\{[\s\S]*?if \(!deck\.dismissHifiScreenOrMenus\(\)\) deck\.closeRequested\(\);/);
    assert.match(deck, /if\s*\(event\.key\s*===\s*Qt\.Key_Escape\)\s*\{\s*if \(modeRow\.discovering\) discoveryPane\.back\(\);\s*else if \(!deck\.dismissHifiScreenOrMenus\(\)\) deck\.closeRequested\(\);\s*event\.accepted\s*=\s*true;\s*return;/);
    assert.doesNotMatch(deck, /\bdeck\.menuOpen\s*=/,
        "a direct write to the bound child would break dock-to-panel sync");
    assert.match(deck, /visible:\s*menuOpen/);
    assert.match(deck, /if\s*\(deck\.transportMode\s*!==\s*"mpd"\)\s*return;/);
    assert.match(deck, /WlrLayershell\.keyboardFocus:\s*menuOpen\s*\?\s*WlrKeyboardFocus\.OnDemand\s*:\s*WlrKeyboardFocus\.None/);
    assert.doesNotMatch(deck, /WlrKeyboardFocus\.Exclusive/);
    assert.doesNotMatch(deck, /sequence:\s*"Esc"[\s\S]{0,150}runTransport/);
});

test("Shift selection remains fail-closed; bare grave is reserved", () => {
    assert.match(deck, /standaloneShiftVerified:\s*false/);
    assert.match(deck, /shiftCandidate = standaloneShiftVerified/);
    assert.match(deck, /!browserControls\.searchEditing/);
    assert.match(deck, /event\.modifiers !== Qt\.NoModifier/);
    assert.match(deck, /event\.key === Qt\.Key_Return/);
    assert.doesNotMatch(deck, /Qt\.Key_QuoteLeft|Qt\.Key_AsciiTilde/);
});

test("cassette seating is mechanical; explicit SELECT and LOAD remain on the control bay", () => {
    const ui = fs.readFileSync(path.join(base, "widgets/MediaDeckBrowserControls.qml"), "utf8");
    assert.match(deck, /catalogSource === "direct-stream"/);
    assert.match(deck, /controller\.loadRadio\(ref\.id\)/);
    assert.match(deck, /controller\.loadMedia\(ref, favorite\)/);
    assert.match(deck, /function selectHighlighted\(\)/);
    assert.match(bridge, /ref\.source !== "direct-stream"/);
    assert.match(ui, /modeName: bay\.discovery \? bay\.discovery\.sourceName : bay\.empressMode \? String\(bay\.empressPlayer\?\.identity \|\| "Empress"\) : bay\.deckHost\.catalogSource === "youtube"/);
    assert.match(deck, /ref\.source === "direct-stream" \|\| ref\.source === "radio-browser"/);
    assert.doesNotMatch(deck, /id:\s*grooveMouse/);
});

test("analog controls follow slider, face keys, thumbstick order", () => {
    const ui = fs.readFileSync(path.join(base, "widgets/MediaDeckBrowserControls.qml"), "utf8");
    const parts = [
        "id: resultSlider", "id: faceControls", "id: tuningJoystick"
    ];
    const offsets = parts.map(id => ui.indexOf(id));
    assert.ok(offsets.every(offset => offset !== -1));
    assert.ok(offsets.every((offset, i) => i === 0 || offset > offsets[i - 1]));
    assert.match(ui, /id:\s*resultSlider[\s\S]*?width:\s*40/);
    assert.match(ui, /id:\s*faceCluster\s*objectName:\s*"mediaDeckBrowserFaceDiamond"[\s\S]*?faceControls\.width/);
    assert.match(ui, /id:\s*tuningJoystick[\s\S]*?onStepped:/);
    assert.match(ui, /navigationRig\.width - resultSlider\.width - 150/);
});

test("SEARCH and source button positions are swapped, input uses magenta and the Post Apollo writing caret", () => {
    const ui = fs.readFileSync(path.join(base, "widgets/MediaDeckBrowserControls.qml"), "utf8");
    assert.match(ui, /id:\s*searchKey[\s\S]*?x:\s*Number\.isFinite\(bay\.searchKeyCenterX\)/);
    assert.match(ui, /id:\s*sourceKey[\s\S]*?right:\s*bay\.hasQueue \? queueKey\.left : parent\.right/);
    assert.match(ui, /left: searchKey\.right; right: sourceKey\.left/);
    assert.match(ui, /PlasticEngravedInset\s*\{\s*id:\s*searchCut[\s\S]*?anchors\.fill:\s*queryBezel[\s\S]*?ink:\s*bay\.searchPowered \? Colors\.magenta : bay\.plasticMaterial\.recess[\s\S]*?lipWidth:\s*bay\.searchPowered && bay\.searchEditing \? 2 : 1/);
    assert.match(ui, /id:\s*searchInput[\s\S]*?color:\s*Colors\.magenta/);
    assert.match(ui, /cursorDelegate:\s*Item\s*\{ width: 0; height: 0; visible: false \}/);
    assert.match(ui, /AnimatedTextCursor\s*\{\s*objectName: "mediaDeckSearchWritingCaret"\s*input: bay\.searchFocusEditor[\s\S]*?visible: bay\.searchFocusEditor\.activeFocus && bay\.searchFocusEditor\.enabled && !bay\.searchFocusEditor\.readOnly/);
    assert.match(ui, /GohuText\s*\{[\s\S]*?FAVORITES \/ CHOOSE A SAVED STATION[\s\S]*?color:\s*Colors\.magenta/);
});

test("browser action controls retain ordinary ActionButton variants", () => {
    const ui = fs.readFileSync(path.join(base, "widgets/MediaDeckBrowserControls.qml"), "utf8");
    // Other local actions may be added; the source and search must remain
    // ordinary ActionButtons and not silently swap to a different control.
    for (const id of ["sourceKey", "searchKey"]) {
        const item = ui.lastIndexOf("ActionButton {", ui.indexOf("id: " + id));
        assert.ok(item >= 0 && ui.slice(item, ui.indexOf("id: " + id)).includes("plasticMaterial:"));
    }
    assert.doesNotMatch(ui, /selected:\s*bay\.deckHost\.navigationZone/);
    assert.doesNotMatch(ui, /destructive:\s*true|variant:\s*"special"/);
    assert.match(ui, /id:\s*sourceKey[\s\S]*?onTriggered:\s*\{\s*if \(bay\.empressMode\) \{\s*if \(bay\.empressCanCycle\) bay\.empressAdapter\.selectNextPlayer\(\);\s*\} else if \(bay\.discovery\) bay\.discovery\.cycle\(\);\s*else bay\.deckHost\.toggleCatalogSource\(\);/);
    assert.match(ui, /id:\s*searchKey[\s\S]*?onClicked:\s*\{ if \(bay\.discovery\) bay\.discovery\.search\(\); else bay\.deckHost\.searchLibrary\(\); \}/);
});

test("radio directory supports paging and station-specific guarded loading", () => {
    const ui = fs.readFileSync(path.join(base, "widgets/MediaDeckBrowserControls.qml"), "utf8");
    assert.match(deck, /catalogSource === "radio-browser"/);
    assert.match(deck, /function nextRadioPage\(\)/);
    assert.match(deck, /headless\.searchMedia\("radio-browser", browserControls\.queryText, nextBrowseCursor\)/);
    assert.match(deck, /controller\.loadRadio\(ref\.id\)/);
    assert.match(deck, /controller\.loadMedia\(ref, favorite\)/);
    assert.match(deck, /headless\.browse\.nextCursor/);
    assert.match(ui, /label: "NEXT 50"/);
    assert.match(ui, /onClicked: if \(available\) bay\.deckHost\.nextRadioPage\(\)/);
    assert.match(ui, /modeName: bay\.discovery \? bay\.discovery\.sourceName : bay\.empressMode \? String\(bay\.empressPlayer\?\.identity \|\| "Empress"\) : bay\.deckHost\.catalogSource === "youtube"/);
    assert.match(bridge, /source !== "radio-browser"/);
    assert.match(bridge, /ref\.source !== "radio-browser"/);
    assert.match(bridge, /issue\("load", \["--uri", ref\.id, "--source", ref\.source\]\)/);
});


test("Weather RADIO opts into shared Hi-Fi client scope without new playback owner", () => {
    const radio = fs.readFileSync(path.join(base, "widgets/weather/StationRadio.qml"), "utf8");
    const weather = fs.readFileSync(path.join(base, "widgets/weather/WeatherStationW.qml"), "utf8");
    assert.match(bridge, /property string radioClient:\s*"default"/);
    assert.match(bridge, /radioClient === "default"[\s\S]*?issue\("snapshot", \[\]\)/);
    assert.match(bridge, /issue\("snapshot", \["--client", radioClient\]\)/);
    assert.match(bridge, /if \(source === "radio-browser" && radioClient !== "default"\)[\s\S]*?args\.push\("--client", radioClient\)/);
    assert.match(bridge, /if \(ref\.source === "radio-browser" && radioClient !== "default"\)[\s\S]*?args\.push\("--client", radioClient\)/);
    assert.match(bridge, /return issue\("load", \["--client", radioClient\]\)/);
    assert.match(bridge, /"load", \["--uri", ref\.id, "--source", ref\.source,[\s\S]*?"--client", radioClient\]/);
    assert.match(bridge, /interval:\s*bridge\.pollingInterval/);
    assert.match(radio, /MediaServices\.HeadlessMediaController\s*\{[\s\S]*?radioClient:\s*"weather-radio"/);
    assert.match(radio, /polling:\s*stationRadio\.stationOpen && stationRadio\.visible/);
    assert.match(radio, /function broadcastTag\(item\)/);
    assert.match(radio, /color:\s*Colors\.magenta/);
    assert.match(radio, /tag:news/);
    assert.match(radio, /tag:talk/);
    assert.match(radio, /country:US/);
    assert.match(radio, /function selectHighlighted\(\)/);
    assert.match(radio, /function loadSelection\(\)/);
    assert.match(radio, /function enterHighlighted\(\)/);
    assert.match(radio, /function playbackAction\(action\)/);
    assert.match(radio, /lastLoadRequestedId !== ""/);
    assert.match(radio, /stationRadio\.canTransport/);
    assert.doesNotMatch(radio, /StationDiscoveryService|Qt\.openUrlExternally|--autoplay|mpc |systemctl/);
    // The subject navigator now owns mounting. Check both INDEX and the
    // workspace route, the actual RADIO/NEWS components, and EARTH's map.
    const navigator = fs.readFileSync(path.join(base, "widgets/weather/StationSubjectNavigator.qml"), "utf8");
    const workspace = fs.readFileSync(path.join(base, "widgets/weather/StationWorkspaceSurface.qml"), "utf8");
    const media = fs.readFileSync(path.join(base, "widgets/weather/StationMediaSubjectPane.qml"), "utf8");
    const earth = fs.readFileSync(path.join(base, "widgets/weather/StationEarthSubjectPane.qml"), "utf8");
    assert.match(weather, /StationSubjectNavigator\s*\{\s*id: subjectNavigator/);
    assert.match(navigator, /StationMediaSubjectPane\s*\{\s*id: mediaLivePane[\s\S]*?visible: browser\.visible && browser\.indexOpen\s*&& browser\.liveMediaKind !== ""/);
    assert.match(navigator, /StationWorkspaceSurface\s*\{[\s\S]*?subjectWorkspaceActive: !browser\.indexOpen/);
    assert.match(workspace, /StationMediaSubjectPane\s*\{\s*id: mediaWorkspacePane[\s\S]*?visible: surface\.activeFamily === "media"\s*&& surface\.subjectWorkspaceActive/);
    assert.match(media, /active: mediaPane\.visible && mediaPane\.kind !== ""/);
    assert.match(media, /mediaPane\.kind === "radio"\s*\? radioComponent/);
    assert.match(media, /id: radioComponent\s*StationRadio\s*\{\s*stationOpen: mediaPane\.visible && mediaPane\.providerActivationAllowed/);
    assert.match(media, /StationRadio\s*\{\s*id: overviewRadio[\s\S]*?stationOpen: mediaPane\.visible && mediaPane\.providerActivationAllowed/);
    assert.match(media, /id: newsComponent\s*StationNewsHub\s*\{/);
    assert.match(earth, /id: earthMapComponent\s*StationDiscovery\s*\{[\s\S]*?domain:\s*"map"/);
    for (const source of [weather, navigator, workspace, media, earth]) {
        assert.doesNotMatch(source, /domain:\s*"radio"/);
        assert.doesNotMatch(source, /MediaServices\.HeadlessMediaController\s*\{/);
    }
});


test("DW6r shared Media Deck chrome keeps dock authority and all section heights", () => {
    assert.match(deck, /WindowPanelFrame\s*\{\s*id: deckFrame/);
    assert.match(deck, /managed: true/);
    assert.match(deck, /receiverGrowthRoom: Math\.max\(0,\s*deckUsableHeight - effectivePanelTop - baseChassisHeight - reservedJackDepth\)/);
    assert.match(deck, /chassisHeight: baseChassisHeight\s*\+ receiverOuterGrowth/);
    assert.match(deck, /receiverOuterGrowth: Math\.round\(\s*\(fullyOpenReceiverChassisHeight - baseChassisHeight\) \* receiverReveal\)/);
    assert.match(deck, /receiverBayHeight: Math\.max\(0,\s*receiverOuterGrowth \+ receiverInteriorSpend - receiverBayGap\)/);
    assert.match(deck, /sectionHeightBudget: Math\.max\(0, deck\.baseChassisHeight[\s\S]*?deck\.extraScreenGap - deck\.receiverInteriorSpend\)/);
    assert.match(deck, /fullyOpenReceiverChassisHeight: baseChassisHeight\s*\+ \(receiverBayOpenHeight > 0 \? Math\.min\(receiverBayOpenHeight \+ sectionSpacing, receiverGrowthRoom\) : 0\)/);
    assert.match(deck, /reservedReceiverChassisHeight: receiverSurfaceReserved\s*\? fullyOpenReceiverChassisHeight : baseChassisHeight/);
    assert.match(deck, /effectivePanelTop: Math\.max\(panelTopMargin, closeTopTabDepth\)/);
    assert.match(deck, /normalSurfaceHeight: Math\.max\(baselineSurfaceHeight,/);
    assert.match(deck, /implicitHeight: Math\.max\(normalSurfaceHeight,/);
    assert.match(deck, /baselineSurfaceHeight: reservedReceiverChassisHeight \+ castTop\s*\+ receiverSurfaceBottomFor\(reservedReceiverChassisHeight\)/);
    assert.match(deck, /anchors.topMargin: deck.contentInset \+ deck.managedHeaderHeight/);
    assert.match(deck, /onManagedCloseRequested: deck.closeRequested\(\)/);
    assert.match(deck, /sizeOptions: \[\{ id: "fixed", label: "STANDARD" \}\]/);
    assert.doesNotMatch(deck, /\bdeck\.menuOpen\s*=/);
    assert.doesNotMatch(deck, /onManagedReloadRequested\s*:/);
});

test("media plastic retains one molded paint recipe around an open Receiver joint", () => {
    assert.match(deck, /plasticPreset: "post-apollo-black"/);
    assert.match(deck, /Colors\.forestPlastic\(plasticPreset\)/);
    assert.match(deck, /Item\s*\{\s*id: housing\s*objectName: "mediaDeckPlasticHousing"\s*parent: deckFrame.contentItem\s*anchors.fill: parent/);
    assert.match(deck, /Component\s*\{\s*id: receiverSplitHousingPaint\s*PlasticTopDeck\s*\{/);
    assert.equal((deck.match(/sourceComponent: receiverSplitHousingPaint/g) || []).length, 3);
    assert.match(deck, /objectName: "mediaDeckReceiverDockedSeamBacking"[\s\S]*?height: housing\.seamBacked \? housing\.apertureDepth : 0[\s\S]*?clip: true[\s\S]*?sourceComponent: receiverSplitHousingPaint/);
    assert.match(deck, /seamBacked: apertureDepth > 0 && !deck\.receiverDetached/);
    assert.match(deck, /straightCornerCut: topHousing\.item\?\.straightCornerCut/);
    assert.equal((deck.match(/PlasticTopDeck\s*\{/g) || []).length, 2);
    assert.match(deck, /PlasticTopDeck\s*\{\s*id: contextTrayChassis[\s\S]*?plastic: deck\.housingMaterial\.base/);
    assert.match(deck, /plasticEdge: deck\.housingMaterial\.edge/);
    assert.match(deck, /\? Colors\.shelfPlastic : plasticMaterial/);
    const shelf = fs.readFileSync(path.join(base, "widgets/CredenzaW.qml"), "utf8");
    assert.match(shelf, /shelfMaterial: Colors\.shelfPlastic/);
    assert.match(deck, /idleFillColor: deck\.plasticMaterial\.base/);
    const middle = deck.slice(deck.indexOf("id: displaySection"), deck.indexOf("id: controlSection"));
    const railStart = middle.indexOf("id: empressAudioRail");
    const railEnd = middle.indexOf("id: resultViewport", railStart);
    assert.ok(railStart > 0 && railEnd > railStart);
    const panelBody = middle.slice(0, railStart) + middle.slice(railEnd);
    assert.doesNotMatch(panelBody, /PlasticTopDeck|PlasticGrain/);
    assert.match(panelBody, /id: hifiSetup[\s\S]*?material: deck\.plasticMaterial/);
    assert.match(panelBody, /objectName: "mediaDeckPx5StorageClose"[\s\S]*?plasticMaterial: deck\.plasticMaterial/);
    assert.match(panelBody, /visible: deck\.receiverDetached\s*available: visible\s*label: "×"\s*plasticMaterial: deck\.plasticMaterial/);
    assert.equal((panelBody.match(/(?:material|plasticMaterial): deck\.plasticMaterial/g) || []).length, 3);
    const rail = middle.slice(railStart, railEnd);
    const hush = fs.readFileSync(path.join(base, "widgets/MediaDeckHushMuteKey.qml"), "utf8");
    assert.match(hush, /plasticMaterial: muteKey\.volumeActionPlastic/);
    assert.match(hush, /ticket === target && pressedMuted === muted/);
    assert.doesNotMatch(rail, /PlasticTopDeck|PlasticGrain/);
    assert.match(middle, /id: cassetteSection\s*objectName: "mediaDeckCassetteScreenPocket"/);
    assert.equal((middle.match(/fillOpacity: 1\b/g) || []).length, 2);
    const controls = deck.slice(deck.indexOf("id: controlSection"));
    assert.match(controls, /fillVisible: false\s*borderVisible: false/);
    assert.match(controls, /objectName: "mediaDeckControlMountingWell"[\s\S]*?backingEnabled: !deck\.moldedTransportControls[\s\S]*?visible: backingEnabled && modelData\.visible/);
    assert.match(controls, /moldedKeys: deck\.moldedTransportControls/);
    assert.match(rail, /visible: deck\.transportMode === "mpris"/);
    const externalGain = fs.readFileSync(path.join(base, "widgets/MediaDeckMprisStreamGain.qml"), "utf8");
    assert.match(deck, /sourceComponent: MediaDeckMprisStreamGain\s*\{/);
    assert.match(externalGain, /MediaDeckHushMuteKey\s*\{[\s\S]*?target:[^\n]+gain\.ticket[\s\S]*?onToggleRequested: .*gain\.toggleMute\(\)/);
    assert.doesNotMatch(controls, /temporary_audio_test/);
    assert.match(controls, /PlaybackTransportKey\s*\{[\s\S]*?compactMaterial: deck\.plasticMaterial/);
    assert.match(controls, /onContextTriggered:[\s\S]*?\} else deck\.runTransport\(modelData\.action\)/);
    const renderSwitch = fs.readFileSync(path.join(base, "components/PlaybackTransportKey.qml"), "utf8");
    assert.match(renderSwitch, /PlasticGrain\s*\{/);
    assert.match(renderSwitch, /mediaDeckTransportSocket[\s\S]*?color: key\.compactStateSpill \? Qt\.darker\(key\.compactMaterial\.recess, 2\.6\) : key\.compactMaterial\.recess/);
    assert.match(renderSwitch, /mediaDeckTransportSocket[\s\S]*?edgeInk: key\.compactStateSpill \? Qt\.darker\(key\.compactMaterial\.recess, 1\.7\) : key\.compactMaterial\.edge/);
    const browser = fs.readFileSync(path.join(base, "widgets/MediaDeckBrowserControls.qml"), "utf8");
    assert.match(browser, /color: bay\.plasticMaterial\.recess/);
});

test("catalog navigation cannot change the exact routed transport or dedicated gain", () => {
    assert.match(deck, /property var headless: splitRadioView \? splitRadioMpd : splitLibraryView \? ownedMpd\s*: \(catalogSource === "local-mpd"/);
    assert.match(deck, /property var playbackController: splitRadioView \? splitRadioMpd : splitLibraryView \? ownedMpd\s*: loadedMpdRoute === "shared"/);
    assert.match(deck, /monitoring: deck\.menuOpen && visible && !deck\.weatherBrowserVisible\s*&& \(deck\.splitRadioView \? splitRadioMpd\.permittedRoute\s*: deck\.playbackController === ownedMpd && ownedMpd\.permittedRoute/);
    assert.match(deck, /controller === ownedMpd && ref\.source !== "local-mpd"/);
    assert.match(deck, /current\.state !== "stop" && current\.state !== "unloaded"/);
    assert.match(deck, /!exactRoute \|\| !validIdentity \|\| !matchesLoadRef\(acknowledged, expected\)/);
    assert.match(bridge, /result\.commandIssued === true/);
    assert.match(bridge, /request\.generation === routeGeneration && request\.route === routeKey && request\.client === radioClient/);
});

test("Deck refuses unknown, stale or active routes and only cues a fresh stopped route", () => {
    const vm = require("node:vm");
    const source = ["requestsGuardedSource","matchesLoadRef","queueFromBrowser","finishBrowserLoad"].map(name => {
        const start = deck.indexOf("    function " + name + "(");
        assert.ok(start >= 0, name);
        return deck.slice(start, deck.indexOf("\n    }", start) + 6);
    }).join("\n");
    const ref = {source:"radio-browser", id:"43222599-a9c3-4cc7-a19b-bb3456aa7890"};
    const calls = [];
    const old = {permittedRoute:true, routeKey:"shared", lastRouteObservationAt:-1,
        refresh() {calls.push("snapshot")}};
    const owned = {permittedRoute:true,routeKey:"owned:peer",loadMedia() {calls.push("load");return true}};
    const ctx = vm.createContext({ownedMpd:owned,playbackController:old,verifiedGuardedRadio:true,
        splitRadioMpd:{}, splitLibraryView:false, pendingStationQueuePlay:null,
        requestedGuardedRadio:true,requestedGuardedPreset:false,
        pendingLoadController:null,pendingLoadRef:null,pendingLoadRouteKey:"",loadedMpdRoute:"",
        loadGuardStatus:"",lastLoadGuardProbeAt:0,lastLoadGuardProbeKey:"",
        radioStreamUrl:"https://invalid.example", browserStatus:""});
    vm.runInContext(source,ctx);
    assert.equal(ctx.queueFromBrowser(owned,ref), false);
    assert.match(ctx.loadGuardStatus,/CAN'T VERIFY/);
    assert.equal(ctx.queueFromBrowser(owned,ref), false);
    assert.deepEqual(calls,["snapshot"]); // The second gesture cannot spin a second probe.
    old.snapshot = { session:{observed:true,state:"stop"} };
    old.lastRouteObservationAt = Date.now()-5000;
    assert.equal(ctx.queueFromBrowser(owned,ref), false);
    assert.match(ctx.loadGuardStatus,/CAN'T VERIFY/);
    old.snapshot.session.state = "pause";
    old.lastRouteObservationAt = Date.now();
    assert.equal(ctx.queueFromBrowser(owned,ref), false);
    assert.match(ctx.loadGuardStatus,/STOP CURRENT/);
    old.snapshot.session.state = "stop";
    assert.equal(ctx.queueFromBrowser(owned,{source:"direct-stream",id:ctx.radioStreamUrl}), false);
    assert.deepEqual(calls,["snapshot"]); // Radio preference does not admit the built-in Preset.
    assert.equal(ctx.queueFromBrowser(owned,ref), true);
    assert.deepEqual(calls,["snapshot","load"]); // No Play or Stop was issued.
    owned.loaded = {ref,queueId:null,stageId:"not-a-stage"};
    ctx.finishBrowserLoad(owned,ref);
    assert.equal(ctx.loadedMpdRoute,"");
    assert.match(ctx.browserStatus,/NOT VERIFIED/);
    assert.equal(ctx.queueFromBrowser(owned,ref), true);
    owned.loaded={ref,queueId:null,stageId:"a".repeat(32)};
    ctx.finishBrowserLoad({routeKey:"owned:other"},ref); // Foreign callback cannot clear pending.
    assert.equal(ctx.pendingLoadController,owned);
    ctx.finishBrowserLoad(owned,{...ref,id:"43222599-a9c3-4cc7-a19b-bb3456aa7891"});
    assert.equal(ctx.loadedMpdRoute,"");
    assert.equal(ctx.queueFromBrowser(owned,ref), true);
    owned.routeKey="owned:revoked";
    ctx.finishBrowserLoad(owned,ref);
    assert.equal(ctx.loadedMpdRoute,"");
    assert.equal(ctx.queueFromBrowser(owned,ref), true);
    ctx.finishBrowserLoad(owned,{...ref,id:ref.id.toUpperCase()});
    assert.equal(ctx.loadedMpdRoute,"owned");
    assert.equal(ctx.browserStatus,"LOADED / PRESS PLAY");
    assert.equal(ctx.pendingStationQueuePlay, null); // Browsing never arms explicit queue playback.
    assert.deepEqual(calls,["snapshot","load","load","load","load"]);
});

test("Unopened dedicated preference cannot block the first shared source; established custody stays pinned", () => {
    const vm = require("node:vm");
    const expression = /readonly property var playbackController: ([^\n]+(?:\n\s*:[^\n]+)+)/.exec(deck)[1];
    const ownedMpd={permittedRoute:false},sharedMpd={},splitRadioMpd={};
    const current = (loadedMpdRoute, dedicatedConfigured, splitRadioView=false, splitLibraryView=false) =>
        vm.runInNewContext(expression,{ownedMpd,sharedMpd,splitRadioMpd,loadedMpdRoute,dedicatedConfigured,splitRadioView,splitLibraryView});
    assert.equal(current("shared", true, true), splitRadioMpd);
    assert.equal(current("shared", true, false, true), ownedMpd);
    assert.equal(current("",true),sharedMpd);
    assert.equal(current("owned",true),ownedMpd);
    ownedMpd.permittedRoute=true;
    assert.equal(current("",true),ownedMpd);
    assert.equal(current("shared",true),sharedMpd);
    assert.equal(current("",false),sharedMpd);
});
test("Weather browser only observes its separate owner and opens the original Weather control view", () => {
    const read = name => fs.readFileSync(path.join(base, name), "utf8");
    const shell = read("shell.qml");
    const media = read("modules/Mediaplayer.qml");
    const owner = read("services/media/WeatherRadioOwner.qml");
    const setup = read("services/media/DedicatedHifiSetupOwner.qml");
    const observation = owner.slice(owner.indexOf("readonly property var deckObservation"), owner.indexOf("readonly property var deckActionProof"));
    assert.match(observation, /Object\.freeze\(\{attached, playing, state:playing \? state : "idle", level\}\)/);
    assert.doesNotMatch(observation, /\b(peer|queueId|stageId|ref|transport|start|setGain)\b/);
    const mountedWeather = deck.slice(deck.indexOf("component MediaDeckWeatherRadioMode"), deck.indexOf("component HiFiScreenText"));
    assert.doesNotMatch(mountedWeather, /OPEN WEATHER RADIO|openRequested\(/);
    assert.match(deck, /rightActionLabel: deck\.weatherBrowserVisible \? "OPEN WEATHER RADIO" : deck\.libraryFoldersOpen \? "TRACKS" : "FOLDER"/);
    assert.match(deck, /onRightActionRequested: \{\s*if \(deck\.weatherBrowserVisible\) deck\.openWeatherRadio\(\)/);
    assert.match(deck, /function openWeatherRadio\(\) \{\s*if \(!menuOpen \|\| !weatherBrowserVisible\) return false;\s*weatherRadioOpenRequested\(\)/);
    assert.match(shell, /onWeatherRadioOpenRequested: weatherStationWindow\.openNotificationView\("radio"\)/);
    assert.doesNotMatch(deck, /mediaDeckWeatherRadioFader|weatherRadioGain:/);
    assert.match(media, /automaticSetupAllowed: !deckPanel\.splitHifiPlayers && !deckPanel\.passiveLibraryReturn/);
    assert.match(setup, /if \(!automaticSetupAllowed \|\| !localOpen \|\| !librarySelected/);
    assert.match(setup, /function startSelection\(folder, output, auto\) \{/);
    assert.doesNotMatch(setup.slice(setup.indexOf("function startSelection"), setup.indexOf("function startFromLibrary")),
        /automaticSetupAllowed/, "explicit setup remains available after a passive return");
});

test("Weather scope opts the same lower keys into exact held transport, with no fallback", () => {
    const owner=fs.readFileSync(path.join(base,"services/media/WeatherRadioOwner.qml"), "utf8");
    const key=fs.readFileSync(path.join(base,"components/DeckButton.qml"), "utf8");
    const widget=deck.slice(deck.indexOf("component MediaDeckWeatherRadioMode"),deck.indexOf("component HiFiScreenText"));
    assert.doesNotMatch(widget,/WeatherTransport_|PLAY WEATHER|PAUSE WEATHER|STOP WEATHER|controller\.request/);
    assert.match(deck,/rightActionLabel: deck\.weatherBrowserVisible \? "OPEN WEATHER RADIO" : deck\.libraryFoldersOpen \? "TRACKS" : "FOLDER"/);
    assert.match(deck,/weatherBrowserVisible && \["play", "pause", "stop"\]\.includes\(modelData\.action\)/);
    assert.match(deck,/canControl: deck\.weatherBrowserVisible \? !!weatherTicket/);
    assert.match(deck,/if \(context\.weather\) \{[\s\S]*?context\.target\.request\(modelData\.action, context\.ticket\);\s*\} else deck\.runTransport/);
    const transport = deck.slice(deck.indexOf("function runTransport(action)"), deck.indexOf("property real displayHeightShare"));
    assert.match(transport,/if \(weatherBrowserVisible\) return;[^\n]*\n\s*if \(transportMode === "mpris"\)/);
    assert.match(deck,/onCatalogSourceChanged:\s*\{[\s\S]*?if \(weatherBrowserVisible\) deckQueueOpen = false;/);
    assert.match(deck,/readonly property bool libraryFavoritesView: catalogSource === "library-favorites"/);
    assert.match(deck,/exposed: deck\.menuOpen && !deck\.weatherBrowserVisible/);
    assert.match(deck,/monitoring: deck\.menuOpen && visible && !deck\.weatherBrowserVisible/);
    assert.match(key,/property bool pinActivation: false/);
    assert.match(key,/heldContext = activationContext/);
    assert.match(key,/onActivationContextChanged: cancelActivation\(\)/);
    assert.match(key,/armActivation\("keyboard"\)/);
    assert.match(key,/armActivation\("pointer"\)/);
    assert.match(key,/context === activationContext/);
    assert.match(owner,/ticket !== current\.ticket\s*\|\| radio\.busy/);
    assert.match(owner,/args:\{expectedController, expectedLoaded\}/);
    assert.match(owner,/const args = \{expectedController, expectedCurrent\}/);
});


test("Weather tuning uses a bounded passive directory and exact owner confirmation", () => {
    const owner = fs.readFileSync(path.join(base, "services/media/WeatherRadioOwner.qml"), "utf8");
    const tuner = fs.readFileSync(path.join(base, "widgets/MediaDeckWeatherTuner.qml"), "utf8");
    assert.match(owner, /rows\.slice\(0, 50\)/);
    assert.match(owner, /!radio\.separate \|\| !radio\.ready/);
    assert.match(owner, /stationRows: radio\.deckStationOffer\.map\(row => row\.publicRow\)/);
    assert.match(owner, /row\.publicRow\.ticket === ticket/);
    assert.match(owner, /action === "load" && selectedStationKey !== offer\.ref\.id/);
    assert.match(deck, /ticket === weatherTuneTicket\(letter\)/);
    assert.match(tuner, /onClicked: mouse =>/);
    assert.doesNotMatch(tuner, /onPositionChanged:|onEntered:|requestStation\(|issue\("play"/);
});
