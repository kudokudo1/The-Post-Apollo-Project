import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
    id:h
    property int step:0
    property int ticks:0
    property string selectedId:""
    property string savedInk:""
    TestEvent{id:pointer}
    SoulArtboardDraft{id:doc}
    SoulLayoutDraft{id:layout}
    SoulCanvasArchiveReader{id:archive;doc:doc}
    Window{id:window;visible:true;width:1400;height:900;color:"#14101f"
        SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:archive;editorOpen:false;artboardOpen:false;helpOpen:false}
    }
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const q=find(c,n);if(q)return q;}return null;}
    function get(n){return find(work,n);}
    function check(ok,label){if(!ok){console.error("SOUL_BURN_LAYER_FAIL",step,label,doc.notice);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(i,button=Qt.LeftButton){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,button,Qt.NoModifier,0);}
    Timer{interval:320;repeat:true;running:true;onTriggered:{
        if(++h.ticks>100){h.check(false,"timeout");return;}
        const pane=h.get("soulPane6ModeOne");if(!pane)return;
        if(h.step===0){window.requestActivate();if(!window.active)return;
            layout.setExtent("right-inner",220);
            const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};
            if(!h.check(doc.spawnCanvas(500,350,120,120,meta,"Burn test")&&doc.addLayer()&&doc.beginStroke(20,20,"#ff0000",5,100,"pen")&&doc.commitStroke(),"nonempty dedicated layer"))return;
            h.selectedId=doc.selectedLayer(doc.selectedBoard).id;h.savedInk=JSON.stringify(doc.selectedLayer(doc.selectedBoard).content);h.step++;return;}
        if(h.step===1){
            const del=h.get("soulPane6SecondRight_8"),glyph=h.find(del,"burnGlyph"),host=h.find(del,"burnArtworkHost"),mask=h.get("soulPane6SecondRight_6");
            if(!del||!glyph||!host||glyph.status!==Image.Ready||!mask)return;
            if(!h.check(del.destructive&&!del.showLabel&&del.contentGlowSource===null&&h.find(del,"burnArtworkHashGlow")?.safeSource===glyph&&String(glyph.source).endsWith("/assets/icons/burn.svg")&&del.width===mask.width&&del.height===mask.height,"canonical Burn SVG and existing exact slot geometry"))return;
            h.step=10;
            if(!h.check(host.grabToImage(img=>{if(h.check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/burn-layer.png"),"native Burn raster"))h.step=2;}),"actual glyph capture"))return;return;}
        if(h.step===2){const del=h.get("soulPane6SecondRight_8");if(!h.check(h.click(del)&&del.burnState==="armed"&&!pane.layerDeletePopup.visible&&doc.layerList(doc.selectedBoard).length===2,"first exact click arms in place, no delete or popup"))return;h.step++;return;}
        if(h.step===3){const del=h.get("soulPane6SecondRight_8");del.forceActiveFocus();if(!h.check(pointer.keyClick(Qt.Key_Escape,Qt.NoModifier,0)&&del.burnState==="idle"&&doc.layerList(doc.selectedBoard).length===2,"actual Escape cancels without deletion"))return;h.step++;return;}
        if(h.step===4){const del=h.get("soulPane6SecondRight_8");if(!h.check(h.click(del)&&del.burnState==="armed"&&doc.setLayerLocked(h.selectedId,true)&&!del.available&&del.burnState==="idle"&&h.click(del)&&h.click(del,Qt.RightButton)&&doc.layerList(doc.selectedBoard).length===2,"locking exact layer cancels arm"))return;
            if(!h.check(doc.setLayerLocked(h.selectedId,false)&&h.click(del)&&del.burnState==="armed","unlock permits fresh deliberate arm"))return;h.step++;return;}
        if(h.step===5){const del=h.get("soulPane6SecondRight_8");if(!h.check(h.click(del)&&del.burnState==="success"&&doc.layerList(doc.selectedBoard).length===1&&!pane.layerDeletePopup.visible&&doc.undoEdit()&&doc.selectedLayer(doc.selectedBoard).id===h.selectedId&&JSON.stringify(doc.selectedLayer(doc.selectedBoard).content)===h.savedInk,"second exact click receives genuine deletion receipt and undo preserved"))return;h.step++;return;}
        if(h.step===6){const del=h.get("soulPane6SecondRight_8");if(!h.check(del.burnState==="success","new exact revised layer is actionable during prior success"))return;
            if(!h.check(h.click(del,Qt.RightButton)&&del.burnState==="success"&&doc.layerList(doc.selectedBoard).length===1&&!pane.layerDeletePopup.visible&&doc.undoEdit()&&doc.selectedLayer(doc.selectedBoard).id===h.selectedId&&JSON.stringify(doc.selectedLayer(doc.selectedBoard).content)===h.savedInk,"single right pointer exact owner deletion and Undo"))return;
            console.info("SOUL_BURN_LAYER_NATIVE_PASS");Qt.quit();}
    }}
}
