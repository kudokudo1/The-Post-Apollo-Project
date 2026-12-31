import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/SoulSparseRegionPolicy.js" as Sparse
ShellRoot{
    id:h
    property int step:0
    property int ticks:0
    property string original:""
    property string beforeCancel:""
    TestEvent{id:pointer}
    SoulArtboardDraft{id:doc}
    SoulLayoutDraft{id:layout}
    SoulCanvasArchiveReader{id:archive;doc:doc}
    Window{id:window;visible:true;width:1400;height:900;color:"#14101f"
        SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:archive;editorOpen:false;artboardOpen:false;helpOpen:false}
    }
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const q=find(c,n);if(q)return q;}return null;}
    function get(n){return find(work,n);}
    function check(ok,label){if(!ok){console.error("SOUL_SHAPE_SELECTION_FAIL",step,label,doc.notice,JSON.stringify(doc.activeRegion));Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function drag(v,x,y,xx,yy,mods=Qt.NoModifier,release=true){
        const b=doc.selectedBoard,p=v.screenAt(b.x+x,b.y+y),q=v.screenAt(b.x+xx,b.y+yy);
        pointer.mousePress(v,p.x,p.y,Qt.LeftButton,mods,0);
        pointer.mouseMove(v,q.x,q.y,75,Qt.LeftButton,mods);
        if(release)pointer.mouseRelease(v,q.x,q.y,Qt.LeftButton,mods,0);
    }
    function release(v,x,y){const b=doc.selectedBoard,q=v.screenAt(b.x+x,b.y+y);pointer.mouseRelease(v,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);}
    function choose(i,index){if(!i)return false;i.forceActiveFocus();pointer.keyClick(Qt.Key_Home,Qt.NoModifier,0);for(let j=0;j<index;j++)pointer.keyClick(Qt.Key_Down,Qt.NoModifier,0);return true;}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        if(++h.ticks>200){h.check(false,"timeout");return;}
        const v=h.get("soulWorkspaceViewport");if(!v)return;
        if(h.step===0){window.requestActivate();v.forceActiveFocus();if(!window.active)return;
            const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};
            if(!h.check(doc.spawnCanvas(500,350,120,120,meta,"Shape selection")&&doc.commitRegion([{x:5,y:5,w:4}],{kind:"solid",color:"#ff0000",opacity:100}),"real artwork source"))return;
            h.original=JSON.stringify(doc.layerList(doc.selectedBoard));layout.setExtent("left-outer",100);layout.setExtent("left-inner",180);v.zoomCenter(2);v.centerSelected();h.step++;return;
        }
        if(h.step===1){
            const shape=h.get("soulPaneOneSection_3_button_5"),lasso=h.get("soulPaneOneSection_3_button_1");
            if(!shape||!lasso)return;
            const a=shape.mapToItem(work,0,0),b=lasso.mapToItem(work,0,0);
            if(!h.check((a.y<b.y||a.y===b.y&&a.x<b.x)&&h.click(shape)&&v.shapeSelectorActive&&layout.paneOneActiveButton==="2:4","new tool before Lasso, stable IDs"))return;
            h.step++;return;
        }
        if(h.step===2){if(!h.check(!!h.get("soulSelectionShapeMode")&&!!h.get("soulRegionOperation"),"actual P2 shape and Lasso operation controls"))return;h.drag(v,10,10,30,20);h.step++;return;}
        if(h.step===3){if(!h.check(doc.activeRegion?.pixels===200,"exact rectangle filled extent"))return;h.drag(v,40,10,50,20,Qt.ShiftModifier);h.step++;return;}
        if(h.step===4){if(!h.check(doc.activeRegion?.pixels===300&&doc.regionOperation==="replace","Shift union, baseline unchanged"))return;h.drag(v,10,10,15,15,Qt.AltModifier);h.step++;return;}
        if(h.step===5){if(!h.check(doc.activeRegion?.pixels===275,"Alt subtract actual rectangle"))return;h.drag(v,0,0,35,30,Qt.ShiftModifier|Qt.AltModifier);h.step++;return;}
        if(h.step===6){if(!h.check(doc.activeRegion?.pixels===175&&v.undoEdit()&&doc.activeRegion?.pixels===275&&v.redoEdit()&&doc.activeRegion?.pixels===175,"intersection and exact history undo/redo"))return;
            const combo=h.get("soulSelectionShapeMode");if(!h.check(h.choose(combo,1),"actual choice keyboard"))return;h.step++;return;}
        if(h.step===7){if(!h.check(layout.selectionShapeMode==="ellipse","actual ellipse selected in P2"))return;
            if(!h.check(v.rotateView()&&v.zoomCenter(2.5),"actual rotated zoom"))return;v.centerSelected();h.step++;return;}
        if(h.step===8){h.drag(v,40,40,60,60);h.step++;return;}
        if(h.step===9){const r=doc.activeRegion;if(!h.check(r?.pixels>290&&r.pixels<340&&Sparse.contains(r.runs,50,50)&&!Sparse.contains(r.runs,40,40),"actual ellipse after rotation and zoom"))return;
            h.beforeCancel=JSON.stringify(r);h.drag(v,80,80,105,105,Qt.NoModifier,false);h.step++;return;}
        if(h.step===10){
            if(!h.check(doc.pendingLasso?.shape.mode==="ellipse"&&JSON.stringify(doc.activeRegion)===h.beforeCancel,"actual transient preview, committed mask remains"))return;
            const overlay=h.get("soulRegionSelectionOverlay"),b=doc.selectedBoard;
            if(!h.check(!!overlay,"actual preview overlay"))return;
            const p=v.screenAt(b.x+92,b.y+92),q=v.screenAt(b.x+78,b.y+78),inside=overlay.mapFromItem(v,p.x,p.y),outside=overlay.mapFromItem(v,q.x,q.y);
            h.step=100;
            if(!h.check(overlay.grabToImage(pic=>{if(h.check(pic.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/shape-preview.png"),"native shape preview raster")){console.info("SOUL_SHAPE_PREVIEW_PIXELS",JSON.stringify([inside.x,inside.y,outside.x,outside.y]));h.step=101;}}),"grab actual overlay"))return;
            return;
        }
        if(h.step===101){v.forceActiveFocus();pointer.keyClick(Qt.Key_Escape,Qt.NoModifier,0);h.release(v,105,105);h.step=11;return;}
        if(h.step===11){if(!h.check(!doc.pendingLasso&&JSON.stringify(doc.activeRegion)===h.beforeCancel&&JSON.stringify(doc.layerList(doc.selectedBoard))===h.original,"Escape cancels preview and no art mutation"))return;
            if(!h.check(h.choose(h.get("soulSelectionShapeMode"),4),"choose star"))return;h.step++;return;}
        if(h.step===12){if(!h.check(layout.selectionShapeMode==="star","actual star choice"))return;h.drag(v,20,20,90,90);h.step++;return;}
        if(h.step===13){const r=doc.activeRegion;if(!h.check(r?.pixels>700&&r.pixels<2000&&Sparse.contains(r.runs,55,55)&&!Sparse.contains(r.runs,20,20)&&JSON.stringify(doc.layerList(doc.selectedBoard))===h.original,"actual star shape no marks"))return;
            if(!h.check(h.click(h.get("soulPaneOneSection_3_button_1"))&&v.lassoActive,"existing Lasso unchanged stable id"))return;
            console.info("SOUL_SHAPE_SELECTION_NATIVE_PASS");Qt.quit();}
    }}
}
