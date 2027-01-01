import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot{
    id:h
    property int step:0
    property int ticks:0
    property int rotations:0
    property bool waiting:false
    property string boardsBefore:""
    property point anchor:Qt.point(0,0)
    property point pixel:Qt.point(0,0)
    property point panBefore:Qt.point(0,0)
    property point drawPoint:Qt.point(0,0)
    property real zoomBefore:0
    property string savedRef:""
    TestEvent{id:p}
    PanelWindow{
        screen:Quickshell.screens[0];anchors{bottom:true;right:true}
        implicitWidth:70;implicitHeight:70;color:"transparent"
        SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
    }
    SoulW{id:window;screen:Quickshell.screens[0]}
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
    function get(name){return find(window.contentItem,name);}
    function require(ok,label){if(!ok){console.error("SOUL_VIEW_ROTATION_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(name){const b=get(name);if(!b)return false;if(name.startsWith("soulCanvasArchiveSave")){const switcher=get("soulCanvasSettingsTab");if(!b.visible&&switcher?.visible)p.mouseClick(switcher,switcher.width/2,switcher.height/2,Qt.LeftButton,Qt.NoModifier,0);const v=get("soulArtboardSettingsViewport");if(v){const y=b.mapToItem(v.contentItem,0,0).y;v.contentY=Math.max(0,Math.min(v.contentHeight-v.height,y-v.height/2));}}else if(name==="soulCanvasCommand_recent"&&!b.visible){const switcher=get("soulCanvasCommandsTab");if(switcher?.visible)p.mouseClick(switcher,switcher.width/2,switcher.height/2,Qt.LeftButton,Qt.NoModifier,0);}return b&&b.visible&&p.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function near(a,b,t=.75){return Math.hypot(a.x-b.x,a.y-b.y)<=t;}
    function capture(item,name,next){h.waiting=true;item.grabToImage(img=>{const dir=Quickshell.env("PA_MANIFEST_OUT");if(dir&&!h.require(img.saveToFile(dir+"/"+name+".png"),"capture "+name))return;h.waiting=false;h.step=next;});}
    Timer{
        interval:220;repeat:true;running:true
        onTriggered:{
            if(++h.ticks>200){h.require(false,"timeout "+h.step);return;}
            if(h.waiting||!dock.buttonItem.alternateArtworkReady)return;
            if(h.step===0){const b=dock.buttonItem;if(b&&p.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0))h.step++;return;}
            const d=window.artboardDraft,v=h.get("soulWorkspaceViewport"),layout=window.layoutDraft,archive=window.canvasArchive;
            if(!v)return;
            if(h.step===1){
                d.setDocumentExtent("width",8000);d.setDocumentExtent("height",8000);d.resizeSelected(1600);d.move(d.selectedId,3000,3000);v.zoomCenter(.25);v.centerSelected();
                v.forceActiveFocus();h.step++;return;
            }
            if(h.step===2){
                h.boardsBefore=JSON.stringify(d.boards);h.anchor=v.logicalAt(v.width/2,v.height/2);
                if(!h.require(v.rotateView(),"actual rotation owner step"))return;
                h.step++;return;
            }
            if(h.step===3){
                const nav=h.get("soulPane5Navigator"),paint=h.get("soulVirtualArtboardPaint"),poly=h.get("soulNavigatorRotatedPolygon");
                if(!h.require(d.cameraRotation===30&&paint.rotation===30&&h.near(v.logicalAt(v.width/2,v.height/2),h.anchor)&&JSON.stringify(d.boards)===h.boardsBefore&&paint.width<=v.width+v.height&&paint.height<=v.width+v.height,"actual bounded clockwise rotation, unchanged board, fixed center"))return;
                if(!h.require(nav&&poly&&poly.visible&&nav.fullyVisible,"whole rotated board visible"))return;
                h.capture(h.get("soulWidgetFrame"),"soul-view-rotation-fit",103);return;
            }
            if(h.step===103){
                v.zoomCenter(1);v.setPan(3400,3400);h.step=104;return;
            }
            if(h.step===104){
                const nav=h.get("soulPane5Navigator"),poly=h.get("soulNavigatorRotatedPolygon");
                if(!h.require(nav&&poly&&poly.visible&&nav.visiblePolygon.length===4&&nav.visibleFraction>0&&nav.visibleFraction<1,"exact four-corner Navigator polygon"))return;
                h.pixel=Qt.point(v.width*.36,v.height*.62);h.anchor=v.logicalAt(h.pixel.x,h.pixel.y);h.zoomBefore=v.zoom;
                const map=v.screenAt(h.anchor.x,h.anchor.y);if(!h.require(h.near(map,h.pixel,.01),"inverse screen map"))return;
                p.mouseWheel(v,h.pixel.x,h.pixel.y,Qt.NoButton,Qt.NoModifier,0,120,0);h.step=4;return;
            }
            if(h.step===4){
                if(!h.require(v.zoom>h.zoomBefore&&h.near(v.logicalAt(h.pixel.x,h.pixel.y),h.anchor)&&JSON.stringify(d.boards)===h.boardsBefore,"native rotated wheel zoom anchors exact logical pointer"))return;
                if(!h.require(h.click("soulPaneOneSection_4_button_7")&&v.handActive,"actual Hand tool"))return;
                h.step++;return;
            }
            if(h.step===5){
                h.panBefore=Qt.point(d.cameraX,d.cameraY);h.anchor=v.logicalAt(v.width/2,v.height/2);
                p.mousePress(v,v.width/2,v.height/2,Qt.LeftButton,Qt.NoModifier,20);
                p.mouseMove(v,v.width/2+40,v.height/2+15,20,Qt.LeftButton,Qt.NoModifier);
                p.mouseMove(v,v.width/2+80,v.height/2+30,20,Qt.LeftButton,Qt.NoModifier);
                p.mouseRelease(v,v.width/2+80,v.height/2+30,Qt.LeftButton,Qt.NoModifier,20);
                h.step++;return;
            }
            if(h.step===6){
                if(!h.require(h.near(v.logicalAt(v.width/2+80,v.height/2+30),h.anchor,2)&&Math.abs(d.cameraY-h.panBefore.y)>1&&JSON.stringify(d.boards)===h.boardsBefore,"native inverse Hand pan moves content with pointer, not board "+[d.cameraX,d.cameraY,h.panBefore.x,h.panBefore.y]))return;
                h.capture(v,"soul-view-rotation-30",7);return;
            }
            if(h.step===7){
                if(!h.require(h.click("soulPaneOneSection_2_button_2")&&v.brushActive,"native Pencil pointer on rotated view"))return;
                h.drawPoint=v.logicalAt(v.width*.5,v.height*.5);
                layout.colorDraft.editHsv(0,1,1);
                p.mouseClick(v,v.width*.5,v.height*.5,Qt.LeftButton,Qt.NoModifier,20);h.step++;return;
            }
            if(h.step===8){
                const mark=d.selectedLayer(d.selectedBoard).content[0];
                if(!h.require(mark&&h.near(Qt.point(mark.points[0][0]+d.selectedBoard.x,mark.points[0][1]+d.selectedBoard.y),h.drawPoint,2),"rotated native pencil lands at inverse logical point"))return;
                h.boardsBefore=JSON.stringify(d.boards);h.anchor=v.logicalAt(v.width/2,v.height/2);
                h.rotations=0;h.step++;return;
            }
            if(h.step===9){
                if(h.rotations<11){if(!h.require(v.rotateView(),"actual rotation owner step"))return;h.rotations++;return;}
                if(!h.require(d.cameraRotation===0&&h.near(v.logicalAt(v.width/2,v.height/2),h.anchor)&&JSON.stringify(d.boards)===h.boardsBefore,"full 360 wrap restores view with no artwork mutation"))return;
                if(!h.require(v.rotateView(),"actual rotation owner step"))return;h.step++;return;
            }
            if(h.step===10){
                if(!h.require(d.cameraRotation===30&&d.exportSnapshot(d.selectedId).camera.rotation===30,"optional durable camera rotation, not artwork metadata"))return;
                if(h.click("soulRailTool_artboard"))h.step++;return;
            }
            if(h.step===11){if(archive.busy)return;if(h.click("soulCanvasArchiveSaveEditable"))h.step++;return;}
            if(h.step===12){
                if(archive.busy)return;
                if(!h.require(d.selectedBoard.archiveRef?.id,"actual archive save rotation"))return;
                h.savedRef=d.selectedBoard.archiveRef.id;
                const b=h.get("soulArtboardDelete");if(b?.available&&p.mouseClick(b,b.width/2,b.height/2,Qt.RightButton,Qt.NoModifier,0))h.step++;return;
            }
            if(h.step===13){
                if(!h.require(d.cameraRotation===0&&!d.selectedBoard,"different/empty camera resets independent rotation"))return;
                if(h.click("soulCanvasCommand_recent"))h.step++;return;
            }
            if(h.step===14){
                if(archive.busy)return;
                if(h.click("soulCanvasOpenSaved_"+h.savedRef))h.step++;return;
            }
            if(h.step===15){
                if(archive.busy)return;
                if(!h.require(d.selectedBoard.archiveRef?.id===h.savedRef&&d.cameraRotation===30&&d.selectedLayer(d.selectedBoard).content.length===1,"saved camera reopen exact rotation and deliberate artwork"))return;
                console.info("SOUL_VIEW_ROTATION_NATIVE_PASS steps=12 wrap=1 inverse_zoom=1 hand_pan=1 ink=1 polygon=1 archive=1 bounded=1");Qt.quit();
            }
        }
    }
}
