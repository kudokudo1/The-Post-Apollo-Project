import QtQuick
import QtQuick.Window
import "../../widgets/SoulSparseRegionPolicy.js" as Sparse

Window{
    id:root
    width:300;height:300;color:"#14101f";visible:true
    property bool complete:false
    property string result:""
    property var job:null
    property var request:null
    property var contiguousResult:null
    property int stage:0
    function finish(text){result=text;complete=true;}
    function check(ok,why){if(!ok)finish("FAIL "+why);return ok;}
    function begin(contiguous){
        job=Sparse.beginWand(640,520,250,120,0,contiguous);request=null;
    }
    function advance(){
        if(complete||request||!job)return;
        if(job.state==="complete"){
            const r=Sparse.result(job);
            if(!check(r.ok&&Sparse.validRuns(640,520,r.runs)&&Sparse.contains(r.runs,20,270)
                 &&Sparse.contains(r.runs,499,400),"absolute native tile seam mask"))return;
            if(stage===0){
                if(!check(!Sparse.contains(r.runs,21,269)&&!Sparse.contains(r.runs,602,22)
                    &&job.sampledTiles>1&&job.sampledTiles<job.totalTiles,"true contiguous excludes diagonal and island"))return;
                contiguousResult=r;stage=1;begin(false);return;
            }
            if(!check(Sparse.contains(r.runs,21,269)&&Sparse.contains(r.runs,602,22)
                &&r.pixels-contiguousResult.pixels===26&&job.sampledTiles===job.totalTiles,"native global exact disconnected mask"))return;
            const q=Sparse.lasso(2480,3508,[[100,100],[2400,100],[2400,3400],[100,3400]]);
            if(!check(q.ok&&q.pixels===7590000&&q.runs.length===3300,"A4 logical sparse lasso"))return;
            const shape=Sparse.combine(2480,3508,q.runs,q.runs,"subtract");
            if(!check(shape.ok&&shape.pixels===0&&shape.runs.length===0,"empty interval subtraction"))return;
            finish("PASS actual Qt Canvas RGBA, native asynchronous seam flood and global; sparse A4 lasso and algebra");return;
        }
        if(job.state!=="sampling"){finish("FAIL "+job.reason);return;}
        request=Sparse.nextTile(job);
        if(!request){finish("FAIL missing request "+job.state);return;}
        tile.requestPaint();
    }
    Component.onCompleted:begin(true)
    Timer{interval:30;repeat:true;running:!root.complete;onTriggered:root.advance()}
    Canvas{
        id:tile
        width:root.request?.width??1;height:root.request?.height??1
        visible:true
        renderTarget:Canvas.Image
        onPaint:{
            const r=root.request;if(!r||root.complete)return;
            const ctx=getContext("2d");ctx.reset();ctx.clearRect(0,0,width,height);
            ctx.fillStyle="#0000ff";ctx.fillRect(0,0,width,height);
            ctx.fillStyle="#ff0000";
            // Actual native RGBA readback of absolute logical artwork
            // rendered into only the requested tile, including edge tiles.
            function rect(x,y,w,h){ctx.fillRect(x-r.x,y-r.y,w,h);}
            rect(240,120,260,1);rect(499,120,1,281);
            rect(20,400,480,1);rect(20,270,1,131);
            rect(21,269,1,1);rect(600,20,5,5);
            const data=ctx.getImageData(0,0,width,height).data;
            const receipt=Sparse.acceptTile(root.job,r,data);
            root.request=null;
            if(!receipt.ok)root.finish("FAIL "+receipt.reason);
        }
    }
}
