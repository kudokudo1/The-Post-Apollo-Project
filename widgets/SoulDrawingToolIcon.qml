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
        ctx.strokeStyle=ink;ctx.fillStyle=ink;ctx.lineWidth=1.55;ctx.lineCap="round";ctx.lineJoin="round";
        function path(points,closed=false,fill=false){
            ctx.beginPath();ctx.moveTo(points[0][0],points[0][1]);
            for(let i=1;i<points.length;i++)ctx.lineTo(points[i][0],points[i][1]);
            if(closed)ctx.closePath();
            if(fill)ctx.fill();else ctx.stroke();
        }
        if(tool==="pen"){
            // Fountain nib with shoulder and ink slit.
            path([[3,17],[5,8],[12,5],[16,9],[13,15],[3,17]],true);
            path([[12,5],[15,2],[18,5],[16,9]],false);
            path([[3,17],[9,11]],false);
            ctx.beginPath();ctx.arc(9.5,10.5,1.15,0,Math.PI*2);ctx.fill();
        }else if(tool==="pencil"){
            path([[2,18],[4,11],[14,2],[18,6],[8,16],[2,18]],true);
            path([[4,11],[8,16]],false);path([[12,4],[16,8]],false);
            path([[2,18],[4,15],[5,17]],true,true);
        }else if(tool==="brush"){
            path([[8,11],[14,3],[17,2],[18,5],[11,13]],true);
            path([[8,11],[11,13],[8,16],[3,18],[2,17],[4,13],[8,11]],true);
            path([[4,13],[7,15]],false);
        }else if(tool==="eraser"){
            path([[2,13],[12,3],[18,9],[8,19],[2,13]],true);
            path([[7,8],[13,14]],false);
            path([[9,19],[17,19]],false);
        }
    }
}
