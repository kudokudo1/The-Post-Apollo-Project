import QtQuick
import "MediaDeckJackDimensions.js" as JackDimensions
import "MediaDeckCordGeometry.js" as Cord
import "MediaDeckHdmiDirection.js" as Direction

// Stock/supplied analog fittings are visual only here. Route authorization
// belongs to the socket owner, never the ApolloSong gear instance.
MediaDeckApolloSongCord {
    id: analog
    layoutConnector: "analog"
    layoutOccupant: row => registry?.reservedBy(row.id) || row.occupant || ""
    layoutCanFit: (key,head) => accepted(head,key) && !!registry?.available(registry.current(key),head,"cable")
    layoutClaimsSnapshot: () => registry ? Object.assign({},registry.reservations) : null
    layoutRestoreClaims: claims => { if (registry) registry.reservations = claims; }
    property var registry: null
    property var acceptsTarget: null
    function endpointRole(end) {
        return end?.hasClaim && !end.pulled ? (ownDescriptor(end.socketKey) ?? registry?.current(end.socketKey))?.role ?? "" : "";
    }
    directionModeAllowed: mode => {
        const first=endpointRole(endpointA), second=endpointRole(endpointB);
        return Direction.known(mode) && first!=="control" && second!=="control"
            && (!Direction.known(first) || first===Direction.opposite(mode))
            && (!Direction.known(second) || second===mode);
    }
    function accepted(head, socket) {
        if (acceptsTarget && !acceptsTarget(head,socket)) return false;
        if (!directionInstalled) return true; // unchanged bare TRS cable
        const row=ownDescriptor(socket) ?? registry?.current(socket);
        if (!row || row.role==="control") return false;
        const first=head===firstId;
        return !Direction.known(row.role) || row.role===(first ? Direction.opposite(directionMode) : directionMode);
    }
    // The baseline analog cable is mechanically reversible; same-role
    // seats already cannot authorize audio. A fitted direction clip has a
    // stricter physical admission check. Both use the same red witness.
    function mismatch(row,head) {
        if (!row || !directionInstalled) return false;
        return Direction.rejectsMode(row.role,head===firstId,directionMode) || row.role==="control";
    }
    function rejectionFit(key,head) {
        const row=ownDescriptor(key) ?? registry?.current(key);
        const home=headHome(head);
        const possible=row && (row===home ? homeIsPainted(home) && homeAvailable(head)
            : registry?.available(row,head,"cable"));
        return possible && (!acceptsTarget || acceptsTarget(head,key)) && mismatch(row,head) ? descriptor(row) : null;
    }
    property var lastAudioBank: null
    readonly property string acceptedAudioPath: !directionFault && (effectiveChannelMode === "stereo" || effectiveChannelMode === "mono")
        && endpointA?.hasClaim && endpointB?.hasClaim && !endpointA.pulled && !endpointB.pulled
        ? JSON.stringify([endpointA.socketKey,endpointB.socketKey,effectiveChannelMode]) : ""
    function publishAudioPath() {
        if (lastAudioBank !== registry) lastAudioBank?.publishAudioCable?.(cordId,analog,"","");
        lastAudioBank = registry;
        const pair = acceptedAudioPath ? JSON.parse(acceptedAudioPath) : ["",""];
        registry?.publishAudioCable?.(cordId,analog,pair[0],pair[1],pair[2]);
    }
    onAcceptedAudioPathChanged: publishAudioPath()
    onRegistryChanged: publishAudioPath()
    Component.onCompleted: publishAudioPath()
    Component.onDestruction: lastAudioBank?.publishAudioCable?.(cordId,analog,"","")
    // The host provides the physical socket, not the cable's seat state.
    property var homeRow: null
    property var secondHomeRow: null
    function ownDescriptor(key) {
        return key === initialSocket ? homeRow : key === secondInitialSocket ? secondHomeRow : null;
    }
    function headHome(head) {
        return head === firstId ? homeRow : head === secondId ? secondHomeRow : null;
    }
    function homeIsPainted(row) {
        return row === homeRow ? homePainted : (row?.painted ?? row?.visible) === true;
    }
    property bool homePainted: false
    property string homeLauncherPreference: ""
    property bool otherHardwareHeld: false
    function homeAvailable(head) {
        const row = headHome(head);
        return !!row && row.home === head
            && (!registry || !registry.rows?.some(candidate => candidate?.id === row.id)
                || registry.current(row.id)?.home === head)
            && !registry?.reservedBy(row.id);
    }
    function fallbackSeat(row) {
        const angle = row.angle * Math.PI / 180;
        return Qt.point(row.jointPoint.x + Math.sin(angle) * 6 * scaleFactor,
                        row.jointPoint.y - Math.cos(angle) * 6 * scaleFactor);
    }
    function nearestMount(point, head, limit) {
        const row = headHome(head);
        if (!homeIsPainted(row) || !homeAvailable(head) || !accepted(head,row.id)) return null;
        if (Math.hypot(point.x - row.point.x, point.y - row.point.y) > limit) return null;
        return descriptor(row);
    }
    launcherPreference: homeLauncherPreference
    policyRows: registry?.rows ?? []
    headWidth: JackDimensions.barrelSpan
    headLength: JackDimensions.barrelLength
    drawDepth: JackDimensions.barrelLength - 5
    artPivot: 0
    artAngleOffset: 0
    // Cover the fractional bevel with the entire welded head and join.
    seatedArtInset: .55
    firstLooseAngle: 0
    secondLooseAngle: 0
    minimumScale: .24
    endpointLabel: "Visual analog plug"
    firstId: cordId + ":out-plug"
    secondId: cordId + ":loose-end"
    firstName: cordId + "PatchOutputGrip"
    secondName: cordId + "PatchFreeEndGrip"
    ropeName: cordId + "PatchLooseCord"
    function descriptor(row) {
        if (!row) return null;
        const verticalDeckSocket = (row.id === "hifi:deck-out" || /^px[67]:/.test(row.id))
            && (row.angle === 0 || Math.abs(row.angle) === 180);
        const seat = registry?.fittedSeat(row, scaleFactor, false) ?? fallbackSeat(row);
        // While held, set the visible end of the full pin just outside the
        // actual rim. The higher deck surface would cover it if we drew it
        // at the committed shoulder pose. Neither the snap nor seat moves.
        const r = row.angle * Math.PI / 180;
        const lip = row.jointPoint;
        const axis = {x:-Math.sin(r), y:Math.cos(r)};
        const lipOffset = lip ? JackDimensions.lipAlongAxis(seat,lip,axis) / scaleFactor : 0;
        const baseOverlap = !lip ? 0 : row.flushPaintedShoulder
            ? Math.max(0, JackDimensions.barrelPaintedShoulder - lipOffset - seatedArtInset - .15)
            : 1.25 + (verticalDeckSocket ? row.seatedBodyDepth ?? 0 : 0);
        // An actual painted collar, not an inferred drop target, can stop
        // the molded shoulder. Keep the acquisition and held pin unchanged.
        const paintedShoulder = JackDimensions.barrelClipShoulder
            + (JackDimensions.barrelPaintedShoulder - JackDimensions.barrelClipShoulder) / 2;
        // A downward-facing collar's outer rim is already measured by
        // contactCenter. Stop at the first *visible clipped* rubber, not
        // the pin weld datum; otherwise the wider shell consumes the ring.
        // The painted head and its cord junction share this one correction.
        const measuredShoulder = JackDimensions.hasPaintedShoulder(row);
        const bottomFacing = Math.abs(axis.x) < .0001 && axis.y > .9999;
        const overlap = measuredShoulder && bottomFacing
            ? JackDimensions.bottomShoulderOverlap(lipOffset,seatedArtInset)
            : measuredShoulder
                ? baseOverlap - JackDimensions.shoulderClearance(
                    lipOffset + seatedArtInset + baseOverlap, paintedShoulder)
                : baseOverlap;
        const exposedNose = JackDimensions.trsPinLength - JackDimensions.barrelPaintedShoulder;
        const previewOutset = lip ? Math.max(0, lipOffset) + exposedNose + seatedArtInset + .6 : 0;
        return {key:row.id, angle:row.angle, seat,
            insertionLip: row.jointPoint ?? null,
            paintedJointOwner: row.paintedJointOwner ?? null, paintedJointItem: row.paintedJointItem ?? null,
            nativeHeadSeat: row.nativeHeadSeat && lip ? {host:row.nativeHeadSeat.host,
                point:Qt.point(row.nativeHeadSeat.point.x+seat.x-lip.x,
                               row.nativeHeadSeat.point.y+seat.y-lip.y)} : null,
            previewOutset: Math.max(row.previewOutset ?? 0, previewOutset),
            extraSeatedOverlap: overlap,
            launcherFace:row.closedLauncherRect, launcherOwner:row.launcherOwner ?? row.closedLauncherOwner,
            coverProvider:row.coverProvider, coveredContact:row.coveredContact};
    }
    paintOccluders: registry?.cordPaintOccluders ?? []
    shadowCasters: registry?.cordShadowCasters ?? []
    portPolicy: ({
        row: key => analog.descriptor(analog.ownDescriptor(key) ?? analog.registry?.current(key)),
        firstOpen: key => key && key === analog.initialSocket && analog.homePainted
            ? analog.descriptor(analog.homeRow) : null,
        reserve: (key, head) => {},
        owns: (key, head) => !!key && (analog.headHome(head)?.id === key && analog.homeAvailable(head)
            || analog.registry?.reservations?.[head] === key),
        seated: (key, head) => key && analog.headHome(head)?.id === key && analog.homeAvailable(head)
            ? analog.homeIsPainted(analog.headHome(head)) ? analog.descriptor(analog.headHome(head)) : null
            : analog.descriptor(analog.registry?.liveFit(head)),
        nearest: (point, head, limit) => {
            const home = analog.nearestMount(point, head, limit);
            const foreign = analog.registry?.grabCandidate(head, point, limit, "cable", true,
                analog.acceptsTarget || analog.directionInstalled ? key => analog.accepted(head,key) : null);
            const local = analog.headHome(head);
            if (home && (!foreign
                    || Math.hypot(point.x - local.point.x, point.y - local.point.y)
                       <= Math.hypot(point.x - foreign.point.x, point.y - foreign.point.y))) return home;
            return analog.descriptor(foreign);
        },
        homeNeck: (point, head, limit) => {
            const own = analog.headHome(head);
            const self = own && analog.homeIsPainted(own) && analog.homeAvailable(head);
            // For a dedicated wired pair, guide the actual rigid neck to its
            // exact typed socket rather than swinging the inferred tip onto
            // a nearer but incompatible neighboring collar.
            const rows = self ? [own] : analog.acceptsTarget
                ? (analog.registry?.rows ?? []).filter(row => analog.accepted(head,row.id)
                    && analog.registry.available(row, head, "cable")) : [];
            for (const row of rows) {
                const mouth = analog.descriptor(row);
                const angle = mouth.angle * Math.PI / 180;
                const depth = analog.pointerDepth * analog.scaleFactor;
                const x = mouth.seat.x - Math.sin(angle) * depth;
                const y = mouth.seat.y + Math.cos(angle) * depth;
                if (Math.hypot(point.x - x, point.y - y) <= limit) return mouth;
            }
            return null;
        },
        swept: (head, guide, previous, current, motion, retained) => analog.accepted(head,guide)
            ? analog.descriptor(analog.registry?.sweptGrabCandidate(head, {id:guide}, previous, current, motion, "cable", retained)) : null,
        directionConflict: () => Direction.fixedConflict(analog.endpointRole(analog.endpointA),analog.endpointRole(analog.endpointB))
            || (analog.directionInstalled && !analog.directionModeAllowed(analog.directionMode)),
        rejectionFit: (key,head) => analog.rejectionFit(key,head),
        nearestRejection: (point,head,limit,neck) => {
            let closest=null,best=limit;
            const home=analog.headHome(head);
            const rows=[...(analog.registry?.rows ?? []), ...(home ? [home] : [])];
            for (const row of rows) {
                const fit=analog.rejectionFit(row.id,head);
                if (!fit) continue;
                const r=fit.angle*Math.PI/180, tail=analog.pointerDepth*analog.scaleFactor;
                const tipDist=Math.hypot(point.x-row.point.x,point.y-row.point.y);
                const neckDist=neck ? Math.hypot(neck.x-fit.seat.x+Math.sin(r)*tail,
                    neck.y-fit.seat.y-Math.cos(r)*tail) : Infinity;
                const dist=Math.min(tipDist,neckDist);
                if (dist<best) {best=dist;closest=fit;}
            }
            return closest;
        },
        commit: (key, head, point) => {
            const r = analog.registry;
            if (key && analog.headHome(head)?.id === key && analog.homeIsPainted(analog.headHome(head)) && analog.homeAvailable(head) && analog.accepted(head,key)) {
                r?.detach(head);
                return key;
            }
            if (!r) return "";
            if (key && analog.accepted(head,key) && r.attach(head,key,"cable")) return key;
            if (!key && !analog.acceptsTarget && !analog.directionInstalled && r.attachClosedLauncher(head,point,"cable")) return r.reservations[head] ?? "";
            r.detach(head);
            return "";
        },
        retreated: head => analog.registry?.liveFit(head) ? null : analog.registry?.retreatFor(head),
        busy: () => analog.otherHardwareHeld,
        setActive: (head, active) => {},
        release: head => analog.registry?.detach(head)
    })
    plugArt: Component {
        // The common Loader already rotates about the real insertion tip.
        // Render the reusable nominal barrel, pin and accent at one local
        // scale so SVG clipping and the glow outline remain registered.
        Item {
            id: sleeve
            MediaDeckMovingCableHead {
                tip: Qt.point(sleeve.width / 2, 0)
                angle: 0
                barrelScale: sleeve.parent.connectorScale
                tipVisible: !sleeve.parent.pinSeated
            }
        }
    }
}
