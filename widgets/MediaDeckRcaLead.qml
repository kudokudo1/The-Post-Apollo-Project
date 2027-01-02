import QtQuick
import "../components"
import "MediaDeckRubberProfile.js" as RubberProfile
import "MediaDeckJackDimensions.js" as Jack
import "MediaDeckRcaGeometry.js" as Rca
import "MediaDeckTypedCordPolicy.js" as Typed
import "MediaDeckHdmiDirection.js" as Direction

// Channel-keyed fittings. Publish physical seats only; the owning devices
// decide whether to arm an actual audio or video path.
MediaDeckApolloSongCord {
    id: lead
    required property string channel
    required property var registry
    readonly property var spec: Rca.itemFor(channel)
    readonly property string fittingKind: Rca.fittingKind(channel)
    // RCA's channel key stays physical and immutable; a removable clip can
    // constrain cable direction but cannot manufacture a device-side role.
    inlineAdapterKind: "rca-direction"
    seedInlineAdapter: !initialSocket && !secondInitialSocket
    inlineSwitchEnabled: true
    property string explicitDirection: ""
    readonly property string effectiveDirection: adapterRegistered ? inlineAdapterReceipt?.mode
        ?? (inlineAdapterReceipt ? explicitDirection : "") : explicitDirection
    readonly property string aRole: fittedRole(endpointA)
    readonly property string bRole: fittedRole(endpointB)
    function fittedRole(end) {
        return end?.hasClaim && !end.pulled ? rowFor(end.socketKey)?.role ?? "" : "";
    }
    inlineMode: Direction.firstMode(effectiveDirection,aRole,bRole,!!initialSocket)
    inlineLeadingMode: "in"; inlineTrailingMode: "out"
    inlineLeadingLabel: "IN"; inlineTrailingLabel: "OUT"
    inlineSwitchChooseByPosition: true
    inlineSwitchLabel: "RCA near end: "+inlineMode.toUpperCase()
    inlineSwitchLockedReason: "Disconnect fitted ends before changing direction."
    inlineSwitchInteractive: !Direction.known(aRole) && !Direction.known(bRole)
        && !(endpointA?.hasClaim && endpointB?.hasClaim)
    inlineRejectMode: mode=>Direction.rejectsMode(aRole,true,mode) || Direction.rejectsMode(bRole,false,mode)
    inlineSwitchAction: mode=>{ if(inlineSwitchInteractive && !captured && Direction.known(mode)) explicitDirection=mode; }
    resetInlineAdapterMode: ()=>lead.explicitDirection=""
    function admitsInlineAdapterMode(mode) {
        return Direction.known(mode) && !inlineRejectMode(mode);
    }
    property var previousCompositeBank: null
    readonly property string compositeFittings: !directionFault && endpointA?.hasClaim && endpointB?.hasClaim
        && !endpointA.pulled && !endpointB.pulled
        ? JSON.stringify([endpointA.socketKey,endpointB.socketKey,firstId,secondId]) : ""
    function publishCompositeFittings() {
        if (previousCompositeBank !== registry) previousCompositeBank?.publishCompositePair(cordId,lead,null,null);
        previousCompositeBank = registry;
        const pair = compositeFittings ? JSON.parse(compositeFittings) : null;
        previousCompositeBank?.publishCompositePair(cordId,lead,pair ? {socket:pair[0],head:pair[2]} : null,
            pair ? {socket:pair[1],head:pair[3]} : null);
    }
    onCompositeFittingsChanged: publishCompositeFittings()
    onRegistryChanged: publishCompositeFittings()
    Component.onCompleted: publishCompositeFittings()
    Component.onDestruction: previousCompositeBank?.publishCompositePair(cordId,lead,null,null)
    policyRows: registry?.rows ?? []
    layoutCatalogued: false // No persisted layout contract yet for RCA.
    layoutConnector: fittingKind
    // Only the jacket and its short exit neck use this material.
    rubberEdge: Colors.dark
    // Keep Post Apollo Dark at the edge; only the crown catches light.
    rubberLight: Qt.tint(rubberEdge, Qt.rgba(.57,.46,.68,.25))
    rubberRoundJacket: RubberProfile.rounded(rubberEdge,rubberLight)
    endpointLabel: spec ? spec.label + " RCA (visual only)" : "RCA (visual only)"
    firstLooseAngle: 0
    secondLooseAngle: 0
    factoryHangsStraight: true
    headWidth: Jack.barrelSpan
    headLength: 10 + Jack.barrelLength - 6 + 4
    drawDepth: 10 + Jack.barrelLength - 8
    artPivot: 0
    artAngleOffset: 0
    minimumScale: .24

    function contact(row) {
        if (!row || row.kind !== fittingKind || !fittingKind) return null;
        const r = row.angle * Math.PI / 180;
        const shoulder = 10 * scaleFactor;
        const axis = Qt.point(-Math.sin(r), Math.cos(r));
        const origin = lip => Qt.point(lip.x-axis.x*shoulder,lip.y-axis.y*shoulder);
        const mounted = row.nativeHeadSeat;
        return Object.assign({},row,{insertionLip:row.seat,seat:origin(row.seat),
            // The shared Loader offsets from the nominal front datum. It
            // takes the exact same datum in window-local and output space.
            nativeHeadSeat: mounted ? Object.assign({},mounted,{point:origin(mounted.point)}) : null,
            // The colored grip starts exactly at its 10-unit shoulder.
            // Keep it outside the painted rim; only the crown/pin inserts.
            previewOutset:10, extraSeatedOverlap:0});
    }
    function rowFor(key) {
        if (!fittingKind) return null;
        const rows=policyRows.filter(row => row.key === key && row.kind === fittingKind);
        return rows.length === 1 ? rows[0] : null;
    }
    function directionAdmits(row, head) {
        if (!row) return false;
        const mate = head === firstId ? endpointB : head === secondId ? endpointA : null;
        const other = mate?.hasClaim ? rowFor(mate.socketKey) : null;
        if (Direction.fixedConflict(row.role,other?.role)) return false;
        // A bare lead remains physically reversible; an installed, explicitly
        // chosen clip applies the same typed directional rule as HDMI.
        if (!inlineAdapterInstalled || (!Direction.known(effectiveDirection) && !Direction.known(other?.role))) return true;
        return Direction.admits(row,other,head===firstId,effectiveDirection,aRole,bRole,!!initialSocket);
    }
    function rejectionFit(key,head) {
        if (!registry) return null;
        const row=Typed.admitted(policyRows,registry.claims,key,fittingKind,head);
        return row && row.accepting!==false && !directionAdmits(row,head) ? contact(row) : null;
    }
    paintOccluders: registry?.cordPaintOccluders ?? []
    shadowCasters: registry?.cordShadowCasters ?? []
    portPolicy: ({
        row: key => lead.contact(lead.rowFor(key)),
        firstOpen: key => {
            const row = lead.rowFor(key);
            // Use the actual collar mouth for the untouched mate's hanger.
            return row?.visible ? row : null;
        },
        reserve: (key,head) => {
            if (lead.rowFor(key)) lead.registry?.reserveStock(key,head,lead.fittingKind);
        },
        owns: (key,head) => !!lead.fittingKind && lead.registry?.claims?.[key] === head,
        seated: (key,head) => lead.contact(lead.registry?.seated(key,lead.fittingKind,head)),
        nearest: (point,head,limit) => lead.registry ? lead.contact(Typed.nearest(
            lead.policyRows.filter(row => lead.directionAdmits(row,head) && lead.rowFor(row.key) === row),
            lead.registry.claims,point,lead.fittingKind,head,limit)) : null,
        homeNeck: (point,head,limit) => {
            const bank = lead.registry;
            if (!lead.fittingKind || !bank) return null;
            let closest = null, best = limit;
            for (const row of lead.policyRows) {
                if (!lead.directionAdmits(row,head)
                        || Typed.admitted(lead.policyRows,bank.claims,row.key,lead.fittingKind,head) !== row) continue;
                const fit=lead.contact(row);
                if (!fit) continue;
                const r=fit.angle*Math.PI/180, tail=lead.drawDepth*lead.scaleFactor;
                const dist=Math.hypot(point.x-fit.seat.x+Math.sin(r)*tail,
                                      point.y-fit.seat.y-Math.cos(r)*tail);
                if (dist < best) { best=dist; closest=fit; }
            }
            return closest;
        },
        directionConflict: () => Direction.fixedConflict(lead.aRole,lead.bRole)
            || (lead.inlineAdapterInstalled && Direction.known(lead.effectiveDirection)
                && lead.inlineRejectMode(lead.effectiveDirection)),
        rejectionFit: (key,head) => lead.rejectionFit(key,head),
        nearestRejection: (point,head,limit,neck) => {
            if (!lead.registry) return null;
            let closest=null,best=limit;
            for (const row of lead.policyRows) {
                const fit=lead.rejectionFit(row.key,head);
                if (!fit) continue;
                const r=fit.angle*Math.PI/180, tail=lead.drawDepth*lead.scaleFactor;
                const tipDist=Math.hypot(point.x-row.seat.x,point.y-row.seat.y);
                const neckDist=neck ? Math.hypot(neck.x-fit.seat.x+Math.sin(r)*tail,
                    neck.y-fit.seat.y-Math.cos(r)*tail) : Infinity;
                const dist=Math.min(tipDist,neckDist);
                if (dist<best) {best=dist;closest=fit;}
            }
            return closest;
        },
        commit: (key,head) => lead.registry?.commit(lead.directionAdmits(lead.rowFor(key),head) ? key : "",
            lead.fittingKind,head),
        retreated: head => null,
        busy: () => !!lead.registry?.activeHead,
        setActive: (head,active) => {
            const bank=lead.registry;
            if (bank && (active || bank.activeHead === head)) bank.activeHead = active ? head : "";
        },
        release: head => lead.registry?.release(head)
    })
    plugArt: Component {
        Item {
            id: assembly
            MediaDeckRcaConnector {
                channel: lead.channel
                plugFace: true
                seated: assembly.parent.pinSeated
                cordJacket: lead.rubberEdge
                cordRoundJacket: lead.rubberRoundJacket
                width: Jack.barrelSpan
                height: lead.headLength
                transform: Scale {
                    xScale: assembly.parent.connectorScale
                    yScale: assembly.parent.connectorScale
                }
            }
        }
    }
}
