import QtQuick

// Original compact line-art specimens. Tips/work faces point down-left;
// state ink comes directly from the shared ActionButton.
Canvas{
    id:icon
    required property string tool
    required property color ink
    objectName:"soulDrawingToolIcon_"+tool
    renderTarget:Canvas.Image
    onToolChanged:requestPaint();onInkChanged:requestPaint()
    onWidthChanged:requestPaint();onHeightChanged:requestPaint()
    onPaint:{
        if(width<=0||height<=0)return;
        const ctx=getContext("2d");ctx.reset();ctx.clearRect(0,0,width,height);
        const scale=Math.min(width,height)/20;
        ctx.translate((width-20*scale)/2,(height-20*scale)/2);ctx.scale(scale,scale);
        ctx.strokeStyle=ink;ctx.fillStyle=ink;ctx.lineWidth=1.55;ctx.lineCap=tool==="pencil"||tool==="eraser"?"round":"butt";ctx.lineJoin=tool==="pencil"||tool==="eraser"?"round":"miter";
        function path(points,closed=false,fill=false){
            ctx.beginPath();ctx.moveTo(points[0][0],points[0][1]);
            for(let i=1;i<points.length;i++)ctx.lineTo(points[i][0],points[i][1]);
            if(closed)ctx.closePath();
            if(fill)ctx.fill();else ctx.stroke();
        }
        if(tool==="pen"){
            // Isolated geometric chisel nib; the straight writing face is 45°.
            path([[2,14],[6,18],[15,12],[18,8],[12,2],[8,5],[2,14]],true);
            path([[4,16],[10,10]],false);
            ctx.beginPath();ctx.arc(10,10,1.15,0,Math.PI*2);ctx.fill();
        }else if(tool==="pencil"){
            path([[2,18],[4,11],[14,2],[18,6],[8,16],[2,18]],true);
            path([[4,11],[8,16]],false);path([[12,4],[16,8]],false);
            path([[2,18],[4,15],[5,17]],true,true);
        }else if(tool==="brush"){
            // Brush head only: ferrule and straight broad chisel bristle face.
            path([[2,11],[9,18],[18,9],[11,2]],true);
            path([[8,5],[15,12]],false);
            path([[5,14],[11,8]],false);
            path([[7,16],[13,10]],false);
        }else if(tool==="eraser"){
            path([[2,13],[12,3],[18,9],[8,19],[2,13]],true);
            path([[7,8],[13,14]],false);
            path([[9,19],[17,19]],false);
        }
    }
}
