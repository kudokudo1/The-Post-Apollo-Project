import QtQuick

// Private ApolloSong head view. Connector parts are material layers inside
// this Loader; the whole cord supplies the only art and junction frame.
Loader {
    id: head
    required property var frame
    required property point localOrigin
    readonly property real connectorScale: frame?.scale ?? 1
    property bool pinSeated: false
    property bool gripPressed: false
    property bool gripHovered: false
    property bool mateInHand: false
    width: frame?.span ?? 0
    height: frame?.length ?? 0
    x: (frame?.front.x ?? 0) - localOrigin.x - width / 2
    y: (frame?.front.y ?? 0) - localOrigin.y - (frame?.pivot ?? 0)
    transform: Rotation {
        origin.x: head.width / 2
        origin.y: head.frame?.pivot ?? 0
        angle: head.frame?.angle ?? 0
    }
}
