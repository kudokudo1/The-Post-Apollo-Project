import QtQuick
import QtQuick.Effects
import "../components"
import "MediaDeckPx7OrbGeometry.js" as Orb
import "../components/MediaFormatArtwork.js" as MediaFormats
import "MediaDeckWrittenCdrPolicy.js" as Written

// Paint only: the recorder and cassette still own their exact media.
Item {
    id: globe
    objectName: "mediaDeckPx7MediaGlobe"
    required property real apertureRadius
    required property var orientation
    readonly property real centerCapRadius: fixedCap.projectedOuterRadius
    property var disc: null
    property var exchangeDisc: null
    property real exchangeProgress: 1
    property int exchangeDirection: 1
    property var backingDiscs: []
    property var cartridge: null
    property var cassette: null
    property bool cassetteTargetReady: false
    property bool cassetteTargetHover: false
    readonly property Item cassetteDropTarget: cassetteTargetReady && cassette ? cassetteFace : null
    property real discAngle: 0
    property string settledFace: ""
    property string discTitle: ""
    property string discHint: ""
    property color hintInkColor: glassInkColor
    property int trashFeedback: 0
    property string tapeTitle: ""
    property real glassInkSize: 9
    property color glassInkColor: Colors.cyan
    property var lastCapOrientation: null
    property real fixedCapPhase: 0
    onOrientationChanged: {
        if (lastCapOrientation)
            fixedCapPhase=Orb.advanceCapTwist(lastCapOrientation,orientation,fixedCapPhase)%(2*Math.PI);
        lastCapOrientation=orientation;
    }
    property Component microphoneMenu: null
    property bool microphoneMounted: false
    readonly property alias microphoneMenuItem: micMenuLoader.item
    property Component outputMenu: null
    property bool outputMounted: false
    readonly property alias outputMenuItem: outputMenuLoader.item
    // The chassis hub owns press timing; only this viewing-axis plunger travels.
    property real capPressPhase: 0
    readonly property real capFaceDepth: .833-.17*Math.max(-.10,Math.min(1,capPressPhase))
    property color capInk: "#8ea8bb"
    readonly property var front: Orb.shelfCamera(orientation,1,apertureRadius,.265)
    readonly property var stackLayers: {
        const discs=backingDiscs.concat(disc ? [disc] : []).filter(item=>item?.diameter>0);
        const depth=.105/Math.max(1,discs.length);
        let occluded=0;
        // Edge-on all real layers show. Print only faces that can
        // expose a rim at rest; this avoids repeatedly loading the same
        // hidden image when several recordings have equal diameters.
        return discs.map((_,i)=>{
            const k=discs.length-1-i, item=discs[k];
            const diameter=Math.min(item.diameter,apertureRadius*1.76);
            const printed=diameter>occluded+.25;
            occluded=Math.max(occluded,diameter);
            return {item, written:Written.metadata(item),diameter,depth,bottom:.16+k*depth,top:.16+(k+1)*depth,printed,front:k===discs.length-1 && !!disc};
        }).reverse();
    }
    readonly property real cartridgeScale: cartridge ? Math.min(1,apertureRadius*.87 /
        Math.hypot(cartridge.width*.5,cartridge.height*.5+cartridge.offset)) : 0
    // The painted front media owns its hit region. Backing rings are
    // illustrative stock or covered discs, not independent pointer targets.
    function topMediaHit(point) {
        const sx=point.x-width/2, sy=point.y-height/2;
        if (!Orb.containsGlobePoint(sx,sy,apertureRadius)) return false;
        if (cartridge) {
            const local=Orb.shelfLocalPoint(front,sx,sy);
            return !!local && Math.abs(local.x)<=cartridge.width*cartridgeScale/2
                && Math.abs(local.y-cartridge.offset*cartridgeScale)<=cartridge.height*cartridgeScale/2;
        }
        if (!disc) return false;
        const layer=stackLayers[stackLayers.length-1];
        if (!layer || layer.item!==disc) return false;
        const local=Orb.shelfLocalPoint(Orb.shelfCamera(orientation,1,apertureRadius,layer.top),sx,sy);
        return !!local && Math.hypot(local.x,local.y)<=layer.diameter/2;
    }
    readonly property var reverse: Orb.shelfCamera(orientation,-1,apertureRadius,.262)
    readonly property real cassetteWidth: apertureRadius*1.37
    readonly property real cassetteHeight: cassetteWidth*132.5/225.5
    readonly property real cassetteOffset: -apertureRadius*.245

    Item {
        id: apertureMask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        Rectangle {
            anchors.centerIn: parent
            width: globe.apertureRadius*2
            height: width
            radius: width/2
            antialiasing: true
            color: "white"
        }
    }
    Item {
        id: contents
        anchors.fill: parent
        // One circular composite contains both faces, both caps, and their
        // shadows and ink. Loose/ejected media is not a child of this item.
        // Software uses the Canvas clip and bounds each projected ink/glow
        // footprint, because its renderer does not implement MultiEffect.
        layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
        layer.effect: MultiEffect { maskEnabled:true; maskSource:apertureMask }

        component RotorCanvas: Canvas {
            id: rotorCanvas
            anchors.fill: parent
            onAvailableChanged: if (available) requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Connections {
                target: globe
                function onOrientationChanged() { rotorCanvas.requestPaint(); }
                function onApertureRadiusChanged() { rotorCanvas.requestPaint(); }
                function onStackLayersChanged() { rotorCanvas.requestPaint(); }
                function onCartridgeChanged() { rotorCanvas.requestPaint(); }
                function onCassetteChanged() { rotorCanvas.requestPaint(); }
                function onCapInkChanged() { rotorCanvas.requestPaint(); }
            }
            function start(c,r) {
                c.reset();
                if (r<5) return false;
                c.translate(width/2,height/2);
                c.beginPath(); c.arc(0,0,r,0,Math.PI*2); c.clip();
                return true;
            }
            function poly(c,points) {
                c.beginPath(); c.moveTo(points[0].x,points[0].y);
                for (let i=1;i<points.length;i++) c.lineTo(points[i].x,points[i].y);
                c.closePath();
            }
            function direction(a,b,c) {
                const x=b.x-a.x,y=b.y-a.y,z=b.z-a.z;
                const u=c.x-a.x,v=c.y-a.y,w=c.z-a.z;
                const n={x:y*w-z*v,y:z*u-x*w,z:x*v-y*u};
                const d=Math.hypot(n.x,n.y,n.z);
                if (d<.00001) return null;
                return {x:n.x/d,y:n.y/d,z:n.z/d};
            }
            // Profile stations are actual revolving sections: the pitch
            // reveals moving cross-sections, not duplicate shifted sprites.
            function ringMesh(faces, sign, shape, profile, palette, yOffset=0, orientation=globe.orientation) {
                const r=globe.apertureRadius, camera=Orb.viewFrame(orientation,r);
                const rings=profile.map(([scale,z])=>shape.map(([x,y])=>
                    Orb.viewVertex(camera,x*scale,(y*scale+yOffset)*sign,z*sign*r)));
                for (let j=1;j<rings.length;j++) for(let i=0;i<shape.length;i++) {
                    const k=(i+1)%shape.length;
                    const pts=[rings[j-1][i],rings[j-1][k],rings[j][k],rings[j][i]];
                    const n=direction(pts[0],pts[1],pts[2]) || direction(pts[0],pts[2],pts[3]);
                    if (!n || n.z<0) continue;
                    const light=Math.max(0,-.43*n.x-.58*n.y+.67*n.z);
                    const spec=Math.pow(light,13)*.17;
                    const rgb=palette[Math.min(j-1,palette.length-1)];
                    const ink=Qt.rgba(Math.min(1,rgb[0]*(.43+.66*light)+spec),
                        Math.min(1,rgb[1]*(.43+.66*light)+spec),
                        Math.min(1,rgb[2]*(.43+.66*light)+spec),1);
                    faces.push({pts,z:pts.reduce((sum,p)=>sum+p.z,0)/4,ink});
                }
            }
            function circle(radius, count=40) {
                return Array.from({length:count},(_,i)=>{
                    const a=i/count*Math.PI*2;
                    return [radius*Math.cos(a),radius*Math.sin(a)];
                });
            }
            function draw(c,faces) {
                faces.sort((a,b)=>a.z-b.z);
                for (const face of faces) {
                    poly(c,face.pts);c.fillStyle=face.ink;c.fill();
                    c.strokeStyle=face.ink;c.lineWidth=.46;c.stroke();
                }
            }
        }

        RotorCanvas {
            id: bodyPaint
            onPaint: {
                const c=getContext("2d"),r=globe.apertureRadius;
                if (!start(c,r)) return;
                const body=c.createRadialGradient(-r*.31,-r*.38,r*.026,0,0,r);
                body.addColorStop(0,"#59466c");
                body.addColorStop(.48,"#30253d");
                body.addColorStop(.76,"#22192b");
                body.addColorStop(.97,"#0f0817");
                body.addColorStop(1,"#32253b");
                c.beginPath();c.arc(0,0,r,0,Math.PI*2);c.fillStyle=body;c.fill();

                const faces=[];
                const lip=[[.34,.27,.43],[.26,.20,.36],[.21,.16,.29]];
                for (const sign of [-1,1]) {
                    // A narrow rounded structural shoulder. The underlying
                    // carrier no longer fills an opaque plane beneath each
                    // medium: the curved body and glass remain visible there.
                    ringMesh(faces,sign,circle(r*.912),[
                        [1,0],[.998,.021],[.989,.043],[.970,.057]
                    ],lip);
                }
                for (const discLayer of globe.stackLayers) {
                    const z=discLayer.bottom, d=discLayer.depth;
                    ringMesh(faces,1,circle(discLayer.diameter*.5,30),[
                        [.97,z],[1,z+d*.16],[1,z+d*.55],[.995,z+d*.81],[.97,discLayer.top],[0,discLayer.top]
                    ],[[.24,.25,.38],[.65,.73,.88],[.22,.26,.35],[.75,.82,.93],[.22,.24,.35]]);
                }
                if (globe.cartridge) {
                    const w=globe.cartridge.width*globe.cartridgeScale*.5;
                    const h=globe.cartridge.height*globe.cartridgeScale*.5,b=Math.min(w,h)*.12;
                    const shell=[[-w+b,-h],[w-b,-h],[w,-h+b],[w,h-b],[w-b,h],
                        [-w+b,h],[-w,h-b],[-w,-h+b]];
                    ringMesh(faces,1,shell,[[.95,.161],[1,.177],[1,.228],[.97,.265],[0,.265]],
                        [[.16,.14,.23],[.24,.26,.37],[.57,.56,.69],[.22,.21,.33]],
                        globe.cartridge.offset*globe.cartridgeScale);
                }
                if (globe.cassette) {
                    const w=globe.cassetteWidth/2,h=globe.cassetteHeight/2,b=r*.035;
                    const shell=[[-w+b,-h],[w-b,-h],[w,-h+b],[w,h-b],[w-b,h],
                        [-w+b,h],[-w,h-b],[-w,-h+b]];
                    ringMesh(faces,-1,shell,[
                        [.965,.16],[1,.176],[1,.233],[.975,.262],[0,.262]
                    ],[[.14,.11,.19],[.28,.21,.37],[.45,.35,.53],[.21,.16,.27]],globe.cassetteOffset);
                }
                draw(c,faces);
            }
        }

        component ArtPlane: Item {
            id: plane
            required property var pose
            anchors.fill: parent
            opacity: pose.alpha
            visible: opacity>0
            transform: Matrix4x4 {
                matrix: {
                    const p=plane.pose,cx=plane.width/2,cy=plane.height/2;
                    const ox=p.origin.x-p.x.x*cx-p.y.x*cy, oy=p.origin.y-p.x.y*cx-p.y.y*cy;
                    const oz=p.origin.z-p.x.z*cx-p.y.z*cy;
                    const dx=-p.x.z/p.focal,dy=-p.y.z/p.focal,d=1-oz/p.focal;
                    return Qt.matrix4x4(p.factor*p.x.x+cx*dx,p.factor*p.y.x+cx*dy,0,p.factor*ox+cx*d,
                        p.factor*p.x.y+cy*dx,p.factor*p.y.y+cy*dy,0,p.factor*oy+cy*d,
                        0,0,1,0, dx,dy,0,d);
                }
            }
        }
        Repeater {
            model: globe.stackLayers.filter(layer=>layer.printed)
            ArtPlane {
                required property var modelData
                pose: Orb.shelfCamera(globe.orientation,1,globe.apertureRadius,modelData.top)
                Image {
                    anchors.centerIn: parent
                    readonly property bool exchanging: parent.modelData.front && !!globe.exchangeDisc
                    anchors.horizontalCenterOffset: exchanging ? globe.exchangeDirection*width*.16*(1-globe.exchangeProgress) : 0
                    scale: exchanging ? .76+.24*globe.exchangeProgress : 1
                    opacity: exchanging ? globe.exchangeProgress : 1
                    width: parent.modelData.diameter*.967
                    height: width
                    readonly property var written:parent.modelData.written
                    source:written ? Qt.resolvedUrl("../assets/media/"+written.art) : parent.modelData.item.artwork ?? ""
                    objectName: parent.modelData.front ? "mediaDeckPx7GlobeFrontArtwork" : "mediaDeckPx7GlobeBackingArtwork"
                    rotation: parent.modelData.front ? globe.discAngle : 0
                    sourceSize: Qt.size(420,420)
                    mipmap: true
                    fillMode:Image.PreserveAspectFit
                    Loader {
                        id:writtenFrontPrint
                        objectName:"mediaDeckPx7GlobeWrittenPrint"
                        active:!!parent.written && parent.status===Image.Ready && parent.paintedWidth>=55
                        anchors.centerIn:parent;width:parent.paintedWidth;height:parent.paintedHeight
                        readonly property var written:parent.written
                        sourceComponent:MediaFormatGalleryPrint {
                            printWindows:writtenFrontPrint.written.windows
                            fileName:writtenFrontPrint.written.name
                            fileSizeBytes:writtenFrontPrint.written.bytes
                        }
                    }
                    Text {
                        visible: parent.parent.modelData.item.number>0
                        anchors.horizontalCenter: parent.horizontalCenter
                        y:parent.height*.75
                        text:MediaFormats.takePrintLabel(parent.parent.modelData.item.number)
                        color:"#303d3d";font.family:"serif";font.italic:true
                        font.pixelSize:Math.max(7,parent.width*.089)
                    }
                }
            }
        }
        ArtPlane {
            visible: !!globe.exchangeDisc && globe.exchangeProgress<1 && opacity>0
            pose: globe.front
            Image {
                objectName:"mediaDeckPx7GlobeOutgoingArtwork"
                anchors.centerIn: parent
                anchors.horizontalCenterOffset:-globe.exchangeDirection*width*.16*globe.exchangeProgress
                width:Math.min(globe.exchangeDisc?.diameter ?? 0,globe.apertureRadius*1.76)*.967
                height:width
                scale:1-.24*globe.exchangeProgress
                opacity:1-globe.exchangeProgress
                readonly property var written:Written.metadata(globe.exchangeDisc)
                source:written ? Qt.resolvedUrl("../assets/media/"+written.art) : globe.exchangeDisc?.artwork ?? ""
                sourceSize:Qt.size(420,420);mipmap:true
                Loader {
                    id:writtenOutgoingPrint
                    objectName:"mediaDeckPx7GlobeOutgoingWrittenPrint"
                    active:!!parent.written && parent.status===Image.Ready && parent.paintedWidth>=55
                    anchors.centerIn:parent;width:parent.paintedWidth;height:parent.paintedHeight
                    readonly property var written:parent.written
                    sourceComponent:MediaFormatGalleryPrint {
                        printWindows:writtenOutgoingPrint.written.windows
                        fileName:writtenOutgoingPrint.written.name
                        fileSizeBytes:writtenOutgoingPrint.written.bytes
                    }
                }
                Text {
                    visible:(globe.exchangeDisc?.number ?? 0)>0
                    anchors.horizontalCenter:parent.horizontalCenter
                    y:parent.height*.75
                    text:MediaFormats.takePrintLabel(globe.exchangeDisc?.number ?? 0)
                    color:"#303d3d";font.family:"serif";font.italic:true
                    font.pixelSize:Math.max(7,parent.width*.089)
                }
            }
        }
        ArtPlane {
            visible: !!globe.cartridge && opacity>0
            pose: globe.front
            Image {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: (globe.cartridge?.offset ?? 0)*globe.cartridgeScale
                width:(globe.cartridge?.width ?? 0)*globe.cartridgeScale*.97
                height:(globe.cartridge?.height ?? 0)*globe.cartridgeScale*.97
                source:globe.cartridge?.artwork ?? ""
                sourceSize: Qt.size(360,360)
                mipmap:true
            }
        }
        ArtPlane {
            pose: globe.reverse
            Item {
                id: cassetteFace
                anchors.centerIn: parent
                anchors.verticalCenterOffset: globe.cassetteOffset
                width: globe.cassetteWidth*.971
                height: width*132.5/225.5
                MediaCassettePhysicalFace {
                    visible:!!globe.cassette
                    physicalCassette: globe.cassette ? Object.assign({},globe.cassette,{scale:parent.width/225.5}) : null
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -2
                    visible: globe.cassetteTargetReady && globe.cassetteTargetHover
                    radius: 3
                    color: "transparent"
                    border.color: Colors.cyan
                }
            }
        }

        ArtPlane {
            id: microphonePlane
            readonly property var surfacePose: Orb.microphonePose(globe.settledFace==="mic"
                ? Orb.faceHome("mic") : globe.orientation)
            pose: Orb.shelfCamera(surfacePose,1,globe.apertureRadius,.60)
            opacity: pose.alpha * Math.max(0,Math.min(1,(pose.depth-.25)/.4))
            Loader {
                id: micMenuLoader
                readonly property var orbSurface: ({root:micMenuLoader,plane:microphonePlane.pose,
                    camera:Orb.viewFrame(microphonePlane.surfacePose,globe.apertureRadius),radius:globe.apertureRadius})
                anchors.centerIn: parent
                width: globe.apertureRadius*1.19
                height: globe.apertureRadius*1.40
                sourceComponent: globe.microphoneMenu
                enabled: globe.microphoneMounted
            }
        }

        ArtPlane {
            id: outputPlane
            readonly property var surfacePose: Orb.outputPose(globe.settledFace==="output"
                ? Orb.faceHome("output") : globe.orientation)
            pose: Orb.shelfCamera(surfacePose,1,globe.apertureRadius,.60)
            opacity: pose.alpha * Math.max(0,Math.min(1,(pose.depth-.25)/.4))
            Loader {
                id: outputMenuLoader
                readonly property var orbSurface: ({root:outputMenuLoader,plane:outputPlane.pose,
                    camera:Orb.viewFrame(outputPlane.surfacePose,globe.apertureRadius),radius:globe.apertureRadius})
                anchors.centerIn: parent
                width: globe.apertureRadius*1.19
                height: globe.apertureRadius*1.40
                sourceComponent: globe.outputMenu
                enabled: globe.outputMounted
            }
        }

        MediaDeckPx7Cap {
            // One centered cap above the carrier, with only in-plane twist.
            id: fixedCap
            objectName: "mediaDeckPx7ClosedCapPaint"
            anchors.fill: parent
            z: 3
            apertureRadius:globe.apertureRadius
            capFaceDepth:globe.capFaceDepth
            fixedCapPhase:globe.fixedCapPhase
            capInk:globe.capInk
        }
        MediaDeckPx7OrbGlass {
            anchors.fill: parent
            apertureRadius: globe.apertureRadius
            orientation: globe.orientation
            opacity: .59
        }
        component GlassRibbon: Item {
            id: ribbon
            anchors.fill: parent
            required property string words
            required property int sign
            required property int vertical
            property color inkColor: globe.glassInkColor
            // Ink may be rewritten upright when its own face has settled.
            // This does not change the carrier or disc artwork orientation.
            readonly property string faceName: sign===1 ? "disc" : "tape"
            readonly property var camera: Orb.viewFrame(globe.settledFace===faceName
                ? Orb.faceHome(faceName) : globe.orientation,globe.apertureRadius)
            readonly property real availableWidth: globe.apertureRadius*1.25
            property font labelFont: Qt.font({family:"sans-serif",bold:vertical<0,
                pixelSize:Math.max(6,Math.min(globe.glassInkSize,
                    Math.floor(globe.glassInkSize*availableWidth/Math.max(1,measure.advanceWidth))))})
            TextMetrics {
                id: measure
                text: ribbon.words
                font: Qt.font({family:"sans-serif",bold:ribbon.vertical<0,pixelSize:globe.glassInkSize})
            }
            TextMetrics {
                id: fitted
                text: ribbon.words
                font: ribbon.labelFont
                elide: Text.ElideRight
                elideWidth: ribbon.availableWidth
            }
            TextMetrics { id: total; text: fitted.elidedText; font: ribbon.labelFont }
            Repeater {
                model: Array.from(fitted.elidedText)
                Item {
                    id: glyph
                    required property int index
                    required property string modelData
                    readonly property real r: globe.apertureRadius
                    readonly property real u: before.advanceWidth+character.advanceWidth/2-total.advanceWidth/2
                    readonly property real v: ribbon.vertical*r*(.67-.11*(u/Math.max(1,r*.58))**2)
                    readonly property var origin: Orb.glassInkPoint(ribbon.camera,r,ribbon.sign,u,v)
                    readonly property var tangentX: Orb.glassInkPoint(ribbon.camera,r,ribbon.sign,u+.6,v)
                    readonly property var tangentY: Orb.glassInkPoint(ribbon.camera,r,ribbon.sign,u,v+.6)
                    width: Math.ceil(ink.implicitWidth)+2
                    height: Math.ceil(ink.implicitHeight)+2
                    x: ribbon.width/2 + (origin?.x ?? 0) - width/2
                    y: ribbon.height/2 + (origin?.y ?? 0) - height/2
                    opacity: GraphicsInfo.api===GraphicsInfo.Software
                        ? Orb.fitGlassInk(r,origin,tangentX,tangentY,width/2,height/2,
                            VisualLanguage.textHashRadius+2) : 1
                    visible: !!origin && !!tangentX && !!tangentY && opacity>0
                    // Both sharp ink and the original hash effect share this
                    // local tangent. Each glyph's tangent changes along the arc.
                    transform: Matrix4x4 {
                        matrix: {
                            if (!glyph.visible) return Qt.matrix4x4(1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1);
                            const ax=(glyph.tangentX.x-glyph.origin.x)/.6;
                            const ay=(glyph.tangentX.y-glyph.origin.y)/.6;
                            const bx=(glyph.tangentY.x-glyph.origin.x)/.6;
                            const by=(glyph.tangentY.y-glyph.origin.y)/.6;
                            const x=glyph.width/2,y=glyph.height/2;
                            return Qt.matrix4x4(ax,bx,0,x-ax*x-bx*y,
                                ay,by,0,y-ay*x-by*y, 0,0,1,0, 0,0,0,1);
                        }
                    }
                    TextMetrics {
                        id: before
                        text: Array.from(fitted.elidedText).slice(0,glyph.index).join("")
                        font: ribbon.labelFont
                    }
                    TextMetrics { id: character; text: glyph.modelData; font: ribbon.labelFont }
                    Text {
                        id: ink
                        anchors.fill: parent
                        text: glyph.modelData
                        color: ribbon.inkColor
                        font: ribbon.labelFont
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    Loader {
                        id: halo
                        anchors.fill: parent
                        active: globe.visible && glyph.visible && glyph.modelData.trim().length>0
                        sourceComponent: TextHashGlow {
                            objectName: "mediaDeckPx7GlobeInkHashGlow"
                            safeSource: ink
                            foregroundColor: ink.color
                        }
                    }
                }
            }
        }
        GlassRibbon { words: globe.discTitle; sign: 1; vertical: -1 }
        GlassRibbon { words: globe.discHint; sign: 1; vertical: 1; inkColor: globe.hintInkColor }
        GlassRibbon { words: globe.tapeTitle; sign: -1; vertical: -1 }
        MediaDeckPx7OrbGrazingRim {
            apertureRadius: globe.apertureRadius
            capInk: globe.capInk
        }
        MediaDeckPx7TrashFeedback {
            anchors.fill: parent
            apertureRadius: globe.apertureRadius
            feedback: globe.trashFeedback
        }
    }
}
