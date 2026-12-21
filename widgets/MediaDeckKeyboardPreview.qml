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
    readonly property real chassisExtension: 30 * face.scale
    readonly property real sideTabOverhang: (sideTab.x + sideTab.width - face.width) * face.scale
    readonly property var shell: material || Colors.shelfPlastic

    Item {
        id: face
        width: 840; height: bed.height / Math.max(.001,scale)
        scale: bed.width / width
        transformOrigin: Item.TopLeft

        readonly property real extendedWidth: width + 30
        PlasticTopDeck {
            width: face.extendedWidth
            height: face.height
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

        // The full lower plate shares the actual PX-6/PX-7 brushed face.
        // The upper controls still sit on their original molded plastic.
        MediaDeckAnodizedFace {
            objectName: "mediaDeckKeyboardLowerChassisPlate"
            x: 12; y: 157
            width: face.extendedWidth - 21
            height: Math.max(0,face.height-y-5)
            cornerCut: 9
        }
        Seam {
            objectName: "mediaDeckKeyboardSideBadgeSeam"
            vertical: true
            x: 824; y: 18; width: 2; height: face.height - 35
        }

        // Stepped lines divide the hardware, control strip and keybed,
        // laid into the molded deck rather than drawn across key caps.
        Rectangle {
            objectName: "mediaDeckKeyboardContinuousDialBackplate"
            x: 349; y: 18; width: 421; height: 86
            radius: 2
            color: tiles.materialWhite
            border.width: 1.25
            border.color: tiles.grout
        }
        Rectangle {
            objectName: "mediaDeckKeyboardAdjacentButtonBackplate"
            x: 772; y: 18; width: 49; height: 86
            radius: 2
            color: "#d6d0d8"
            border.width: 1.25
            border.color: tiles.grout
        }
        Rectangle {
            x: 772; y: 61; width: 49; height: 1.25
            color: tiles.grout
        }
        Seam { objectName: "mediaDeckKeyboardControlSeam"; x: 20; y: 106; width: 800; height: 3 }
        Seam { objectName: "mediaDeckKeyboardKeySeam"; x: 20; y: 155; width: 800; height: 3 }
        Seam { x: 164; y: 19; width: 3; height: 82; vertical: true }
        Seam { x: 157; y: 162; width: 3; height: 115; vertical: true }
        Seam { x: 429.5; y: 19; width: 1.4; height: 87; vertical: true }
        Seam { x: 570.5; y: 19; width: 1.4; height: 87; vertical: true }
        Seam { x: 770; y: 19; width: 2; height: 87; vertical: true }

        // Keys, the utility row, and the knob deck share registered
        // dividers. Offsets are resolved between rows, never over glass
        // or across an existing key's input/face.
        Shape {
            objectName: "mediaDeckKeyboardScreenStopJoint"
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "transparent"; strokeColor: tiles.grout; strokeWidth: 1.55
                startX: tiles.x+4*tiles.pitch; startY: tiles.y
                PathLine { x: 349.5; y: 150 }
                PathLine { x: 349.5; y: 106.5 }
                PathLine { x: 338; y: 106.5 }
                PathLine { x: 338; y: 95 }
            }
        }
        Shape {
            objectName: "mediaDeckKeyboardDialRegistration"
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "transparent"; strokeColor: tiles.grout; strokeWidth: 1.55
                startX: tiles.x+7*tiles.pitch; startY: tiles.y
                PathLine { x: 489.5; y: 153 }
                PathLine { x: 489.5; y: 108 }
                PathLine { x: 500.5; y: 108 }
                PathLine { x: 500.5; y: 19 }
            }
            ShapePath {
                fillColor: "transparent"; strokeColor: tiles.grout; strokeWidth: 1.55
                startX: tiles.x+11*tiles.pitch; startY: tiles.y
                PathLine { x: 677.5; y: 152 }
                PathLine { x: 677.5; y: 108 }
                PathLine { x: 645; y: 108 }
                PathLine { x: 645; y: 19 }
            }
        }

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
            ink: "#352c3b"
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

        Seam {
            objectName: "mediaDeckKeyboardLowerLip"
            x: 20; y: 287; width: 800; height: 3
        }
        Item {
            x: 825; y: 207
            width: face.extendedWidth - x - 9
            height: 73
            ShelfEngravedText {
                objectName: "mediaDeckKeyboardTitle"
                anchors.centerIn: parent
                width: 60; height: 22
                rotation: -90
                alignment: Text.AlignHCenter
                text: "PX-1"
                pixelSize: 16
                ink: bed.cyan
                recess: bed.shell.recess; highlight: bed.shell.highlight
                luminousCut: true
            }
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
            id: tiles
            x: 166; y: 164; width: 646; height: 114
            readonly property real pitch: width / bed.whiteCount
            // Starting on F gives a real 3–2–3–2 pattern across 14 white keys.
            readonly property var notes: ["F","G","A","B","C","D","E"]
            function noteLabel(index, accidental) {
                const name = notes[index % notes.length];
                const octave = 3 + Math.floor((index + 3) / notes.length);
                return name + (accidental ? " sharp " : "") + octave;
            }
            readonly property color grout: "#211b27"
            readonly property color materialWhite: "#f0edf0"
            Rectangle {
                objectName: "mediaDeckKeyboardWhiteTileBed"
                anchors.fill: parent
                anchors.margins: -1
                color: tiles.materialWhite
                border.width: 1.25
                border.color: parent.grout
            }
            Rectangle {
                x: 0; y: 34; width: parent.width; height: 1.4
                color: parent.grout
            }
            // The upper group joints have their own fixed pitch. The two
            // offset joints jog just below the accidentals, then register
            // with natural-key seams 5/6, 7/8 and 12/13.
            Repeater {
                model: [[4,5],[7,7],[11,12]]
                delegate: Item {
                    id: joint
                    required property int index
                    required property var modelData
                    objectName: "mediaDeckKeyboardGroupSeam" + index
                    readonly property int upperPitch: modelData[0]
                    readonly property int lowerPitch: modelData[1]
                    anchors.fill: parent
                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: tiles.grout
                            strokeWidth: 1.3
                            capStyle: ShapePath.FlatCap
                            startX: joint.upperPitch * tiles.pitch; startY: 0
                            PathLine { x: joint.upperPitch * tiles.pitch; y: 33 }
                            PathLine { x: joint.lowerPitch * tiles.pitch; y: 33 }
                            PathLine { x: joint.lowerPitch * tiles.pitch; y: 36 }
                        }
                    }
                }
            }
            Repeater {
                model: bed.whiteCount - 1
                delegate: Rectangle {
                    required property int index
                    x: (index + 1) * parent.pitch
                    y: 35; width: 1.25; height: Math.max(0,parent.height-y)
                    color: parent.grout
                }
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
            x: face.extendedWidth - 2; y: 236; width: 18; height: 39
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
        Rectangle {
            objectName: "mediaDeckKeyboardDialGridCell"
            anchors.fill: parent; anchors.margins: 3
            radius: 2; color: "transparent"
            border.color: Qt.alpha(tiles.grout,.18)
        }
        Rectangle {
            objectName: "mediaDeckKeyboardDialFixedCollar"
            anchors.centerIn: parent; width: 58; height: width; radius: width / 2
            border.color: "#725d76"; border.width: 1.2
            gradient: Gradient {
                GradientStop { position: 0; color: "#89758B" }
                GradientStop { position: .42; color: "#453449" }
                GradientStop { position: 1; color: "#201623" }
            }
        }
        Rectangle {
            anchors.centerIn: parent; width: 47; height: width; radius: width / 2
            color: bed.shell.recess; border.color: bed.shell.edge
        }
        Rectangle {
            objectName: "mediaDeckKeyboardDialProudCap"
            anchors.centerIn: parent; anchors.verticalCenterOffset: -2
            width: 39; height: width; radius: width / 2
            border.color: Qt.tint("#89758B", Qt.alpha(dial.modeInk, .28))
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.tint("#65556A", Qt.alpha(dial.modeInk, .46)) }
                GradientStop { position: .57; color: Qt.tint("#53435A", Qt.alpha(dial.modeInk, .56)) }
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
        PlasticControlRecess { anchors.fill: parent; material: bed.shell; corner: 3 }
        Rectangle {
            anchors.fill: parent; anchors.margins: aux.round ? 5 : 4
            radius: Math.min(width,height) / 2
            border.color: bed.shell.edge
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.tint(bed.shell.base, Qt.alpha(bed.shell.highlight, .31)) }
                GradientStop { position: 1; color: Qt.darker(bed.shell.base, 1.17) }
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 3; width: parent.width * .44; height: 1; radius: .5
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
                Rectangle {
                    objectName: "mediaDeckKeyboardNoteCollar"
                    width: key.accidental ? 25 : parent.width - 6
                    height: key.accidental ? width : parent.height - 6
                    radius: key.accidental ? width / 2 : 11
                    anchors.centerIn: parent
                    color: key.accidental ? "#25202B" : "#32283C"
                    border.color: key.accidental ? "#67546E" : "#6D5B79"
                    border.width: 1
                }
                Rectangle {
                    // Contact shadow stays in the cell and tightens as
                    // the independent cap sinks; its hitbox never shrinks.
                    x: cap.x + 1; y: cap.y + (key.held ? 1 : 3)
                    width: cap.width; height: cap.height; radius: cap.radius
                    color: Qt.alpha(Colors.black,key.held ? .8 : .58)
                }
                Rectangle {
                    id: cap
                    objectName: "mediaDeckKeyboardNoteCap"
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: (key.accidental ? 3 : 5) + (key.held ? key.keyTravel : 0)
                    width: key.accidental ? 20 : parent.width - 12
                    height: key.accidental ? width : parent.height - 15
                    radius: key.accidental ? width / 2 : 13
                    border.width: 1
                    border.color: key.held ? Colors.magenta : key.hovered ? Colors.orange
                        : key.accidental ? "#77677F" : "#A394AE"
                    gradient: Gradient {
                        GradientStop { position: 0; color: key.accidental ? "#51445A" : "#E6DFE9" }
                        GradientStop { position: .22; color: key.accidental ? "#3F3249" : "#D7CCD9" }
                        GradientStop { position: .78; color: key.accidental ? "#241C2B" : "#C4B4CD" }
                        GradientStop { position: 1; color: key.accidental ? "#1A1321" : "#AB97B5" }
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: key.accidental ? 3 : 5; width: parent.width * .47; height: 1
                        radius: .5
                        color: Qt.alpha(key.accidental ? "#ABA0B2" : "#FFF5FF", .52)
                        visible: !key.held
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
