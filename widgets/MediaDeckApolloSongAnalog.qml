import QtQuick
import "MediaDeckJackDimensions.js" as JackDimensions
import "MediaDeckCordGeometry.js" as Cord

// Stock/supplied analog fittings are visual only here. Route authorization
// belongs to the socket owner, never the ApolloSong gear instance.
MediaDeckApolloSongCord {
    id: analog
    layoutConnector: "analog"
    layoutOccupant: row => registry?.reservedBy(row.id) || row.occupant || ""
    layoutCanFit: (key,head) => !!registry?.available(registry.current(key),head,"cable")
    layoutClaimsSnapshot: () => registry ? Object.assign({},registry.reservations) : null
    layoutRestoreClaims: claims => { if (registry) registry.reservations = claims; }
    property var registry: null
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
        if (!homeIsPainted(row) || !homeAvailable(head)) return null;
        if (Math.hypot(point.x - row.point.x, point.y - row.point.y) > limit) return null;
        return descriptor(row);
    }
    allowFactoryWithoutContact: !homeRow
    launcherPreference: homeLauncherPreference
    defaultLooseLauncher: homeRow && !secondHomeRow && !homePainted && endpointA.hasClaim && endpointA.coveredEvidence
        ? Cord.launcherTail(homeRow.closedLauncherRect, sourceScreen, homeLauncherPreference === "top") : null
    policyRows: registry?.rows ?? []
    headWidth: JackDimensions.barrelSpan
    headLength: JackDimensions.barrelLength
    drawDepth: JackDimensions.barrelLength - 5
    artPivot: 0
    artAngleOffset: 0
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
        // On a PX sidecar's upright 3.5 mm socket, the held pilot
        // rests tip-first at the lip. The exposed 7-unit pin and the
        // clipped 6-unit shoulder occupy 13 nominal units between poses.
        const verticalSidecar = /^px[67]:/.test(row.id)
            && (row.angle === 0 || Math.abs(row.angle) === 180);
        return {key:row.id, angle:row.angle,
            previewStandOff: verticalSidecar ? (7 + 6 + .45) * scaleFactor : 0,
            seat:registry?.fittedSeat(row, scaleFactor, false) ?? fallbackSeat(row),
            launcherFace:row.closedLauncherRect, coveredContact:row.coveredContact};
    }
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
            const foreign = analog.registry?.grabCandidate(head, point, limit, "cable", true);
            const local = analog.headHome(head);
            if (home && (!foreign
                    || Math.hypot(point.x - local.point.x, point.y - local.point.y)
                       <= Math.hypot(point.x - foreign.point.x, point.y - foreign.point.y))) return home;
            return analog.descriptor(foreign);
        },
        homeNeck: (point, head, limit) => {
            const row = analog.headHome(head);
            if (!analog.homeIsPainted(row) || !analog.homeAvailable(head)) return null;
            const mouth = analog.descriptor(row);
            const angle = mouth.angle * Math.PI / 180;
            const depth = analog.pointerDepth * analog.scaleFactor;
            const x = mouth.seat.x - Math.sin(angle) * depth;
            const y = mouth.seat.y + Math.cos(angle) * depth;
            return Math.hypot(point.x - x, point.y - y) <= limit ? mouth : null;
        },
        swept: (head, guide, previous, current, motion, retained) => analog.descriptor(
            analog.registry?.sweptGrabCandidate(head, {id:guide}, previous, current, motion, "cable", retained)),
        commit: (key, head, point) => {
            const r = analog.registry;
            if (key && analog.headHome(head)?.id === key && analog.homeIsPainted(analog.headHome(head)) && analog.homeAvailable(head)) {
                r?.detach(head);
                return key;
            }
            if (!r) return "";
            if (key && r.attach(head,key,"cable")) return key;
            if (!key && r.attachClosedLauncher(head,point,"cable")) return r.reservations[head] ?? "";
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
                // Cover the fractional painted collar bevel, without moving
                // either the typed seat or the fixed metal ring.
                tip: Qt.point(sleeve.width / 2, sleeve.parent.pinSeated ? -.55 * sleeve.parent.connectorScale : 0)
                angle: 0
                barrelScale: sleeve.parent.connectorScale
                tipVisible: !sleeve.parent.pinSeated
                hovered: sleeve.parent.gripHovered
                held: sleeve.parent.gripPressed || sleeve.parent.mateInHand
            }
        }
    }
}
