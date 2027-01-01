import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import qs.services.location
import "services/location/PlacePolicy.js" as Places
import "widgets"
ShellRoot{
    id:h
    property string phase:Quickshell.env("SOUL_WORKSPACE_SKY_PHASE")
    property int step:0
    property int ticks:0
    property bool waiting:false
    property string initialBoard:""
    property string fixedSpec:""
    property string fixedReceipt:""
    property string liveReceipt:""
    TestEvent{id:pointer}
    SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true}
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const q=find(c,name);if(q)return q;}return null;}
    function get(name){return find(w.contentItem,name);}
    function check(ok,why){if(!ok){console.error("SOUL_WORKSPACE_SKY_FAIL",why);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(name){
        const item=get(name);if(!item||!item.visible)return false;
        const scroll=get("soulLayoutEditorViewport");
        if(scroll&&(name.startsWith("soulWorkspaceBackground_")||name==="soulLayoutDone"))scroll.reveal(item);
        return pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    function snap(name,item,next){waiting=true;item.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"image "+name))return;waiting=false;step=next;});}
    function boardBytes(){const v=w.artboardDraft.exportSnapshot(w.artboardDraft.selectedId);delete v.camera;return JSON.stringify(v);}
    function load(doc){PlaceRegistry.acceptLoaded(JSON.stringify(doc));}
    function next(n){step=n;ticks=0;}
    Timer{interval:220;repeat:true;running:true;onTriggered:{
        if(h.waiting)return;if(++h.ticks>70){h.check(false,"timeout "+h.step);return;}
        const a=w.artboardDraft,d=w.layoutDraft,v=h.get("soulWorkspaceViewport"),p=w.layoutPreferences,sky=h.get("soulWorkspaceSky"),paint=h.get("soulWorkspaceSkyPaint"),reader=h.get("soulWorkspaceAstroReader");
        if(!p.loaded||!v||PlaceRegistry.storageState==="loading")return;
        if(h.phase==="restore"){
            if(!h.check(p.ready&&d.workspaceBackground.mode==="live"&&Object.keys(d.workspaceBackground).length===2&&p.confirmedText===d.layoutSnapshotText,"cold workspace background exact live reference"))return;
            if(!sky||!reader)return;
            if(!h.check(!reader.resolvedGuide&&!reader.liveTimerRunning&&!reader.stars.length,"cold no accepted CPU source, no fake sky or timer"))return;
            console.info("SOUL_WORKSPACE_SKY_COLD_PASS");Qt.quit();return;
        }
        if(h.step===0){
            if(!h.check(d.workspaceBackground.mode==="grid"&&!sky&&!reader,"default grid no sky reader"))return;
            h.load(Places.initialDocument());
            if(!h.check(a.setSkyGuide("checker")&&a.setGuideOpacity(40)&&a.beginStroke(60,60,"#ff0000",12,100)&&a.commitStroke(),"original canvas guide and art"))return;
            v.centerSelected();h.initialBoard=h.boardBytes();h.next(1);return;
        }
        if(h.step===1){if(h.ticks<3)return;h.snap("workspace-grid",v,2);return;}
        if(h.step===2){if(h.click("soulRailTool_settings"))h.next(3);return;}
        if(h.step===3){
            const idle=h.get("soulWorkspaceBackground_random"),tab=h.get("soulSettingsHotkeysMode"),rail=h.get("soulLayoutSelectRail_upper-1"),guide=h.get("soulSkyGuideMode_checker"),halo=h.find(idle,"soulSettingsIdleBorderHalo");
            if(!h.check(idle&&tab&&rail&&guide&&halo&&[idle,tab,rail,guide].every(b=>b.bordered&&b.borderThickness===1)&&halo.glowEnabled,"actual Settings canonical one-pixel border and shared underneath idle glow"))return;
            const border=h.get("soulWorkspaceBackground_live"),editor=h.get("soulLayoutEditor"),q=border.mapToItem(editor,0,0);
            console.info("SOUL_WORKSPACE_BORDER_RECT",JSON.stringify({x:q.x,y:q.y,w:border.width,h:border.height}));
            h.snap(h.phase==="visual"?"settings-borders-rhi":"settings-borders",h.get("soulLayoutEditor"),31);return;
        }
        if(h.step===31){if(h.phase==="visual"){console.info("SOUL_WORKSPACE_SKY_RHI_PASS");Qt.quit();return;}if(h.click("soulWorkspaceBackground_random"))h.next(4);return;}
        if(h.step===4){if(!h.check(d.workspaceBackground.mode==="random"&&sky?.visible&&!reader&&h.boardBytes()===h.initialBoard,"inset Settings leaves real procedural workspace visible; no astronomical reader or document edit"))return;if(h.click("soulLayoutDone"))h.next(5);return;}
        if(h.step===5){if(!sky||!paint)return;if(!h.check(!reader&&h.boardBytes()===h.initialBoard,"random painted independent of original canvas"))return;if(h.ticks<3)return;
            console.info("SOUL_WORKSPACE_SKY_APERTURE",JSON.stringify({x:paint.holeX,y:paint.holeY,w:paint.holeW,h:paint.holeH}));h.snap("random-aperture",paint,6);return;}
        if(h.step===6){h.snap("workspace-random",v,7);return;}
        if(h.step===7){v.zoomCenter(2);v.centerSelected();v.rotateView();h.next(8);return;}
        if(h.step===8){if(h.ticks<3)return;if(!h.check(paint&&paint.frame.rotation===30&&paint.holeW===a.boardWidth(a.selectedBoard)*2&&h.boardBytes()===h.initialBoard,"rotated zoom camera same document"))return;h.snap("workspace-random-rotated",v,9);return;}
        if(h.step===9){if(h.click("soulRailTool_settings"))h.next(10);return;}
        if(h.step===10){if(h.click("soulWorkspaceBackground_fixed"))h.next(11);return;}
        if(h.step===11){if(!h.check(d.workspaceBackground.mode==="random"&&h.get("soulWorkspaceBackgroundStatus").text.includes("UNAVAILABLE"),"fixed unavailable no fabricated fallback"))return;
            h.load(Places.withHome(Places.initialDocument(),"Synthetic observer",12.345678,-54.321).document);h.next(12);return;}
        if(h.step===12){if(h.click("soulWorkspaceBackground_fixed"))h.next(13);return;}
        if(h.step===13){if(!h.check(d.workspaceBackground.mode==="fixed"&&d.workspaceBackground.lat===12.345678&&d.workspaceBackground.lon===-54.321&&d.workspaceBackground.utc.length===19,"explicit fixed pin"))return;h.fixedSpec=JSON.stringify(d.workspaceBackground);if(h.click("soulLayoutDone"))h.next(14);return;}
        if(h.step===14){if(!reader||reader.pending||!reader.receiptKey||reader.receiptKey!==reader.key||!reader.stars.length)return;
            if(!h.check(reader.sampledUtc===d.workspaceBackground.utc&&!reader.liveTimerRunning,"actual fixed AstroTerm receipt, no timer"))return;
            h.fixedReceipt=reader.receiptKey;h.snap("workspace-fixed",v,15);return;}
        if(h.step===15){h.load(Places.withExplore(PlaceRegistry.document,"Synthetic explore",-22.75,111.25,"MANUAL",Date.now()).document);h.next(16);return;}
        if(h.step===16){if(!h.check(JSON.stringify(d.workspaceBackground)===h.fixedSpec&&reader.receiptKey===h.fixedReceipt&&h.boardBytes()===h.initialBoard,"fixed stays pinned after accepted location changes"))return;if(h.click("soulRailTool_settings"))h.next(17);return;}
        if(h.step===17){if(h.click("soulWorkspaceBackground_live"))h.next(18);return;}
        if(h.step===18){if(!h.check(JSON.stringify(d.workspaceBackground)==='{"mode":"live","observer":"cpu"}'&&sky?.visible&&reader?.sampling&&h.boardBytes()===h.initialBoard,"live source-only reference; sampling only on still-visible workspace and no document edit"))return;if(h.click("soulLayoutDone"))h.next(19);return;}
        if(h.step===19){if(!reader||reader.pending||!reader.receiptKey||reader.receiptKey!==reader.key||!reader.stars.length)return;
            if(!h.check(reader.resolvedGuide.lat===-22.75&&reader.liveTimerRunning,"actual live accepted observer"))return;h.liveReceipt=reader.receiptKey;h.snap("workspace-live",v,20);return;}
        if(h.step===20){h.load(Places.initialDocument());h.next(21);return;}
        if(h.step===21){if(!h.check(reader&&!reader.resolvedGuide&&!reader.liveTimerRunning&&!reader.stars.length&&!reader.receiptKey&&h.boardBytes()===h.initialBoard,"missing source retires live receipt, no document change"))return;
            w.requestClose();h.next(22);return;}
        if(h.step===22){if(p.saving)return;if(!h.check(!w.menuOpen&&!p.dirty&&p.confirmedText===d.layoutSnapshotText&&JSON.parse(p.confirmedText).workspaceBackground.mode==="live","workspace preference actual atomic local save"))return;console.info("SOUL_WORKSPACE_SKY_WRITE_PASS");Qt.quit();}
    }}
}
