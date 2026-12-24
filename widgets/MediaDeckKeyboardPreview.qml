import QtQuick
import QtQuick.Shapes
import "../components"
import "MediaDeckInstrumentShape.js" as InstrumentShape
import "MediaDeckUtilityCaps.js" as UtilityCaps

// Visual instrument. Utility caps may move but do not own audio or transport.
Item {
    id: bed
    objectName: "mediaDeckKeyboardBed"
    property var material
    property var lighting
    property color cyan: Colors.cyan
    property bool mirroredLayout: false
    property string modelMark: "PX//1"
    property string heldNote: ""
    property bool sequencerLayout: false
    readonly property var capDefinitions: UtilityCaps.makeCaps(sequencerLayout ? "op-xy" : "op1")
    property var capOrder: UtilityCaps.defaultOrder()
    property var capInHand: null
    property int previewOctave: 0
    property string lastCap: ""
    function capAt(index) {
        const id=capOrder[index];
        return Number.isInteger(id) ? capDefinitions[id] : null;
    }
    function exchangeCap(index) {
        const result=UtilityCaps.takeOrSwap(capOrder,capInHand,index);
        capOrder=result.order;
        capInHand=result.held;
    }
    function operateCap(index) {
        if (capInHand) { exchangeCap(index); return; }
        const cap=capAt(index);
        if (!cap) return;
        previewOctave=UtilityCaps.octaveAfter(cap,previewOctave);
        lastCap=cap.label;
    }
    onVisibleChanged: if (!visible && capInHand) exchangeCap(capInHand.index)
    property bool sideLeverDown: false
    readonly property rect sideTabInput: Qt.rect(face.x + sideTab.x * face.scale, sideTab.y * face.scale,
        sideTab.width * face.scale, sideTab.height * face.scale)
    // The engraving is rotated -90°. Use its painted 22x60 rectangle,
    // not the nearby display or the entire utility-column width.
    readonly property rect nativeMoveGrip: Qt.rect(
        face.x + (instrumentNameplate.x + (instrumentNameplate.width - modelEtch.height) / 2) * face.scale,
        face.y + (instrumentNameplate.y + (instrumentNameplate.height - modelEtch.width) / 2) * face.scale,
        modelEtch.height * face.scale, modelEtch.width * face.scale)
    readonly property int whiteCount: 14
    readonly property real leverEnvelope: InstrumentShape.leverWidth - InstrumentShape.caseWidth
    readonly property real chassisExtension: (InstrumentShape.caseWidth - InstrumentShape.deckWidth
        + (mirroredLayout ? leverEnvelope : 0)) * face.scale
    readonly property real sideTabOverhang: (InstrumentShape.leverWidth - InstrumentShape.deckWidth) * face.scale
    readonly property var shell: material || Colors.shelfPlastic

    Item {
        id: face
        width: InstrumentShape.deckWidth; height: bed.height / Math.max(.001,scale)
        x: bed.mirroredLayout ? bed.leverEnvelope * scale : 0
        scale: bed.width / width
        transformOrigin: Item.TopLeft

        readonly property real extendedWidth: InstrumentShape.caseWidth
        readonly property real gridLeft: 18
        readonly property real gridTop: 14
        readonly property real cellWidth: 802/17
        readonly property real cellHeight: 46
        function gx(column) { return gridLeft + cellWidth*column; }
        function place(left, span) { return bed.mirroredLayout ? extendedWidth - left - span : left; }
        function gy(row) { return gridTop + cellHeight*row; }

        // One uninterrupted chamfered, brushed casting surrounds every tile.
        MediaDeckAnodizedFace {
            objectName: "mediaDeckKeyboardLowerChassisPlate"
            width: face.extendedWidth
            height: face.height
            cornerCut: InstrumentShape.corner
        }
        Canvas {
            objectName: "mediaDeckKeyboardTileGrid"
            x: face.place(face.gridLeft,width); y: face.gridTop
            width: face.cellWidth*17; height: face.cellHeight*6
            readonly property bool reflected: bed.mirroredLayout
            function grooveX(column) { return reflected ? width - column * face.cellWidth : column * face.cellWidth; }
            onReflectedChanged: requestPaint()
            readonly property color tilePigment: bed.shell.base
            readonly property color seamPigment: bed.shell.recess
            readonly property color bevelPigment: Qt.alpha(bed.shell.highlight, .30)
            readonly property color grooveReflection: Qt.alpha(bed.shell.highlight, .14)
            onTilePigmentChanged: requestPaint()
            onSeamPigmentChanged: requestPaint()
            onBevelPigmentChanged: requestPaint()
            onGrooveReflectionChanged: requestPaint()
            onPaint: {
                const ctx=getContext("2d");
                const w=face.cellWidth, h=face.cellHeight;
                ctx.reset();
                ctx.fillStyle=tilePigment;
                ctx.fillRect(0,0,width,height);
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
                function strokeGrooves(offset, ink, thickness) {
                    ctx.beginPath();
                    for (const r of rules) {
                        ctx.moveTo(grooveX(r[0]) + offset, r[1]*h + offset);
                        ctx.lineTo(grooveX(r[2]) + offset, r[3]*h + offset);
                    }
                    ctx.strokeStyle=ink;
                    ctx.lineWidth=thickness;
                    ctx.stroke();
                }
                // Only the existing molded grooves get a reflected edge.
                // The cut remains shallower and finer than the case seam.
                strokeGrooves(.78, grooveReflection, 2.05);
                strokeGrooves(0, seamPigment, 2.05);

                // Cut the perimeter more deeply than the internal tile
                // lines. Both marks stay inside the existing plastic face.
                ctx.lineWidth=3.2;
                ctx.strokeRect(1.6,1.6,width-3.2,height-3.2);
                ctx.strokeStyle=bevelPigment;
                ctx.lineWidth=1.2;
                ctx.beginPath();
                ctx.moveTo(3.8,height-3.8);
                ctx.lineTo(width-3.8,height-3.8);
                ctx.lineTo(width-3.8,3.8);
                ctx.stroke();
            }
        }
        Item {
            x: face.place(face.gx(0)+12,width); y: face.gy(0)+8; width: face.cellWidth*2-24; height: face.cellHeight*2-16
            MoldedShoulder {
                objectName: "mediaDeckKeyboardSpeakerMold"
                anchors.centerIn: parent
                width: Math.max(0, Math.min(parent.width,parent.height)-5)
                height: width
                radius: width/2
            }
            Canvas {
                objectName: "mediaDeckKeyboardSpeakerPerforations"
                anchors.fill: parent; anchors.margins: 10
                readonly property real pitch: 5.35
                readonly property real hole: 2.0
                readonly property real fieldRadius: Math.max(0, Math.min(width,height)/2-hole-.95)
                readonly property int columns: Math.floor(width/pitch)
                readonly property int rows: Math.floor(height/pitch)
                function holeAt(row,col) {
                    const dx=(col-(columns-1)/2)*pitch, dy=(row-(rows-1)/2)*pitch;
                    return dx*dx + dy*dy <= fieldRadius*fieldRadius;
                }
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    const ctx=getContext("2d");
                    ctx.reset();
                    const startX=(width-(columns-1)*pitch)/2;
                    const startY=(height-(rows-1)*pitch)/2;
                    // Same punched highlights and dark holes as PX-7.
                    // Omitting outer centers makes a stepped circular field.
                    for(let row=0;row<rows;row++) {
                        for(let col=0;col<columns;col++) {
                            if (!holeAt(row,col)) continue;
                            const x=startX+col*pitch, y=startY+row*pitch;
                            ctx.beginPath();
                            ctx.arc(x,y+.38,hole+.32,0,Math.PI*2);
                            ctx.fillStyle="#77657f"; ctx.fill();
                            ctx.beginPath();
                            ctx.arc(x,y,hole,0,Math.PI*2);
                            ctx.fillStyle="#211429"; ctx.fill();
                            // The bottom lip catches light; the dark, open
                            // cavity below it keeps each perforation distinct.
                            ctx.beginPath();
                            ctx.arc(x,y+.12,hole-.30,0,Math.PI*2);
                            ctx.fillStyle="#0a050d"; ctx.fill();
                        }
                    }
                }
            }
        }
        Item {
            objectName: "mediaDeckKeyboardSpeakerCaps"
            x: face.place(face.gx(2),width); y: face.gy(0); width: face.cellWidth*2; height: face.cellHeight*2
            // Four physical preview caps share the speaker segment.
            Repeater {
                model: 4
                delegate: AuxiliaryCap {
                    required property int index
                    objectName: "mediaDeckKeyboardSpeakerCap" + index
                    slotIndex: index
                    x: (index % 2) * face.cellWidth + (face.cellWidth-width)/2
                    y: Math.floor(index / 2) * face.cellHeight + (face.cellHeight-height)/2
                    width: 31; height: 32
                    round: index % 2 === 0
                }
            }
        }
        Repeater {
            model: [Colors.cyan, Colors.omnitrix, Colors.white, Colors.orange]
            delegate: Dial {
                required property int index
                required property color modelData
                objectName: "mediaDeckKeyboardDial" + index
                x: face.place(face.gx(8+2*index),width); y: face.gy(0)+1
                width: face.cellWidth*2; height: face.cellHeight*2-2
                modeInk: modelData
            }
        }
        Item {
            id: readout
            objectName: "mediaDeckKeyboardScreen"
            x: face.place(face.gx(4)+1,width); y: face.gy(0)+1; width: face.cellWidth*4-2; height: face.cellHeight*2-2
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
            MediaDeckSidecarScreenGlass {
                anchors.fill: parent
                anchors.margins: 5
            }
            GohuText {
                x: 12; y: 13; width: parent.width - 24; elide: Text.ElideRight
                text: bed.capInHand ? bed.capDefinitions[bed.capInHand.id].label + " / IN HAND"
                    : bed.heldNote ? "NOTE  " + bed.heldNote : bed.lastCap ? "CAP / " + bed.lastCap
                    : bed.sequencerLayout ? "STEP KEYS / PREVIEW" : "KEYBED PREVIEW"
                font.pixelSize: 15
                color: bed.heldNote ? Colors.magenta : bed.cyan
            }
            GohuText {
                x: 12; y: parent.height-20
                width: parent.width - 24; elide: Text.ElideRight
                text: bed.capInHand ? "PICK A SOCKET / ESC CANCEL"
                    : "OCT " + (bed.previewOctave > 0 ? "+" : "") + bed.previewOctave + " / RIGHT-CLICK TO LIFT"
                font.pixelSize: 10
                color: "#a4a0ae"
            }
        }
        Repeater {
            model: 2
            delegate: AuxiliaryCap {
                required property int index
                objectName: "mediaDeckKeyboardRightColumn" + index
                slotIndex: 4+index
                x: face.place(face.gx(16)+(face.cellWidth-width)/2,width)
                y: face.gy(index)+(face.cellHeight-height)/2
                width: 33; height: 33
            }
        }

        Item {
            id: instrumentNameplate
            x: face.place(825,width); y: 207
            width: face.extendedWidth - 825 - 9
            height: 73
            ShelfEngravedText {
                id: modelEtch
                objectName: "mediaDeckKeyboardTitle"
                anchors.centerIn: parent
                width: 60; height: 22
                rotation: -90
                alignment: Text.AlignHCenter
                text: bed.modelMark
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
                slotIndex: 6+index
                x: face.place(face.gx(index)+(face.cellWidth-width)/2,width); y: face.gy(2)+(face.cellHeight-height)/2
                width: 34; height: 34
                round: index < 4
            }
        }
        Repeater {
            model: 9
            delegate: AuxiliaryCap {
                required property int index
                slotIndex: 23+index
                x: face.place(face.gx(index % 3)+(face.cellWidth-width)/2,width)
                y: face.gy(3+Math.floor(index/3))+(face.cellHeight-height)/2
                width: 34; height: 34
                round: index % 3 === 0
            }
        }

        Item {
            id: tiles
            x: face.place(face.gx(3),width); y: face.gy(3); width: 14*face.cellWidth; height: 3*face.cellHeight
            readonly property real pitch: width / bed.whiteCount
            // Starting on F gives a real 3–2–3–2 pattern across 14 white keys.
            function noteLabel(index, accidental) {
                return UtilityCaps.noteLabel(index,accidental,bed.previewOctave);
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
            x: face.place(face.extendedWidth - 2,width); y: 236
            width: bed.leverEnvelope + 2; height: 39
            transform: Scale { origin.x: sideTab.width/2; xScale: bed.mirroredLayout ? -1 : 1 }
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

    // Use the existing deck-key mold grain, with an inner cut contained
    // by the raised caps instead of stippling their white tile substrate.
    component KeyMoldGrain: PlasticGrain {
        objectName: "mediaDeckKeyboardMoldedGrain"
        strength: 0.11
        density: 0.075
        mottleStrength: 0.040
        clipPolygons: !circularClip && width > 6 && height > 6
            ? [[[3,0],[width-3,0],[width,3],[width,height-3],
                [width-3,height],[3,height],[0,height-3],[0,3]]] : []
    }

    component Dial: MediaDeckKeyboardDial {}

    // The apron begins in the same plastic as the tile. Its face rolls
    // up into the cap, with the dark cut confined to the actual contact.
    component MoldedShoulder: Rectangle {
        objectName: "mediaDeckKeyboardMoldedShoulder"
        readonly property color plastic: bed.shell.base
        property bool softRise: false
        antialiasing: true
        gradient: Gradient {
            GradientStop { position: 0; color: plastic }
            GradientStop { position: .18; color: Qt.tint(plastic, Qt.alpha(bed.shell.highlight, softRise ? .16 : .26)) }
            GradientStop { position: .40; color: Qt.lighter(plastic, softRise ? 1.23 : 1.34) }
            GradientStop { position: .70; color: Qt.lighter(plastic, softRise ? 1.11 : 1.16) }
            GradientStop { position: 1; color: plastic }
        }
    }

    // One local contact cast for the raised caps on both instruments.
    // Its shape never changes the hit area, and a pressed cap closes the gap.
    component CapContactCast: Item {
        id: cast
        required property Item targetCap
        required property bool depressed
        readonly property real offsetX: depressed ? .25 : 1.25
        readonly property real offsetY: depressed ? .35 : 2.0
        visible: !!targetCap && targetCap.visible
        x: targetCap.x + offsetX
        y: targetCap.y + offsetY
        width: targetCap.width
        height: targetCap.height
        // Two restrained feather steps and one crisp contact edge, each in
        // the cap local frame. No global shadow or surrounding dark plate.
        Rectangle {
            anchors.fill: parent
            anchors.margins: -1.5
            radius: cast.targetCap.radius + 1.5
            color: Qt.alpha(Colors.black, cast.depressed ? .06 : .13)
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: -.65
            radius: cast.targetCap.radius + .65
            color: Qt.alpha(Colors.black, cast.depressed ? .10 : .22)
        }
        Rectangle {
            anchors.fill: parent
            radius: cast.targetCap.radius
            color: Qt.alpha(Colors.black, cast.depressed ? .52 : .76)
        }
    }

    component AuxiliaryCap: Item {
        id: aux
        required property int slotIndex
        property bool round: false
        readonly property var cap: bed.capAt(slotIndex)
        readonly property bool compactFace: bed.sequencerLayout
        readonly property bool circularPaint: compactFace || round
        readonly property real paintedDiameter: Math.min(width,height)
        readonly property real pocketInset: circularPaint ? 4 : 3
        readonly property bool returning: bed.capInHand?.index === slotIndex
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: cap ? cap.label + " utility cap" : "Empty utility socket"
        Accessible.description: bed.capInHand ? "Place the cap in this socket" : "Right-click to lift cap"
        Accessible.onPressAction: bed.operateCap(slotIndex)
        Keys.onSpacePressed: bed.operateCap(slotIndex)
        Keys.onReturnPressed: bed.operateCap(slotIndex)
        Keys.onPressed: event => {
            if (event.key===Qt.Key_Menu) bed.exchangeCap(slotIndex);
            else if (event.key===Qt.Key_Escape && bed.capInHand) bed.exchangeCap(bed.capInHand.index);
            else return;
            event.accepted=true;
        }
        MoldedShoulder {
            objectName: "mediaDeckUtilityShoulder_" + aux.slotIndex
            width: aux.compactFace ? aux.paintedDiameter : aux.width
            height: aux.compactFace ? aux.paintedDiameter : aux.height
            anchors.centerIn: parent
            radius: aux.circularPaint ? width / 2 : 8
            softRise: true
        }
        Rectangle {
            id: capPocket
            objectName: "mediaDeckUtilitySocket_" + aux.slotIndex
            width: (aux.compactFace ? aux.paintedDiameter : aux.width) - 2 * aux.pocketInset
            height: (aux.compactFace ? aux.paintedDiameter : aux.height) - 2 * aux.pocketInset
            anchors.centerIn: parent
            radius: Math.min(width,height) / 2
            border.color: aux.returning ? bed.cyan : "transparent"
            // A narrow pocket, not an outer drop shadow. Leave a slightly
            // wider strip below the cap so the near-flush top has height.
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.tint(bed.shell.base,Qt.alpha(bed.shell.recess,.40)) }
                GradientStop { position: .62; color: Qt.tint(bed.shell.base,Qt.alpha(bed.shell.recess,.70)) }
                GradientStop { position: 1; color: Qt.darker(bed.shell.recess,1.38) }
            }
        }
        CapContactCast {
            objectName: "mediaDeckUtilityContactCast_" + aux.slotIndex
            targetCap: capTop
            depressed: capMouse.pressed
        }
        Rectangle {
            id: capTop
            objectName: "mediaDeckUtilityCapFace_" + aux.slotIndex
            readonly property real faceDiameter: Math.min(capPocket.width - 1.7, capPocket.height - 2.4)
            width: aux.compactFace ? faceDiameter : capPocket.width - 1.7
            height: aux.compactFace ? faceDiameter : capPocket.height - 2.4
            x: capPocket.x + (capPocket.width - width) / 2
            y: capPocket.y + .65 + (capMouse.pressed ? .65 : 0)
            visible: !!aux.cap
            radius: Math.min(width,height) / 2
            border.color: capMouse.pressed || aux.activeFocus ? bed.cyan
                : aux.compactFace ? "#69646f" : Qt.tint(bed.shell.edge,Qt.alpha(bed.shell.recess,.30))
            gradient: Gradient {
                GradientStop { position: 0; color: aux.compactFace
                    ? (aux.cap?.family === "mode" ? "#625e6a" : "#504d57")
                    : Qt.tint(bed.shell.base, Qt.alpha(bed.shell.highlight, .39)) }
                GradientStop { position: 1; color: aux.compactFace ? "#24222a" : Qt.darker(bed.shell.base, 1.17) }
            }
            KeyMoldGrain {
                anchors.fill: parent; anchors.margins: 2
                circularClip: aux.circularPaint
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                // Light catches the cap edge before it reaches the pocket.
                y: 1.25; width: capTop.width * .50; height: 1.25; radius: height/2
                color: Qt.alpha(bed.shell.highlight, capMouse.pressed ? .36 : .68)
            }
            GohuText {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: aux.cap?.label ?? ""
                font.pixelSize: text.length>4 ? 7 : text.length>3 ? 8 : 10
                color: aux.cap?.label === "REC" ? "#ff8e9c"
                    : aux.cap?.family === "mode" ? bed.cyan : "#ede7f0"
            }
        }
        MouseArea {
            id: capMouse
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: bed.capInHand ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: mouse => {
                aux.forceActiveFocus(Qt.MouseFocusReason);
                if (mouse.button===Qt.RightButton) bed.exchangeCap(aux.slotIndex);
                else bed.operateCap(aux.slotIndex);
            }
        }
    }

    component KeyCap: DeckButton {
        id: key
        required property string label
        required property bool accidental
        property bool stamped: false
        readonly property bool held: pressed
        readonly property bool compactPad: bed.sequencerLayout && !accidental
        readonly property real padDiameter: Math.min(34, width - 10, height - 10)
        readonly property real keyTravel: 4
        objectName: "mediaDeckKeyboardKey " + label
        accessibleLabel: label + (bed.sequencerLayout ? " note pad, visual preview" : " piano key, visual preview")
        onHeldChanged: {
            if (held) bed.heldNote = label;
            else if (bed.heldNote === label) bed.heldNote = "";
        }
        alternateFace: Component {
            Item {
                anchors.fill: parent
                MoldedShoulder {
                    // Naturals rise from their tile. On accidentals the
                    // same plastic rises around the smaller dark insert.
                    width: key.accidental ? 32 : key.compactPad ? key.padDiameter + 6 : parent.width - 4
                    height: key.accidental || key.compactPad ? width : parent.height - 4
                    anchors.centerIn: parent
                    radius: key.accidental || key.compactPad ? width/2 : 14
                    softRise: true
                }
                Rectangle {
                    objectName: "mediaDeckKeyboardNoteCollar"
                    width: key.accidental ? 25 : key.compactPad ? key.padDiameter + 3 : parent.width - 6
                    height: key.accidental || key.compactPad ? width : parent.height - 6
                    radius: key.accidental || key.compactPad ? width / 2 : 11
                    anchors.centerIn: parent
                    visible: key.accidental || key.compactPad
                    color: Qt.darker(bed.shell.recess,1.15)
                    border.color: Qt.alpha(bed.shell.edge,.68)
                    border.width: 1
                }
                CapContactCast {
                    objectName: "mediaDeckNoteContactCast"
                    targetCap: cap
                    depressed: key.held
                }
                Rectangle {
                    id: cap
                    objectName: "mediaDeckKeyboardNoteCap"
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: (key.accidental ? 3 : key.compactPad ? (parent.height-height)/2-1 : 5)
                        + (key.held ? (key.compactPad ? 1.5 : key.keyTravel) : 0)
                    width: key.accidental ? 20 : key.compactPad ? key.padDiameter : parent.width - 12
                    height: key.accidental || key.compactPad ? width : parent.height - 15
                    radius: key.accidental || key.compactPad ? width / 2 : 13
                    border.width: 1
                    border.color: key.held ? Colors.magenta : key.hovered ? Colors.orange
                        : key.accidental ? Qt.alpha(bed.shell.highlight,.39) : Qt.alpha(bed.shell.edge,.40)
                    readonly property color pigment: key.accidental
                        ? Qt.tint(bed.shell.recess,Qt.alpha(Colors.magenta,.38))
                        : bed.shell.base
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.tint(cap.pigment,Qt.alpha(bed.shell.highlight,.35)) }
                        GradientStop { position: .35; color: cap.pigment }
                        GradientStop { position: .77; color: cap.pigment }
                        GradientStop { position: 1; color: Qt.darker(cap.pigment,1.17) }
                    }
                    KeyMoldGrain {
                        anchors.fill: parent; anchors.margins: key.accidental ? 1 : 3
                        circularClip: key.accidental || key.compactPad
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: key.accidental ? 1.75 : 2.25; width: parent.width * .54; height: 1.2
                        radius: height/2
                        color: Qt.alpha(bed.shell.highlight,key.accidental ? .42 : .54)
                        visible: !key.held
                    }
                    GohuText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: key.compactPad ? (parent.height-height)/2 : parent.height-height-7
                        visible: key.stamped || key.compactPad
                        text: key.label
                        color: key.held ? Colors.black : Colors.white
                        font.pixelSize: key.compactPad ? 9 : 11
                    }
                    Behavior on y { NumberAnimation { duration: 62; easing.type: Easing.OutCubic } }
                }
            }
        }
    }
}
