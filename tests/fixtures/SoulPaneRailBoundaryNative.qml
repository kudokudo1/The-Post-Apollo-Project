import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components"

ShellRoot {
    id:h
    property int stage:0
    property int ticks:0
    property bool grabbing:false
    property real prior:0
    property int settleFrames:0
    property point target:Qt.point(0,0)
    TestEvent{id:pointer}
    SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const child of i.children??[]){const r=find(child,n);if(r)return r;}return null;}
    function get(name){return find(w.contentItem,name);}
    function require(ok,msg){if(!ok){console.error("SOUL_SHARED_BOUNDARY_FAIL",stage,msg);Qt.exit(1);}return ok;}
    function click(i,button=Qt.LeftButton){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,button,Qt.NoModifier,0);}
    function drag(i,dx,dy){const x=i.width/2,y=i.height/2;pointer.mousePress(i,x,y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(i,x+dx,y+dy,0,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(i,x+dx,y+dy,Qt.LeftButton,Qt.NoModifier,0);}
    function capture(item,name,next){grabbing=true;item.grabToImage(img=>{if(!h.require(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"actual native raster "+name))return;h.grabbing=false;h.stage=next;});}
    function exactBoundary(first,second,rail){
        const a=get("soulNumberedPane_"+first),b=get("soulNumberedPane_"+second),line=get("soulPaneBoundary_"+first+"_"+second),split=get("soulPaneSplitter_"+first+"_"+second),stack=get("soulPaneStack_"+rail),end=get("soulPaneEnd_"+first);
        if(!a||!b||!line||!split||!stack||!end)return false;
        const core=find(line,"soulPaneBoundaryCore");
        if(!core)return false;
        const horizontal=stack.horizontal;
        return line.parent===split&&split.parent===stack&&line.width===split.width&&line.height===split.height
            &&Math.abs((horizontal?b.x-a.x-a.width:b.y-a.y-a.height)-5)<.1
            &&Math.abs((horizontal?split.x-a.x-a.width:split.y-a.y-a.height))<.1
            &&(horizontal?core.width===1&&end.width<=5:core.height===1&&end.height<=5)
            &&!get("soulPaneEdgeGlow_"+first)&&!get("soulPaneEdgeGlow_"+second)
            &&end.children.every(c=>c.objectName!=="soulPaneBoundaryCore");
    }
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(h.grabbing)return;if(++h.ticks>150){h.require(false,"timeout");return;}
        const d=w.layoutDraft;
        if(!w.layoutPreferences.ready||!h.get("soulWorkspace"))return;
        if(h.stage===0){
            if(!h.exactBoundary(2,3,"left-inner")||!h.exactBoundary(5,6,"right-inner"))return;
            const first=h.get("soulBrushSizePreset_1"),grip=h.get("soulPaneHeading_3"),p7=h.get("soulPane7Heading"),strip=h.get("soulPaneModeStrip_3"),placement=h.get("soulPanePlacementGrip_3"),terminal=h.get("soulPaneBoundaryEnd_4");
            if(!h.require(grip&&p7&&strip&&terminal&&grip.width<=12&&p7.width<=12&&placement.title===grip&&grip.documentSelectionRole==="exclude"&&grip.text===undefined&&p7.text===undefined&&Math.abs(h.get("soulPane3Mode_1").mapToItem(grip,0,0).y)<1&&h.get("soulPane3Mode_1").mapToItem(grip,0,0).x>=grip.width&&first&&first.mapToItem(p7,0,0).x>=p7.width&&Math.abs(first.mapToItem(p7,0,0).y)<1,"one inline star only, actual modes same row and remain accessible"))return;
            const rose=h.get("soulPaneBoundary_5_6");if(!h.require(rose&&Qt.colorEqual(rose.ink,Colors.rose)&&Qt.colorEqual(h.find(rose,"soulPaneBoundaryCore").color,Colors.rose),"actual P5/P6 idle Rose identity"))return;
            const a=h.find(grip,"soulPanePlacementStar"),b=h.find(p7,"soulPanePlacementStar");
            const halo=grip.children.find(c=>c.objectName==="soulPanePlacementFlameHalo");
            if(!h.require(a&&b&&a.width===Math.max(0,Math.min(11,grip.width-1))&&b.width===Math.max(0,Math.min(11,p7.width-1))&&halo&&halo.safeSource===a&&halo.parent===a.parent,"same actual solar path size and local flame face "+JSON.stringify([a?.width,b?.width,grip.width,p7.width,GraphicsInfo.api,!!halo,halo?.safeSource===a,halo?.parent===a?.parent])))return;
            h.capture(a,"soul-p3-flame-star",90);return;
        }
        if(h.stage===90){h.capture(h.find(h.get("soulPane7Heading"),"soulPanePlacementStar"),"soul-p7-flame-star",91);return;}
        if(h.stage===91){h.capture(h.get("soulPaneBoundary_5_6"),"shared-p5-p6-rose",93);return;}
        if(h.stage===93){h.capture(h.get("soulPaneBoundary_2_3"),"shared-vertical",1);return;}
        if(h.stage===1){const line=h.get("soulPaneBoundary_2_3"),split=h.get("soulPaneSplitter_2_3");if(!h.require(h.click(split,Qt.MiddleButton)&&Qt.colorEqual(line.ink,Colors.magenta)&&h.click(split,Qt.MiddleButton)&&!split.locked,"shared line reflects actual pair lock"))return;const end=h.get("soulPaneEnd_2");if(!h.require(h.click(end,Qt.MiddleButton)&&Qt.colorEqual(line.ink,Colors.magenta)&&h.click(end,Qt.MiddleButton)&&!end.locked,"same shared line reflects independent end lock"))return;h.prior=h.get("soulNumberedPane_2").height;h.drag(split,0,20);h.stage++;return;}
        if(h.stage===2){if(!h.require(h.exactBoundary(2,3,"left-inner")&&h.get("soulNumberedPane_2").height>h.prior+15&&h.get("soulPane6ListHost")&&h.click(h.get("soulPane3Mode_2")),"actual pair resizing and P3/P6 content retained"))return;h.stage++;return;}
        if(h.stage===3){if(!h.get("soulPane3ColorSliders"))return;if(!h.require(h.click(h.get("soulPane3Mode_1")),"actual P3 Wheel mode click"))return;const grip=h.get("soulPanePlacementGrip_3"),rail=h.get("soulRail_upper-1");if(!h.require(grip&&rail&&grip.title&&grip.width<=12,"new grip retains actual placement target"))return;h.target=rail.mapToItem(grip,rail.width*.85,rail.height/2);pointer.mousePress(grip,grip.width/2,grip.height/2,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(grip,h.target.x,h.target.y,0,Qt.LeftButton,Qt.NoModifier);h.stage++;return;}
        if(h.stage===4){const grip=h.get("soulPanePlacementGrip_3"),work=h.get("soulWorkspace");if(!h.require(work.placementPreview?.railId==="upper-1","actual new grip previews horizontal relocation"))return;pointer.mouseRelease(grip,h.target.x,h.target.y,Qt.LeftButton,Qt.NoModifier,0);h.stage++;return;}
        if(h.stage===5){if(!h.require(d.paneLocation(3)==="upper-1"&&d.movePane(4,"upper-1",1),"actual relocation and adjacent horizontal pane"))return;h.stage++;return;}
        if(h.stage===6){if(!h.exactBoundary(3,4,"upper-1"))return;if(++h.settleFrames<4)return;const grip=h.get("soulPanePlacementGrip_3"),strip=h.get("soulPaneModeStrip_3");if(!h.require(grip.width<=12&&h.get("soulPane3Mode_1").mapToItem(grip,0,0).x>=grip.width&&Math.abs(h.get("soulPane3Mode_1").mapToItem(grip,0,0).y)<1,"horizontal rail star and modes share one row without overlap"))return;h.capture(h.get("soulPaneBoundary_3_4"),"shared-horizontal",7);return;}
        if(h.stage===7){h.capture(h.get("soulWidgetFrame"),"shared-pane-layout",8);return;}
        if(h.stage===8){h.capture(h.find(h.get("soulPaneHeading_3"),"soulPanePlacementStar"),"soul-p3-flame-relocated",92);return;}
        if(h.stage===92){console.info("SOUL_SHARED_BOUNDARY_PASS");Qt.quit();}
    }}
}
