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
        ctx.strokeStyle=ink;ctx.fillStyle=ink;ctx.lineWidth=1.55;ctx.lineCap=tool==="eraser"?"round":"butt";ctx.lineJoin=tool==="eraser"?"round":"miter";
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
        }else if(tool==="brush"){
            // Short geometric ferrule, then a curved fire-like tuft tapering down-left.
            ctx.beginPath();ctx.moveTo(14,2);ctx.lineTo(18,6);ctx.lineTo(16,8);
            ctx.bezierCurveTo(16.2,11.3,13.6,13.2,10.6,14.6);
            ctx.bezierCurveTo(9,15.3,9,17.1,6.3,17.8);
            // Curved open cleft between the second and longest tufts.
            ctx.bezierCurveTo(7.7,15.5,6.5,14.4,6.6,13.6);
            ctx.bezierCurveTo(5.7,15.6,4,17.8,1.5,18.8);
            ctx.bezierCurveTo(3,15.2,1.8,12.4,4.1,10);
            // A second open cleft separates the upper swept patch.
            ctx.bezierCurveTo(3.9,11.7,4.7,12.5,5.5,12.6);
            ctx.bezierCurveTo(5.1,9.6,9.4,6.6,12,4);ctx.closePath();ctx.stroke();
            path([[12,4],[16,8]],false);
            ctx.beginPath();ctx.moveTo(13.4,6.5);ctx.bezierCurveTo(11.3,9.3,12.2,11.4,9.2,12.9);ctx.stroke();
        }else if(tool==="eraser"){
            path([[2,13],[12,3],[18,9],[8,19],[2,13]],true);
            path([[7,8],[13,14]],false);
            path([[9,19],[17,19]],false);
        }
    }
}
