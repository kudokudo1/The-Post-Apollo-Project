import QtQuick
import "MediaDeckJackDimensions.js" as JackDimensions

// Stock/supplied analog fittings are visual only here. Route authorization
// belongs to the socket owner, never the ApolloSong gear instance.
MediaDeckApolloSongCord {
    id: analog
    property var registry: null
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
            seat:registry.fittedSeat(row, scaleFactor, false), launcherFace:row.closedLauncherRect};
    }
    portPolicy: ({
        row: key => analog.descriptor(analog.registry?.current(key)),
        firstOpen: key => null,
        reserve: (key, head) => {},
        owns: (key, head) => analog.registry?.reservations?.[head] === key,
        seated: (key, head) => analog.descriptor(analog.registry?.liveFit(head)),
        nearest: (point, head, limit) => analog.descriptor(
            analog.registry?.grabCandidate(head, point, limit, "cable", true)),
        swept: (head, guide, previous, current, motion, retained) => analog.descriptor(
            analog.registry?.sweptGrabCandidate(head, {id:guide}, previous, current, motion, "cable", retained)),
        commit: (key, head, point) => {
            const r = analog.registry;
            if (!r) return "";
            if (key && r.attach(head,key,"cable")) return key;
            if (!key && r.attachClosedLauncher(head,point,"cable")) return r.reservations[head] ?? "";
            r.detach(head);
            return "";
        },
        retreated: head => analog.registry?.retreatFor(head),
        busy: () => false,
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
