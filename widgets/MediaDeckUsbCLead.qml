import QtQuick
import "MediaDeckTypedCordPolicy.js" as TypedPolicy

// USB-C is an ApolloSong instance. This adapter knows typed socket
// compatibility and the sleeve art; the common cord owns all gestures.
MediaDeckApolloSongCord {
    id: digital
    property var registry: null
    property var lastDataBank: null
    readonly property string acceptedDataPath: endpointA?.hasClaim && endpointB?.hasClaim
        && !endpointA.pulled && !endpointB.pulled
        && dataEligible(endpointA.socketKey) && dataEligible(endpointB.socketKey)
        ? JSON.stringify([endpointA.socketKey,endpointB.socketKey]) : ""
    function dataEligible(key) {
        const row=(registry?.allRows ?? registry?.rows ?? []).find(port=>port.key===key);
        return row?.visualOnly!==true && !registry?.portableVisualClaims?.[key];
    }
    Connections {
        target:digital.registry
        function onPortableVisualSocketRetired(key, head, seat, angle) {
            digital.endpointA?.retirePortableSocket(key,head,seat,angle);
            digital.endpointB?.retirePortableSocket(key,head,seat,angle);
        }
    }
    function publishDataPath() {
        if (lastDataBank !== registry) lastDataBank?.publishDataPair(cordId,digital,"","",firstId,secondId);
        lastDataBank = registry;
        const ends = acceptedDataPath ? JSON.parse(acceptedDataPath) : ["",""];
        registry?.publishDataPair(cordId,digital,ends[0],ends[1],firstId,secondId);
    }
    onAcceptedDataPathChanged: publishDataPath()
    onRegistryChanged: publishDataPath()
    Component.onCompleted: publishDataPath()
    Component.onDestruction: lastDataBank?.publishDataPair(cordId,digital,"","",firstId,secondId)
    policyRows: registry?.allRows ?? registry?.rows ?? []
    layoutOccupant: row => registry?.claims?.[row.key] ?? ""
    layoutCanFit: (key,head) => !!registry && !!TypedPolicy.admitted(policyRows.filter(row=>row.sessionOnly!==true),registry.claims,key,"usb-c",head)
    layoutClaimsSnapshot: () => registry ? Object.assign({},registry.claims) : null
    layoutRestoreClaims: claims => { if (registry) registry.claims = claims; }
    ropeName: "mediaDeckDigitalRubberLead"
    endpointLabel: "Visual USB-C plug"
    firstName: initialSocket ? "mediaDeckDigitalPlugA" : cordId + ":a"
    secondName: initialSocket ? "mediaDeckDigitalPlugB" : cordId + ":b"
    function contact(row) {
        if (!row) return null;
        // The typed row is already the painted mouth for USB-C, not the
        // analog shoulder's inset pin origin. Leave that geometry intact.
        return Object.assign({}, row, {insertionLip: row.seat,
            extraSeatedOverlap: .55});
    }
    paintOccluders: registry?.cordPaintOccluders ?? []
    shadowCasters: registry?.cordShadowCasters ?? []
    portPolicy: ({
        row: key => digital.policyRows.find(row => row.key === key && row.kind === "usb-c"),
        firstOpen: key => digital.policyRows.find(row => row.visible && row.kind === "usb-c"
            && (!key || row.key === key)),
        reserve: (key, head) => digital.registry?.reserveStock(key, head, "usb-c"),
        owns: (key, head) => digital.registry?.claims?.[key] === head,
        seated: (key, head) => digital.contact(digital.registry?.seated(key, "usb-c", head)),
        nearest: (point, head, limit) => digital.contact(digital.registry?.nearest(point, "usb-c", head, limit)),
        commit: (key, head) => digital.registry?.commit(key, "usb-c", head),
        retreated: head => null,
        busy: () => !!digital.registry?.activeHead,
        setActive: (head, active) => {
            const r = digital.registry;
            if (r && (active || r.activeHead === head)) r.activeHead = active ? head : "";
        },
        release: head => digital.registry?.release(head)
    })
    plugArt: Component {
        MediaDeckUsbCPlugHousing {
            scaleFactor: parent.connectorScale
            contacting: parent.pinSeated
        }
    }
}
