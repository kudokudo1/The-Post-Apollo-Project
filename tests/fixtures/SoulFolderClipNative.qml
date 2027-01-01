import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/SoulExportScopePolicy.js" as Scope
import "widgets/SoulTimelapsePolicy.js" as Timeline
ShellRoot {
    id:h;property int step:0;property int ticks:0;property bool failed:false;property var tile:null;property string error:"";property int frameBaseline:0;property var heldFrame:null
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
    function check(ok,label){if(!ok){failed=true;console.error("SOUL_FOLDER_CLIP_FAIL",step,label,doc.notice);Qt.exit(1);}return ok;}
    function click(i,mods=Qt.NoModifier){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,mods,0)}
    function paint(x,y,w,h,color,opacity=100){const rows=Array.from({length:h},(_,i)=>({x:x,y:y+i,w:w}));return doc.commitRegion(rows,{kind:"solid",color:color,opacity:opacity});}
    function sample(next,board=doc.selectedBoard){tile=null;error="";if(!check(exporter.start(board,doc.layerList(board),120,120),"actual export start"))return;step=next;}
    function single(next){tile=null;error="";const scope=Scope.singleLayer(doc.selectedBoard,"layer-3");if(!check(scope.ok&&!!scope.clipMask&&exporter.startScope(scope),"actual single-layer group alpha export"))return;step=next;}
    function rgba(x,y){const codes="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/",start=(y*120+x)*4;return Array.from({length:4},(_,c)=>{const i=start+c,at=Math.floor(i/3)*4,n=i%3,a=codes.indexOf(tile.rgba[at+n]),b=codes.indexOf(tile.rgba[at+n+1]);return ((a<<(2+2*n))|(b>>(4-2*n)))&255;});}
    function near(a,b,tolerance=2){return a.every((v,i)=>Math.abs(v-b[i])<=tolerance)}
    function expect(groupOpacity=100,only=false){if(error){check(false,error);return false;}if(!tile)return false;const a=rgba(40,40),b=rgba(70,40),blue=rgba(12,40),clear=rgba(100,40);return check(near(a,[0,255,0,Math.round(255*groupOpacity/100)])&&near(b,[0,255,0,Math.round(128*groupOpacity/100)])&&near(blue,only?[0,0,0,0]:[0,0,255,255])&&near(clear,[0,0,0,0]),"actual isolated group alpha/RGB "+JSON.stringify([a,b,blue,clear]));}
    function layer(id){return doc.layerList(doc.selectedBoard).find(l=>l.id===id)}
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(h.failed)return;if(++h.ticks>250){h.check(false,"deadline");return;}
        const b=doc.selectedBoard;
        if(h.step===0){window.requestActivate();if(!window.active)return;layout.setExtent("right-inner",240);layout.setPaneExtent(6,600);if(Quickshell.env("SOUL_GROUP_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
            const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
            if(!h.check(doc.spawnCanvas(480,360,120,120,meta,"Folder clip native")&&h.paint(5,10,12,80,"#0000ff")&&doc.addLayer()&&h.paint(30,20,25,40,"#ff0000")&&h.paint(60,20,25,40,"#ff0000",50)&&doc.createFolderForSelectedLayer()&&doc.selectLayer("layer-1")&&doc.addLayer()&&doc.moveLayerAt("layer-3","","",true)&&h.paint(10,10,100,80,"#00ff00"),"actual independent backdrop, isolated folder base and clip pigment"))return;
            if(!h.check(doc.setFolderBlend("folder-1","pass-through")&&!doc.toggleLayerClip()&&doc.notice==="NORMAL FOLDER REQUIRED FOR CLIPPING"&&doc.setFolderBlend("folder-1","normal"),"explicit non-Normal clipping refusal"))return;h.step=1;return;
        }
        if(h.step===1){const row=h.get("soulPane6LowerButton_1");if(!row||!row.visible)return;if(!h.check(h.click(row)&&h.layer("layer-3").clipBaseId==="folder-1","actual P6 clip to Normal folder"))return;h.sample(2);return;}
        if(h.step===2){if(!h.expect())return;if(!h.check(doc.selectFolder("folder-1")&&doc.toggleLayerMask()&&doc.beginStroke(40,20,"#000000",10,100,"pen")&&doc.appendStroke(40,60)&&doc.commitStroke(),"real folder mask pressure/stroke write"))return;h.sample(10);return;}
        if(h.step===10){if(error){h.check(false,error);return;}if(!tile)return;if(!h.check(near(rgba(40,40),[0,0,0,0])&&near(rgba(70,40),[0,255,0,128])&&near(rgba(12,40),[0,0,255,255]),"folder masked clipping alpha "+JSON.stringify([rgba(40,40),rgba(70,40),rgba(12,40)])))return;
            const thumb=h.get("soulFolderMaskMark_folder-1");if(!thumb||!thumb.visible)return;
            if(!h.check(h.click(thumb,Qt.AltModifier)&&doc.maskOverlayId==="folder-1"&&doc.activeMaskOverlay,"actual Alt thumbnail opens mask overlay"))return;h.step=13;return;}
        if(h.step===13){
            const overlay=h.get("soulMaskAreaOverlay"),thumb=h.get("soulFolderMaskMark_folder-1");if(!overlay||!overlay.paintReady||!thumb)return;
            if(!h.check(h.click(thumb,Qt.AltModifier)&&!doc.activeMaskOverlay&&h.click(thumb,Qt.ShiftModifier)&&!doc.selectedFolder(doc.selectedBoard).mask.enabled&&doc.undoEdit()&&doc.selectedFolder(doc.selectedBoard).mask.enabled&&doc.redoEdit()&&!doc.selectedFolder(doc.selectedBoard).mask.enabled,"actual Shift toggles folder mask; undo/redo; Alt closes"))return;h.sample(11);return;}
        if(h.step===11){if(!h.expect())return;if(!h.check(doc.setLayerMaskEnabled("folder-1",true)&&h.click(h.get("soulFolderMaskMark_folder-1"))&&doc.maskEditing&&doc.selectLayer("layer-3"),"reenable and select clip"))return;h.sample(12);return;}
        if(h.step===12){if(!tile)return;if(!h.check(near(rgba(40,40),[0,0,0,0])&&near(rgba(70,40),[0,255,0,128]),"reenabled exact"))return;
            const frame=Timeline.checkpoint(doc.selectedBoard),materialized=Timeline.materialize(frame,0,{});
            if(!h.check(materialized?.layerFolders?.[0]?.mask?.content?.length===1,"timelapse mask pooled/materialized"))return;h.sample(14,materialized);return;}
        if(h.step===14){if(!tile)return;if(!h.check(near(rgba(40,40),[0,0,0,0])&&near(rgba(70,40),[0,255,0,128]),"timelapse exact masked output"))return;if(!h.check(doc.setLayerMaskEnabled("folder-1",false),"retain disabled mask for archive regression"))return;if(!h.check(!doc.setFolderBlend("folder-1","pass-through")&&doc.setFolderOpacity("folder-1",50),"clip base mode protected; group opacity after alpha"))return;h.sample(3);return;}
        if(h.step===3){if(!h.expect(50))return;if(!h.check(doc.setFolderOpacity("folder-1",100),"restore folder opacity"))return;h.single(4);return;}
        if(h.step===4){if(!h.expect(100,true))return;if(!h.check(doc.addAdjustmentLayer()&&h.layer("layer-4").clipBaseId==="folder-1"&&doc.selectLayer("layer-3")&&doc.addLayer()&&h.layer("layer-5").clipBaseId==="folder-1","add inherits exact same Normal-folder clipping chain"))return;
            if(!h.check(doc.layerList(doc.selectedBoard).map(l=>l.id).join(",")==="layer-1,layer-2,layer-3,layer-5,layer-4","insert in actual chain order"))return;
            if(!h.check(doc.undoEdit()&&!h.layer("layer-5")&&doc.redoEdit()&&h.layer("layer-5").clipBaseId==="folder-1","exact insertion undo and redo"))return;
            if(!h.check(doc.toggleSolo("layer-3")&&!h.layer("layer-1").visible&&h.layer("layer-2").visible&&doc.toggleSolo("layer-3")&&h.layer("layer-1").visible,"solo shows actual group base and restores unrelated visibility"))return;
            if(!h.check(!doc.moveLayerAt("layer-3","","",false),"move cannot split active clip chain"))return;
            const frame=Timeline.checkpoint(doc.selectedBoard),materialized=Timeline.materialize(frame,0,{});if(!h.check(frame&&materialized&&materialized.layers.find(l=>l.id==="layer-3").clipBaseId==="folder-1","timelapse retains exact group clip reference"))return;h.sample(5,materialized);return;}
        if(h.step===5){if(!h.expect())return;if(!h.check(archive.saveSelected(false),"actual archive save"))return;h.step=6;return;}
        if(h.step===6){if(archive.busy)return;if(!h.check(doc.selectedBoard.archiveRef,"actual archive receipt"))return;console.info("SOUL_FOLDER_CLIP_WRITE_PASS");Qt.quit();return;}
        if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"actual cold read"))return;h.step=21;return;}
        if(h.step===21){if(archive.busy)return;if(!h.check(doc.folders(doc.selectedBoard)[0].mask?.content?.length===1&&doc.folders(doc.selectedBoard)[0].mask?.enabled===false,"cold folder mask exact record"))return;if(!h.check(h.layer("layer-3").clipBaseId==="folder-1"&&h.layer("layer-4").clipBaseId==="folder-1"&&h.layer("layer-5").clipBaseId==="folder-1","cold exact group clipping chain"))return;h.sample(22);return;}
        if(h.step===22){if(!h.expect())return;h.single(23);return;}
        if(h.step===23){if(!h.expect(100,true))return;
            if(!h.check(doc.selectFolder("folder-1")&&doc.setLayerMaskEnabled("folder-1",true)&&doc.toggleLayerMask()&&doc.setTimelapseEnabled(true),"actual disk-backed recording enabled on reopened folder mask"))return;h.step=24;return;}
        if(h.step===24){if(doc.timelapsePending()||doc.timelapseFrameCount()<1)return;h.frameBaseline=doc.timelapseFrameCount();
            if(!h.check(doc.beginStroke(70,20,"#000000",8,100,"pen")&&doc.appendStroke(70,30),"held folder mask native owner"))return;h.step=25;return;}
        if(h.step===25){if(doc.timelapsePending()||doc.timelapseFrameCount()<=h.frameBaseline)return;h.step=26;
            if(!h.check(doc.requestTimelapseFrame(doc.timelapseFrameCount()-1,frame=>{h.heldFrame=frame;}),"actual held frame journal read"))return;return;}
        if(h.step===26){if(!h.heldFrame)return;const mask=h.heldFrame.layerFolders[0].mask;h.heldFrame=null;
            if(!h.check(doc.pendingStroke?.maskTarget&&doc.selectedFolder(doc.selectedBoard).mask.content.length===1&&mask?.content?.length===2&&JSON.stringify(mask.content[1].points)===JSON.stringify([[70,20],[70,30]]),"actual held frame, durable record not prematurely modified"))return;
            h.frameBaseline=doc.timelapseFrameCount();if(!h.check(doc.appendStroke(70,60),"extend same held contact"))return;h.step=27;return;}
        if(h.step===27){if(doc.timelapsePending()||doc.timelapseFrameCount()<=h.frameBaseline)return;h.step=28;if(!h.check(doc.requestTimelapseFrame(doc.timelapseFrameCount()-1,frame=>{h.heldFrame=frame;}),"actual extended frame journal read"))return;return;}
        if(h.step===28){if(!h.heldFrame)return;const mask=h.heldFrame.layerFolders[0].mask;h.heldFrame=null;
            if(!h.check(mask.content?.length===2&&JSON.stringify(mask.content[1].points)===JSON.stringify([[70,20],[70,30],[70,60]])&&doc.commitStroke()&&doc.selectedFolder(doc.selectedBoard).mask.content.length===2,"release equals actual extended held frame"))return;h.step=29;return;}
        if(h.step===29){if(doc.timelapsePending())return;h.frameBaseline=doc.timelapseFrameCount();if(!h.check(doc.beginStroke(60,68,"#000000",8,100,"pen"),"new independent transient contact"))return;h.step=40;return;}
        if(h.step===40){if(doc.timelapsePending()||doc.timelapseFrameCount()<=h.frameBaseline)return;h.frameBaseline=doc.timelapseFrameCount();doc.cancelStroke();h.step=41;return;}
        if(h.step===41){if(doc.timelapsePending()||doc.timelapseFrameCount()<=h.frameBaseline)return;h.step=42;if(!h.check(doc.requestTimelapseFrame(doc.timelapseFrameCount()-1,frame=>{h.heldFrame=frame;}),"actual canceled restoration frame"))return;return;}
        if(h.step===42){if(!h.heldFrame)return;if(!h.check(Timeline.stable(h.heldFrame.layerFolders[0].mask)===Timeline.stable(doc.selectedFolder(doc.selectedBoard).mask)&&doc.selectedFolder(doc.selectedBoard).mask.content.length===2,"canceled contact restores prior exact mask in journal "+JSON.stringify([h.heldFrame.layerFolders[0].mask,doc.selectedFolder(doc.selectedBoard).mask])))return;console.info("SOUL_FOLDER_MASK_HELD_PASS");console.info("SOUL_FOLDER_CLIP_READ_PASS");Qt.quit();return;}
    }}
}
