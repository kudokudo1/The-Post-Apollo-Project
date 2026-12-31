import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool guard:false
 property int seed:1
 property var original:null
 property var placed:null
 property var refreshed:null
 property bool pixelsDone:false
 property var samples:[]
 TestEvent{id:pointer}
 SoulArtboardDraft{id:doc}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archive;doc:doc}
 // Synthetic image data is copied only into this disposable Sway session.
 Process{
    id:clipboard
    command:["/usr/bin/python3","-B","-c","import io,sys,subprocess;from PIL import Image;seed=int(sys.argv[1]);im=Image.new('RGBA',(10,8) if seed==1 else (8,6),(0,0,0,0));im.paste((255,0,0,255) if seed==1 else (0,0,255,255),(0,0,im.width//2,im.height));out=io.BytesIO();im.save(out,format='PNG');subprocess.run(['/usr/bin/wl-copy','--type','image/png'],input=out.getvalue(),stdout=subprocess.DEVNULL,check=True)",String(h.seed)]
    onExited:code=>{if(!h.check(code===0,"synthetic private clipboard transport"))return;h.step=h.seed===1?2:8;}
 }
 Window{id:window;visible:true;width:1400;height:900;color:"#14101f"
    SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:archive;editorOpen:false;artboardOpen:false;helpOpen:false}
    SoulArtworkSampler{id:proofSampler;onCompleted:(token,rgba,w,hh)=>{const l=doc.selectedLayer(doc.selectedBoard),o=l.content[0].object;
        const a=(Math.floor(o.y+o.height/2)*w+Math.floor(o.x+o.width/4))*4,b=(Math.floor(o.y+o.height/2)*w+Math.floor(o.x+o.width*.8))*4;
        h.samples=[rgba.slice(a,a+4),rgba.slice(b,b+4)];h.pixelsDone=true;
    };onRefused:(token,why)=>h.check(false,why)}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n);}
 function check(ok,label){if(!ok){console.error("SOUL_FILE_OBJECT_FAIL",step,label,doc.notice,archive.notice,JSON.stringify(samples));Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function action(id){const i=get("soulLayer_"+id),scroll=get("soulLayerScroll");if(!i||!scroll)return false;const at=i.mapToItem(scroll.contentItem,0,0);scroll.contentY=Math.max(0,Math.min(scroll.contentHeight-scroll.height,at.y-2));return click(i);}
 function drag(v,i,dx,dy){const p=i.mapToItem(v,i.width/2,i.height/2);pointer.mousePress(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,p.x+dx,p.y+dy,40,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(v,p.x+dx,p.y+dy,Qt.LeftButton,Qt.NoModifier,0);}
 function sample(){pixelsDone=false;return proofSampler.start(step,doc.selectedBoard,doc.layerList(doc.selectedBoard),64,64,true,0,0);}
 function colorIs(index){return samples.length===2&&samples[0][index]>=245&&samples[0][3]===255&&samples[1][3]<=4;}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.guard)return;h.guard=true;try{
    if(++h.ticks>180){h.check(false,"timeout");return;}
    const v=h.get("soulWorkspaceViewport");if(!v)return;
    if(h.step===0){window.requestActivate();v.forceActiveFocus();if(!window.active)return;
       if(Quickshell.env("SOUL_SNAP_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
       if(!h.check(doc.spawnCanvas(300,300,64,64,{dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null},"File Object proof"),"actual page"))return;v.centerSelected();h.step=1;clipboard.running=true;return;}
    if(h.step===2){if(!h.check(h.click(h.get("soulRailTool_layer")),"L opens"))return;h.step++;return;}
    if(h.step===3){if(!h.check(h.action("file"),"actual File Object submenu"))return;h.step++;return;}
    if(h.step===4){if(!h.check(h.action("file-clipboard")&&archive.busy,"native File Object command uses actual archive clipboard owner"))return;h.step++;return;}
    if(h.step===5){if(archive.busy)return;const l=doc.selectedLayer(doc.selectedBoard),m=l?.content?.[0];
       if(!h.check(l?.storageType==="file-object"&&m.object.revision===1&&m.width===10&&m.height===8&&doc.selectedBoard.assetSources[m.sha256].endsWith("/"+m.sha256+".png")&&!doc.beginStroke(20,20,"#00ff00",3,100,"pencil"),"managed digest source, immutable pigment"))return;
       h.original=doc.copy(m);if(!h.check(h.action("file-edit")&&!work.layerOpen,"same Operation tool edits object placement"))return;h.step++;return;}
    if(h.step===6){const move=h.get("soulFileObjectMove_layer-2");if(!move)return;h.drag(v,move,10,5);h.step++;return;}
    if(h.step===7){const m=doc.selectedLayer(doc.selectedBoard).content[0],resize=h.get("soulFileObjectResize_layer-2");if(!h.check(m.object.x>h.original.object.x&&m.object.y>h.original.object.y&&resize,"actual move persisted"))return;
       h.drag(v,resize,10,5);h.seed=2;h.step=70;clipboard.running=true;return;}
    if(h.step===8){h.placed=doc.copy(doc.selectedLayer(doc.selectedBoard).content[0]);
       if(!h.check(h.placed.object.width>h.original.object.width&&h.placed.object.height>h.original.object.height&&doc.undoEdit()&&doc.selectedLayer(doc.selectedBoard).content[0].object.width===h.original.object.width&&doc.redoEdit()&&JSON.stringify(doc.selectedLayer(doc.selectedBoard).content[0])===JSON.stringify(h.placed)&&h.sample(),"actual resized source sample"))return;h.step++;return;}
    if(h.step===9){if(!h.pixelsDone)return;if(!h.check(h.colorIs(0)&&h.click(h.get("soulRailTool_layer")),"actual red source and alpha at edited placement"))return;h.step++;return;}
    if(h.step===10){if(!h.check(h.action("file"),"reopen File Object commands"))return;h.step++;return;}
    if(h.step===11){if(!h.check(h.action("file-refresh-clipboard")&&archive.busy,"explicit refresh from actual private clipboard"))return;h.step++;return;}
    if(h.step===12){if(archive.busy)return;const m=doc.selectedLayer(doc.selectedBoard).content[0];h.refreshed=doc.copy(m);
       if(!h.check(m.object.revision===2&&m.sha256!==h.placed.sha256&&m.width===8&&m.height===6&&m.object.x===h.placed.object.x&&m.object.width===h.placed.object.width&&h.sample(),"new immutable source digest, exact placement retained"))return;h.step++;return;}
    if(h.step===13){if(!h.pixelsDone)return;if(!h.check(h.colorIs(2)&&doc.undoEdit()&&JSON.stringify(doc.selectedLayer(doc.selectedBoard).content[0])===JSON.stringify(h.placed)&&doc.redoEdit()&&JSON.stringify(doc.selectedLayer(doc.selectedBoard).content[0])===JSON.stringify(h.refreshed),"actual blue refresh pixels, exact source Undo and Redo"))return;
       if(!h.check(h.click(h.get("soulLayerBack"))&&archive.saveSelected(false),"save managed File Object project"))return;h.step++;return;}
    if(h.step===14){if(archive.busy)return;if(!h.check(doc.selectedBoard.archiveRef,"persisted source"))return;console.info("SOUL_FILE_OBJECT_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold archive open"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const l=doc.selectedLayer(doc.selectedBoard),m=l?.content?.[0];
       if(!h.check(l?.storageType==="file-object"&&m.object.revision===2&&m.width===8&&m.height===6&&m.object.width>10&&m.object.x>27&&h.sample(),"cold exact source and placement"))return;h.step++;return;}
    if(h.step===22){if(!h.pixelsDone)return;if(!h.check(h.colorIs(2),"cold actual blue source and transparent half"))return;console.info("SOUL_FILE_OBJECT_PASS");Qt.quit();}
    }finally{h.guard=false;}
 }}
}
