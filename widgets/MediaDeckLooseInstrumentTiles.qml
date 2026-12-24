import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckUtilityCaps.js" as Model

// Exact identity drives the model; moving or picking a parked part updates
// its receipt, not the native delegate identity. No parked part is duplicated.
Scope {
    id: tiles
    required property var custody
    property var material
    Variants {
        model: tiles.custody.looseIds
        PanelWindow {
            id: surface
            required property string modelData
            objectName: "mediaDeckLooseInstrumentTile_"+modelData
            readonly property var receipt: tiles.custody.record(modelData)
            readonly property var cap: Model.definition(modelData)
            readonly property var output: Quickshell.screens.find(s=>s.name===receipt?.pose?.output)??null
            readonly property bool inHand: tiles.custody.held?.id===modelData
            readonly property bool workingMode: !!output && tiles.custody.workOnOutput?.(output)===true
            property bool grabbing:false
            readonly property bool registered: tiles.custody.looseSurfaces[modelData]===surface
            Component.onCompleted: tiles.custody.registerSurface(modelData,surface)
            Component.onDestruction: tiles.custody?.unregisterSurface(modelData,surface)
            readonly property string layerTier: layerState.layer
            property QtObject layerState: MediaDeckPortableLayerState {
                eligible: !!surface.receipt
                workingMode: surface.workingMode
                grabActive: surface.grabbing
                fallbackTier:"bottom"
                raiseOnAcquire:true
            }
            screen:output; visible:registered&&!!receipt&&!!output
            anchors { top:true; bottom:true; left:true; right:true }
            exclusionMode:ExclusionMode.Ignore; focusable:false; color:"transparent"
            WlrLayershell.layer: layerTier==="overlay"?WlrLayer.Overlay:layerTier==="top"?WlrLayer.Top:WlrLayer.Bottom
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {
                x:Math.floor(grip.x); y:Math.floor(grip.y)
                width:surface.visible?Math.ceil(grip.x+grip.width)-x:0
                height:surface.visible?Math.ceil(grip.y+grip.height)-y:0
            }
            MediaDeckInstrumentTileArt {
                id: artwork
                cap:surface.cap; material:tiles.material
                x:grip.x; y:grip.y; width:implicitWidth; height:implicitHeight
                scale:surface.receipt?.pose?.scale??1
                transformOrigin:Item.TopLeft
                active:surface.inHand || grip.pressed; hovered:grip.containsMouse
            }
            MouseArea {
                id:grip
                objectName:"mediaDeckLooseTileGrip_"+surface.modelData
                width:artwork.implicitWidth*(surface.receipt?.pose?.scale??1)
                height:artwork.implicitHeight*(surface.receipt?.pose?.scale??1)
                x:(surface.receipt?.pose?.x??0)-width/2; y:(surface.receipt?.pose?.y??0)-height/2
                hoverEnabled:true; acceptedButtons:Qt.LeftButton|Qt.RightButton|Qt.MiddleButton
                cursorShape: pressed?Qt.ClosedHandCursor:Qt.OpenHandCursor
                property point before
                property point grabAt
                property bool moved:false
                onPressed:mouse=>{
                    if(mouse.button!==Qt.LeftButton)return;
                    if(!tiles.custody.beginGrab(surface.modelData)){mouse.accepted=false;return;}
                    surface.grabbing=true; moved=false;
                    before=Qt.point(surface.receipt.pose.x,surface.receipt.pose.y);
                    grabAt=mapToItem(surface.contentItem,mouse.x,mouse.y);
                }
                onPositionChanged:mouse=>{
                    if(!surface.grabbing||!surface.receipt||!surface.output)return;
                    const at=mapToItem(surface.contentItem,mouse.x,mouse.y);
                    if(!moved&&Math.hypot(at.x-grabAt.x,at.y-grabAt.y)<4)return;
                    moved=true;
                    const x=Math.max(width/2,Math.min(surface.output.width-width/2,before.x+at.x-grabAt.x));
                    const y=Math.max(height/2,Math.min(surface.output.height-height/2,before.y+at.y-grabAt.y));
                    tiles.custody.moveGrab(surface.modelData,{output:surface.output.name,x,y,scale:surface.receipt.pose.scale});
                }
                onReleased:mouse=>{
                    if(mouse.button!==Qt.LeftButton||!surface.grabbing)return;
                    const at=mapToItem(surface.contentItem,mouse.x,mouse.y), pose=surface.receipt?.pose;
                    tiles.custody.finishGrab(surface.modelData,surface.output?.name,at,pose,surface.layerState.allowsWorkDrop,moved);
                    surface.grabbing=false;
                }
                onCanceled:{ if(surface.grabbing)tiles.custody.cancelGrab(surface.modelData,surface.receipt?.pose);surface.grabbing=false; }
                onClicked:mouse=>{
                    if((mouse.button===Qt.RightButton||mouse.button===Qt.MiddleButton)&&surface.inHand)
                        tiles.custody.park(surface.modelData,surface.receipt.pose);
                }
                Accessible.name: surface.cap?.label+" loose instrument tile"
                Accessible.description:"Drag to rearrange or fit a compatible instrument socket. Right or middle-click a held tile to park."
            }
        }
    }
}
