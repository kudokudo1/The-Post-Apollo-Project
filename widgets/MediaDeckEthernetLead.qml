import QtQuick
import "MediaDeckRubberProfile.js" as RubberProfile

// RJ45-shaped geometry only. The common conductor still owns both ends,
// gestures, occupancy and parking. No interface or network capability.
MediaDeckApolloSongCord {
    id: ethernet
    required property var registry
    readonly property string connectorKind: "ethernet"
    property var previousEthernetBank: null
    readonly property string fittedEthernetEnds: endpointA?.hasClaim && endpointB?.hasClaim
        && !endpointA.pulled && !endpointB.pulled
        ? JSON.stringify([endpointA.socketKey,endpointB.socketKey,firstId,secondId]) : ""
    function publishEthernetFittings() {
        if (previousEthernetBank !== registry) previousEthernetBank?.publishEthernetPair(cordId,ethernet,null,null);
        previousEthernetBank=registry;
        const path=fittedEthernetEnds ? JSON.parse(fittedEthernetEnds) : null;
        registry?.publishEthernetPair(cordId,ethernet,
            path ? {socket:path[0],head:path[2]} : null, path ? {socket:path[1],head:path[3]} : null);
    }
    onFittedEthernetEndsChanged: publishEthernetFittings()
    onRegistryChanged: publishEthernetFittings()
    Component.onCompleted: publishEthernetFittings()
    Component.onDestruction: previousEthernetBank?.publishEthernetPair(cordId,ethernet,null,null)
    layoutConnector: connectorKind
    layoutCatalogued: false
    policyRows: (registry?.rows ?? []).filter(row => row.kind === connectorKind)
    endpointLabel: "Ethernet RJ45 plug (visual only)"
    rubberEdge: "#153f43"
    rubberLight: "#54d3d5"
    rubberRoundJacket: RubberProfile.rounded(rubberEdge,rubberLight)
    headWidth: 30
    headLength: 45
    // Start inside the opaque boot, not at its antialiased last row.
    drawDepth: 39
    // Keep a return bend from showing through the clear tongue at preview.
    previewRubberShield: ({near: 2.5, far: 15, half: 11})
    artPivot: 0
    artAngleOffset: 0
    minimumScale: .24

    function contact(row) {
        if (!row || row.kind !== connectorKind) return null;
        const r = row.angle * Math.PI / 180;
        const depth = 12 * scaleFactor;
        const origin = point => Qt.point(point.x + Math.sin(r)*depth, point.y - Math.cos(r)*depth);
        const mounted = row.nativeHeadSeat;
        return Object.assign({},row,{insertionLip:row.seat, seat:origin(row.seat),
            nativeHeadSeat:mounted ? Object.assign({},mounted,{point:origin(mounted.point)}) : null});
    }
    paintOccluders: registry?.cordPaintOccluders ?? []
    shadowCasters: registry?.cordShadowCasters ?? []
    portPolicy: ({
        row: key => ethernet.contact(ethernet.policyRows.find(row => row.key === key)),
        firstOpen: key => ethernet.policyRows.find(row => row.visible && row.key === key) ?? null,
        retreated: head => null,
        reserve: (key,head) => ethernet.registry?.reserveStock(key,head,ethernet.connectorKind),
        owns: (key,head) => ethernet.registry?.claims?.[key] === head,
        seated: (key,head) => ethernet.contact(ethernet.registry?.seated(key,ethernet.connectorKind,head)),
        nearest: (point,head,limit) => ethernet.contact(ethernet.registry?.nearest(point,ethernet.connectorKind,head,limit)),
        commit: (key,head) => ethernet.registry?.commit(key,ethernet.connectorKind,head),
        busy: () => !!ethernet.registry?.activeHead,
        setActive: (head,active) => {
            const r = ethernet.registry;
            if (r && (active || r.activeHead === head)) r.activeHead = active ? head : "";
        },
        release: head => ethernet.registry?.release(head)
    })
    plugArt: Component { MediaDeckEthernetPlugArt {} }
}
