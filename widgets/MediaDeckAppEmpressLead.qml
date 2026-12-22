import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../components"
import "MediaDeckJackDimensions.js" as JackDimensions
import "MediaDeckCordGeometry.js" as Cord

// Showing the cable is not authority. Only deliberately reseating one
// end with both ends at their exact home sockets can start the audio lease.
Scope {
    id: lead
    objectName: "appControlReceiverEmpressLead"
    required property var deckWindow
    required property var appWindow
    property bool launcherRevealRequested: false
    property var dockScreen: null
    property real dockTopReservation: 0
    property rect deckLauncherFace: Qt.rect(0,0,0,0)
    property rect appLauncherFace: Qt.rect(0,0,0,0)
    readonly property var sourceScreen: deckWindow?.screen ?? null
    readonly property bool deckOpen: deckWindow?.menuOpen === true
    readonly property bool appOpen: appWindow?.menuOpen === true
    readonly property bool dockOnSource: !!sourceScreen && dockScreen === sourceScreen
    readonly property var patchRegistry: deckWindow?.patchRegistry ?? null
    readonly property string appSocketKey: "app-control:empress-out"
    readonly property string appPlugKey: "app-control:empress-plug"
    readonly property string receiverPlugKey: "app-control:receiver-empress-plug"
    readonly property string receiverSocketKey: deckWindow?.receiverEmpressSocketId ?? "receiver:empress-in"
    readonly property string streamId: deckWindow?.empressPatchSourceId ?? ""
    readonly property var liveStream: deckWindow?.empressCableStream ?? null
    property var leasedStream: null
    property bool audioVerified: false
    property string audioNotice: ""
    readonly property bool keepSelection: audioVerified && audioWorker.running
    readonly property bool seatedForAudio: cord.endpointA.socketKey === appSocketKey
        && cord.endpointB.socketKey === receiverSocketKey
        && cord.endpointA.hasClaim && cord.endpointB.hasClaim
    function stopAudio() {
        audioVerified = false;
        leasedStream = null;
        audioWorker.running = false;
    }
    function tryAudioReseat() {
        if (!fullPatch || !seatedForAudio || !liveStream || audioWorker.running) return false;
        const serial = streamId;
        const nodeId = String(liveStream.properties?.["object.id"] ?? liveStream.id ?? "");
        if (!/^[1-9][0-9]*$/.test(serial) || !/^[0-9]+$/.test(nodeId)) return false;
        leasedStream = liveStream;
        audioNotice = "VERIFYING EMP IN";
        audioWorker.exec(["/usr/bin/python3", "-B",
            Quickshell.shellPath("scripts/audio/receiver_emp_seated.py"), serial, nodeId]);
        return true;
    }
    onLiveStreamChanged: if (leasedStream && liveStream !== leasedStream) stopAudio()
    onSeatedForAudioChanged: if (!seatedForAudio && leasedStream) stopAudio()
    onFullPatchChanged: if (!fullPatch && leasedStream && !audioVerified) stopAudio()
    Binding {
        target: lead.deckWindow
        property: "empressCableKeepsSelection"
        when: !!target && ("empressCableKeepsSelection" in target)
        value: lead.keepSelection
    }
    Process {
        id: audioWorker
        stdinEnabled: true
        stdout: SplitParser {
            onRead: raw => {
                let result;
                try { result = JSON.parse(raw); } catch (_) { return; }
                if (!lead.leasedStream || lead.leasedStream !== lead.liveStream) return;
                if (result.state === "linked" && lead.seatedForAudio
                        && (lead.fullPatch || lead.audioVerified)) {
                    lead.audioVerified = true;
                    lead.audioNotice = "EMP IN / CONNECTED";
                } else if (result.state === "failed") {
                    lead.audioVerified = false;
                    lead.audioNotice = "EMP IN / " + result.message;
                } else lead.stopAudio();
            }
        }
        onExited: {
            lead.audioVerified = false;
            lead.leasedStream = null;
            if (lead.audioNotice === "EMP IN / CONNECTED") lead.audioNotice = "";
        }
    }
    readonly property real appTop: appWindow?.screen === dockScreen
        && appWindow?.exclusionMode !== ExclusionMode.Ignore ? dockTopReservation : 0
    readonly property point appPoint: appWindow?.empressPatchPort ?? Qt.point(-1,-1)
    readonly property point appLip: Qt.point(appWindow?.empressPatchLipX ?? -1, appPoint.y + appTop)
    readonly property point receiverPoint: deckWindow?.receiverEmpressInputPort ?? Qt.point(-1,-1)
    readonly property point receiverLip: Qt.point(deckWindow?.receiverEmpressInputLipX ?? -1, receiverPoint.y)
    readonly property rect recorderBody: deckWindow?.receiverEmpressRecorderBody ?? Qt.rect(0,0,0,0)
    readonly property rect appFace: appWindow?.empressPatchFace ?? Qt.rect(0,0,0,0)
    readonly property real scaleFactor: deckWindow?.sharedJackScale ?? JackDimensions.normalScale
    Binding {
        target: lead.appWindow
        property: "jackVisualScale"
        when: !!target && "jackVisualScale" in target && target.screen === lead.sourceScreen
        value: lead.scaleFactor
    }

    readonly property real plugLength: JackDimensions.barrelLength * scaleFactor
    readonly property real plugWidth: JackDimensions.barrelSpan * scaleFactor
    readonly property bool appOnOutput: !!sourceScreen && appWindow?.screen === sourceScreen
    readonly property bool sameOutput: appOnOutput && appOpen
    function pointOnOutput(point) {
        return !!sourceScreen && point.x >= 4 && point.y >= 4
            && point.x < sourceScreen.width && point.y < sourceScreen.height;
    }
    readonly property bool appExposed: sameOutput && pointOnOutput(appLip)
        && appLip.x + plugLength + 5 < sourceScreen.width
    readonly property rect absoluteAppFace: Qt.rect(appFace.x,appFace.y + appTop,appFace.width,appFace.height)
    readonly property bool receiverCoveredByApp: sameOutput && appFace.width > 0
        && receiverLip.x - plugLength < absoluteAppFace.x + absoluteAppFace.width
        && receiverLip.x > absoluteAppFace.x
        && receiverLip.y - plugWidth / 2 < absoluteAppFace.y + absoluteAppFace.height
        && receiverLip.y + plugWidth / 2 > absoluteAppFace.y
    readonly property bool receiverExposed: deckOpen && pointOnOutput(receiverLip)
        && receiverLip.x > plugLength + 8 && !receiverCoveredByApp
    // Keep the proven audio provision condition: exact homes with clear,
    // real same-output geometry. Showing a proxy or changing a menu never
    // grants a lease. A verified lease survives hiding until truly detached.
    readonly property bool fullPatch: appExposed && receiverExposed
        && receiverLip.x - appLip.x > 2 * plugLength + 7
        && (!recorderBody.width || Math.max(appLip.y,receiverLip.y) + 15 < recorderBody.y
            || Math.min(appLip.y,receiverLip.y) - 15 > recorderBody.y + recorderBody.height
            || recorderBody.x + recorderBody.width < appLip.x || recorderBody.x > receiverLip.x)

    readonly property bool appOnDock: dockOnSource && (!appWindow?.screen || appOnOutput)
    readonly property var appRow: ({
        id:appSocketKey, home:appPlugKey, point:Qt.point(appPoint.x,appPoint.y + appTop), jointPoint:appLip,
        angle:-90, role:"out", visible:appExposed, speakerClear:false,
        closedLauncherRect:appOnDock && !appOpen ? appLauncherFace : null,
        coveredContact:appOnDock && !appOpen
            ? Cord.ownedLauncherPaint(appLauncherFace, dockScreen, sourceScreen,
                receiverExposed ? receiverLip : null, deckLauncherFace) : null
    })
    readonly property var receiverRow: ({
        id:receiverSocketKey, home:receiverPlugKey, point:receiverPoint, jointPoint:receiverLip,
        angle:90, role:"control", visible:receiverExposed, speakerClear:false,
        coverProvider:deckWindow,
        closedLauncherRect:dockOnSource && !deckOpen ? deckLauncherFace : null,
        coveredContact:!receiverExposed
            ? Cord.ownedLauncherPaint(deckLauncherFace, dockScreen, sourceScreen,
                appExposed ? appLip : null, appOnDock ? appLauncherFace : null) : null
    })
    MediaDeckApolloSongAnalog {
        id: cord
        cordId: "stock-app-control-empress"
        sourceScreen: lead.sourceScreen
        hardwareScale: lead.scaleFactor
        registry: lead.patchRegistry
        initialSocket: lead.appSocketKey
        secondInitialSocket: lead.receiverSocketKey
        homeRow: lead.appRow
        homePainted: lead.appExposed
        secondHomeRow: lead.receiverRow
        firstId: lead.appPlugKey
        secondId: lead.receiverPlugKey
        firstName: "appControlEmpressOutGrip"
        firstAccessibilityLabel: "App Control Empress OUT plug. " + lead.audioNotice
        secondAccessibilityLabel: "Receiver EMP IN plug. " + lead.audioNotice
        secondName: "receiverEmpressInputGrip"
        ropeName: "appControlReceiverEmpressCable"
        switchName: "appControlEmpressCordChannelMode"
        switchOccluder: routeOccluder
        layoutHasInlineMode: true
        inlineSwitchEnabled: lead.fullPatch && lead.seatedForAudio
        allowCoveredPickup: true
        cordsVisible: lead.deckWindow?.cordsVisible !== false
        traceRequested: lead.launcherRevealRequested
        routeAperture: lead.deckWindow?.externalCordAperture ?? Qt.rect(0,0,0,0)
        routeOccluder: lead.deckWindow?.externalCordChassis ?? Qt.rect(0,0,0,0)
        routeOccluderCorner: lead.deckWindow?.externalCordChassisCorner ?? 0
        onCableHeadMoved: _head => {
            if (lead.leasedStream) lead.stopAudio();
        }
        onCableHeadReleased: (head, socket, launcherPickup) => {
            const own = head === lead.appPlugKey ? lead.appSocketKey
                : head === lead.receiverPlugKey ? lead.receiverSocketKey : "";
            if (own && socket === own && !launcherPickup && lead.seatedForAudio)
                lead.tryAudioReseat();
        }
    }
    Binding {
        target: lead.deckWindow
        property: "appControlPatchSocket"
        when: !!target && ("appControlPatchSocket" in target)
        value: Object.assign({}, lead.appRow, {
            occupant: cord.endpointA.socketKey === lead.appSocketKey ? lead.appPlugKey : ""
        })
    }
    Binding {
        target: lead.deckWindow
        property: "receiverEmpressPatchOccupant"
        when: !!target && ("receiverEmpressPatchOccupant" in target)
        value: cord.endpointB.socketKey === lead.receiverSocketKey ? lead.receiverPlugKey : ""
    }
}
