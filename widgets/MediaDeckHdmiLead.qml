import QtQuick
import "MediaDeckHdmiGeometry.js" as HdmiGeometry
import "MediaDeckTypedCordPolicy.js" as TypedPolicy

// ApolloSong owns both grips, parking and the rope. Publish the two
// committed fittings for display only; there is no player or audio route.
MediaDeckApolloSongCord {
    id: hdmi
    required property var registry
    readonly property string connectorKind: "hdmi"
    property var previousVideoBank: null
    readonly property string videoFittings: endpointA?.hasClaim && endpointB?.hasClaim
        && !endpointA.pulled && !endpointB.pulled
        ? JSON.stringify([endpointA.socketKey,endpointB.socketKey,firstId,secondId]) : ""
    function publishVideoFittings() {
        if (previousVideoBank !== registry) previousVideoBank?.publishHdmiPair(cordId,hdmi,null,null);
        previousVideoBank = registry;
        const path = videoFittings ? JSON.parse(videoFittings) : null;
        registry?.publishHdmiPair(cordId,hdmi,path ? {socket:path[0],head:path[2]} : null,
            path ? {socket:path[1],head:path[3]} : null);
    }
    onVideoFittingsChanged: publishVideoFittings()
    onRegistryChanged: publishVideoFittings()
    Component.onCompleted: publishVideoFittings()
    Component.onDestruction: previousVideoBank?.publishHdmiPair(cordId,hdmi,null,null)
    // Preset v1 has no HDMI schema; do not corrupt its saved USB/analog roster.
    layoutConnector: connectorKind
    layoutCatalogued: false
    policyRows: (registry?.rows ?? []).filter(row => row.kind === connectorKind)
    layoutOccupant: row => registry?.claims?.[row.key] ?? ""
    layoutCanFit: (key, head) => !!registry
        && !!TypedPolicy.admitted(registry.rows, registry.claims, key, connectorKind, head)
    layoutClaimsSnapshot: () => registry ? Object.assign({},registry.claims) : null
    layoutRestoreClaims: claims => { if (registry) registry.claims = claims; }

    ropeName: "mediaDeckHdmiRubberLead"
    endpointLabel: "HDMI plug"
    headWidth: 33
    // The extra molded length belongs to the fixed silhouette in every
    // state; the common cord joins the same live rear of the longer grip.
    headLength: 50
    drawDepth: headLength - 1
    firstLooseAngle: 0

    function contact(row) {
        // The settled housing meets the actual receptacle lip. Only the
        // exact seated frame tells the artwork to hide the metal contact.
        return row ? Object.assign({}, row, {insertionLip: row.seat,
            extraSeatedOverlap: HdmiGeometry.insertedTravel(scaleFactor,row.seatedMouthDepth)}) : null;
    }
    function directionAdmits(row, head) {
        if (!row) return false;
        const mate = head === firstId ? endpointB : head === secondId ? endpointA : null;
        const other = mate?.hasClaim ? policyRows.find(port => port.key === mate.socketKey) : null;
        const known = port => port?.role === "in" || port?.role === "out";
        return !known(row) || !known(other) || row.role !== other.role;
    }
    portPolicy: ({
        row: key => hdmi.policyRows.find(row => row.key === key && row.visible),
        firstOpen: key => hdmi.policyRows.find(row => row.visible && (!key || row.key === key)),
        reserve: (key, head) => {
            if (hdmi.layoutCanFit(key, head))
                hdmi.registry?.reserveStock(key, head, hdmi.connectorKind);
        },
        owns: (key, head) => hdmi.registry?.claims?.[key] === head,
        seated: (key, head) => hdmi.contact(hdmi.registry?.seated(key, hdmi.connectorKind, head)),
        nearest: (point, head, limit) => hdmi.registry ? hdmi.contact(TypedPolicy.nearest(
            hdmi.policyRows.filter(row => hdmi.directionAdmits(row,head)),
            hdmi.registry.claims,point,hdmi.connectorKind,head,limit)) : null,
        commit: (key, head) => hdmi.registry?.commit(
            hdmi.directionAdmits(hdmi.policyRows.find(row => row.key === key),head) ? key : "",
            hdmi.connectorKind,head),
        retreated: head => null,
        busy: () => !!hdmi.registry?.activeHead,
        setActive: (head, active) => {
            const r = hdmi.registry;
            if (r && (active || r.activeHead === head)) r.activeHead = active ? head : "";
        },
        release: head => hdmi.registry?.release(head)
    })
    plugArt: Component {
        MediaDeckHdmiPlugArt {
            seated: parent.pinSeated
            mouthDepth: parent.frame?.mouthDepth ?? 0
        }
    }
}
