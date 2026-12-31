import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
    id:h
    property int step:0
    property int ticks:0
    property string phase:Quickshell.env("SOUL_NEW_DEFAULTS_PHASE")
    property bool opened:true
    property int count:0
    property string priorName:""
    SoulArtboardDraft{id:documentOwner}
    SoulCanvasNewPreferences{id:defaultsOwner;doc:documentOwner}
    TestEvent{id:pointer}
    PanelWindow{
        screen:Quickshell.screens[0];anchors{top:true;left:true}
        implicitWidth:620;implicitHeight:820;color:"#14101f"
        SoulArtboardViewport{id:view;width:180;height:120;doc:documentOwner;visible:false}
        Loader{id:dialog;anchors.fill:parent;active:h.opened
            sourceComponent:SoulCanvasNewDialog{doc:documentOwner;canvas:view;preferences:defaultsOwner;onCreated:h.opened=false;onCanceled:h.opened=false}}
    }
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const n=find(c,name);if(n)return n;}return null;}
    function get(name){return find(dialog.item,name);}
    function check(ok,label){if(!ok){console.error("SOUL_NEW_DEFAULTS_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(name){const item=get(name);return item&&item.visible&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function expected(){const d=dialog.item,g=get("soulNewSkyGuide");return d&&d.pixelWidth===2480&&d.pixelHeight===3508&&d.dpi===300&&d.unit==="cm"&&d.colorExpression==="CMYK"&&d.project===5&&d.paperPreset===1&&d.paperEnabled&&d.paperColor==="#123456"&&JSON.stringify(d.paperHistory)===JSON.stringify(["#123456","#010107","#010106","#010105","#010104","#010103","#010102"])&&d.guideOpacity===77&&g.mode==="fixed"&&get("soulNewSkyGuideLatitude").text==="40"&&get("soulNewSkyGuideLongitude").text==="-77"&&get("soulNewSkyGuideUtc").text==="2026-12-30T00:00:00"&&get("soulNewFileName").text==="";}
    function fresh(){const d=dialog.item;return d&&d.pixelWidth===120&&d.pixelHeight===120&&d.dpi===96&&d.unit==="px"&&d.colorExpression==="RGB"&&d.project===1&&!d.paperEnabled&&d.paperColor==="#ffffff"&&d.paperHistory.length===0&&d.guideOpacity===40&&get("soulNewSkyGuide").mode==="random"&&get("soulNewFileName").text==="";}
    function created(){const b=documentOwner.selectedBoard;return b.width===2480&&b.height===3508&&b.metadata.dpi===300&&b.metadata.unit==="cm"&&b.metadata.colorExpression==="CMYK"&&b.metadata.project===5&&b.metadata.paperColor==="#123456"&&b.guideOpacity===77&&b.skyGuide.mode==="fixed"&&b.skyGuide.lat===40&&b.skyGuide.lon===-77&&b.skyGuide.utc==="2026-12-30T00:00:00";}
    function done(){console.info("SOUL_NEW_DEFAULTS_PASS",phase);Qt.quit();}
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(++h.ticks>150){h.check(false,"timeout "+h.step+" "+defaultsOwner.status);return;}
        if(h.step===0){
            if(!defaultsOwner.loaded||!dialog.item)return;
            h.count=documentOwner.boardIds.length;
            if(h.phase==="corrupt"){
                if(!h.check(h.fresh()&&defaultsOwner.status.includes("INVALID"),"corrupt exact safe defaults"))return;
                if(h.click("soulNewCancel"))h.step=30;return;
            }
            if(h.phase==="read"){
                if(!h.check(h.expected()&&defaultsOwner.status.includes("RESTORED"),"cold New Canvas exact restored controls with empty name"))return;
                h.priorName=documentOwner.nextCanvasLabel;
                if(h.click("soulNewOkay"))h.step=20;return;
            }
            if(!h.check(h.fresh(),"initial canonical defaults"))return;
            const d=dialog.item;d.setDpi(300);d.applyPreset(1);d.unit="cm";d.colorExpression="CMYK";d.project=5;d.paperEnabled=true;for(let i=1;i<=7;i++)d.commitPaperChoice("#01010"+i);d.commitPaperChoice("#123456");d.guideOpacity=77;
            get("soulNewSkyGuide").mode="fixed";get("soulNewSkyGuideLatitude").text="40";get("soulNewSkyGuideLongitude").text="-77";get("soulNewSkyGuideUtc").text="2026-12-30T00:00:00";
            get("soulNewFileName").text="Name not remembered";
            h.step++;return;
        }
        if(h.step===1){
            if(!h.check(documentOwner.boardIds.length===h.count,"draft edits do not create or change canvas"))return;
            if(h.click("soulNewOkay"))h.step++;return;
        }
        if(h.step===2){
            if(defaultsOwner.saving)return;
            if(!h.check(!h.opened&&documentOwner.boardIds.length===h.count+1&&h.created()&&defaultsOwner.status.includes("SAVED"),"actual successful New saved exact settings and one board"))return;
            h.opened=true;h.step++;return;
        }
        if(h.step===3){
            if(!dialog.item)return;
            if(!h.check(h.expected(),"same process actual reopen exact last successful settings, no name"))return;
            dialog.item.pixelWidth=999;dialog.item.unit="in";dialog.item.commitPaperChoice("#ffffff");dialog.item.guideOpacity=10;
            if(h.click("soulNewCancel"))h.step++;return;
        }
        if(h.step===4){
            if(!h.check(!h.opened&&documentOwner.boardIds.length===h.count+1&&defaultsOwner.lastConfirmed.width===2480&&h.created(),"Cancel preserves confirmed preferences and document count"))return;
            h.opened=true;h.step++;return;
        }
        if(h.step===5){if(dialog.item){if(h.check(h.expected(),"reopen after Cancel exact settings"))h.done();}return;}
        if(h.step===20){if(defaultsOwner.saving)return;if(h.check(!h.opened&&documentOwner.boardIds.length===h.count+1&&h.created()&&documentOwner.label(documentOwner.selectedId)===h.priorName,"cold creation uses remembered settings and fresh generated name"))h.done();return;}
        if(h.step===30){if(h.check(!h.opened&&documentOwner.boardIds.length===h.count&&defaultsOwner.status.includes("INVALID"),"Cancel invalid fallback never writes"))h.done();return;}
    }}
}
