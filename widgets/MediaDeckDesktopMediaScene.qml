import QtQuick
import QtQml.Models
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckDesktopMediaGeometry.js" as Geometry

// A display-local projection of already restored explicit Save-to-Desktop
// records. No filesystem, discovery, playback, seating, or write authority.
Scope {
    id: scene
    property var output: null
    property var records: []
    property bool workingMode:false
    property var raisedIds: []
    onWorkingModeChanged: if (!workingMode) { capture=null; raisedIds=[]; }
    function raised(item) { return workingMode && raisedIds.includes(item.row.id); }
    readonly property var readyItems: Geometry.items(records,output?.name ?? "",
        output?.width ?? 0,output?.height ?? 0)
    signal dropRequested(var exactRow, point pointer, rect fullPose, rect desktopPose)
    property var capture: null
    readonly property bool dragging: !!capture && capture.dragging
    property real imageScale: dragging ? 1 : Geometry.parkedScale
    Behavior on imageScale { NumberAnimation { duration: 145; easing.type: Easing.OutCubic } }

    function sameOutput(c) {
        return !!c && output===c.output && output.name===c.outputName
            && output.width===c.w && output.height===c.h;
    }
    function sameRecord(a,b) {
        return !!a && !!b && a.id===b.id && a.state===b.state && a.size===b.size
            && a.receipt.kind===b.receipt.kind && a.receipt.identity===b.receipt.identity
            && a.receipt.uri===b.receipt.uri && a.receipt.folder===b.receipt.folder
            && a.pose.output===b.pose.output && a.pose.screenWidth===b.pose.screenWidth
            && a.pose.screenHeight===b.pose.screenHeight && a.pose.x===b.pose.x && a.pose.y===b.pose.y;
    }
    function hasRecord(c) {
        return readyItems.some(item => sameRecord(item.row,c?.item.row));
    }
    function begin(rendered,p) {
        if (capture || !output) return;
        // Repeater modelData can cross a QVariant bridge. Verify the complete
        // receipt/pose and keep the authoritative row from readyItems.
        const item=readyItems.find(candidate => sameRecord(candidate.row,rendered?.row));
        if (!item) return;
        capture=Object.freeze({item,output,outputName:output.name,w:output.width,h:output.height,
            origin:p,pointer:p,dragging:false,pick:Qt.point((p.x-item.x)/(item.w*Geometry.parkedScale),
                (p.y-item.y)/(item.h*Geometry.parkedScale))});
    }
    function move(p) {
        const c=capture;
        if (!sameOutput(c) || !hasRecord(c)) { capture=null; return; }
        const distance=Math.hypot(p.x-c.origin.x,p.y-c.origin.y);
        if (c.dragging || distance>=Math.max(8,Qt.styleHints?.startDragDistance ?? 8))
            capture=Object.freeze(Object.assign({},c,{pointer:p,dragging:true}));
    }
    function finish(p, commitment) {
        if (commitment && capture) move(p);
        const c=capture;
        capture=null;
        if (!commitment || !c?.dragging || !sameOutput(c) || !hasRecord(c)
                || p.x<0 || p.y<0 || p.x>=c.w || p.y>=c.h) return;
        const b=Geometry.dragRect(c.item,p,c.pick,1);
        const parked=Geometry.dragRect(c.item,p,c.pick,Geometry.parkedScale);
        dropRequested(c.item.row,p,Qt.rect(b.x,b.y,b.width,b.height),
            Qt.rect(parked.x,parked.y,parked.width,parked.height));
        // Change layers after release; keep the existing pointer capture intact.
        if (workingMode && !raisedIds.includes(c.item.row.id))
            raisedIds=raisedIds.concat([c.item.row.id]);
    }
    onOutputChanged: { capture=null; raisedIds=[]; }
    onReadyItemsChanged: {
        if (capture && !hasRecord(capture)) capture=null;
        raisedIds=raisedIds.filter(id=>readyItems.some(item=>item.row.id===id));
    }

    component Carrier: Item {
        id: carrier
        required property var media
        property bool lifted: false
        MediaDeckLooseMediaShadow {
            anchors.fill:parent
            round: !carrier.media.tape
            elevation: carrier.lifted ? .55 : 0
        }
        Loader {
            anchors.fill:parent
            sourceComponent: parent.media.tape ? tape : take
        }
        Component {
            id:tape
            Item {
                readonly property var media: carrier.media
                readonly property real s: width/225.5
                MediaCassettePhysicalFace {
                    physicalCassette: Object.freeze({id:parent.media.row.id,folder:parent.media.row.receipt.folder,
                        label:parent.media.row.receipt.folder.split("/").filter(Boolean).pop() ?? "",
                        palette:"apollo",scale:parent.s})
                }
            }
        }
        Component {
            id:take
            Item {
                MediaDiscUndersideLip { anchors.fill:parent }
                MediaDeckRecordedDiscFace {
                    anchors.fill:parent
                    disc: Object.freeze({kind:"take",ref:carrier.media.row.receipt.uri,
                        identity:carrier.media.row.receipt.identity,
                        artwork:Qt.resolvedUrl("../assets/media/wav-apollo-disc.svg")})
                }
            }
        }
    }

    component MediaLayer: PanelWindow {
        id: parked
        required property bool upper
        readonly property var items: scene.readyItems.filter(item=>scene.raised(item)===upper)
        screen: scene.output
        visible: !!scene.output && items.length>0
        anchors { top:true; bottom:true; left:true; right:true }
        color:"transparent"
        focusable:false
        exclusionMode:ExclusionMode.Ignore
        WlrLayershell.layer:upper ? WlrLayer.Overlay : WlrLayer.Bottom
        WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
        mask:Region {id:parkedMask}
        Instantiator {
            model: Geometry.masks(parked.items)
            delegate: Region {
                required property var modelData
                x:modelData.x; y:modelData.y; width:modelData.width; height:modelData.height
                intersection:Intersection.Combine
            }
            onObjectAdded: (index,region)=>parkedMask.regions.push(region)
            onObjectRemoved: (index,region)=>{
                parkedMask.regions=Array.from(parkedMask.regions).filter(other=>other!==region);
            }
        }
        Repeater {
            model:parked.items
            delegate: Item {
                id: parkedToken
                required property var modelData
                x:modelData.x; y:modelData.y
                width:modelData.w*Geometry.parkedScale
                height:modelData.h*Geometry.parkedScale
                Carrier {
                    anchors.fill:parent
                    media:parkedToken.modelData
                    visible:!scene.dragging || !scene.sameRecord(scene.capture.item.row,media.row)
                }
                MouseArea {
                    anchors.fill:parent
                    acceptedButtons:Qt.LeftButton
                    preventStealing:true
                    containmentMask:QtObject {
                        readonly property var bands: Geometry.bodyRects(parkedToken.modelData)
                        function contains(p: point): bool { return Geometry.contains(bands,p.x,p.y); }
                    }
                    cursorShape:pressed?Qt.ClosedHandCursor:Qt.OpenHandCursor
                    function at(m) {return mapToItem(parked.contentItem,m.x,m.y)}
                    onPressed:m=>scene.begin(parkedToken.modelData,at(m))
                    onPositionChanged:m=>{if(pressed) scene.move(at(m));}
                    onReleased:m=>scene.finish(at(m),true)
                    onCanceled:scene.finish(Qt.point(0,0),false)
                }
            }
        }
    }

    MediaLayer { upper:false }
    MediaLayer { upper:true }

    // Warm only on a display with saved media, entirely click-through:
    // even while painting above apps it never becomes an input surface.
    PanelWindow {
        screen:scene.output
        visible:!!scene.output && scene.readyItems.length>0
        anchors { top:true; bottom:true; left:true; right:true }
        color:"transparent"
        focusable:false
        exclusionMode:ExclusionMode.Ignore
        WlrLayershell.layer:WlrLayer.Overlay
        WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
        mask:Region {}
        Loader {
            active:scene.dragging
            readonly property var b: !active ? null
                : Geometry.dragRect(scene.capture.item,scene.capture.pointer,scene.capture.pick,scene.imageScale)
            x:b?.x ?? 0; y:b?.y ?? 0
            width:b?.width ?? 0; height:b?.height ?? 0
            sourceComponent:Carrier {media:scene.capture?.item;lifted:true}
        }
    }
}
