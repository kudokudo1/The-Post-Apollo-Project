import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
import "widgets/SoulBlendPolicy.js" as Blend
ShellRoot{
    id:h
    property int step:0
    property int ticks:0
    property int modeIndex:0
    property bool busy:false
    TestEvent{id:pointer}
    PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true}
        implicitWidth:70;implicitHeight:70;color:"transparent"
        SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
    SoulW{id:window;screen:Quickshell.screens[0]}
    function find(i,name){if(!i)return null;if(i.objectName===name)return i;for(const c of i.children||[]){const p=find(c,name);if(p)return p;}return null;}
    function get(name){return find(window.contentItem,name);}
    function check(ok,label){if(!ok){console.error("SOUL_LAYER_BLEND_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function capture(item,name,next){busy=true;item.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}
    function mark(a,x,y,xx,yy,color){return a.beginStroke(x,y,color,28,100,"pen")&&a.appendStroke(xx,yy)&&a.commitStroke();}
    Timer{interval:250;repeat:true;running:true;onTriggered:{
        if(h.busy)return;if(++h.ticks>220){h.check(false,"timeout "+h.step+" mode "+h.modeIndex);return;}
        if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return;}
        const a=window.artboardDraft,d=window.layoutDraft,archive=window.canvasArchive,view=h.get("soulWorkspaceViewport"),root=h.get("soulSceneArtworkComposite_"+a.selectedId);
        if(!view||!root)return;
        if(h.step===1){if(Quickshell.env("SOUL_BLEND_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
            a.resizeSelected(120);a.setGuideOpacity(0);d.setExtent("right-inner",220);d.setExtent("left-outer",100);view.centerSelected();
            if(!h.check(h.mark(a,25,60,95,60,"#804060")&&a.addLayer()&&h.mark(a,60,25,60,95,"#4090c0"),"actual two layer vector artwork"))return;h.step++;return;}
        if(h.step===2){const combo=h.get("soulPane6Choice_2");if(!h.check(combo&&combo.model.length===17&&combo.currentIndex===0&&h.click(combo),"actual 17 mode layer dropdown"))return;h.step++;return;}
        if(h.step===3){const combo=h.get("soulPane6Choice_2"),option=h.find(combo.popup.contentItem,"soulBlendOption_multiply");if(!h.check(option&&h.click(option)&&a.selectedLayer(a.selectedBoard).blendMode==="multiply","actual native Multiply selection"))return;h.step++;return;}
        if(h.step===4){if(!root.sampleReady||!root.blending)return;h.capture(root,"blend-multiply-native",40);return;}
        if(h.step===40){const nav=h.get("soulNavigatorLayerContent");if(!nav?.sampleReady||!nav.blending)return;h.capture(nav,"blend-navigator-multiply",41);return;}
        if(h.step===41){if(!h.check(h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual Eyedropper samples composed blend"))return;const board=h.get("soulWorkspaceSquare"),p=board.mapToItem(view,60,60);pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);h.step=42;return;}
        if(h.step===42){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex==="#202448"&&h.click(h.get("soulPaneOneSection_4_button_8")),"actual Eyedropper same blended pixel"))return;h.step=5;return;}
        if(h.step===5){if(h.modeIndex>=Blend.modes.length){h.step=8;return;}const mode=Blend.modes[h.modeIndex].id;if(!h.check(a.setLayerBlend(a.selectedLayer(a.selectedBoard).id,mode),"owner accepts exact "+mode))return;h.step=6;return;}
        if(h.step===6){const mode=Blend.modes[h.modeIndex].id;if(!root.sampleReady||root.blending!==(mode!=="normal"))return;const expected=Blend.blendPixel([128,64,96,255],[64,144,192,255],mode,1);console.warn("SOUL_BLEND_EXPECT",mode,JSON.stringify(expected));h.capture(root,"blend-"+mode,7);return;}
        if(h.step===7){h.modeIndex++;h.step=5;return;}
        if(h.step===8){if(!h.check(a.setLayerOpacity(a.selectedLayer(a.selectedBoard).id,50),"set half opacity for Glow comparisons"))return;h.modeIndex=0;h.step=50;return;}
        if(h.step===50){const modes=["add","add-glow","color-dodge","glow-dodge"];if(h.modeIndex>=modes.length){h.step=53;return;}if(!h.check(a.setLayerBlend(a.selectedLayer(a.selectedBoard).id,modes[h.modeIndex]),"set partial Glow pair"))return;h.step=51;return;}
        if(h.step===51){if(!root.sampleReady)return;const mode=["add","add-glow","color-dodge","glow-dodge"][h.modeIndex];console.warn("SOUL_BLEND_EXPECT","partial-"+mode,JSON.stringify(Blend.blendPixel([128,64,96,255],[64,144,192,255],mode,.5)));h.capture(root,"blend-partial-"+mode,52);return;}
        if(h.step===52){h.modeIndex++;h.step=50;return;}
        if(h.step===53){if(!h.check(a.setLayerBlend(a.selectedLayer(a.selectedBoard).id,"multiply")&&a.setLayerOpacity(a.selectedLayer(a.selectedBoard).id,50) ,"actual opacity independent of blend mode"))return;h.step=9;return;}
        if(h.step===9){if(!root.sampleReady)return;console.warn("SOUL_BLEND_EXPECT","half",JSON.stringify(Blend.blendPixel([128,64,96,255],[64,144,192,255],"multiply",.5)));h.capture(root,"blend-half",10);return;}
        if(h.step===10){if(!h.check(archive.saveSelected(false),"save exact layer blend mode and opacity"))return;h.step++;return;}
        if(h.step===11){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"saved blend"))return;console.warn("SOUL_LAYER_BLEND_WRITE_PASS");Qt.quit();}
        if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold open"))return;h.step++;return;}
        if(h.step===21){if(archive.busy)return;const l=a.selectedLayer(a.selectedBoard);if(!h.check(l.blendMode==="multiply"&&l.opacity===50&&a.layerList(a.selectedBoard).length===2,"exact durable layer mode"))return;view.centerSelected();h.step++;return;}
        if(h.step===22){if(!root.sampleReady||!root.blending)return;h.capture(root,"blend-half-reopened",23);return;}
        if(h.step===23){console.warn("SOUL_LAYER_BLEND_READ_PASS");Qt.quit();}
    }}
}
