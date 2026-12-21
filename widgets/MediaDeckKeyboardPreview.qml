import QtQuick
import QtQuick.Shapes
import "../components"

// Visual instrument: only the note caps have input. The preview readout
// reports their held state; the side lever only demonstrates mechanical travel.
Item {
    id: bed
    objectName: "mediaDeckKeyboardBed"
    property var material
    property var lighting
    property color cyan: Colors.cyan
    property string heldNote: ""
    property bool sideLeverDown: false
    readonly property rect sideTabInput: Qt.rect(sideTab.x * face.scale, sideTab.y * face.scale,
        sideTab.width * face.scale, sideTab.height * face.scale)
    readonly property int whiteCount: 14
    readonly property real sideTabOverhang: (sideTab.x + sideTab.width - face.width) * face.scale
    readonly property var shell: material || Colors.shelfPlastic

    Item {
        id: face
        width: 840; height: bed.height / Math.max(.001,scale)
        scale: bed.width / width
        transformOrigin: Item.TopLeft

        PlasticTopDeck {
            anchors.fill: parent
            plastic: bed.shell.base
            plasticEdge: bed.shell.edge
            plasticHighlight: bed.shell.highlight
            recessShadow: bed.shell.recess
            straightCornerCut: 16
            sceneLight: bed.lighting
        }
        PlasticTopDeck {
            anchors.fill: parent
            anchors.margins: 12
            anchors.bottomMargin: 27
            plastic: Qt.darker(bed.shell.base, 1.32)
            plasticEdge: bed.shell.edge
            plasticHighlight: Qt.darker(bed.shell.highlight, 1.18)
            recessShadow: bed.shell.recess
            straightCornerCut: 7
            sceneLight: bed.lighting
        }

        // Stepped lines divide the hardware, control strip and keybed,
        // laid into the molded deck rather than drawn across key caps.
        Seam { objectName: "mediaDeckKeyboardControlSeam"; x: 20; y: 106; width: 800; height: 3 }
        Seam { objectName: "mediaDeckKeyboardKeySeam"; x: 20; y: 155; width: 800; height: 3 }
        Seam { x: 164; y: 19; width: 3; height: 82; vertical: true }
        Seam { x: 350; y: 19; width: 3; height: 82; vertical: true }
        Seam { x: 645; y: 19; width: 3; height: 82; vertical: true }
        Seam { x: 157; y: 162; width: 3; height: 115; vertical: true }

        Item {
            x: 24; y: 22; width: 66; height: 75
            PlasticControlRecess { anchors.fill: parent; material: bed.shell; corner: 4 }
            Rectangle {
                anchors.fill: parent; anchors.margins: 5; radius: 3
                color: Qt.darker(bed.shell.base, 1.16); border.color: bed.shell.edge
            }
            Repeater {
                model: 7
                delegate: Rectangle {
                    required property int index
                    x: 12; y: 12 + index * 8.1
                    width: 42; height: 3.2; radius: 1
                    color: bed.shell.recess
                    Rectangle { x: 1; y: 2.1; width: parent.width - 2; height: 1; color: Qt.alpha(bed.shell.highlight, 0.44) }
                }
            }
        }
        Item {
            objectName: "mediaDeckKeyboardSpeakerCaps"
            x: 97; y: 23; width: 60; height: 73
            // Four physical preview caps share the speaker segment.
            Repeater {
                model: 4
                delegate: AuxiliaryCap {
                    required property int index
                    objectName: "mediaDeckKeyboardSpeakerCap" + index
                    x: (index % 2) * 29; y: Math.floor(index / 2) * 34 + 3
                    width: 26; height: 29
                    round: index % 2 === 0
                }
            }
        }
        Repeater {
            model: [Colors.blue, Colors.yellow, Colors.green, Colors.orange]
            delegate: Dial {
                required property int index
                required property color modelData
                objectName: "mediaDeckKeyboardDial" + index
                x: 360 + index * 71; y: 22; width: 68; height: 76
                modeInk: modelData
            }
        }
        Item {
            objectName: "mediaDeckKeyboardScreen"
            x: 173; y: 25; width: 165; height: 70
            PlasticEngravedInset {
                anchors.fill: parent
                material: bed.shell
                ink: Qt.alpha(bed.cyan, 0.38)
                shallow: true
            }
            Rectangle {
                anchors.fill: parent; anchors.margins: 5
                color: Colors.dark
            }
            GohuText {
                x: 12; y: 13; width: parent.width - 24; elide: Text.ElideRight
                text: bed.heldNote ? "NOTE  " + bed.heldNote : "KEYBED PREVIEW"
                font.pixelSize: 15
                color: bed.heldNote ? Colors.magenta : bed.cyan
            }
        }
        ShelfEngravedText {
            x: 655; y: 69; width: 109
            text: "PERFORMANCE"
            alignment: Text.AlignRight
            pixelSize: 13
            ink: Colors.white
            recess: bed.shell.recess; highlight: bed.shell.highlight
        }
        // Three aligned caps, with the existing rightmost strip cap as the
        // bottom member. The two added preview caps have no actions.
        Repeater {
            model: 2
            delegate: AuxiliaryCap {
                required property int index
                objectName: "mediaDeckKeyboardRightColumn" + index
                x: 776; y: 28 + index * 44; width: 38; height: 31
            }
        }

        // Same brushed face as the PX-6 / PX-7, only across the badge
        // strip. The keybed, molded walls and hardware inputs stay above it.
        MediaDeckAnodizedFace {
            objectName: "mediaDeckKeyboardBadgePlate"
            x: 18; y: 281
            width: face.width - 36
            height: Math.max(0, face.height - y - 2)
            cornerCut: 5
        }

        Seam {
            objectName: "mediaDeckKeyboardLowerLip"
            x: 20; y: 287; width: 800; height: 3
        }
        ShelfEngravedText {
            objectName: "mediaDeckKeyboardTitle"
            x: 26; y: 291; width: 80; height: Math.max(0,face.height - y - 4)
            text: "PX-1"
            pixelSize: 16
            ink: bed.cyan
            recess: bed.shell.recess; highlight: bed.shell.highlight
            luminousCut: true
        }

        Repeater {
            model: 17
            delegate: AuxiliaryCap {
                required property int index
                objectName: index === 16 ? "mediaDeckKeyboardRightColumn2" : ""
                x: 24 + index * 47; y: 116; width: 38; height: 31
                round: index < 4
            }
        }
        Repeater {
            model: 9
            delegate: AuxiliaryCap {
                required property int index
                x: 21 + index % 3 * 45; y: 168 + Math.floor(index / 3) * 37
                width: 39; height: 32
                round: index % 3 === 0
            }
        }

        Item {
            x: 166; y: 164; width: 646; height: 114
            readonly property real pitch: width / bed.whiteCount
            // Starting on F gives a real 3–2–3–2 pattern across 14 white keys.
            readonly property var notes: ["F","G","A","B","C","D","E"]
            function noteLabel(index, accidental) {
                const name = notes[index % notes.length];
                const octave = 3 + Math.floor((index + 3) / notes.length);
                return name + (accidental ? " sharp " : "") + octave;
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: -2
                color: bed.shell.recess
                border.color: bed.shell.edge
            }
            Rectangle {
                x: 2; y: 33; width: parent.width - 4; height: 1
                color: Qt.alpha(bed.shell.highlight, .52)
            }
            Repeater {
                model: bed.whiteCount
                delegate: KeyCap {
                    required property int index
                    x: index * parent.pitch + 2; y: 37
                    width: parent.pitch - 4; height: 77
                    label: parent.noteLabel(index,false)
                    accidental: false
                    stamped: index % 7 === 4
                }
            }
            Repeater {
                model: [0,1,2,4,5,7,8,9,11,12]
                delegate: KeyCap {
                    required property int modelData
                    x: (modelData + 1) * parent.pitch - width / 2; y: 3
                    width: 30; height: 29
                    label: parent.noteLabel(modelData,true)
                    accidental: true
                }
            }
        }
        // The lower-right seat borrows the PX-6 FX lever silhouette,
        // without pretending there is an FX path or an actionable switch.
        Item {
            id: sideTab
            objectName: "mediaDeckKeyboardLowerSideTab"
            // Match PX-6: bury the mounting edge in the wall, not the cap.
            x: face.width - 2; y: 236; width: 18; height: 39
            Shape {
                anchors.fill: parent
                ShapePath {
                    strokeWidth: -1
                    fillColor: bed.shell.recess
                    PathSvg { path: "M 0 1 H 3 L 16 4 V 35 L 3 38 H 0 Z" }
                }
            }
            Item {
                id: sideCap
                objectName: "mediaDeckKeyboardSideLeverCap"
                x: 1; y: 2; width: 14; height: 31
                transform: MediaDeckSideLeverProjection { id: keyHinge; down: bed.sideLeverDown }
                Shape {
                    anchors.fill: parent
                    ShapePath {
                        strokeWidth: -1
                        fillColor: "#412F49"
                        PathSvg { path: "M .5 29 H 12.5 L 10 32.25 H .5 Z" }
                    }
                }
                Shape {
                    anchors.fill: parent
                    ShapePath {
                        strokeWidth: -1
                        fillGradient: LinearGradient {
                            x1: 13; y1: 0; x2: 0; y2: 0
                            GradientStop { position: 0; color: "#AAA1B3" }
                            GradientStop { position: .31; color: "#71677D" }
                            GradientStop { position: .80; color: "#4A4058" }
                            GradientStop { position: 1; color: "#2A1F32" }
                        }
                        PathSvg { path: "M 12.5 3 V 28 L 10 30.5 H .5 V .5 H 10 Z" }
                    }
                }
                Rectangle { x: 1; y: 1.25; width: 8.5; height: .6; color: "#AE9FB4" }
            }

        }
    }

    component Seam: Item {
        id: seam
        property bool vertical: false
        Rectangle { anchors.fill: parent; color: bed.shell.recess }
        Rectangle {
            x: seam.vertical ? 2 : 0; y: seam.vertical ? 0 : 2
            width: seam.vertical ? 1 : parent.width
            height: seam.vertical ? parent.height : 1
            color: Qt.alpha(bed.shell.highlight, 0.54)
        }
    }

    component Dial: Item {
        id: dial
        required property color modeInk
        // PX-6's fixed metallic collar / pedestal / raised dish language;
        // one uninterrupted cap and one edge index, not a center split.
        PlasticControlRecess { anchors.fill: parent; material: bed.shell; corner: 5 }
        Rectangle {
            anchors.centerIn: parent; width: 65; height: width; radius: width / 2
            border.color: "#725d76"; border.width: 1.2
            gradient: Gradient {
                GradientStop { position: 0; color: "#89758B" }
                GradientStop { position: .42; color: "#453449" }
                GradientStop { position: 1; color: "#201623" }
            }
        }
        Rectangle {
            anchors.centerIn: parent; width: 52; height: width; radius: width / 2
            color: bed.shell.recess; border.color: bed.shell.edge
        }
        Rectangle {
            anchors.centerIn: parent; anchors.verticalCenterOffset: -1
            width: 46; height: width; radius: width / 2
            border.color: Qt.tint("#89758B", Qt.alpha(dial.modeInk, .28))
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.tint("#65556A", Qt.alpha(dial.modeInk, .28)) }
                GradientStop { position: .57; color: Qt.tint("#53435A", Qt.alpha(dial.modeInk, .44)) }
                GradientStop { position: 1; color: Qt.tint("#28202F", Qt.alpha(dial.modeInk, .32)) }
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 5; width: 2.6; height: 9; radius: 1
                color: dial.modeInk
            }
        }
    }

    component AuxiliaryCap: Item {
        id: aux
        property bool round: false
        PlasticControlRecess { anchors.fill: parent; material: bed.shell; corner: aux.round ? 11 : 3 }
        Rectangle {
            anchors.fill: parent; anchors.margins: 4
            radius: aux.round ? 9 : 3
            border.color: bed.shell.edge
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.tint(bed.shell.base, Qt.alpha(bed.shell.highlight, .31)) }
                GradientStop { position: 1; color: Qt.darker(bed.shell.base, 1.17) }
            }
            Rectangle {
                x: 4; y: 3; width: parent.width - 8; height: 1
                color: Qt.alpha(bed.shell.highlight, .4)
            }
        }
    }

    component KeyCap: DeckButton {
        id: key
        required property string label
        required property bool accidental
        property bool stamped: false
        readonly property bool held: pressed
        readonly property real keyTravel: 4
        objectName: "mediaDeckKeyboardKey " + label
        accessibleLabel: label + " piano key, visual preview"
        onHeldChanged: {
            if (held) bed.heldNote = label;
            else if (bed.heldNote === label) bed.heldNote = "";
        }
        alternateFace: Component {
            Item {
                anchors.fill: parent
                PlasticControlRecess { anchors.fill: parent; material: bed.shell; corner: 3 }
                Item {
                    id: cap
                    objectName: "mediaDeckKeyboardNoteCap"
                    x: 1; y: key.held ? 5 : 1
                    width: parent.width - 2; height: parent.height - 6
                    readonly property color idleInk: key.accidental ? bed.shell.edge : "#A394AE"
                    Shape {
                        anchors.fill: parent
                        ShapePath {
                            strokeWidth: 1.25
                            strokeColor: key.held ? Colors.magenta : key.hovered ? Colors.orange : cap.idleInk
                            fillGradient: LinearGradient {
                                x1: 0; y1: 0; x2: 0; y2: cap.height
                                GradientStop { position: 0; color: key.accidental ? "#554462" : "#DAD0E0" }
                                GradientStop { position: .75; color: key.accidental ? Colors.dark : "#BDAACB" }
                                GradientStop { position: 1; color: key.accidental ? "#160B1E" : "#A18FB0" }
                            }
                            startX: 3; startY: 0
                            PathLine { x: cap.width - 3; y: 0 }
                            PathLine { x: cap.width; y: 3 }
                            PathLine { x: cap.width; y: cap.height - 5 }
                            PathLine { x: cap.width - 5; y: cap.height }
                            PathLine { x: 5; y: cap.height }
                            PathLine { x: 0; y: cap.height - 5 }
                            PathLine { x: 0; y: 3 }
                            PathLine { x: 3; y: 0 }
                        }
                    }
                    GohuText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 7
                        visible: key.stamped
                        text: key.label
                        color: key.held ? Colors.black : "#493455"
                        font.pixelSize: 11
                    }
                    Behavior on y { NumberAnimation { duration: 62; easing.type: Easing.OutCubic } }
                }
            }
        }
    }
}
