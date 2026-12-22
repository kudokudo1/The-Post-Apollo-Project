import QtQuick

// Shared painted RJ45 plug; ownership and fitting stay in ApolloSong.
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
