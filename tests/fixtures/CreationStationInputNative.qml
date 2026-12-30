import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id:h
    property int step:0
    property int ticks:0
    property bool capturing:false
    property string originalColor:""
    property string bayOriginal:""
    TestEvent {id:pointer}
    Window {
        id:window
        visible:true;width:1340;height:900
        CreationStationSurface {id:surface;x:30;y:105;width:1120;height:720;menuOpen:true}
    }
    function find(item,name){
        if(!item)return null;if(item.objectName===name)return item;
        for(const child of item.children||[]){const r=find(child,name);if(r)return r;}
        return null;
    }
    function check(ok,label){if(!ok){console.error("INPUT_NATIVE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(item){return !!item&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function key(k,mod=Qt.NoModifier){return pointer.keyClick(k,mod,0);}
    function capture(item,name){
        h.capturing=true;
        if(!item.grabToImage(img=>{
            if(!h.check(img.saveToFile(Quickshell.env("PA_INPUT_OUT")+"/"+name+".png"),"render "+name))return;
            h.capturing=false;h.step++;
        }))h.check(false,"capture "+name);
    }
    Timer {
        interval:230;repeat:true;running:true
        onTriggered:{
            if(++h.ticks>145){h.check(false,"timeout "+h.step);return;}
            if(h.capturing)return;
            if(h.step===0){window.requestActivate();h.step++;return;}
            const s=surface;
            if(!s)return;
            const d=s.inputDraftLoader.item,p=h.find(s,"creationStationInputPane"),g=name=>h.find(p,"creationStationInput"+name);
            switch(h.step){
            case 1:if(h.check(h.click(h.find(s,"creationStationMode_actions")),"Machine pointer"))h.step++;return;
            case 2:if(h.check(h.click(h.find(s,"creationStationMachineMode_input")),"Input pointer"))h.step++;return;
            case 3:
                if(!p||!g("Editor"))return;
                if(!h.check(d.selectedFamily==="prompt"&&g("PromptSpecimen")&&h.click(g("Editor"))&&h.key(Qt.Key_A)&&h.key(Qt.Key_B),"native shared multiline focus and typing"))return;
                h.step++;return;
            case 4:
                if(!h.check(d.text.toLowerCase()==="ab"&&h.click(g("SelectText"))&&g("Editor").selectedText.toLowerCase()==="ab","native Select All local control"))return;
                if(!h.check(h.click(g("Submit"))&&d.receipt.count===1&&d.receipt.length===2,"local-only submit"))return;
                h.capture(g("Specimen"),"prompt-original");return;
            case 5:
                if(!h.check(h.click(g("Plane_fill"))&&h.click(g("Swatch_blue"))&&String(g("PromptSpecimen").color).toUpperCase()===String(d.spec.fill).toUpperCase(),"actual palette fill"))return;
                h.capture(g("Specimen"),"prompt-edited");return;
            case 6:
                if(!h.check(h.click(g("Family_search"))&&g("CompactSpecimen")&&d.text.length===0,"separate search specimen"))return;
                h.step++;return;
            case 7:
                if(!h.check(h.click(g("Editor"))&&h.key(Qt.Key_C)&&h.key(Qt.Key_Return)&&d.receipt.count===1&&d.receipt.length===1,"native compact Enter local only"))return;
                if(!h.check(h.click(g("ClearText"))&&d.text==="","actual Clear"))return;
                h.step++;return;
            case 8:
                if(!h.check(h.click(g("Family_message"))&&g("CompactSpecimen")&&h.click(g("Editor"))&&h.key(Qt.Key_D)&&h.click(g("Submit"))&&d.receipt.count===1,"human-message specimen local send"))return;
                h.step++;return;
            case 9:
                if(!h.check(h.click(g("Family_cherry"))&&g("CherrySpecimen")&&g("Editor")&&g("CherrySpecimen").mechanicalDeck,"real Cherry mechanical component"))return;
                {
                    const row=g("CherrySpecimen"),bay=h.find(row,"promptAttachmentMediaBay"),upper=h.find(row,"promptAttachmentMediaSlotUpper"),lower=h.find(row,"promptAttachmentMediaSlotLower");
                    if(!h.check(bay?.visible&&upper?.visible&&lower?.visible&&upper.y===14&&upper.height===10&&lower.y===29&&lower.height===12&&upper.width===lower.width&&upper.width>12,"actual two live-source media slots"))return;
                    if(!h.check(h.click(upper)&&h.click(lower)&&!row.speechModeField.attachmentIngress.pickerVisible&&!row.speechModeField.attachmentAvailable&&!row.speechModeField.attachmentDropEnabled,"both slots inert, no real picker"))return;
                    h.bayOriginal=String(upper.border.color);
                    h.capture(bay,"cherry-bay-original");return;
                }
            case 10:
                if(!h.check(h.click(g("Editor"))&&h.key(Qt.Key_E)&&h.click(g("Submit"))&&d.receipt.count===1&&d.text.toLowerCase()==="e","Cherry local input, no runtime action"))return;
                const w=g("Workspace"),plane=g("Plane_bayRim");
                w.contentY=Math.max(0,Math.min(w.contentHeight-w.height,plane.mapToItem(w.contentItem,0,0).y-w.height/2));
                h.step++;return;
            case 11:
                if(!h.check(h.click(g("Plane_bayRim"))&&h.click(g("Swatch_blue"))&&String(h.find(g("CherrySpecimen"),"promptAttachmentMediaSlotUpper").border.color)!==h.bayOriginal,"real bay rim swatch style"))return;
                h.capture(h.find(g("CherrySpecimen"),"promptAttachmentMediaBay"),"cherry-bay-edited");return;
            case 12:
                if(!h.check(h.click(h.find(s,"creationStationMachineMode_action"))&&h.click(h.find(s,"creationStationMachineMode_input")),"Machine mode continuity"))return;
                h.step++;return;
            case 13:
                if(!p)return;
                if(!h.check(d.selectedFamily==="cherry"&&d.text.toLowerCase()==="e"&&h.click(g("Family_prompt"))&&d.text.toLowerCase()==="ab","independent family text and retained style"))return;
                h.step++;return;
            case 14:{
                const slider=g("Slider_radius");
                if(!h.check(pointer.mouseClick(slider,slider.width*.65,slider.height/2,Qt.LeftButton,Qt.NoModifier,0)
                    &&d.spec.radius>8&&g("PromptSpecimen").radius===d.spec.radius,"actual radius fader"))return;
                const width=g("Slider_width");
                if(!h.check(pointer.mouseClick(width,width.width*.7,width.height/2,Qt.LeftButton,Qt.NoModifier,0)
                    &&d.spec.width>320&&g("Specimen").width===d.spec.width,"actual width fader and preview"))return;
                h.step++;return;
            }
            case 15:{
                const field=g("Placeholder");
                if(!h.check(h.click(field)&&h.key(Qt.Key_A,Qt.ControlModifier)&&h.key(Qt.Key_X)&&d.spec.placeholder.toLowerCase()==="x"
                    &&g("PromptSpecimen").placeholder.toLowerCase()==="x","native configurable placeholder"))return;
                surface.selectedFontFamily=Qt.fontFamilies()[0]??"";
                if(!h.check(h.click(g("MagickFont"))&&d.spec.fontFamily===surface.selectedFontFamily&&g("Editor").font.family===d.spec.fontFamily,"actual Magick font family binding"))return;
                h.step++;return;
            }
            case 16:
                if(!h.check(h.click(g("Toggle_primary"))&&!d.spec.primary&&!g("Submit").visible
                    &&h.click(g("Toggle_primary"))&&d.spec.primary&&g("Submit").visible,"actual optional submit button visibility"))return;
                surface.width=620;surface.height=320;h.step++;return;
            case 17:{
                if(!p)return;
                const w=g("Workspace"),bar=g("WorkspaceScrollbar");
                if(!h.check(w&&w.width>0&&w.contentHeight>=w.height&&bar&&bar.x>=w.x+w.width+2&&surface.menuOpen,"compact actual separate gutter"))return;
                if(!h.check(h.click(g("Family_cherry")),"compact Cherry family pointer"))return;
                h.step++;return;
            }
            case 18:{
                const row=g("CherrySpecimen"),bay=h.find(row,"promptAttachmentMediaBay"),upper=h.find(row,"promptAttachmentMediaSlotUpper"),lower=h.find(row,"promptAttachmentMediaSlotLower");
                if(!h.check(row?.mechanicalDeck&&bay?.visible&&upper?.visible&&lower?.visible&&upper.width>12&&upper.y+upper.height<lower.y,"compact same two-slot artwork"))return;
                if(!h.check(h.click(upper)&&h.click(lower)&&!row.speechModeField.attachmentIngress.pickerVisible,"compact slots local only"))return;
                h.capture(bay,"cherry-bay-compact");return;
            }
            case 19:{
                console.info("INPUT_NATIVE_PASS shared_prompt=1 search=1 message=1 cherry=1 media_bay=2 local_only=1 compact=1");
                Qt.quit();return;
            }
            }
        }
    }
}
