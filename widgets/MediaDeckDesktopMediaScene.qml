import QtQuick
import QtQml.Models
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckDesktopMediaGeometry.js" as Geometry
import "MediaDeckDesktopSavePolicy.js" as Saves
import "MediaDeckPortableMediaPolicy.js" as PortableWork

// A display-local projection of already restored explicit Save-to-Desktop
// records. No filesystem, discovery, playback, seating, or write authority.
Scope {
    id: scene
    property var output: null
    property var records: []
    property bool workingMode:false
    // A work placement is transient presentation of the exact saved row,
    // never another copy, save record, media identity, or storage writer.
    property var workPlacements: []
    onWorkingModeChanged: if (!workingMode) closeWork()
    function closeWork() {
        // Do not replace either native layer's delegate model while one
        // of them holds a pointer. Complete the grab, then lower all.
        if (capture) capture=PortableWork.closeCapture(capture);
        else workPlacements=[];
    }
    function placement(item) {
        return workPlacements.find(entry=>PortableWork.sameMedia(entry.row,item?.row)) ?? null;
    }
    function raised(item) { return !!placement(item); }
    function present(item) {
        const work=placement(item);
        return Object.assign({},item,{x:work?.pose.x ?? item.x,y:work?.pose.y ?? item.y,
            viewScale:work ? 1 : Geometry.parkedScale});
    }
    function recordWork(item, pose) {
        const photo=item.photo?Geometry.clampPhoto(item.row,pose,output.width,output.height):null;
        if(item.photo&&!photo)return;
        const full=Object.freeze({x:photo?.x??Math.max(0,Math.min(output.width-item.w,pose.x)),
            y:photo?.y??Math.max(0,Math.min(output.height-item.h,pose.y))});
        workPlacements=workPlacements.filter(entry=>entry.row.id!==item.row.id)
            .concat([Object.freeze({row:item.row,pose:full})]);
    }
    property bool upperOrderPulse:false
    function requestUpperOrder() {
        if (capture || !workingMode || !workPlacements.length) return;
        upperOrderPulse=true;
        orderReset.restart();
    }
    Timer {
        id:orderReset; interval:32
        onTriggered: if (scene.capture) restart(); else scene.upperOrderPulse=false
    }
    readonly property var readyItems: Geometry.items(records,output?.name ?? "",
        output?.width ?? 0,output?.height ?? 0)
    property bool ownerBusy:false
    property var dropRequested:null // exact owner callback returns admission
    property var capture: null
    property var lookRow:null
    function openPhotoLook(row){
        const item=readyItems.find(v=>sameRecord(v.row,row));if(!item?.photo||!item.row.photo||capture)return false;
        lookRow=item.row;return true;
    }
    readonly property bool dragging: !!capture && capture.dragging
    property real imageScale: capture ? (dragging ? capture.dragScale : capture.startScale) : Geometry.parkedScale
    Behavior on imageScale { NumberAnimation { duration: 145; easing.type: Easing.OutCubic } }

    function sameOutput(c) {
        return !!c && output===c.output && output.name===c.outputName
            && output.width===c.w && output.height===c.h;
    }
    function sameRecord(a,b) {
        return !!a && !!b && a.id===b.id && a.state===b.state && Saves.equalSavedRecord(a,b);
    }
    function hasRecord(c) {
        return readyItems.some(item => sameRecord(item.row,c?.item.row));
    }
    function begin(rendered,p) {
        if (capture || !output || ownerBusy) return;
        // Repeater modelData can cross a QVariant bridge. Verify the complete
        // receipt/pose and keep the authoritative row from readyItems.
        const item=readyItems.find(candidate => sameRecord(candidate.row,rendered?.row));
        if (!item) return;
        const shown=present(item);
        capture=Object.freeze({item,output,outputName:output.name,w:output.width,h:output.height,
            origin:p,pointer:p,dragging:false,workAllowed:workingMode,scopeClosed:false,grabTier:PortableWork.grabTier(workingMode),
            startScale:shown.viewScale,dragScale:workingMode ? 1 : shown.viewScale,
            pick:Qt.point((p.x-shown.x)/(item.w*shown.viewScale),(p.y-shown.y)/(item.h*shown.viewScale))});
    }
    function move(p) {
        const c=capture;
        if (!sameOutput(c) || !hasRecord(c)) { discardCapture(c); return; }
        const distance=Math.hypot(p.x-c.origin.x,p.y-c.origin.y);
        if (c.dragging || distance>=Math.max(8,Qt.styleHints?.startDragDistance ?? 8))
            capture=Object.freeze(Object.assign({},c,{pointer:p,dragging:true}));
    }
    function rejectWork(row) {
        if (capture) {
            capture=Object.freeze(Object.assign({},capture,{rejectedWork:(capture.rejectedWork ?? []).concat([row])}));
            return;
        }
        const kept=workPlacements.filter(entry=>!PortableWork.sameMedia(entry.row,row));
        if (kept.length!==workPlacements.length) workPlacements=kept;
    }
    function discardCapture(c) {
        capture=null;
        if (PortableWork.shouldDemote(c,workingMode)) workPlacements=[];
        else for (const row of c?.rejectedWork ?? []) rejectWork(row);
    }
    function finish(p, commitment) {
        if (commitment && capture) move(p);
        const c=capture;
        if (!commitment || !c?.dragging || !sameOutput(c) || !hasRecord(c)
                || p.x<0 || p.y<0 || p.x>=c.w || p.y>=c.h) { discardCapture(c); return; }
        const b=Geometry.dragRect(c.item,p,c.pick,1);
        const parked=Geometry.dragRect(c.item,p,c.pick,Geometry.parkedScale);
        // This is the pre-existing explicit move/drop owner, not a mode
        // change. The work/desktop layer state itself never writes storage.
        const keepWork=workingMode && c.workAllowed && !c.scopeClosed;
        const admitted=typeof dropRequested==="function" && dropRequested(c.item.row,p,Qt.rect(b.x,b.y,b.width,b.height),
            Qt.rect(parked.x,parked.y,parked.width,parked.height),keepWork)!==false;
        capture=null;
        if (PortableWork.shouldDemote(c,workingMode)) workPlacements=[];
        else if (admitted && keepWork && readyItems.some(item=>PortableWork.sameMedia(item.row,c.item.row))) {
            recordWork(c.item,b);
            requestUpperOrder();
        }
        for (const row of c.rejectedWork ?? []) rejectWork(row);
    }
    onOutputChanged: { capture=null; lookRow=null; workPlacements=[]; upperOrderPulse=false; }
    onReadyItemsChanged: {
        if (capture && !hasRecord(capture)) discardCapture(capture);
        if(lookRow&&!readyItems.some(item=>sameRecord(item.row,lookRow)))lookRow=null;
        const retained=workPlacements.filter(entry=>readyItems.some(item=>PortableWork.sameMedia(item.row,entry.row)));
        if (retained.length!==workPlacements.length) workPlacements=retained;
    }

    component Carrier: Item {
        id: carrier
        required property var media
        property bool lifted: false
        MediaDeckLooseMediaShadow {
            anchors.fill:parent
            visible:!carrier.media.photo
            round: !carrier.media.tape
            elevation: carrier.lifted ? .55 : 0
        }
        Loader {
            anchors.fill:parent
            sourceComponent: parent.media.photo ? photo : parent.media.tape ? tape : take
        }
        Component {
            id:photo
            PhysicalPhotoPrint {
                objectName:"mediaDeckSavedPhotoPrint"
                fileName:carrier.media.row.receipt.name
                photo:carrier.media.row.photo.photo
                rotation:carrier.media.row.receipt.angle
                elevation:carrier.lifted?.55:0
            }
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
                    disc: Object.freeze({kind:carrier.media.row.receipt.kind==="optical-written" ? "px9-data-cdr-written" : "take",
                        ref:carrier.media.row.receipt.uri,identity:carrier.media.row.receipt.identity,
                        artwork:Qt.resolvedUrl(carrier.media.row.receipt.kind==="optical-written"
                            ? "../assets/media/data-cdr-blank.svg" : "../assets/media/wav-apollo-disc.svg")})
                }
            }
        }
    }

    component MediaLayer: PanelWindow {
        id: parked
        required property bool upper
        readonly property var items: scene.readyItems.filter(item=>scene.raised(item)===upper)
            .map(item=>scene.present(item))
        function renderedToken(row) {
            const index=items.findIndex(item=>scene.sameRecord(item.row,row));
            return index>=0 ? tokens.itemAt(index) : null;
        }
        screen: scene.output
        visible: !!scene.output && items.length>0
        anchors { top:true; bottom:true; left:true; right:true }
        color:"transparent"
        focusable:false
        exclusionMode:ExclusionMode.Ignore
        WlrLayershell.layer:upper ? (scene.upperOrderPulse ? WlrLayer.Top : WlrLayer.Overlay) : WlrLayer.Bottom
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
            id:tokens
            model:parked.items
            delegate: Item {
                id: parkedToken
                objectName:"mediaDeckSavedMediaToken"
                required property var modelData
                x:modelData.x; y:modelData.y
                width:modelData.w*modelData.viewScale
                height:modelData.h*modelData.viewScale
                Carrier {
                    anchors.fill:parent
                    media:parkedToken.modelData
                    visible:!scene.dragging || !scene.sameRecord(scene.capture.item.row,media.row)
                }
                MouseArea {
                    id:parkedGrip
                    readonly property var photoBox:parkedToken.modelData.photo?Geometry.photoBounds(parkedToken.modelData):null
                    x:photoBox?.x??0;y:photoBox?.y??0;width:photoBox?.width??parkedToken.width;height:photoBox?.height??parkedToken.height
                    property bool lookGesture:false
                    property point lookDown
                    acceptedButtons:Qt.LeftButton
                    preventStealing:true
                    containmentMask:QtObject {
                        readonly property var bands: Geometry.bodyRects(parkedToken.modelData)
                        function contains(p: point): bool { return Geometry.contains(bands,p.x+parkedGrip.x,p.y+parkedGrip.y); }
                    }
                    cursorShape:pressed?Qt.ClosedHandCursor:Qt.OpenHandCursor
                    function at(m) {return mapToItem(parked.contentItem,m.x,m.y)}
                    onPressed:m=>{lookGesture=parkedToken.modelData.photo&&(m.modifiers&Qt.ShiftModifier);if(lookGesture)lookDown=at(m);else scene.begin(parkedToken.modelData,at(m));}
                    onPositionChanged:m=>{if(pressed&&!lookGesture) scene.move(at(m));}
                    onReleased:m=>{if(lookGesture){lookGesture=false;const p=at(m);if(Math.hypot(p.x-lookDown.x,p.y-lookDown.y)<8)scene.openPhotoLook(parkedToken.modelData.row);}else scene.finish(at(m),true);}
                    onCanceled:{lookGesture=false;scene.finish(Qt.point(0,0),false);}
                }
            }
        }
    }

    PanelWindow {
        id:lookWindow
        screen:scene.output
        visible:!!scene.output&&!!scene.lookRow
        anchors{top:true;bottom:true;left:true;right:true}
        color:"transparent";focusable:false;exclusionMode:ExclusionMode.Ignore
        WlrLayershell.layer:WlrLayer.Overlay
        WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
        mask:Region{width:scene.lookRow?lookWindow.width:0;height:scene.lookRow?lookWindow.height:0}
        Loader {
            anchors.fill:parent;active:!!scene.lookRow
            sourceComponent:MediaDeckPhotoLook {
                media:scene.lookRow?{kind:"shelf-file",name:scene.lookRow.receipt.name,shelfFile:scene.lookRow.photo}:null
                onCloseRequested:scene.lookRow=null
            }
        }
    }
    MediaLayer { id:lowerLayer;upper:false }
    MediaLayer { id:upperLayer;upper:true }
    // Exact rendered carrier observation, not a second scene or input route.
    function renderedToken(row) {
        return upperLayer.renderedToken(row) ?? lowerLayer.renderedToken(row);
    }

    // Warm only on a display with saved media, entirely click-through:
    // even while painting above apps it never becomes an input surface.
    PanelWindow {
        screen:scene.output
        visible:!!scene.output && scene.readyItems.length>0
        anchors { top:true; bottom:true; left:true; right:true }
        color:"transparent"
        focusable:false
        exclusionMode:ExclusionMode.Ignore
        WlrLayershell.layer:scene.capture?.grabTier==="bottom" ? WlrLayer.Bottom : WlrLayer.Overlay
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
