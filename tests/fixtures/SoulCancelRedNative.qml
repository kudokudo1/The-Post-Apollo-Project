import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:h
    property int step:0
    property int ticks:0
    property bool waiting:false
    property bool newOpen:true
    property int newCancels:0
    property int created:0
    property string snapshot:""
    property int surface:0
    TestEvent{id:pointer}
    SoulArtboardDraft{id:documentOwner}
    SoulCanvasNewPreferences{id:defaultsOwner;doc:documentOwner}
    QtObject{id:fakeExporter;property bool busy:true;property bool canCancel:true;property string notice:"SYNTHETIC TEST";property int cancels:0;function cancel(){cancels++;canCancel=false;busy=false;}function start(){throw new Error("unexpected export")}}
    QtObject{id:fakeVideo;property bool busy:true;property bool canCancel:true;property string notice:"SYNTHETIC TEST";property int cancels:0;function cancel(){cancels++;canCancel=false;busy=false;}function start(){throw new Error("unexpected render")}}
    Window {
        id:win;width:720;height:900;visible:true;color:"#1b0623"
        SoulArtboardViewport{id:view;width:180;height:120;doc:documentOwner;visible:false}
        Loader{id:newLoader;anchors.fill:parent;active:h.newOpen;sourceComponent:SoulCanvasNewDialog{doc:documentOwner;canvas:view;preferences:defaultsOwner;onCanceled:{h.newCancels++;h.newOpen=false;}onCreated:h.created++}}
        SoulLayerStyleDialog{id:style;owner:documentOwner;x:30;y:30}
        SoulLayerPropertiesDialog{id:props;owner:documentOwner;x:300;y:30}
        SoulAdjustmentDialog{id:adj;owner:documentOwner;x:30;y:30}
        SoulHalftoneDialog{id:tone;owner:documentOwner;x:30;y:30}
        Loader{id:finalLoader;anchors.fill:parent;active:h.surface>0;sourceComponent:h.surface===1?exportPane:videoPane}
        Component{id:exportPane;SoulCanvasExportDialog{doc:documentOwner;canvas:view;exporter:fakeExporter}}
        Component{id:videoPane;SoulTimelapseVideoDialog{doc:documentOwner;canvas:view;video:fakeVideo}}
    }
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
    function check(ok,label){if(!ok){console.error("SOUL_CANCEL_RED_FAIL "+step+" "+label);waiting=true;Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(b){return b&&b.visible&&pointer.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function standard(b){return b&&b.redActionFace&&b.redDismissPress&&b.washSafePerimeter&&b.perimeterGlowEnabled&&!b.wideGlowEnabled&&b.contentGlowEnabled&&Qt.colorEqual(b.idleFillColor,"#1B0623")&&Qt.colorEqual(b.idleForegroundColor,"#DCF3FA")&&Qt.colorEqual(b.idleBorderColor,"#D16041")&&Qt.colorEqual(b.hoverFillColor,"#F2BE4E")&&Qt.colorEqual(b.hoverForegroundColor,"#DCF3FA")&&Qt.colorEqual(b.hoverBorderColor,"#D16041")&&Qt.colorEqual(b.idleContentGlowColor,"#D16041")&&Qt.colorEqual(b.hoverContentGlowColor,"#D16041");}
    function capture(b,name,next){if(!Quickshell.env("PA_MANIFEST_OUT")){step=next;return;}waiting=true;b.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"native red cancel screenshot"))return;waiting=false;step=next;});}
    function modalCancel(popup,name){const b=find(popup.contentItem,name);return popup.visible&&standard(b)&&click(b);}
    Timer { interval:250;repeat:true;running:true;onTriggered:{
        if(h.waiting)return;if(++h.ticks>120){h.check(false,"timeout");return;}
        const d=newLoader.item,b=d?h.find(d,"soulNewCancel"):null;
        switch(h.step){
        case 0:if(!defaultsOwner.loaded||!b)return;win.requestActivate();if(!win.active)return;pointer.mouseMove(d,5,5,0,Qt.NoButton,Qt.NoModifier);h.snapshot=JSON.stringify(documentOwner.boards);h.step++;return;
        case 1:if(!h.check(h.standard(b)&&!b.hovered&&Qt.colorEqual(b.fillColor,"#1B0623")&&Qt.colorEqual(b.foregroundColor,"#DCF3FA"),"actual New Canvas idle red state"))return;h.capture(b,"soul-cancel-idle",2);return;
        case 2:pointer.mouseMove(b,b.width/2,b.height/2,0,Qt.NoButton,Qt.NoModifier);h.step++;return;
        case 3:if(!h.check(b.hovered&&Qt.colorEqual(b.fillColor,"#F2BE4E")&&Qt.colorEqual(b.foregroundColor,"#DCF3FA")&&Qt.colorEqual(b.activeBorderColor,"#D16041"),"actual native yellow hover red rim"))return;h.capture(b,"soul-cancel-hover",4);return;
        case 4:if(!h.check(h.click(h.find(d,"soulNewPaperSwatch")),"actual paper picker entry"))return;h.step++;return;
        case 5:if(!d.paperPopup.visible)return;h.find(d.paperPopup.contentItem,"soulNewPaperHex").text="#123456";if(!h.check(h.modalCancel(d.paperPopup,"soulNewPaperCancel"),"actual paper cancel"))return;h.step++;return;
        case 6:if(!h.check(!d.paperPopup.visible&&d.paperColor!=="#123456"&&h.newOpen&&h.newCancels===0,"paper draft discarded without closing canvas"))return;
            pointer.mousePress(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;
        case 7:if(!h.check(b.pressed&&b.redDismissHeld&&Qt.colorEqual(b.fillColor,"#C74EC7")&&Qt.colorEqual(b.contentGlowColor,"#D16041"),"actual magenta depress/red emission"))return;h.capture(b,"soul-cancel-press",8);return;
        case 8:pointer.mouseRelease(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;
        case 9:if(!h.check(!h.newOpen&&h.newCancels===1&&h.created===0&&JSON.stringify(documentOwner.boards)===h.snapshot,"actual New cancel no artwork mutation"))return;
            if(!h.check(documentOwner.spawnCanvas(300,300,200,200,{dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null},"Cancel fixture"),"actual board"))return;
            h.snapshot=JSON.stringify(documentOwner.boards);style.edit(documentOwner.selectedBoard,documentOwner.selectedLayer(documentOwner.selectedBoard));h.step++;return;
        case 10:if(!style.visible)return;style.overlayEnabled=!style.overlayEnabled;if(!h.check(h.modalCancel(style,"soulLayerStyleCancel"),"actual style cancel"))return;h.step++;return;
        case 11:if(!h.check(!style.visible&&JSON.stringify(documentOwner.boards)===h.snapshot,"style draft discarded"))return;props.edit(documentOwner.selectedBoard,documentOwner.selectedLayer(documentOwner.selectedBoard));h.step++;return;
        case 12:if(!props.visible)return;if(!h.check(h.modalCancel(props,"soulLayerPropertiesCancel"),"actual properties cancel"))return;h.step++;return;
        case 13:if(!h.check(!props.visible&&JSON.stringify(documentOwner.boards)===h.snapshot,"properties unchanged"))return;if(!h.check(documentOwner.addAdjustmentLayer(),"actual adjustment layer"))return;h.snapshot=JSON.stringify(documentOwner.boards);adj.edit(documentOwner.selectedBoard,documentOwner.selectedLayer(documentOwner.selectedBoard));h.step++;return;
        case 14:if(!adj.visible)return;if(!h.check(h.modalCancel(adj,"soulAdjustmentCancel"),"actual adjustment cancel"))return;h.step++;return;
        case 15:if(!h.check(!adj.visible&&JSON.stringify(documentOwner.boards)===h.snapshot,"adjustment unchanged"))return;if(!h.check(documentOwner.addHalftoneLayer(),"actual halftone layer"))return;h.snapshot=JSON.stringify(documentOwner.boards);tone.edit(documentOwner.selectedBoard,documentOwner.selectedLayer(documentOwner.selectedBoard));h.step++;return;
        case 16:if(!tone.visible)return;tone.changed("angle",45);if(!h.check(h.modalCancel(tone,"soulHalftoneCancel"),"actual halftone cancel"))return;h.step++;return;
        case 17:if(!h.check(!tone.visible&&JSON.stringify(documentOwner.boards)===h.snapshot,"halftone source unchanged"))return;h.surface=1;h.step++;return;
        case 18:{const x=h.find(finalLoader.item,"soulExportCancel");if(!x)return;if(!h.check(h.standard(x)&&h.click(x),"actual export dialog cancellation with synthetic transport"))return;h.step++;return;}
        case 19:if(!h.check(fakeExporter.cancels===1&&JSON.stringify(documentOwner.boards)===h.snapshot,"single exporter cancel, document unchanged"))return;h.surface=2;h.step++;return;
        case 20:{const x=h.find(finalLoader.item,"soulTimelapseVideoCancel");if(!x)return;if(!h.check(h.standard(x)&&h.click(x),"actual timelapse render cancel with synthetic transport"))return;h.step++;return;}
        case 21:if(!h.check(fakeVideo.cancels===1&&JSON.stringify(documentOwner.boards)===h.snapshot,"single video cancellation, document unchanged"))return;console.info("SOUL_CANCEL_RED_NATIVE_PASS");Qt.exit(0);return;
        }
    }}
}
