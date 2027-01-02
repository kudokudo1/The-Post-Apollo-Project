import QtQuick
import "MediaDeckRubberProfile.js" as RubberProfile
import "MediaDeckHdmiGeometry.js" as HdmiGeometry
import "MediaDeckTypedCordPolicy.js" as TypedPolicy
import "MediaDeckHdmiDirection.js" as Direction

// ApolloSong owns both grips, parking and the rope. Publish the two
// committed fittings for display only; there is no player or audio route.
MediaDeckApolloSongCord {
    id: hdmi
    required property var registry
    readonly property string connectorKind: "hdmi"
    property var previousVideoBank: null
    readonly property string videoFittings: !directionFault && endpointA?.hasClaim && endpointB?.hasClaim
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

    // The head and its Omnitrix molding are unchanged; round only the jacket.
    rubberRoundJacket: RubberProfile.rounded(rubberEdge,rubberLight)
    ropeName: "mediaDeckHdmiRubberLead"
    endpointLabel: "HDMI plug"
    headWidth: 33
    // The extra molded length belongs to the fixed silhouette in every
    // state; the common cord joins the same live rear of the longer grip.
    headLength: 50
    drawDepth: headLength - 1
    firstLooseAngle: 0
    // This is the near cable end's direction, not a switch on a device.
    // Keep old typed-seat inference until a loose/neutral cord is flipped.
    property string explicitDirection: ""
    inlineAdapterKind: "hdmi-direction"
    readonly property string effectiveDirection: adapterRegistered ? inlineAdapterReceipt?.mode
        ?? (inlineAdapterReceipt ? explicitDirection : "") : explicitDirection
    resetInlineAdapterMode: () => hdmi.explicitDirection=""
    readonly property var aRole: socketRole(endpointA)
    readonly property var bRole: socketRole(endpointB)
    inlineSwitchEnabled: true
    inlineMode: Direction.firstMode(effectiveDirection,aRole,bRole,!!initialSocket)
    inlineLeadingMode: "in"
    inlineTrailingMode: "out"
    inlineLeadingLabel: "IN"
    inlineTrailingLabel: "OUT"
    inlineSwitchLabel: "HDMI near end: " + inlineMode.toUpperCase()
    inlineSwitchChooseByPosition: true
    inlineSwitchLockedReason: Direction.known(aRole) || Direction.known(bRole)
        ? "Direction fixed by connected device. Disconnect fitted ends before changing direction."
        : endpointA?.hasClaim && endpointB?.hasClaim ? "Disconnect a fitted end before changing direction."
        : "Direction cannot change while another connector is in motion."
    inlineSwitchInteractive: !Direction.known(aRole) && !Direction.known(bRole)
        && !(endpointA?.hasClaim && endpointB?.hasClaim)
    inlineRejectMode: mode => Direction.rejectsMode(aRole,true,mode) || Direction.rejectsMode(bRole,false,mode)
    inlineSwitchAction: mode=>{
        if (inlineSwitchInteractive && !captured && Direction.known(mode)) explicitDirection=mode;
    }
    function socketRole(end) {
        return end?.hasClaim && !end.pulled
            ? policyRows.find(port=>port.key===end.socketKey)?.role ?? "" : "";
    }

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
        return Direction.admits(row,other,head===firstId,effectiveDirection,aRole,bRole,!!initialSocket);
    }
    function rejectionFit(key,head) {
        if (!registry) return null;
        const row=TypedPolicy.admitted(policyRows,registry.claims,key,connectorKind,head);
        return row && row.accepting!==false && !directionAdmits(row,head) ? contact(row) : null;
    }
    paintOccluders: registry?.cordPaintOccluders ?? []
    shadowCasters: registry?.cordShadowCasters ?? []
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
        directionConflict: () => Direction.fixedConflict(hdmi.aRole,hdmi.bRole)
            || (Direction.known(hdmi.effectiveDirection) && hdmi.inlineRejectMode(hdmi.effectiveDirection)),
        rejectionFit: (key,head) => hdmi.rejectionFit(key,head),
        nearestRejection: (point,head,limit,neck) => {
            let closest=null,best=limit;
            for (const row of hdmi.policyRows) {
                const fit=hdmi.rejectionFit(row.key,head);
                if (!fit) continue;
                const r=fit.angle*Math.PI/180, tail=hdmi.pointerDepth*hdmi.scaleFactor;
                const tipDist=Math.hypot(point.x-row.seat.x,point.y-row.seat.y);
                const neckDist=neck ? Math.hypot(neck.x-fit.seat.x+Math.sin(r)*tail,
                    neck.y-fit.seat.y-Math.cos(r)*tail) : Infinity;
                const dist=Math.min(tipDist,neckDist);
                if (dist<best) {best=dist;closest=fit;}
            }
            return closest;
        },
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
