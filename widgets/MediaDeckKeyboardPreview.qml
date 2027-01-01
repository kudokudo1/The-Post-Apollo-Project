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
    required property var capCustody
    readonly property string instrumentId: sequencerLayout ? "px2" : "px1"
    readonly property var capInHand: capCustody.held
    readonly property var carriedCap: capCustody.carried
    readonly property var dialInks: [Colors.cyan,Colors.omnitrix,Colors.white,Colors.orange]
    property int previewOctave: 0
    property string lastCap: ""
    property string heldNoteReceipt: ""
    property var tileRegistry: ({})
    function registerTile(index,tile) { const next=Object.assign({},tileRegistry);next[index]=tile;tileRegistry=next; }
    function unregisterTile(index,tile) {
        if(tileRegistry[index]!==tile)return;
        const next=Object.assign({},tileRegistry);delete next[index];tileRegistry=next;
    }
    function tileAt(index) { return tileRegistry[index] ?? null; }
    function socketAtOutput(output,point,project) {
        let found=-1;
        for(const key of Object.keys(tileRegistry)) {
            const tile=tileRegistry[key], index=Number(key);
            if(!tile?.visible) continue;
            const a=project(instrumentId,tile,0,0), b=project(instrumentId,tile,tile.width,tile.height);
            if(a?.screen?.name!==output || b?.screen?.name!==output) continue;
            if(point.x<Math.min(a.point.x,b.point.x)||point.x>Math.max(a.point.x,b.point.x)
                    ||point.y<Math.min(a.point.y,b.point.y)||point.y>Math.max(a.point.y,b.point.y))continue;
            if(found>=0)return -2;
            found=index;
        }
        return found;
    }
    Component.onCompleted: capCustody.registerBed(bed)
    Component.onDestruction: capCustody?.unregisterBed(bed)
    function capAt(index) { return capCustody.capAt(instrumentId,index); }
    function canFit(index) { return capCustody.canFit(instrumentId,index); }
    function capLabel(cap) {
        return cap?.action==="note" ? UtilityCaps.noteLabel(cap.noteIndex,cap.accidental,previewOctave)
            : cap?.label ?? "";
    }
    function capEngraving(cap) { return cap?.engraving ?? capLabel(cap); }
    function capCompactInk(cap) { return cap?.origin==="px2" && cap.family!=="note" && cap.family!=="dial"; }
    function capLegendInk(cap) {
        return cap?.label==="REC" ? "#ff8e9c" : cap?.family==="mode" ? bed.cyan : Colors.white;
    }
    function exchangeCap(index) {
        return capCustody.exchange(instrumentId,index);
    }
    function operateCap(index) {
        if (capInHand) return exchangeCap(index);
        const cap=capAt(index);
        if (!cap || cap.action==="unrouted") return false;
        previewOctave=UtilityCaps.octaveAfter(cap,previewOctave);
        lastCap=capLabel(cap);
        return true;
    }
    function beginNote(index) {
        const cap=capAt(index);
        if (capInHand || cap?.action!=="note") return "";
        heldNoteReceipt=cap.id;
        heldNote=capLabel(cap);
        return cap.id;
    }
    function endNote(receipt) {
        if (receipt && heldNoteReceipt===receipt) { heldNote=""; heldNoteReceipt=""; }
    }
    Connections {
        target: bed.capCustody
        function onStateChanged() { bed.heldNote=""; bed.heldNoteReceipt=""; }
    }
    onVisibleChanged: if (!visible) { heldNote=""; heldNoteReceipt=""; }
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
                if (bed.sequencerLayout) {
                    // Neutral middle strip has no sockets yet; retain the
                    // full bottom natural row and separate grouped sharps.
                    rules.push([3,5,17,5]);
                    for(let c=4;c<17;c++) rules.push([c,5,c,6]);
                    for(const c of [4.5,5.5,7,8.5,10,11.5,12.5,14,15.5])
                        rules.push([c,4,c,5]);
                } else {
                    for(let c=4;c<17;c++) rules.push([c,4,c,6]);
                    for(const c of [4.5,5.5,7,8.5,10,11.5,12.5,14,15.5])
                        rules.push([c,3,c,4]);
                }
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
            model: 4
            delegate: Dial {
                required property int index
                slotIndex: 56+index
                objectName: "mediaDeckKeyboardDial" + index
                x: face.place(face.gx(8+2*index),width); y: face.gy(0)+1
                width: face.cellWidth*2; height: face.cellHeight*2-2
            }
        }
        Item {
            id: readout
            objectName: "mediaDeckKeyboardScreen"
            x: face.place(face.gx(4)+1,width); y: face.gy(0)+1; width: face.cellWidth*4-2; height: face.cellHeight*2-2
            Rectangle {
                anchors.fill: parent
                color: Colors.dark
            }
            MediaDeckScreenBevel {
                anchors.fill: parent
                housingPalette: bed.shell
                sceneLight: bed.lighting
                // Keep the exact existing keyboard glass aperture.
                inner: 5
            }
            MediaDeckSidecarScreenGlass {
                anchors.fill: parent
                anchors.margins: 5
            }
            GohuText {
                x: 12; y: 13; width: parent.width - 24; elide: Text.ElideRight
                text: bed.capInHand ? bed.capLabel(bed.carriedCap) + " / IN HAND"
                    : bed.heldNote ? "NOTE  " + bed.heldNote : bed.lastCap ? "CAP / " + bed.lastCap
                    : bed.sequencerLayout ? "STEP KEYS / PREVIEW" : "KEYBED PREVIEW"
                font.pixelSize: 15
                color: bed.heldNote ? Colors.magenta : bed.cyan
            }
            GohuText {
                x: 12; y: parent.height-20
                width: parent.width - 24; elide: Text.ElideRight
                text: bed.capInHand ? "FIT A MATCHING SOCKET / ESC CANCEL"
                    : "OCT " + (bed.previewOctave > 0 ? "+" : "") + bed.previewOctave + " / MIDDLE-CLICK TO LIFT"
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
            CredenzaEngravedText {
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
            MediaDeckEngravedStar {
                objectName:bed.sequencerLayout ? "mediaDeckPx2TitleStar" : "mediaDeckPx1TitleStar"
                anchors.horizontalCenter:parent.horizontalCenter
                // The vertical nameplate's text reads up; the blank rail
                // above it mirrors with the complete nameplate, not the glyph.
                y:-18
                width:14; height:14
                ink:bed.cyan
                recess:bed.shell.recess
                highlight:bed.shell.highlight
                luminousCut:true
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
                    x: index * parent.pitch + 2
                    y: (bed.sequencerLayout ? 2 : 1)*face.cellHeight+2
                    width: parent.pitch - 4
                    height: (bed.sequencerLayout ? 1 : 2)*face.cellHeight-4
                    slotIndex: 32+index
                    label: parent.noteLabel(index,false)
                    accidental: false
                    stamped: index % 7 === 4
                }
            }
            Repeater {
                model: [0,1,2,4,5,7,8,9,11,12]
                delegate: KeyCap {
                    required property int index
                    required property int modelData
                    slotIndex: 46+index
                    x: (modelData + 1) * parent.pitch - width / 2
                    y: (bed.sequencerLayout ? face.cellHeight : 0)+(face.cellHeight-height)/2
                    width: bed.sequencerLayout ? 34 : 30
                    height: bed.sequencerLayout ? 34 : 29
                    label: parent.noteLabel(modelData,true)
                    accidental: true
                }
            }
        }
        // Only the hovered receiving instrument paints the one held part.
        // This preview cannot take any input away from the actual sockets.
        HoverHandler { id: carryingHover }
        Rectangle {
            id: heldPartPreview
            objectName: "mediaDeckCarriedInstrumentCap"
            z: 90
            enabled: false
            visible: !!bed.carriedCap && !bed.capInHand?.pose && carryingHover.hovered
            width: bed.carriedCap?.fit==="key2" ? face.cellWidth-16
                : bed.carriedCap?.fit==="key-small" ? 20 : 30
            height: bed.carriedCap?.fit==="key2" ? face.cellHeight*2-19 : width
            radius: bed.carriedCap?.fit==="key2" ? 12 : width/2
            x: Math.max(0,Math.min(face.width-width,carryingHover.point.position.x+9))
            y: Math.max(0,Math.min(face.height-height,carryingHover.point.position.y+9))
            color: bed.carriedCap?.family==="dial" ? Qt.tint("#9c8da5",Qt.alpha(bed.dialInks[bed.carriedCap.inkIndex],.57))
                : bed.carriedCap?.fit==="key-small" && bed.carriedCap?.origin==="px1"
                    ? Qt.tint(bed.shell.recess,Qt.alpha(Colors.magenta,.38)) : bed.shell.base
            border.color: Colors.orange
            KeyMoldGrain { anchors.fill: parent; anchors.margins: 2; circularClip: bed.carriedCap?.fit!=="key2" }
            GohuText {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: bed.capEngraving(bed.carriedCap)
                font.pixelSize: Math.min(9,Math.max(6,parent.width/4))
                color: Colors.white
                elide: Text.ElideRight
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

    // All rotary lids share only shaft-fit custody. No dial currently has
    // a native routed action, including one moved from the other keyboard.
    component Dial: MediaDeckKeyboardDial {
        id: rotary
        required property int slotIndex
        chassisPalette: bed.shell
        readonly property var installedCap: bed.capAt(slotIndex)
        capInstalled: !!installedCap
        modeInk: installedCap ? bed.dialInks[installedCap.inkIndex] : Colors.white
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: installedCap ? bed.capLabel(installedCap)+" / visual dial only" : "Empty dial shaft"
        Accessible.description: bed.capInHand ? "Match a dial shaft to seat or swap" : "Middle-click to lift dial cap"
        Accessible.onPressAction: if (bed.capInHand) bed.exchangeCap(slotIndex)
        Keys.onMenuPressed: event => { if (!event.isAutoRepeat) bed.exchangeCap(slotIndex); }
        Keys.onEscapePressed: bed.capCustody.cancel()
        MouseArea {
            objectName: "mediaDeckDialCapInput_"+rotary.slotIndex
            anchors.centerIn: parent
            width: rotary.rimDiameter; height: width
            acceptedButtons: Qt.MiddleButton | Qt.RightButton | (bed.capInHand ? Qt.LeftButton : Qt.NoButton)
            cursorShape: bed.capInHand && !bed.canFit(rotary.slotIndex) ? Qt.ForbiddenCursor : Qt.PointingHandCursor
            property var pressedInventory: null
            onPressed: pressedInventory=bed.capCustody.state
            onClicked: {
                rotary.forceActiveFocus();
                if (pressedInventory===bed.capCustody.state) bed.exchangeCap(rotary.slotIndex);
            }
        }
    }

    // A bare fixed switch remains visible when its cap is in hand.
    component ExposedKeyswitch: Rectangle {
        objectName: "mediaDeckExposedKeyswitch"
        anchors.centerIn: parent
        width: 13; height: width; radius: 1.8
        border.color: "#244b3d"
        color: "#527967"
        Rectangle {
            anchors.centerIn: parent
            width: parent.width*.52; height: width*.72; radius: .6
            color: "#e2e6df"
        }
        Rectangle {
            anchors.centerIn: parent
            height: parent.width*.52; width: height*.72; radius: .6
            color: "#e2e6df"
        }
    }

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
        Component.onCompleted: bed.registerTile(slotIndex,aux)
        Component.onDestruction: bed.unregisterTile(slotIndex,aux)
        property bool round: false
        readonly property var cap: bed.capAt(slotIndex)
        readonly property bool compactFace: bed.sequencerLayout
        readonly property bool circularPaint: compactFace || round
        readonly property real paintedDiameter: Math.min(width,height)
        readonly property real pocketInset: circularPaint ? 4 : 3
        readonly property bool returning: bed.capInHand?.instrument === bed.instrumentId && bed.capInHand?.index === slotIndex
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: cap ? bed.capLabel(cap) + " preview cap" : "Empty one-cell switch"
        Accessible.description: bed.capInHand ? "Place a compatible cap in this socket" : "Middle-click to lift cap"
        Accessible.onPressAction: bed.operateCap(slotIndex)
        Keys.onSpacePressed: bed.operateCap(slotIndex)
        Keys.onReturnPressed: bed.operateCap(slotIndex)
        Keys.onPressed: event => {
            if (event.key===Qt.Key_Menu) bed.exchangeCap(slotIndex);
            else if (event.key===Qt.Key_Escape && bed.capInHand) bed.capCustody.cancel();
            else return;
            event.accepted=true;
        }
        MoldedShoulder {
            objectName: "mediaDeckUtilityShoulder_" + aux.slotIndex
            width: aux.compactFace ? aux.paintedDiameter : aux.width
            height: aux.compactFace ? aux.paintedDiameter : aux.height
            anchors.centerIn: parent
            radius: 6
            visible: !!aux.cap
            softRise: true
        }
        Rectangle {
            id: capPocket
            objectName: "mediaDeckUtilitySocket_" + aux.slotIndex
            width: (aux.compactFace ? aux.paintedDiameter : aux.width) - 2 * aux.pocketInset
            height: (aux.compactFace ? aux.paintedDiameter : aux.height) - 2 * aux.pocketInset
            anchors.centerIn: parent
            radius: Math.min(width,height) / 2
            visible: !!aux.cap
            border.color: aux.returning ? bed.cyan : "transparent"
            // A narrow pocket, not an outer drop shadow. Leave a slightly
            // wider strip below the cap so the near-flush top has height.
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.tint(bed.shell.base,Qt.alpha(bed.shell.recess,.40)) }
                GradientStop { position: .62; color: Qt.tint(bed.shell.base,Qt.alpha(bed.shell.recess,.70)) }
                GradientStop { position: 1; color: Qt.darker(bed.shell.recess,1.38) }
            }
        }
        Rectangle {
            objectName: "mediaDeckEmptyUtilityTileSocket_"+aux.slotIndex
            anchors.fill: parent; anchors.margins: 1.5
            radius: 5; color: bed.shell.recess
            border.color: aux.returning ? bed.cyan : bed.shell.edge
            visible: !aux.cap
        }
        ExposedKeyswitch { visible: !aux.cap }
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
                GradientStop { position: 1; color: bed.capCompactInk(aux.cap) ? "#24222a" : Qt.darker(bed.shell.base, 1.17) }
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
                text: bed.capEngraving(aux.cap)
                font.pixelSize: text.length>4 ? 7 : text.length>3 ? 8 : 10
                color: bed.capLegendInk(aux.cap)
            }
        }
        MouseArea {
            id: capMouse
            anchors.fill: parent
            objectName: "mediaDeckUtilityCapInput_"+aux.slotIndex
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            cursorShape: bed.capInHand && !bed.canFit(aux.slotIndex) ? Qt.ForbiddenCursor
                : bed.capInHand ? Qt.PointingHandCursor : Qt.ArrowCursor
            property var pressedInventory: null
            property string noteReceipt: ""
            onPressed: mouse => {
                pressedInventory=bed.capCustody.state;
                if (mouse.button===Qt.LeftButton && !bed.capInHand) noteReceipt=bed.beginNote(aux.slotIndex);
            }
            onReleased: { bed.endNote(noteReceipt); noteReceipt=""; }
            onCanceled: { bed.endNote(noteReceipt); noteReceipt=""; pressedInventory=null; }
            onClicked: mouse => {
                aux.forceActiveFocus(Qt.MouseFocusReason);
                if (pressedInventory!==bed.capCustody.state) return;
                if (mouse.button===Qt.MiddleButton || mouse.button===Qt.RightButton) bed.exchangeCap(aux.slotIndex);
                else bed.operateCap(aux.slotIndex);
            }
        }
    }

    component KeyCap: DeckButton {
        id: key
        required property int slotIndex
        Component.onCompleted: bed.registerTile(slotIndex,key)
        Component.onDestruction: bed.unregisterTile(slotIndex,key)
        required property string label
        required property bool accidental
        property bool stamped: false
        readonly property var installedCap: bed.capAt(slotIndex)
        readonly property string installedLabel: bed.capLabel(installedCap)
        readonly property bool noteAction: installedCap?.action==="note"
        property string noteReceipt: ""
        available: !!installedCap && !bed.capInHand
        pinActivation: true
        activationContext: installedCap
        onContextTriggered: bed.operateCap(slotIndex)
        readonly property bool held: pressed
        readonly property bool compactPad: bed.sequencerLayout
        readonly property bool legacyAccidental: accidental && !compactPad
        // The original PX-1 small part retains its pigment if swapped; the
        // PX-2 factory small part shares the dark circular pad material.
        readonly property bool pinkSmallPart: installedCap?.fit==="key-small" && installedCap?.origin==="px1"
        readonly property real padDiameter: Math.min(34, width - 10, height - 10)
        readonly property real keyTravel: 4
        objectName: "mediaDeckKeyboardKey " + label
        accessibleLabel: installedCap ? installedLabel + " / local preview cap" : "Empty note switch"
        Accessible.description: bed.capInHand ? "Place compatible cap" : "Middle-click to lift cap"
        Keys.onMenuPressed: event => { if (!event.isAutoRepeat) bed.exchangeCap(slotIndex); }
        Keys.onEscapePressed: bed.capCustody.cancel()
        onHeldChanged: {
            if (held) noteReceipt=bed.beginNote(slotIndex);
            else { bed.endNote(noteReceipt); noteReceipt=""; }
        }
        alternateFace: Component {
            Item {
                anchors.fill: parent
                MoldedShoulder {
                    // Naturals rise from their tile. On accidentals the
                    // same plastic rises around the smaller dark insert.
                    width: key.legacyAccidental ? 32 : key.compactPad ? key.padDiameter + 6 : parent.width - 4
                    height: key.legacyAccidental || key.compactPad ? width : parent.height - 4
                    anchors.centerIn: parent
                    radius: key.legacyAccidental || key.compactPad ? 5 : 10
                    visible: !!key.installedCap
                    softRise: true
                }
                Rectangle {
                    objectName: "mediaDeckKeyboardNoteCollar"
                    width: key.legacyAccidental ? 25 : key.compactPad ? key.padDiameter + 3 : parent.width - 6
                    height: key.legacyAccidental || key.compactPad ? width : parent.height - 6
                    radius: key.legacyAccidental || key.compactPad ? width / 2 : 11
                    anchors.centerIn: parent
                    visible: !!key.installedCap && (key.legacyAccidental || key.compactPad)
                    color: Qt.darker(bed.shell.recess,1.15)
                    border.color: Qt.alpha(bed.shell.edge,.68)
                    border.width: 1
                }
                Rectangle {
                    objectName: "mediaDeckEmptyNoteTileSocket_"+key.slotIndex
                    width: key.legacyAccidental ? 32 : key.compactPad ? key.padDiameter+6 : parent.width-4
                    height: key.legacyAccidental || key.compactPad ? width : parent.height-4
                    anchors.centerIn: parent; radius: 5
                    color: bed.shell.recess; border.color: bed.shell.edge
                    visible: !key.installedCap
                }
                ExposedKeyswitch { visible: !key.installedCap }
                CapContactCast {
                    objectName: "mediaDeckNoteContactCast"
                    targetCap: cap
                    depressed: key.held
                }
                Rectangle {
                    id: cap
                    objectName: "mediaDeckKeyboardNoteCap"
                    visible: !!key.installedCap
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: (key.legacyAccidental ? 3 : key.compactPad ? (parent.height-height)/2-1 : 5)
                        + (key.held ? (key.compactPad ? 1.5 : key.keyTravel) : 0)
                    width: key.legacyAccidental ? 20 : key.compactPad ? key.padDiameter : parent.width - 12
                    height: key.legacyAccidental || key.compactPad ? width : parent.height - 15
                    radius: key.legacyAccidental || key.compactPad ? width / 2 : 13
                    border.width: 1
                    border.color: key.held ? Colors.magenta : key.hovered ? Colors.orange
                        : key.legacyAccidental ? Qt.alpha(bed.shell.highlight,.39) : Qt.alpha(bed.shell.edge,.40)
                    readonly property color pigment: key.pinkSmallPart
                        ? Qt.tint(bed.shell.recess,Qt.alpha(Colors.magenta,.38))
                        : bed.capCompactInk(key.installedCap) ? (key.installedCap.family==="mode" ? "#625e6a" : "#504d57") : bed.shell.base
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.tint(cap.pigment,Qt.alpha(bed.shell.highlight,.35)) }
                        GradientStop { position: .35; color: cap.pigment }
                        GradientStop { position: .77; color: cap.pigment }
                        GradientStop { position: 1; color: Qt.darker(cap.pigment,1.17) }
                    }
                    KeyMoldGrain {
                        anchors.fill: parent; anchors.margins: key.legacyAccidental ? 1 : 3
                        circularClip: key.legacyAccidental || key.compactPad
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: key.legacyAccidental ? 1.75 : 2.25; width: parent.width * .54; height: 1.2
                        radius: height/2
                        color: Qt.alpha(bed.shell.highlight,key.legacyAccidental ? .42 : .54)
                        visible: !key.held
                    }
                    GohuText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: key.compactPad ? (parent.height-height)/2 : parent.height-height-7
                        visible: key.installedCap?.action!=="note" || !!key.installedCap?.engraving || key.installedCap?.stamped === true || key.compactPad
                        text: bed.capEngraving(key.installedCap)
                        color: key.held ? Colors.black : bed.capLegendInk(key.installedCap)
                        font.pixelSize: key.compactPad ? 9 : 11
                    }
                    Behavior on y { NumberAnimation { duration: 62; easing.type: Easing.OutCubic } }
                }
            }
        }
        MouseArea {
            objectName: "mediaDeckNoteCapInput_"+key.slotIndex
            anchors.fill: parent
            z: 2
            acceptedButtons: Qt.MiddleButton | Qt.RightButton | (bed.capInHand ? Qt.LeftButton : Qt.NoButton)
            cursorShape: bed.capInHand && !bed.canFit(key.slotIndex) ? Qt.ForbiddenCursor : Qt.PointingHandCursor
            property var pressedInventory: null
            onPressed: pressedInventory=bed.capCustody.state
            onClicked: {
                key.forceActiveFocus();
                if (pressedInventory===bed.capCustody.state) bed.exchangeCap(key.slotIndex);
            }
        }
    }
}
