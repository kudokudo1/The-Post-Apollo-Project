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
    plugArt: Component {
        Item {
            id: loadedHead
            // ApolloSong's Loader already sizes this root in screen pixels.
            // Give the inner artwork its own fixed model size; anchoring the
            // SVG to the scaled Loader root would shrink the grip twice.
            readonly property real artScale: parent?.connectorScale ?? 1
            readonly property bool seated: parent?.pinSeated ?? false
            Item {
                id: assembly
                width: 30; height: 45
                transform: Scale { xScale: loadedHead.artScale; yScale: xScale }
                Rectangle {
                    // Sink the clear shell visibly into the grip at y=12.
                    x: 4; y: 2.5; width: 22; height: 12.5
                    radius: 1.5; color: "#88b9e7f5"; border.color: "#bcebf7"
                    visible: !loadedHead.seated
                    Rectangle { x: 2; y: 1; width: 18; height: 4; radius: .6; color: "#5b41777b" }
                    Repeater {
                        model: 8
                        Rectangle {
                            required property int index
                            x: 3 + 2.1 * index; y: 1.2; width: 1.05; height: 4.4
                            radius: .25; color: "#d8aa46"
                        }
                    }
                    Rectangle { x: 8; y: 7; width: 6; height: 4; radius: .8; color: "#a8ddf7fb"; border.color: "#cfedf8" }
                }
                Image {
                    anchors.fill: parent
                    source: "../assets/icons/apollosong-rj45-plug.svg"
                    sourceSize: Qt.size(90,135)
                }
            }
        }
    }
}
