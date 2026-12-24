import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckPortableMediaPolicy.js" as PortableWork
import "../components/MediaFormatArtwork.js" as MediaFormats
import "MediaDeckOpticalDropGeometry.js" as DiscGeometry
import "MediaDeckLooseDiscWheel.js" as DiscWheel

// One passive, session-only desktop object. The source is only a reference:
// no FileView, playback action, file operation, or export is attached to it.
PanelWindow {
    id: layer
    objectName: "mediaDeckEjectedTakeDisc"
    property var disc: null
    property real looseFaceAngle: 0
    onDiscChanged: {
        looseFaceAngle=DiscWheel.angleOf(disc);
    }
    property bool desktopSaveEnabled: false
    property bool desktopSaveHeld: false
    readonly property bool desktopSaveIdle: !!disc && pilePickable && !inDiscTransfer
        && !discGrip.pressed && !liftGrip.pressed && !discSlide.running && !discFall.running
    signal desktopSaveRequested(var exact)
    property var output: null
    property var parkedOutput: null
    // Arm only the actual seated face. Keeping this Wayland surface for both
    // poses avoids losing the implicit grab at the ownership handoff.
    property var mounted: null // {ticket, rect} in actual output coordinates
    property var mountedWheel: null
    property string mountedGripName: "Pull the seated Optical disc off the spindle"
    property rect mountedCutout: Qt.rect(0,0,0,0) // native controls above a seated disc only
    property var mountedOccluders: []
    property var liftRequested: null
    property var heldMount: null
    property point liftDown
    property point liftPointer
    property bool liftSent: false
    readonly property var mountGrip: heldMount ?? (!disc ? mounted : null)
    screen: disc ? parkedOutput : (mountGrip ? output : null)
    visible: (!!disc && !!parkedOutput) || (!!mountGrip && !!output)
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    focusable: false
    exclusionMode: ExclusionMode.Ignore
    // A deck can remap above an older Overlay surface. Only the deck's
    // quiet ordering pass may briefly cycle this surface through Top.
    property bool portableOrderPulse: false
    property bool workingMode:true
    readonly property bool raisedForWork: looseLayerState.raisedForWork
    property QtObject looseLayerState: MediaDeckPortableLayerState {
        eligible: !!layer.disc
        workingMode: layer.workingMode
        grabActive: layer.portableGrabActive
        orderPulse: layer.portableOrderPulse
    }
    readonly property bool portableGrabActive: discGrip.pressed || liftGrip.pressed || inDiscTransfer
    readonly property bool portableOrderEligible: visible && !!disc && !mountGrip
        && workingMode && raisedForWork
    readonly property string portableLayer: looseLayerState.layer
    WlrLayershell.layer: portableLayer==="top" ? WlrLayer.Top
        : portableLayer==="overlay" ? WlrLayer.Overlay : WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    property string ejectPile: ""
    property point ejectPileMouth
    property bool pilePickable: true
    property bool inDiscTransfer: false
    property point discGrabOffset
    property real downwardMouthY: 0
    property real upwardMouthY: 0
    readonly property bool empty: !disc && !discGrip.pressed && !inDiscTransfer
    readonly property rect parkedRect: !disc ? Qt.rect(0,0,0,0)
        : Qt.rect(discSlide.running ? discSlide.to : token.x,
            discFall.running ? discFall.to : token.y,token.width,token.height)
    readonly property rect looseInputRect: visible && disc && pilePickable && !inDiscTransfer
        && !liftGrip.pressed ? Qt.rect(token.x,token.y,token.width,token.height) : Qt.rect(0,0,0,0)
    readonly property var discBands: [[.025,.16],[.16,.31],[.31,.5],[.5,.69],[.69,.84],[.84,.975]]
    function discBandRect(face, top, bottom, floorY) {
        const inner=Math.max(Math.abs(top-.5),Math.abs(bottom-.5));
        const half=Math.sqrt(Math.max(0,.25-inner*inner));
        const y=Math.max(Math.ceil(face.y+face.height*top),floorY);
        return Qt.rect(Math.ceil(face.x+face.width*(.5-half)),y,Math.floor(face.width*2*half),
            Math.max(0,Math.ceil(face.y+face.height*bottom)+1-y));
    }
    function planFall(exitPoint,d, pileCenter = null) {
        if (!output || !exitPoint || ![exitPoint.x,exitPoint.y,d].every(Number.isFinite)
                || d < 32 || d > output.width-16 || d > output.height-16) return null;
        const x=Math.round(Math.max(4,Math.min(output.width-d-4,exitPoint.x-d/2)));
        const baseY=Math.max(4,Math.min(output.height-d-4,Math.round(exitPoint.y+2)));
        const space=Math.max(0,output.height-baseY-4);
        const y=Math.min(output.height-d-4,baseY+Math.min(22,(space-d)*.7));
        if (pileCenter) {
            // Place every diameter around the first disc's center. Reject
            // a destination that cannot preserve that center and clearance.
            const left=pileCenter.x-d/2, top=pileCenter.y-d/2;
            if (![left,top].every(Number.isFinite) || left<4 || left+d>output.width-4
                    || top<exitPoint.y || top+d>output.height-4) return null;
            return {rect:Qt.rect(left,top,d,d),baseY};
        }
        return { rect:Qt.rect(x,y,d,d), baseY };
    }
    // Only the literal PX-7 lower muzzle uses this direct parking policy.
    // Other media and top-only Voice-O-Graph keep the original planner.
    function planRecorderFall(exitPoint,d,pileCenter = null) {
        const direct=planFall(exitPoint,d,pileCenter) ?? planFall(exitPoint,d);
        if (!direct || exitPoint.y<0 || exitPoint.y>output.height
                || exitPoint.x<0 || exitPoint.x>output.width) return null;
        // A pile can retain its vertical center but never steer a normal
        // lower-mouth fall sideways away from the exact exit axis.
        const x=Math.max(4,Math.min(output.width-d-4,exitPoint.x-d/2));
        const rect=Qt.rect(x,direct.rect.y,d,d);
        return {rect,baseY:direct.baseY,edge:rect.y<exitPoint.y};
    }
    property bool directRecorderEject: false
    readonly property bool recorderFallActive: directRecorderEject && discFall.running
    signal startLift(string ticket)
    signal liftParked()
    signal discMoved(var disc, point pointer)
    signal discReleased(var disc, point pointer)
    function retireExact(expected) {
        const same = !!expected && disc === expected;
        if (disc === expected) disc = null;
        inDiscTransfer = false;
        return same;
    }

    function launch(kind, ref, artwork, number, caption, exitPoint, requestedDiameter, identity = "", pileCenter = null) {
        if (!["take","mini-cdr","data-cdr","voice-o-graph"].includes(kind)
                || (kind === "take" && !/^file:\/\/\/[^?#\u0000-\u001f]+\.wav$/i.test(ref)))
            return false;
        return launchRecorderReceipt(Object.freeze({kind,ref:kind==="take" ? ref : "",
            artwork,number,caption,identity,diameter:requestedDiameter}),exitPoint,pileCenter);
    }

    function launchRecorderReceipt(receipt,exitPoint,pileCenter = null,direct = false) {
        if (!empty || !receipt || (direct && ["voice-o-graph","voice-o-graph-opus"].includes(receipt.kind))) return false;
        const d=receipt.diameter, plan=direct ? planRecorderFall(exitPoint,d,pileCenter)
            : planFall(exitPoint,d,pileCenter);
        if (!plan) return false;
        discFall.stop(); discSlide.stop(); edgeMouthReveal.stop();
        directRecorderEject=direct;
        parkedOutput=output;
        token.width=d;
        token.x=direct ? exitPoint.x-d/2 : plan.rect.x;
        // Voice-O-Graph is a broad, top-loaded blank. A regular PX-7
        // disc starts behind the case and only paints below the mouth
        // once it crosses the lip.
        const fromSocket=exitPoint.y>0 && (direct || plan.rect.y>=exitPoint.y)
            && !["voice-o-graph","voice-o-graph-opus"].includes(receipt.kind);
        downwardMouthY=fromSocket ? exitPoint.y : 0;
        token.y=fromSocket ? exitPoint.y-d : plan.baseY-Math.min(10,d*.12);
        disc=receipt;
        discFall.from=token.y;
        discFall.to=plan.rect.y;
        if (direct && Math.abs(token.x-plan.rect.x)>.01) {
            // Only a genuinely clipped output edge calls for lateral recovery.
            discSlide.from=token.x; discSlide.to=plan.rect.x; discSlide.start();
        }
        if (direct && plan.edge && fromSocket) {
            // When full emergence is impossible at the physical bottom,
            // reveal the reachable resting disc above the output boundary
            // continuously rather than popping the hidden remainder at end.
            edgeMouthReveal.from=exitPoint.y;
            edgeMouthReveal.to=plan.rect.y;
            edgeMouthReveal.start();
        }
        discFall.start();
        return true;
    }

    // Return a verified read-only source from its own mechanical intake.
    // Use the very same immutable receipt; never reissue file or stock IDs.
    function returnCartridgeDisc(receipt,exitPoint,diameter,emerge=false,pileCenter=null) {
        if (!empty || !receipt || !exitPoint) return false;
        const plan=planFall(exitPoint,diameter,pileCenter);
        if (!plan || plan.rect.y<exitPoint.y) return false;
        discFall.stop();
        discSlide.stop();
        parkedOutput=output;
        token.width=diameter;
        token.x=plan.rect.x;
        downwardMouthY=emerge ? exitPoint.y : 0;
        token.y=emerge ? exitPoint.y-diameter*.82 : exitPoint.y;
        disc=receipt;
        discFall.from=token.y;
        discFall.to=plan.rect.y;
        discFall.start();
        return true;
    }

    function launchUpward(receipt, mouth, finalPosition, diameter) {
        if (!empty || !output || !receipt || !mouth || !finalPosition || diameter < 32
                || ![mouth.y,finalPosition.x,finalPosition.y,diameter].every(Number.isFinite)
                || finalPosition.x<4 || finalPosition.y<4 || finalPosition.x+diameter>output.width-4
                || finalPosition.y+diameter>mouth.y) return false;
        discFall.stop(); discSlide.stop();
        parkedOutput=output;
        token.width=diameter; token.x=finalPosition.x;
        upwardMouthY=mouth.y;
        token.y=mouth.y-diameter*.13;
        disc=receipt;
        discFall.from=token.y;discFall.to=finalPosition.y;
        discFall.start();
        return true;
    }
    function launchOptical(receipt, position) {
        if (!empty || !receipt || !position?.output || !(["dvd", "library", "take"].includes(receipt.kind) || MediaFormats.isBlankDiscKind(receipt.kind)))
            return false;
        const output = position.output;
        const d = position.diameter, x = position.toX, y = position.y;
        if (![d, x, y, position.fromX].every(Number.isFinite)
                || d < 32 || x < 0 || y < 0 || x+d > output.width || y+d > output.height)
            return false;
        discFall.stop();
        discSlide.stop();
        parkedOutput = output;
        token.width = d;
        token.x = position.fromX;
        token.y = y;
        disc = receipt;
        discSlide.from = position.fromX;
        discSlide.to = x;
        discSlide.start();
        return true;
    }

    function resumeDesktopTake(receipt, position, exactOutput) {
        discFall.stop(); discSlide.stop();
        parkedOutput=Qt.binding(()=>Quickshell.screens.find(s=>PortableWork.sameOutput(s,exactOutput)) ?? null);
        token.width=receipt.diameter;
        token.x=position.x;
        token.y=position.y;
        disc=receipt;
    }

    function launchOpticalLift(receipt, position) {
        if (!empty || !receipt || !position?.output || position.output !== output)
            return false;
        const d = position.diameter;
        if (!Number.isFinite(d) || d < 32 || d > output.width || d > output.height)
            return false;
        discFall.stop();
        discSlide.stop();
        parkedOutput = output;
        token.width = d;
        moveLiftDisc();
        disc = receipt;
        return true;
    }
    function moveLiftDisc() {
        if (!output || !parkedOutput) return;
        token.x = Math.max(0,Math.min(output.width-token.width,
            liftPointer.x + liftRequested.rect.x - liftDown.x));
        token.y = Math.max(0,Math.min(output.height-token.height,
            liftPointer.y + liftRequested.rect.y - liftDown.y));
    }
    function resolveLift(receipt, position) {
        if (!liftRequested) return false;
        const placed = launchOpticalLift(receipt,position);
        if (!liftGrip.pressed) liftRequested = null;
        return placed;
    }
    function refuseLift() { if (!disc) liftRequested = null; }

    NumberAnimation {
        id: discSlide
        target: token; property: "x"; duration: layer.directRecorderEject ? 330 : 240
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: discFall
        target: token; property: "y"; duration: layer.directRecorderEject ? 330 : 195
        easing.type: layer.directRecorderEject ? Easing.OutQuad : Easing.OutCubic
        onFinished: {edgeMouthReveal.stop();layer.downwardMouthY=0;layer.upwardMouthY=0;layer.directRecorderEject=false}
    }
    NumberAnimation {
        id: edgeMouthReveal
        target: layer; property: "downwardMouthY"; duration:330
        easing.type:Easing.OutQuad
    }

    // A banded approximation of a circle keeps transparent corners and
    // everything else click-through, without reserving the screen.
    component DiscInputBand: Region {
        required property real topFraction
        required property real bottomFraction
        property bool forMount: false
        readonly property rect face: forMount ? (layer.mountGrip?.rect ?? Qt.rect(0,0,0,0))
            : Qt.rect(token.x,token.y,token.width,token.height)
        readonly property bool enabledForFace: layer.visible && (forMount ? !!layer.mountGrip
            : !!layer.disc && (layer.pilePickable || discGrip.pressed) && (!layer.inDiscTransfer || discGrip.pressed)
                && (layer.disc.kind!=="shelf-file" || layer.upwardMouthY<=0))
        readonly property rect band: layer.discBandRect(face,topFraction,bottomFraction,
            forMount ? 0 : Math.ceil(layer.downwardMouthY))
        x: band.x; y: band.y
        width: enabledForFace ? band.width : 0
        height: enabledForFace ? band.height : 0
        intersection: Intersection.Combine
    }
    // A newer transparent lift window must not grab through the visible
    // loose disc. Subtract the exact same input bands it offers itself.
    Instantiator {
        model: layer.mountGrip && !layer.disc && !liftGrip.pressed
            ? layer.mountedOccluders.length * layer.discBands.length : 0
        delegate: Region {
            required property int index
            readonly property int bandIndex: index % layer.discBands.length
            readonly property var peer: layer.mountedOccluders[Math.floor(index/layer.discBands.length)]
            readonly property rect band: peer ? layer.discBandRect(peer.looseInputRect,
                layer.discBands[bandIndex][0], layer.discBands[bandIndex][1],
                Math.ceil(peer.downwardMouthY)) : Qt.rect(0,0,0,0)
            x: band.x; y: band.y; width: band.width; height: band.height
            intersection: Intersection.Subtract
        }
        onObjectAdded: (index,object) => inputMask.regions.push(object)
        onObjectRemoved: (index,object) => {
            inputMask.regions=Array.from(inputMask.regions).filter(region => region!==object);
        }
    }
    mask: Region {
        id: inputMask
        DiscInputBand { topFraction: .025; bottomFraction: .16 }
        DiscInputBand { topFraction: .16; bottomFraction: .31 }
        DiscInputBand { topFraction: .31; bottomFraction: .5 }
        DiscInputBand { topFraction: .5; bottomFraction: .69 }
        DiscInputBand { topFraction: .69; bottomFraction: .84 }
        DiscInputBand { topFraction: .84; bottomFraction: .975 }
        DiscInputBand { forMount: true; topFraction: .025; bottomFraction: .16 }
        DiscInputBand { forMount: true; topFraction: .16; bottomFraction: .31 }
        DiscInputBand { forMount: true; topFraction: .31; bottomFraction: .5 }
        DiscInputBand { forMount: true; topFraction: .5; bottomFraction: .69 }
        DiscInputBand { forMount: true; topFraction: .69; bottomFraction: .84 }
        DiscInputBand { forMount: true; topFraction: .84; bottomFraction: .975 }
        Region {
            x: layer.mountedCutout.x; y: layer.mountedCutout.y
            width: layer.mountGrip && !layer.disc && !liftGrip.pressed ? layer.mountedCutout.width : 0
            height: layer.mountedCutout.height
            intersection: Intersection.Subtract
        }
    }

    MouseArea {
        id: liftGrip
        readonly property rect area: layer.mountGrip?.rect ?? Qt.rect(0,0,0,0)
        x: area.x; y: area.y; width: area.width; height: area.height
        z: 1
        enabled: !!layer.mountGrip
        acceptedButtons: Qt.LeftButton
        preventStealing: true
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        Accessible.name: layer.mountedGripName
        function pointer(mouse) { return mapToItem(layer.contentItem,mouse.x,mouse.y); }
        onWheel: event => {
            const exact=layer.mounted;
            const p=pointer(event);
            const r=exact?.rect;
            event.accepted = !pressed && !!r && !layer.disc && !!layer.mountedWheel
                && Math.hypot(p.x-r.x-r.width/2,p.y-r.y-r.height/2)<=Math.min(r.width,r.height)/2
                && layer.mountedWheel(exact,event) === true;
        }
        onPressed: mouse => {
            layer.heldMount = layer.mounted;
            layer.liftDown = layer.liftPointer = pointer(mouse);
            layer.liftSent = false;
        }
        onPositionChanged: mouse => {
            if (!pressed || !layer.heldMount) return;
            layer.liftPointer = pointer(mouse);
            const dx = layer.liftPointer.x-layer.liftDown.x, dy = layer.liftPointer.y-layer.liftDown.y;
            const limit = Math.max(9,Qt.styleHints?.startDragDistance ?? 9);
            if (!layer.liftSent && dx*dx + dy*dy >= limit*limit) {
                layer.liftSent = true;
                layer.liftRequested = layer.heldMount;
                layer.startLift(layer.heldMount.ticket);
            }
            if (layer.disc && layer.liftRequested) layer.moveLiftDisc();
        }
        onReleased: mouse => {
            layer.liftPointer = pointer(mouse);
            if (layer.disc && layer.liftRequested) {
                layer.moveLiftDisc();
                layer.liftRequested = null;
            }
            // This first release parks the newly freed disc. Only a new grab
            // can reinsert it; a near-spindle release cannot immediately undo it.
            layer.heldMount = null;
            if (layer.disc) layer.liftParked();
        }
        onCanceled: {
            if (layer.disc) layer.liftRequested = null;
            layer.heldMount = null;
            if (layer.disc) layer.liftParked();
        }
    }

    Item {
        id: token
        objectName: "mediaDeckDesktopTakeToken"
        width: 0
        height: width
        opacity: !layer.disc || layer.inDiscTransfer ? 0 : 1
        Item {
            id: outletClip
            width: token.width
            y: Math.max(0, layer.downwardMouthY>0 ? layer.downwardMouthY-token.y : 0)
            height: Math.max(0,Math.min(token.height-y,layer.upwardMouthY>0 ? layer.upwardMouthY-token.y : token.height))
            clip: layer.downwardMouthY>0 || layer.upwardMouthY>0
            Item {
                width: token.width; height: token.height; y: -outletClip.y
                MediaDeckLooseMediaShadow {
                    anchors.fill: parent
                    visible: !!layer.disc && !layer.inDiscTransfer
                    elevation: discGrip.draggedDisc || !!layer.liftRequested || discFall.running ? .55 : 0
                }
                MediaDiscUndersideLip {
                    objectName: "mediaDeckDesktopTakeUnderside"
                    anchors.fill: parent
                    edgeColor: ["voice-o-graph","voice-o-graph-opus"].includes(layer.disc?.kind) ? "#221b26"
                        : layer.disc?.kind === "data-cdr" ? "#3f354a" : "#30383b"
                }
                // The mouth clip, rim shadow and top-level drag pose stay
                // fixed while the illustrated disc surface turns.
                Item {
                    anchors.fill: parent
                    transformOrigin: Item.Center
                    rotation: layer.looseFaceAngle
                    Image {
                        id: stockFace
                        objectName: visible ? "mediaDeckDesktopTakeArtwork" : ""
                        readonly property int printPixels: ["data-cdr","voice-o-graph","voice-o-graph-opus"].includes(layer.disc?.kind) ? 360 : 300
                        visible: !!layer.disc?.artwork && layer.disc?.kind !== "take"
                        anchors.fill: parent
                        source: layer.disc?.artwork ?? ""
                        fillMode: Image.PreserveAspectFit
                        // Use the same detailed SVG raster budgets as the PX-7 annulus.
                        // The raster stays fixed during the fall and pointer drag.
                        sourceSize: Qt.size(printPixels,printPixels)
                        smooth: true
                        mipmap: true
                    }
                    Loader {
                        readonly property var discMask: layer.disc?.kind === "library"
                            ? MediaFormats.discCoverMask(MediaFormats.formatFor(layer.disc.name),true) : null
                        readonly property string coverPng: layer.disc?.coverPng ?? ""
                        id: stockCover
                        active: stockFace.visible && stockFace.status === Image.Ready && !!discMask
                            && !!MediaFormats.coverPngUrl(coverPng)
                        anchors.centerIn: stockFace
                        width: stockFace.paintedWidth
                        height: stockFace.paintedHeight
                        sourceComponent: MediaDiscCoverPrint {
                            discMask: stockCover.discMask
                            coverPng: stockCover.coverPng
                        }
                    }
                    Rectangle {
                        objectName:"mediaDeckPassiveFileCarrier"
                        anchors.fill:parent
                        anchors.margins:3
                        visible:layer.disc?.kind==="shelf-file" && (!layer.disc.artwork || stockFace.status===Image.Error)
                        radius:width/2
                        color:"#26333a"
                        border.width:2
                        border.color:"#a5bbc2"
                        Rectangle {
                            anchors.centerIn:parent
                            width:parent.width*.8
                            height:parent.height*.54
                            radius:4
                            color:"#1a252a"
                            border.color:"#5c7179"
                        }
                        Text {
                            anchors.horizontalCenter:parent.horizontalCenter
                            y:parent.height*.31
                            width:parent.width*.69
                            horizontalAlignment:Text.AlignHCenter
                            textFormat:Text.PlainText
                            elide:Text.ElideRight
                            color:"#ecf4f5"
                            font.pixelSize:Math.max(8,parent.width*.095)
                            text:layer.disc?.name ?? ""
                        }
                        Text {
                            anchors.horizontalCenter:parent.horizontalCenter
                            y:parent.height*.54
                            textFormat:Text.PlainText
                            color:"#8fd5dd"
                            font.pixelSize:Math.max(7,parent.width*.075)
                            text:layer.disc?.extension ? "."+layer.disc.extension.toUpperCase().slice(0,12) : "FILE DATA"
                        }
                    }
                    MediaFormatIcon {
                        anchors.fill: parent
                        visible: !!layer.disc?.name && !layer.disc?.artwork && layer.disc.kind!=="shelf-file"
                        detailed: true
                        fileName: layer.disc?.name ?? ""
                        fileSizeBytes: layer.disc?.fileSizeBytes ?? -1
                        coverPng: layer.disc?.coverPng ?? ""
                    }
                    MediaDeckRecordedDiscFace {
                        anchors.fill: parent
                        visible: layer.disc?.kind === "take"
                        disc: visible ? layer.disc : null
                        pictureName: visible ? "mediaDeckDesktopTakeArtwork" : ""
                        printName: visible ? "mediaDeckDesktopTakePrint" : ""
                    }
                }
            }
        }
        HoverHandler { id: saveHover }
        MediaDeckDesktopSaveKey {
            anchors.horizontalCenter:parent.horizontalCenter
            y:parent.height*.68
            z:2
            pending:layer.desktopSaveHeld
            visible:(layer.desktopSaveEnabled || pending) && (saveHover.hovered || pending)
                && !!layer.disc && !layer.inDiscTransfer && !discGrip.pressed
                && !discSlide.running && !discFall.running && parent.width>=64
            onRequested: if (layer.desktopSaveEnabled && layer.desktopSaveIdle && !pending)
                layer.desktopSaveRequested(layer.disc)
        }
        MouseArea {
            id: discGrip
            enabled: !layer.desktopSaveHeld && (layer.pilePickable || pressed) && (layer.disc?.kind!=="shelf-file" || layer.upwardMouthY<=0)
            property bool draggedDisc: false
            property point pressPoint
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            // One projection controls both visible position and drop admission.
            // MouseArea.drag.target adds a threshold-dependent smoothing offset,
            // which makes the painted hole disagree with the calibrated grab.
            preventStealing: true
            function moveDisc(point) {
                const center=DiscGeometry.carriedCenter(point,layer.discGrabOffset,
                    Qt.rect(0,0,token.width,token.height),layer.parkedOutput);
                if (!center) return;
                token.x=center.x-token.width/2;
                token.y=center.y-token.height/2;
            }
            hoverEnabled: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            Accessible.name: layer.disc?.caption || "Ejected recording disc"
            onWheel: wheel => {
                const receipt=layer.disc;
                const amount=DiscWheel.delta(wheel.pixelDelta.y,wheel.angleDelta.y);
                wheel.accepted=layer.desktopSaveIdle && !wheel.buttons && DiscWheel.round(receipt)
                    && !(receipt.kind==="shelf-file" && layer.upwardMouthY>0)
                    && DiscWheel.faceHit(wheel.x,wheel.y,width,height) && amount!==0;
                if (wheel.accepted)
                    layer.looseFaceAngle=DiscWheel.turn(receipt,amount);
            }
            onPressed: mouse => {
                discFall.stop(); discSlide.stop(); edgeMouthReveal.stop();
                layer.directRecorderEject=false;layer.downwardMouthY=0;layer.upwardMouthY=0;
                if (mouse.button === Qt.LeftButton) {
                    pressPoint=mapToItem(layer.contentItem,mouse.x,mouse.y);
                    layer.discGrabOffset=Qt.point(mouse.x,mouse.y);
                    draggedDisc=false;
                }
            }
            onPositionChanged: mouse => {
                if (!(pressedButtons & Qt.LeftButton)) return;
                const point=mapToItem(layer.contentItem,mouse.x,mouse.y);
                const limit=Math.max(9,Qt.styleHints?.startDragDistance ?? 9);
                draggedDisc=draggedDisc || Math.hypot(point.x-pressPoint.x,point.y-pressPoint.y)>=limit;
                if (draggedDisc) {
                    moveDisc(point);
                    layer.ejectPile="";
                    layer.discMoved(layer.disc,point);
                }
            }
            onReleased: mouse => {
                if (mouse.button !== Qt.LeftButton) return;
                if (draggedDisc) {
                    const point=mapToItem(layer.contentItem,mouse.x,mouse.y);
                    moveDisc(point);
                    layer.discReleased(layer.disc,point);
                }
                draggedDisc=false;
            }
            onCanceled: {
                if (draggedDisc) layer.discReleased(layer.disc,Qt.point(-10000,-10000));
                draggedDisc=false;
            }
            onClicked: mouse => { if (mouse.button === Qt.RightButton) layer.disc = null; }
        }
    }
}
