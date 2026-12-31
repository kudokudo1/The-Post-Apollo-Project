import QtQuick
import Quickshell
import "widgets"
ShellRoot{
    id:h
    property int stage:0
    property int admitted:0
    property int currentCount:0
    property string boardId:""
    property bool reading:Quickshell.env("SOUL_TIMELAPSE_LONG_PHASE")==="read"
    SoulArtboardDraft{id:doc}
    SoulLayoutDraft{id:layout}
    SoulCanvasArchiveReader{id:archive;doc:doc}
    Window{id:window;visible:true;width:1000;height:720;color:"#14101f"
        SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:archive;editorOpen:false;artboardOpen:false;helpOpen:false}
    }
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const child of item.children??[]){const r=find(child,name);if(r)return r;}return null;}
    function check(ok,label){if(!ok){console.error("SOUL_TIMELAPSE_LONG_NATIVE_FAIL",stage,label,doc.notice,JSON.stringify(doc.selectedBoard?.timelapse));Qt.callLater(()=>Qt.exit(1));}return ok;}
    Timer{interval:10;repeat:true;running:true;onTriggered:{
        if(h.stage===0){
            if(h.reading){if(archive.refresh())h.stage=20;return;}
            const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};
            if(!h.check(doc.spawnCanvas(300,300,64,64,meta,"Long timeline",null,40,true),"new explicit recording"))return;
            h.boardId=doc.selectedId;h.stage=1;return;
        }
        if(h.stage===1){
            if(doc.timelapsePending())return;
            if(!h.check(doc.timelapseFrameCount()===1&&doc.selectedBoard.timelapse.version===2,"acknowledged disk baseline"))return;
            if(!h.check(doc.beginStroke(12,12,"#ff0000",3,100,"pen")&&doc.appendStroke(40,40)&&doc.commitStroke(),"actual artwork edit"))return;
            h.stage=2;return;
        }
        if(h.stage===2){
            if(doc.timelapsePending())return;
            if(!h.check(doc.timelapseState()==="recording","recording not capped"))return;
            if(h.admitted===520){h.stage=3;return;}
            for(let i=0;i<4&&h.admitted<520;i++){
                if(!h.check(doc.setLayerOpacity("layer-1",h.admitted%2===0?50:51),"actual layer opacity edit"))return;
                h.admitted++;
            }
            return;
        }
        if(h.stage===3){
            if(doc.timelapsePending())return;
            if(!h.check(doc.timelapseFrameCount()===522&&doc.timelapseBytes()>128000&&doc.setTimelapseEnabled(false),"522 exact frames beyond legacy cap"))return;
            h.stage=4;return;
        }
        if(h.stage===4){if(!h.check(archive.saveSelected(false),"archive compact reference"))return;h.stage=5;return;}
        if(h.stage===5){if(archive.busy)return;if(!h.check(!!doc.selectedBoard.archiveRef,"save actual receipt"))return;console.warn("SOUL_TIMELAPSE_LONG_WRITE_PASS",doc.timelapseFrameCount(),doc.timelapseBytes());Qt.quit();}
        if(h.stage===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold open"))return;h.stage=21;return;}
        if(h.stage===21){
            if(archive.busy)return;
            if(!h.check(doc.timelapseFrameCount()===522&&doc.timelapseState()==="off","cold receipt, same complete frame count"))return;
            h.stage=22;
            if(!h.check(doc.requestTimelapseFrame(521,frame=>{if(h.check(frame?.layers[0]?.opacity===51&&frame.layers[0].content[0].color==="#ff0000","exact final cold frame"))h.stage=23;}),"actual disk materialization"))return;
            return;
        }
        if(h.stage===23){
            if(!h.check(doc.setTimelapseEnabled(true),"explicit cold resume"))return;
            h.stage=24;return;
        }
        if(h.stage===24){
            if(doc.timelapsePending())return;
            if(!h.check(doc.timelapseFrameCount()===522&&doc.setLayerOpacity("layer-1",75),"dedup resume, new real edit"))return;
            h.stage=25;return;
        }
        if(h.stage===25){
            if(doc.timelapsePending())return;
            if(!h.check(doc.timelapseFrameCount()===523&&doc.setTimelapseEnabled(false),"continued chronology"))return;
            const view=h.find(work,"soulWorkspaceViewport");if(!view)return;
            archive.timelapseVideo.fixtureOutput=Quickshell.env("XDG_DATA_HOME")+"/long-native.mp4";
            if(!h.check(archive.timelapseVideo.start(view,"canvas",320,12,"neutral"),"actual long native artwork video export"))return;
            h.stage=26;return;
        }
        if(h.stage===26){
            if(archive.timelapseVideo.busy)return;
            if(!h.check(archive.timelapseVideo.notice.includes("MP4 SAVED"),"exact stream export "+archive.timelapseVideo.notice))return;
            console.warn("SOUL_TIMELAPSE_LONG_READ_PASS",doc.timelapseFrameCount());Qt.quit();
        }
    }}
    Timer{interval:300000;running:true;repeat:false;onTriggered:h.check(false,"bounded test deadline")}
}
