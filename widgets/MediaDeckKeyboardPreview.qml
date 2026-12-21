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
        readonly property real gridLeft: 18
        readonly property real gridTop: 14
        readonly property real cellWidth: 802/17
        readonly property real cellHeight: 46
        function gx(column) { return gridLeft + cellWidth*column; }
        function gy(row) { return gridTop + cellHeight*row; }

        // One uninterrupted chamfered, brushed casting surrounds every tile.
        MediaDeckAnodizedFace {
            objectName: "mediaDeckKeyboardLowerChassisPlate"
            width: face.extendedWidth
            height: face.height
            cornerCut: 13
            alloy: "#b9b5bc"
        }
        Canvas {
            objectName: "mediaDeckKeyboardTileGrid"
            x: face.gridLeft; y: face.gridTop
            width: face.cellWidth*17; height: face.cellHeight*6
            onPaint: {
                const ctx=getContext("2d");
                const w=face.cellWidth, h=face.cellHeight;
                ctx.reset();
                ctx.fillStyle="#eeebea";
                ctx.fillRect(0,0,width,height);
                ctx.strokeStyle="#211b22";
                ctx.lineWidth=1.65;
                ctx.beginPath();
                ctx.rect(.85,.85,width-1.7,height-1.7);
                const rules=[
                    [0,2,17,2],[0,3,17,3],[0,4,17,4],
                    [2,0,2,2],[4,0,4,2],[8,0,8,2],
                    [10,0,10,2],[12,0,12,2],[14,0,14,2],[16,0,16,2],
                    [2,1,4,1],[3,1,3,2],[16,1,17,1],
                    [0,5,3,5],[1,3,1,6],[2,3,2,6],[3,3,3,6]
                ];
                for(let c=1;c<17;c++) rules.push([c,2,c,3]);
                for(let c=4;c<17;c++) rules.push([c,4,c,6]);
                for(const c of [4.5,5.5,7,8.5,10,11.5,12.5,14,15.5])
                    rules.push([c,3,c,4]);
                for(const r of rules) {
                    ctx.moveTo(r[0]*w,r[1]*h);
                    ctx.lineTo(r[2]*w,r[3]*h);
                }
                ctx.stroke();
            }
        }
        Item {
            x: face.gx(0)+12; y: face.gy(0)+8; width: face.cellWidth*2-24; height: face.cellHeight*2-16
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
            x: face.gx(2); y: face.gy(0); width: face.cellWidth*2; height: face.cellHeight*2
            // Four physical preview caps share the speaker segment.
            Repeater {
                model: 4
                delegate: AuxiliaryCap {
                    required property int index
                    objectName: "mediaDeckKeyboardSpeakerCap" + index
                    x: (index % 2) * face.cellWidth + (face.cellWidth-width)/2
                    y: Math.floor(index / 2) * face.cellHeight + (face.cellHeight-height)/2
                    width: 31; height: 32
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
                x: face.gx(8+2*index); y: face.gy(0)+1
                width: face.cellWidth*2; height: face.cellHeight*2-2
                modeInk: modelData
            }
        }
        Item {
            objectName: "mediaDeckKeyboardScreen"
            x: face.gx(4)+1; y: face.gy(0)+1; width: face.cellWidth*4-2; height: face.cellHeight*2-2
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
            GohuText {
                x: 12; y: parent.height-20
                text: "PERFORMANCE"
                font.pixelSize: 10
                color: "#a4a0ae"
            }
        }
        Repeater {
            model: 2
            delegate: AuxiliaryCap {
                required property int index
                objectName: "mediaDeckKeyboardRightColumn" + index
                x: face.gx(16)+(face.cellWidth-width)/2
                y: face.gy(index)+(face.cellHeight-height)/2
                width: 33; height: 33
            }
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
                x: face.gx(index)+(face.cellWidth-width)/2; y: face.gy(2)+(face.cellHeight-height)/2
                width: 34; height: 34
                round: index < 4
            }
        }
        Repeater {
            model: 9
            delegate: AuxiliaryCap {
                required property int index
                x: face.gx(index % 3)+(face.cellWidth-width)/2
                y: face.gy(3+Math.floor(index/3))+(face.cellHeight-height)/2
                width: 34; height: 34
                round: index % 3 === 0
            }
        }

        Item {
            id: tiles
            x: face.gx(3); y: face.gy(3); width: 14*face.cellWidth; height: 3*face.cellHeight
            readonly property real pitch: width / bed.whiteCount
            // Starting on F gives a real 3–2–3–2 pattern across 14 white keys.
            readonly property var notes: ["F","G","A","B","C","D","E"]
            function noteLabel(index, accidental) {
                const name = notes[index % notes.length];
                const octave = 3 + Math.floor((index + 3) / notes.length);
                return name + (accidental ? " sharp " : "") + octave;
            }
            Repeater {
                model: bed.whiteCount
                delegate: KeyCap {
                    required property int index
                    x: index * parent.pitch + 2; y: face.cellHeight+2
                    width: parent.pitch - 4; height: 2*face.cellHeight-4
                    label: parent.noteLabel(index,false)
                    accidental: false
                    stamped: index % 7 === 4
                }
            }
            Repeater {
                model: [0,1,2,4,5,7,8,9,11,12]
                delegate: KeyCap {
                    required property int modelData
                    x: (modelData + 1) * parent.pitch - width / 2; y: (face.cellHeight-height)/2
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

    component Dial: Item {
        id: dial
        required property color modeInk
        // PX-6's fixed metallic collar / pedestal / raised dish language;
        // one uninterrupted cap and one edge index, not a center split.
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
                    visible: key.accidental
                    color: "#25202B"
                    border.color: "#67546E"
                    border.width: 1
                }
                Rectangle {
                    // Contact shadow stays in the cell and tightens as
                    // the independent cap sinks; its hitbox never shrinks.
                    x: cap.x + 1; y: cap.y + (key.held ? 1 : 3)
                    width: cap.width; height: cap.height; radius: cap.radius
                    color: Qt.alpha(Colors.black,key.accidental ? (key.held ? .8 : .58)
                        : (key.held ? .34 : .22))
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
                        : key.accidental ? "#77677F" : "#b4a9ba"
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
