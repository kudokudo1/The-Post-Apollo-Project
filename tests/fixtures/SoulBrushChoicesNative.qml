import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:host
    property int step:0
    property int waitTicks:0
    property bool takeCapture:false
    property var captureRow:null
    property var captureChoices:null
    Timer{id:afterHalo;interval:300;onTriggered:{
        const dir=Quickshell.env("PA_MANIFEST_OUT");host.captureRow.grabToImage(img=>{
            if(!host.check(img.saveToFile(dir+"/soul-brush-choice-no-halo.png"),"actual no halo row"))return;
            host.captureChoices.specimenGlowEnabled=true;host.takeCapture=false;
        });
    }}
    TestEvent{id:pointer}
    SoulArtboardDraft{id:document}
    SoulLayoutDraft{id:layout}
    Window {
        id:window;visible:true;width:1400;height:900;color:"#14101f"
        SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:document;editorOpen:false;artboardOpen:false;helpOpen:false}
    }
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
    function get(n){return find(work,n);}
    function check(ok,label){if(!ok){console.error("SOUL_BRUSH_CHOICES_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(i){return i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    readonly property var plans:[
        {button:"soulPaneOneSection_2_button_1",key:"1:0",id:"soft",tool:"pen",only:"softEdge"},
        {button:"soulPaneOneSection_2_button_2",key:"1:1",id:"soft",tool:"pencil",only:"softEdge"},
        {button:"soulPaneOneSection_2_button_3",key:"1:2",id:"hardness_0",tool:"brush",only:"brush"},
        {button:"soulPixelBrushButton",key:"pixel",id:"soft",tool:"pixel",only:"softEdge"},
        {button:"soulPaneOneSection_2_button_4",key:"1:3",id:"soft",tool:"eraser",only:"softEdge"},
        {button:"soulPaneOneSection_2_button_5",key:"1:4",id:"pixel",tool:"spray",only:"antialias"},
        {button:"soulPaneOneSection_2_button_6",key:"1:5",id:"ring",tool:"stamp",only:"stamp"}
    ]
    property int planIndex:0
    property var previousStroke:null
    property int previousCount:0
    Timer{interval:250;repeat:true;running:true;onTriggered:{
        if(host.takeCapture)return;
        if(++host.waitTicks>120){host.check(false,"timeout "+host.step+" "+host.planIndex);return;}
        const view=host.get("soulWorkspaceViewport"),d=layout,a=document;
        if(!view)return;
        if(host.step===0){window.requestActivate();if(!window.active)return;const meta={dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};if(!host.check(a.spawnCanvas(300,300,600,600,meta,"Brush choices"),"canvas"))return;d.setExtent("left-outer",100);d.setExtent("left-inner",200);d.setPaneExtent(2,360);view.centerSelected();d.colorDraft.sampleRgba(0,255,0,255);host.step=1;return;}
        if(host.planIndex>=host.plans.length){console.info("SOUL_BRUSH_CHOICES_NATIVE_PASS");Qt.exit(0);return;}
        const plan=host.plans[host.planIndex],choiceName="soulBrushChoice_"+plan.key.replace(":","_")+"_"+plan.id;
        if(host.step===1){if(!host.check(host.click(host.get(plan.button))&&d.activeStrokeKey===plan.key,"actual tool "+plan.key))return;host.step=2;return;}
        if(host.step===2){const item=host.get(choiceName);if(!item||!item.visible)return;host.previousStroke=JSON.stringify(d.activeStroke);host.previousCount=a.selectedLayer(a.selectedBoard).content.length;if(!host.check(host.click(item)&&item.selected&&JSON.stringify(d.activeStroke)===host.previousStroke&&d.colorDraft.selectedHex.toLowerCase()==="#00ff00","actual choice selected, stroke/ink preserved "+[plan.key,item.selected,JSON.stringify(d.activeStroke),host.previousStroke,d.colorDraft.selectedHex]))return;host.step=3;
            if(plan.key==="1:2"&&Quickshell.env("PA_MANIFEST_OUT")){
                host.takeCapture=true;
                host.get("soulBrushChoices").grabToImage(img=>{
                    if(!host.check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/soul-p2-brush-choices.png"),"actual P2 swatches capture"))return;
                    host.captureChoices=host.get("soulBrushChoices").item;host.captureRow=host.get("soulBrushChoice_1_2_hard_edge");
                    const halo=host.get(host.captureRow.objectName+"_halo"),face=host.get(host.captureRow.objectName+"_face");
                    if(!host.check(halo&&face&&halo.safeSource===face&&halo.parent===face.parent&&!host.captureRow.primaryGlowEnabled&&!host.captureRow.labelGlowEnabled,"one local brush face plus blur-only halo"))return;
                    host.captureRow.grabToImage(rowImage=>{
                        if(!host.check(rowImage.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/soul-brush-choice-with-halo.png"),"actual halo row"))return;
                        host.captureChoices.specimenGlowEnabled=false;afterHalo.restart();
                    });
                });
            }
            return;}
        if(host.step===3){const b=a.selectedBoard,p=view.screenAt(b.x+70+host.planIndex*40,b.y+150),q=view.screenAt(b.x+90+host.planIndex*40,b.y+150);pointer.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,q.x,q.y,60,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);host.step=4;return;}
        if(host.step===4){const content=a.selectedLayer(a.selectedBoard).content;if(content.length<=host.previousCount)return;const mark=content[content.length-1];let correct=mark.tool===plan.tool;
            if(plan.only==="softEdge")correct=correct&&mark.softEdge===true;
            else if(plan.only==="brush")correct=correct&&mark.brush?.hardness===0&&mark.brush?.density===100;
            else if(plan.only==="antialias")correct=correct&&mark.antialias===false;
            else if(plan.only==="stamp")correct=correct&&mark.stamp?.shape==="ring";
            if(!host.check(correct,"actual canvas mark "+JSON.stringify(mark)))return;
            console.info("SOUL_BRUSH_CHOICE_PASS "+plan.key+" " +plan.id);
            host.planIndex++;host.step=1;return;}
    }}
}
