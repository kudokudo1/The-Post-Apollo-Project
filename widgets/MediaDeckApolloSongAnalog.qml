import QtQuick
import "MediaDeckJackDimensions.js" as JackDimensions
import "MediaDeckCordGeometry.js" as Cord

// Stock/supplied analog fittings are visual only here. Route authorization
// belongs to the socket owner, never the ApolloSong gear instance.
MediaDeckApolloSongCord {
    id: analog
    property var registry: null
    // The host provides the physical socket, not the cable's seat state.
    property var homeRow: null
    property bool homePainted: false
    property string homeLauncherPreference: ""
    property bool otherHardwareHeld: false
    readonly property var homeRegistryRow: registry?.current(initialSocket)
    function homeAvailable(head) {
        return !!homeRow && homeRow.id === initialSocket && homeRow.home === head
            && (!registry || !registry.rows.some(row => row?.id === initialSocket)
                || homeRegistryRow?.home === head)
            && !registry?.reservedBy(initialSocket);
    }
    function fallbackSeat(row) {
        const angle = row.angle * Math.PI / 180;
        return Qt.point(row.jointPoint.x + Math.sin(angle) * 6 * scaleFactor,
                        row.jointPoint.y - Math.cos(angle) * 6 * scaleFactor);
    }
    function nearestMount(point, head, limit) {
        if (!homePainted || !homeAvailable(head)) return null;
        if (Math.hypot(point.x - homeRow.point.x, point.y - homeRow.point.y) > limit) return null;
        return descriptor(homeRow);
    }
    allowFactoryWithoutContact: !homeRow
    launcherPreference: homeLauncherPreference
    defaultLooseLauncher: homeRow && !homePainted && endpointA.hasClaim && endpointA.coveredEvidence
        ? Cord.launcherTail(homeRow.closedLauncherRect, sourceScreen, homeLauncherPreference === "top") : null
    policyRows: registry?.rows ?? []
    headWidth: JackDimensions.barrelSpan
    headLength: JackDimensions.barrelLength
    pointerDepth: JackDimensions.barrelLength - 1
    drawDepth: JackDimensions.barrelLength - 5
    artPivot: 0
    artAngleOffset: 0
    rigidDrag: false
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
        return {key:row.id, angle:row.angle,
            seat:registry?.fittedSeat(row, scaleFactor, false) ?? fallbackSeat(row), launcherFace:row.closedLauncherRect};
    }
    portPolicy: ({
        row: key => analog.descriptor(key && key === analog.initialSocket
            ? analog.homeRow : analog.registry?.current(key)),
        firstOpen: key => key && key === analog.initialSocket && analog.homePainted
            ? analog.descriptor(analog.homeRow) : null,
        reserve: (key, head) => {},
        owns: (key, head) => key === analog.initialSocket && analog.homeAvailable(head)
            || analog.registry?.reservations?.[head] === key,
        seated: (key, head) => key && key === analog.initialSocket && analog.homeAvailable(head)
            ? analog.homePainted ? analog.descriptor(analog.homeRow) : null
            : analog.descriptor(analog.registry?.liveFit(head)),
        nearest: (point, head, limit) => {
            const home = analog.nearestMount(point, head, limit);
            const foreign = analog.registry?.grabCandidate(head, point, limit, "cable", true);
            if (home && (!foreign
                    || Math.hypot(point.x - analog.homeRow.point.x, point.y - analog.homeRow.point.y)
                       <= Math.hypot(point.x - foreign.point.x, point.y - foreign.point.y))) return home;
            return analog.descriptor(foreign);
        },
        homeNeck: (point, head, limit) => {
            if (!analog.homePainted || !analog.homeAvailable(head)) return null;
            const mouth = analog.descriptor(analog.homeRow);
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
            if (key && key === analog.initialSocket && analog.homePainted && analog.homeAvailable(head)) {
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
        Item {
            MediaDeckJackBarrel { anchors.fill: parent }
            MediaDeckJackContactPin {
                anchors.horizontalCenter: parent.horizontalCenter
                y: -7
                visible: !parent.parent.pinSeated
            }
            MediaDeckJackAccent {
                anchors.fill: parent
                pressedPaint: parent.parent.gripPressed
                visible: pressedPaint || parent.parent.gripHovered
            }
        }
    }
}
