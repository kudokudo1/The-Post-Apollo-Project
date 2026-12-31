import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 property string recordingId:""
 property int heldUntil:0
 property int stoppedCount:0
 TestEvent{id:pointer}
 SoulArtboardDraft{id:document}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archiveOwner;doc:document}
 Window{
    id:window;visible:true;width:1400;height:900;color:"#14101f"
    SoulWorkspace{id:work;objectName:"soulWidgetFrame";anchors.fill:parent;draft:layout;artboardDraft:document;canvasArchive:archiveOwner;editorOpen:false;artboardOpen:false;helpOpen:false}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n);}
 function check(ok,label){if(!ok){console.error("SOUL_TIMELAPSE_VIDEO_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function key(view,k,mods=Qt.ControlModifier){view.forceActiveFocus();return pointer.keyClick(k,mods,0);}
 function point(view,b,x,y){const p=view.screenAt(b.x+x,b.y+y);return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy)return;if(++h.ticks>200){h.check(false,"timeout "+h.step+" "+document.notice);return;}
    const a=document,d=layout,archive=archiveOwner,view=h.get("soulWorkspaceViewport"),sampler=h.get("soulArtworkSampler");
    if(!view||!sampler)return;
    if(h.step===0){window.requestActivate();view.forceActiveFocus();if(!window.active)return;h.step++;return;}
    if(h.step===1){
        if(Quickshell.env("SOUL_TIMELAPSE_VIDEO_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
        const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};
        if(!h.check(a.spawnCanvas(480,360,320,240,meta,"Artwork timelapse",null,42,true,123456),"actual opt-in create"))return;h.recordingId=a.selectedId;h.step=10;return;}
    if(h.step===10){if(a.timelapsePending())return;
        if(!h.check(a.timelapseState()==="recording"&&a.timelapseFrameCount()===1&&a.selectedBoard.skySeed===123456&&a.selectedBoard.guideOpacity===42&&h.get("soulTimelapseLiveIndicator")?.visible,"actual baseline frame, guide, preview seed and live indicator"))return;
        d.setExtent("left-outer",100);d.setExtent("left-inner",180);view.centerSelected();if(!h.check(h.click(h.get("soulPaneOneSection_2_button_1"))&&view.drawingTool==="pen","actual Pen"))return;
        d.colorDraft.editHsv(0,1,1);d.setStroke("1:0","thickness",12);d.setStroke("1:0","opacity",100);h.step=2;return;}
    if(h.step===2){const b=a.selectedBoard,p=view.screenAt(b.x+50,b.y+60),q=view.screenAt(b.x+120,b.y+60);pointer.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,q.x,q.y,75,Qt.LeftButton,Qt.NoModifier);h.heldUntil=h.ticks+4;h.step++;return;}
    if(h.step===3){if(h.ticks<h.heldUntil||a.timelapsePending())return;if(!h.check(a.timelapseFrameCount()>=2&&a.selectedLayer(a.selectedBoard).content.length===0,"actual in-progress artwork checkpoint while pointer held, no document mutation"))return;const b=a.selectedBoard,q=view.screenAt(b.x+160,b.y+60);pointer.mouseMove(view,q.x,q.y,75,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
    if(h.step===4){if(a.timelapsePending())return;if(!h.check(a.selectedLayer(a.selectedBoard).content.length===1&&a.timelapseFrameCount()>=3,"actual committed artwork checkpoint"))return;const n=a.timelapseFrameCount();a.rename(a.selectedId,"Artist drawing");view.rotateView();if(!h.check(a.timelapseFrameCount()===n,"name and camera not recorded"))return;view.rotateView();view.rotateView();view.rotateView();view.rotateView();view.rotateView();view.rotateView();view.rotateView();view.rotateView();view.rotateView();view.rotateView();view.rotateView();h.point(view,a.selectedBoard,200,100);h.step++;return;}
    if(h.step===5){if(a.timelapsePending())return;if(!h.check(a.selectedLayer(a.selectedBoard).content.length===2&&a.timelapseFrameCount()>=4,"actual second edit captured"))return;h.stoppedCount=a.timelapseFrameCount();
        h.step=50;if(!h.check(a.requestTimelapseFrame(0,first=>{if(!h.check(first?.layers.length===0,"baseline disk frame"))return;
            if(!h.check(a.requestTimelapseFrame(h.stoppedCount-1,last=>{if(h.check(last?.layers[0]?.content.length===2&&a.selectedBoard.timelapse.version===2,"actual chronological disk replayable records"))h.step=51;}),"read last disk frame"))return;}),"read first disk frame"))return;return;}
    if(h.step===51){
        if(!h.check(a.setTimelapseEnabled(false)&&a.timelapseState()==="off"&&!h.get("soulTimelapseLiveIndicator")?.visible,"actual stop retaining frames and retiring live indicator"))return;h.point(view,a.selectedBoard,230,140);h.step=6;return;}
    if(h.step===6){if(!h.check(a.selectedLayer(a.selectedBoard).content.length===3&&a.timelapseFrameCount()===h.stoppedCount,"Off never records new artwork"))return;
        archiveOwner.timelapseVideo.fixtureOutput=Quickshell.env("XDG_DATA_HOME")+"/timelapse-full.mp4";
        if(!h.check(archiveOwner.timelapseVideo.start(view,"canvas",320,6,"guide"),"actual native full canvas video rendering"))return;h.step=60;return;}
    if(h.step===60){if(archiveOwner.timelapseVideo.busy)return;if(!h.check(archiveOwner.timelapseVideo.notice.includes("MP4 SAVED"),"actual encoded full silent MP4 "+archiveOwner.timelapseVideo.notice))return;
        if(!h.check(a.beginLasso(40,45)&&a.appendLasso(180,45)&&a.appendLasso(180,80)&&a.appendLasso(40,80)&&a.finishLasso(),"actual chosen crop region"))return;
        archiveOwner.timelapseVideo.fixtureOutput=Quickshell.env("XDG_DATA_HOME")+"/timelapse-crop.mp4";
        if(!h.check(archiveOwner.timelapseVideo.start(view,"selection",320,6,"guide"),"actual cropped canvas-only video"))return;h.step=61;return;}
    if(h.step===61){if(archiveOwner.timelapseVideo.busy)return;if(!h.check(archiveOwner.timelapseVideo.notice.includes("MP4 SAVED")&&a.clearRegion(),"actual encoded cropped MP4 "+archiveOwner.timelapseVideo.notice))return;
        const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};if(!h.check(a.spawnCanvas(480,360,320,240,meta,"Off canvas",null,null,false,null)&&!a.selectedBoard.timelapse&&a.timelapseState()==="off","default Off separate canvas"))return;view.centerSelected();h.point(view,a.selectedBoard,60,60);h.step=7;return;}
    if(h.step===7){if(!h.check(!a.selectedBoard.timelapse&&a.selectedLayer(a.selectedBoard).content.length===1&&a.select(h.recordingId),"Off canvas produced no recorder state"))return;console.warn("SOUL_TIMELAPSE_VIDEO_RECORDS",JSON.stringify(a.selectedBoard.timelapse));if(!h.check(archive.saveSelected(false),"save actual timelapse checkpoints"))return;h.step++;return;}
    if(h.step===8){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"saved recorder"))return;h.capture(work,"soul-timelapse-art",9);return;}
    if(h.step===9){console.warn("SOUL_TIMELAPSE_VIDEO_WRITE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold open timelapse"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const b=a.selectedBoard;if(!h.check(b.timelapse?.version===2&&!b.timelapse.enabled&&a.timelapseFrameCount()>=4&&a.selectedLayer(b).content.length===3,"exact cold receipt and stopped state"))return;h.step=22;
        if(!h.check(a.requestTimelapseFrame(a.timelapseFrameCount()-1,last=>{if(!h.check(last?.layers[0]?.content.length===2,"cold exact last recorded artwork"))return;console.warn("SOUL_TIMELAPSE_VIDEO_RECORDS",JSON.stringify(b.timelapse));console.warn("SOUL_TIMELAPSE_VIDEO_READ_PASS");Qt.quit();}),"cold disk frame read"))return;}
 }}
}
