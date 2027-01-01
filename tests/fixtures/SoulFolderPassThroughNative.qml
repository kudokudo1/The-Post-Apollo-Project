import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/SoulBlendPolicy.js" as Blend
ShellRoot {
    id:h;property int step:0;property int ticks:0;property bool failed:false;property var tile:null;property string error:"";property var mergeBefore:null;property string mergeFolderId:""
    TestEvent{id:pointer}
    SoulArtboardDraft{id:doc}
    SoulLayoutDraft{id:layout}
    SoulCanvasArchiveReader{id:archive;doc:doc}
    Window{id:window;visible:true;width:1400;height:900;color:"#14101f"
        SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:archive;editorOpen:false;artboardOpen:false;helpOpen:false}
        SoulCanvasExportCapture{id:exporter;onTileReady:t=>h.tile=t;onRefused:r=>h.error=r}
    }
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const p=find(c,n);if(p)return p;}return null;}
    function get(n){return find(work,n)}
    function check(ok,label){if(!ok){failed=true;console.error("SOUL_FOLDER_THROUGH_FAIL",step,label);Qt.exit(1);}return ok;}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function sample(next){tile=null;error="";if(!check(exporter.start(doc.selectedBoard,doc.layerList(doc.selectedBoard),120,120),"actual export start"))return;step=next;}
    function rgba(x,y){const codes="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/",start=(y*120+x)*4;return Array.from({length:4},(_,c)=>{const i=start+c,at=Math.floor(i/3)*4,n=i%3,a=codes.indexOf(tile.rgba[at+n]),b=codes.indexOf(tile.rgba[at+n+1]);return ((a<<(2+2*n))|(b>>(4-2*n)))&255;});}
    function pixelBytes(s){const codes="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/",out=[];for(let i=0;i<120*120*4;i++){const at=Math.floor(i/3)*4,n=i%3,a=codes.indexOf(s[at+n]),b=codes.indexOf(s[at+n+1]);out.push(((a<<(2+2*n))|(b>>(4-2*n)))&255);}return out;}
    function near(a,b,tolerance=2){return a.every((v,i)=>Math.abs(v-b[i])<=tolerance)}
    function expect(color,alpha){if(error){check(false,error);return false;}if(!tile)return false;const a=rgba(20,20),b=rgba(40,60),clear=rgba(2,2);return check(near(a,[...color,255])&&near(b,[...color,alpha])&&near(clear,[0,0,0,0]),"actual export RGBA "+JSON.stringify([a,b,clear]));}
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(h.failed)return;if(++h.ticks>200){h.check(false,"deadline");return;}
        const b=doc.selectedBoard,combo=h.get("soulPane6Choice_2");
        if(h.step===0){window.requestActivate();if(!window.active)return;layout.setExtent("right-inner",240);layout.setPaneExtent(6,600);if(Quickshell.env("SOUL_GROUP_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
            const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
            const rect=(x,y,w,h)=>Array.from({length:h},(_,i)=>({x:x,y:y+i,w:w}));
            if(!h.check(doc.spawnCanvas(480,360,120,120,meta,"Pass through native")&&doc.commitRegion(rect(10,10,25,25),{kind:"solid",color:"#ff0000",opacity:100})&&doc.commitRegion(rect(30,50,25,25),{kind:"solid",color:"#ff0000",opacity:50})&&doc.addAdjustmentLayer(),"actual source pigment and adjustment"))return;
            const l=doc.selectedLayer(doc.selectedBoard);
            if(!h.check(doc.setAdjustment(doc.selectedId,l.id,l.adjustment,Object.assign({},l.adjustment,{hue:120}))&&doc.createFolderForSelectedLayer(),"isolated adjustment group"))return;
            h.sample(1);return;
        }
        if(h.step===1){if(!h.expect([255,0,0],128))return;const row=h.get("soulFolderEntry_folder-1");if(!row)return;if(!h.check(h.click(row),"actual folder row selection"))return;h.step=10;return;}
        if(h.step===10){if(!combo||!combo.visible)return;if(!h.check(combo.model.length===18&&combo.currentText==="Normal"&&h.click(combo),"folder-only actual 18-mode menu "+JSON.stringify([combo.model.length,combo.currentText,doc.selectedBoard.selectedFolderId])))return;h.step=2;return;}
        if(h.step===2){const list=h.find(combo.popup.contentItem,"soulPane6Choice_2Options");if(!list)return;list.positionViewAtIndex(0,ListView.Beginning);h.step=12;return;}
        if(h.step===12){const option=h.find(combo.popup.contentItem,"soulBlendOption_pass-through");if(!option)return;console.info("PASS_THROUGH_OPTION_COORD",option.width,option.height,option.mapToItem(null,0,0),combo.popup.visible);const clicked=h.click(option);if(!h.check(clicked,"native Pass Through pointer"))return;h.step=11;return;}
        if(h.step===11){if(!h.check(doc.selectedFolder(doc.selectedBoard)?.blendMode==="pass-through","Pass Through selection "+JSON.stringify([doc.selectedBoard.selectedFolderId,doc.selectedFolder(doc.selectedBoard)?.blendMode,combo.currentIndex,doc.notice])))return;h.sample(3);return;}
        if(h.step===3){if(!h.expect([0,255,0],128))return;if(!h.check(doc.setFolderOpacity("folder-1",50)&&!doc.setLayerBlend("layer-1","pass-through"),"whole group opacity and ordinary layer refusal"))return;h.sample(4);return;}
        if(h.step===4){if(!h.expect([128,128,0],128))return;if(!h.check(doc.undoEdit()&&doc.selectedFolder(doc.selectedBoard)?.blendMode==="normal","exact undo folder mode"))return;h.sample(5);return;}
        if(h.step===5){if(!h.expect([255,0,0],128))return;if(!h.check(doc.redoEdit()&&doc.selectedFolder(doc.selectedBoard)?.blendMode==="pass-through","exact redo folder mode"))return;h.sample(6);return;}
        if(h.step===6){if(!h.expect([128,128,0],128))return;if(!h.check(doc.setFolderLocked("folder-1",true)&&!doc.setFolderBlend("folder-1","normal")&&doc.setFolderLocked("folder-1",false),"locked folder mode refusal"))return;if(!h.check(doc.toggleLayerMask()&&doc.beginStroke(20,10,"#ffffff",10,100,"eraser")&&doc.appendStroke(20,30)&&doc.commitStroke()&&doc.leaveLayerMask(),"actual eraser hides Through group mask"))return;h.sample(15);return;}
        if(h.step===15){if(error){h.check(false,error);return;}if(!tile)return;if(!h.check(near(rgba(20,20),[255,0,0,255])&&near(rgba(40,60),[128,128,0,128]),"Through mask preserves incoming alpha/backdrop and applies outside mask "+JSON.stringify([rgba(20,20),rgba(40,60)])))return;if(!h.check(doc.selectedFolder(doc.selectedBoard).mask.content[0].color==="#000000"&&doc.toggleLayerMask()&&doc.beginStroke(20,10,"#ffffff",10,100,"pen")&&doc.appendStroke(20,30)&&doc.commitStroke(),"white brush reveals masked pixels"))return;h.sample(18);return;}
        if(h.step===18){if(!h.expect([128,128,0],128))return;if(!h.check(doc.undoEdit()&&doc.leaveLayerMask()&&archive.saveSelected(false),"undo white brush keeps original black eraser and archives actual Through mask"))return;h.step=7;return;}
        if(h.step===7){if(archive.busy)return;if(!h.check(doc.selectedBoard.archiveRef,"actual stored receipt"))return;
            const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null},rect=(x,y,w,h)=>Array.from({length:h},(_,i)=>({x:x,y:y+i,w:w}));
            if(!h.check(doc.spawnCanvas(480,360,120,120,meta,"Masked merge witness")&&doc.commitRegion(rect(10,10,90,90),{kind:"solid",color:"#ff0000",opacity:100})&&doc.addLayer()&&doc.commitRegion(rect(25,25,65,65),{kind:"solid",color:"#0000ff",opacity:100})&&doc.createFolderForSelectedLayer(),"actual second scratch Normal group"))return;
            h.mergeFolderId=doc.selectedLayer(doc.selectedBoard).folderId;
            if(!h.check(doc.setFolderOpacity(h.mergeFolderId,50)&&doc.addLayer()&&doc.commitRegion(rect(50,50,30,30),{kind:"solid",color:"#00ff00",opacity:100})&&doc.addAdjustmentLayer(),"isolated Normal correction group"))return;
            const l=doc.selectedLayer(doc.selectedBoard);if(!h.check(doc.setAdjustment(doc.selectedId,l.id,l.adjustment,Object.assign({},l.adjustment,{brightness:20}))&&doc.selectFolder(h.mergeFolderId)&&doc.toggleLayerMask()&&doc.beginStroke(40,25,"#000000",10,100,"pen")&&doc.appendStroke(40,70)&&doc.commitStroke()&&doc.leaveLayerMask(),"actual mask on Normal merge group"))return;
            h.sample(8);return;}
        if(h.step===8){if(!tile)return;if(!h.check(near(rgba(40,40),[255,0,0,255]),"actual masked source before merge"))return;h.mergeBefore=h.pixelBytes(tile.rgba);
            const view=h.get("soulWorkspaceViewport");if(!h.check(view&&view.mergeLayers("selected",null),"actual selected group merge route"))return;h.step=9;return;}
        if(h.step===9){const view=h.get("soulWorkspaceViewport");if(view.mergeJob||view.sampleBinding)return;if(!h.check(doc.layerList(doc.selectedBoard).length===2&&!doc.folders(doc.selectedBoard).length,"actual group collapsed to raster"))return;h.sample(16);return;}
        if(h.step===16){if(!tile)return;if(!h.check(near(h.pixelBytes(tile.rgba),h.mergeBefore,1)&&doc.undoEdit()&&doc.folders(doc.selectedBoard)[0]?.mask?.content?.length===1,"merged masked pixels exact and Undo restored actual mask"))return;h.sample(17);return;}
        if(h.step===17){if(!tile)return;if(!h.check(near(h.pixelBytes(tile.rgba),h.mergeBefore,0),"undo exact masked source pixels"))return;console.info("SOUL_FOLDER_MASK_MERGE_PASS");
            if(!h.check(doc.selectLayer("layer-1")&&doc.toggleLayerMask()&&doc.beginStroke(20,20,"#ffffff",10,100,"eraser")&&doc.commitStroke(),"actual ordinary artwork layer mask eraser"))return;h.sample(30);return;}
        if(h.step===30){if(!tile)return;if(!h.check(near(rgba(20,20),[0,0,0,0])&&doc.selectedLayer(doc.selectedBoard).mask.content[0].color==="#000000","actual ordinary mask eraser hides"))return;
            if(!h.check(doc.beginStroke(20,20,"#ffffff",10,100,"pen")&&doc.commitStroke(),"white brush restores exact ordinary artwork"))return;h.sample(31);return;}
        if(h.step===31){if(!tile)return;if(!h.check(near(rgba(20,20),[255,0,0,255])&&doc.setLayerLocked("layer-1",true)&&!doc.beginStroke(20,20,"#ffffff",10,100,"eraser")&&doc.setLayerLocked("layer-1",false),"white reveals; locked mask refuses"))return;
            const b=doc.selectedBoard,l=doc.selectedLayer(b),mask=JSON.parse(JSON.stringify(l.mask));mask.content[1].tool="eraser";if(!h.check(doc.changeLayerMask(b,l,mask),"legacy stored white eraser remains readable"))return;h.sample(32);return;}
        if(h.step===32){if(!tile)return;if(!h.check(near(rgba(20,20),[255,0,0,255])&&doc.leaveLayerMask()&&doc.beginStroke(20,20,"#ffffff",10,100,"eraser")&&doc.commitStroke(),"legacy stored white eraser retained; ordinary pigment eraser"))return;h.sample(33);return;}
        if(h.step===33){if(!tile)return;if(!h.check(near(rgba(20,20),[0,0,0,0])&&doc.selectedLayer(doc.selectedBoard).mask.content.length===2&&doc.undoEdit(),"ordinary pigment eraser still removes pigment, not mask"))return;h.sample(34);return;}
        if(h.step===34){if(!tile)return;if(!h.check(near(rgba(20,20),[255,0,0,255]),"ordinary erase Undo restores"))return;console.info("SOUL_MASK_ERASER_PASS");console.info("SOUL_FOLDER_THROUGH_WRITE_PASS");Qt.quit();return;}
        if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"actual cold open"))return;h.step=21;return;}
        if(h.step===21){if(archive.busy)return;const f=doc.folders(doc.selectedBoard).find(v=>v.id==="folder-1");if(!h.check(f?.blendMode==="pass-through"&&f.opacity===50&&f.mask?.enabled&&f.mask.content.length===1,"cold exact mode and opacity"))return;h.sample(22);return;}
        if(h.step===22){if(!tile)return;if(!h.check(near(rgba(20,20),[255,0,0,255])&&near(rgba(40,60),[128,128,0,128]),"cold Through mask exact output"))return;console.info("SOUL_FOLDER_THROUGH_READ_PASS");Qt.quit();return;}
    }}
}
