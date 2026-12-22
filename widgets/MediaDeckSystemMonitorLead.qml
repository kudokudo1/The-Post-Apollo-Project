import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckCordGeometry.js" as Cord
import "MediaDeckJackDimensions.js" as JackDimensions

// SYS/WX describe existing physical sockets and their proven control
// relationship. The ordinary ApolloSong instance owns both heads and rope.
Scope {
    id: adapter
    objectName: weatherLink ? "mediaDeckWeatherRadioLead" : "mediaDeckSystemMonitorLead"
    property bool weatherLink: false
    property bool launcherRevealRequested: false
    required property var deckWindow
    required property var mixerWindow
    property var dockScreen: null
    property real dockTopReservation: 0
    property rect mixerLauncherFace: Qt.rect(0, 0, 0, 0)
    property rect deckLauncherFace: Qt.rect(0, 0, 0, 0)
    readonly property var sourceScreen: deckWindow?.screen ?? null
    readonly property string sourceSocket: weatherLink ? "px6:wx-in" : "px6:system-monitor"
    readonly property string destinationSocket: weatherLink ? "weather:radio-out" : "apollo:system-monitor"
    readonly property string destinationHead: weatherLink ? "weather:radio-plug" : "apollo:system-plug"
    readonly property string sourceHead: weatherLink ? "mediaDeckPx6TopInputPlug_1" : "mediaDeckPx6TopJack35mm"
    readonly property bool sameDock: !!sourceScreen && dockScreen === sourceScreen
    readonly property bool destinationOpen: !!sourceScreen && mixerWindow?.screen === sourceScreen
        && mixerWindow?.menuOpen === true
    readonly property bool sourceHome: cord.endpointA.socketKey === sourceSocket && cord.endpointA.hasClaim
    readonly property bool destinationHome: cord.endpointB.socketKey === destinationSocket && cord.endpointB.hasClaim
    // Keep valid hidden seats leased, but a real pull is a physical unplug
    // even before drop settles the socket key. Only re-seat may arm again.
    readonly property bool exactWxPair: weatherLink && sourceHome && destinationHome
        && !cord.endpointA.pulled && !cord.endpointB.pulled
    onExactWxPairChanged: if (weatherLink && !exactWxPair) mixerWindow?.detachVerifiedWeatherWx?.()


    function topReservationFor(panel) {
        return panel && dockScreen && panel.screen === dockScreen && panel.exclusionMode !== ExclusionMode.Ignore
            ? Math.max(0, dockTopReservation) : 0;
    }
    function fromLayerSpace(point) {
        return point && point.x >= 0 && point.y >= 0
            ? Qt.point(point.x,point.y + topReservationFor(mixerWindow)) : Qt.point(-1,-1);
    }
    function pointOnScreen(point) {
        return !!sourceScreen && point.x >= 4 && point.y >= 4
            && point.x < sourceScreen.width && point.y < sourceScreen.height;
    }
    readonly property point destinationPoint: fromLayerSpace(weatherLink
        ? mixerWindow?.weatherRadioPatchJackPoint : mixerWindow?.systemMonitorJackPoint)
    readonly property point destinationLip: fromLayerSpace(weatherLink
        ? mixerWindow?.weatherRadioPatchJackLipPoint : mixerWindow?.systemMonitorJackLipPoint)
    readonly property bool destinationOnDock: sameDock
        && (!mixerWindow?.screen || mixerWindow.screen === sourceScreen)
    readonly property var sourceRow: {
        const row = deckWindow?.externalApolloSongSocket?.(weatherLink);
        return row ? Object.assign({}, row, {
            closedLauncherRect: sameDock && deckWindow.menuOpen !== true ? deckLauncherFace : null,
            coveredContact: row.coveredContact ?? (!row.painted
                ? Cord.ownedLauncherPaint(deckLauncherFace, dockScreen, sourceScreen,
                    destinationOpen ? destinationLip : null, destinationOnDock ? mixerLauncherFace : null)
                : null)
        }) : null;
    }
    readonly property var destinationRow: ({
        id:destinationSocket, home:destinationHead, point:destinationPoint, jointPoint:destinationLip,
        angle:(weatherLink ? mixerWindow?.weatherRadioPatchJackPointAngle
            : mixerWindow?.systemMonitorJackPointAngle) ?? 90, role:weatherLink ? "out" : "control",
        previewOutset: JackDimensions.mountedPreviewOutset,
        visible:destinationOpen && (weatherLink || mixerWindow?.systemMonitorRemovablePlug === true)
            && pointOnScreen(destinationPoint) && pointOnScreen(destinationLip),
        closedLauncherRect:destinationOnDock && !destinationOpen ? mixerLauncherFace : null,
        coveredContact:destinationOnDock && !destinationOpen
            ? Cord.ownedLauncherPaint(mixerLauncherFace, dockScreen, sourceScreen,
                sourceRow?.painted ? sourceRow.jointPoint : null, deckLauncherFace) : null
    })

    MediaDeckApolloSongAnalog {
        id: cord
        sourceScreen: adapter.sourceScreen
        hardwareScale: adapter.deckWindow?.sharedJackScale ?? 1
        cordId: adapter.weatherLink ? "stock-weather" : "stock-system-monitor"
        firstId: adapter.sourceHead
        secondId: adapter.destinationHead
        firstName: adapter.weatherLink ? "mediaDeckPx6SourceJackDrag_1" : "mediaDeckPx6OutputJack"
        secondName: adapter.weatherLink ? "weatherStationRemovableRadioPlug" : "apolloMixerRemovableSystemPlug"
        ropeName: adapter.weatherLink ? "mediaDeckWeatherRadioCablePaint" : "mediaDeckSystemMonitorCablePaint"
        registry: adapter.deckWindow?.patchRegistry
        initialSocket: adapter.sourceSocket
        secondInitialSocket: adapter.destinationSocket
        homeRow: adapter.sourceRow
        homePainted: homeRow?.painted === true
        secondHomeRow: adapter.destinationRow
        firstOutputPicker: !adapter.weatherLink && adapter.deckWindow?.mixerControlsReady === true
            && (adapter.deckWindow.systemMixerAvailable || adapter.deckWindow.hifiOutputCanOpen)
        onPickFirstOutput: adapter.deckWindow?.activatePx6OutputJack()
        onCableHeadReleased: (head, socket, launcherPickup) => {
            const exactDrop = head === adapter.sourceHead && socket === adapter.sourceSocket
                || head === adapter.destinationHead && socket === adapter.destinationSocket;
            if (adapter.exactWxPair && !launcherPickup && exactDrop && adapter.sourceRow?.visible
                    && adapter.destinationRow.visible && endpointA.fitted && endpointB.fitted)
                adapter.mixerWindow?.attachVerifiedWeatherWx?.();
        }
        cordsVisible: adapter.deckWindow?.cordsVisible !== false
        traceRequested: adapter.launcherRevealRequested
        allowCoveredPickup: true
        routeAperture: adapter.deckWindow?.externalCordAperture ?? Qt.rect(0,0,0,0)
        routeOccluder: adapter.deckWindow?.externalCordChassis ?? Qt.rect(0,0,0,0)
        routeOccluderCorner: adapter.deckWindow?.externalCordChassisCorner ?? 0
    }

    Binding {
        target: adapter.deckWindow
        property: adapter.weatherLink ? "weatherPatchSocket" : "apolloPatchSocket"
        when: !!target && ("patchRegistry" in target)
        value: Object.assign({}, adapter.destinationRow, {occupant: cord.endpointB.socketKey === adapter.destinationSocket
            ? adapter.destinationHead : ""})
    }
    Binding {
        target: adapter.deckWindow
        property: adapter.weatherLink ? "wxApolloSongHomeOccupied" : "sysApolloSongHomeOccupied"
        when: !!target && ("patchRegistry" in target)
        value: cord.endpointA.socketKey === adapter.sourceSocket
    }
    Binding {
        target: adapter.mixerWindow
        property: "systemMonitorSharedStrip"
        when: !adapter.weatherLink && !!target && ("systemMonitorSharedStrip" in target)
        // Existing control association only, not a route. Both exact
        // hardware homes have to be present and not in a drag.
        value: adapter.sourceHome && adapter.destinationHome && adapter.sourceRow?.painted
            && adapter.destinationRow.visible && !cord.captured
            ? adapter.deckWindow?.px6ChannelSurface ?? null : null
    }
    Binding {
        target: adapter.mixerWindow
        property: "patchPlugUnseated"
        when: !!target && ("patchPlugUnseated" in target)
        value: !adapter.destinationHome || cord.endpointB.pulled
    }
}
