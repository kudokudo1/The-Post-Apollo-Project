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
        }else if(tool==="pixel brush"){
            // Four crisp stepped square cells, not a pencil silhouette.
            for(const q of [[2,14],[6,10],[10,6],[14,2],[14,10]])ctx.fillRect(q[0],q[1],3.5,3.5);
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
        }else if(tool==="spray paint"){
            path([[8,7],[15,7],[15,18],[8,18]],true);path([[9,7],[9,4],[13,4],[13,7]],false);path([[10,4],[8,3],[6,3]],false);
            for(const q of [[3,2],[5,5],[2,7],[5,9]]){ctx.beginPath();ctx.arc(q[0],q[1],.8,0,Math.PI*2);ctx.fill();}
        }else if(tool==="effects"){
            path([[10,2],[12,8],[18,10],[12,12],[10,18],[8,12],[2,10],[8,8]],true);
        }else if(tool==="shape selector"){
            // Compact dashed marquee, distinct from freehand Lasso.
            ctx.setLineDash([3,2]);ctx.strokeRect(3,3,14,14);ctx.setLineDash([]);
        }else if(tool==="lasso"){
            ctx.beginPath();ctx.save();ctx.translate(10,8);ctx.rotate(.35);ctx.scale(1,.72);ctx.arc(0,0,7,0,Math.PI*2);ctx.restore();ctx.stroke();ctx.beginPath();ctx.moveTo(5,12);ctx.quadraticCurveTo(1,18,7,18);ctx.stroke();
        }else if(tool==="wand"){
            path([[6,12],[15,3],[18,6],[9,15]],true);path([[9,9],[12,12]],false);
            path([[4,12],[4,18]],false);path([[1,15],[7,15]],false);
            path([[2,6],[2,9]],false);path([[.5,7.5],[3.5,7.5]],false);
        }else if(tool==="bucket"){
            path([[3,9],[11,3],[18,10],[10,17],[3,9]],true);path([[3,9],[18,10]],false);path([[6,6],[6,2],[13,2],[13,5]],false);
        }else if(tool==="gradient"){
            path([[2,4],[18,4],[18,16],[2,16]],true);for(let i=0;i<4;i++){ctx.globalAlpha=(i+1)/4;ctx.fillRect(3+i*3.5,5,3.5,10);}ctx.globalAlpha=1;
        }else if(tool==="select"){
            path([[3,2],[3,17],[7,13],[11,18],[14,16],[10,11],[17,11],[3,2]],true);
        }else if(tool==="line"||tool==="figure"){
            path([[3,17],[17,3]],false);for(const p of [[3,17],[17,3]]){ctx.beginPath();ctx.arc(p[0],p[1],1.5,0,Math.PI*2);ctx.fill();}
        }else if(tool==="text"){
            path([[3,4],[17,4]],false);path([[10,4],[10,17]],false);path([[6,17],[14,17]],false);
        }else if(tool==="text bubble"){
            path([[2,3],[18,3],[18,14],[8,14],[4,18],[4,14],[2,14]],true);path([[5,7],[15,7]],false);path([[5,10],[12,10]],false);
        }else if(tool==="protractor"){
            ctx.beginPath();ctx.moveTo(2,15);ctx.arc(10,15,8,Math.PI,Math.PI*2);ctx.lineTo(2,15);ctx.stroke();path([[10,15],[10,8]],false);path([[10,15],[15,10]],false);
        }else if(tool==="angle selector"){
            path([[4,3],[4,17],[17,17]],false);path([[4,17],[15,6]],false);ctx.beginPath();ctx.arc(4,17,6,-Math.PI/2,0);ctx.stroke();
        }else if(tool==="hand"){
            path([[5,10],[5,4],[7,4],[7,10],[8,2],[10,2],[10,10],[11,3],[13,3],[13,10],[14,5],[16,5],[16,13],[12,18],[7,18],[3,13],[2,10],[4,9],[5,10]],true);
        }else if(tool==="eyedropper"){
            path([[2,18],[5,11],[13,3],[17,7],[9,15],[2,18]],true);path([[10,6],[14,10]],false);path([[5,11],[9,15]],false);
        }else if(tool==="blend"){
            ctx.beginPath();ctx.moveTo(3,15);ctx.bezierCurveTo(5,3,16,4,14,10);ctx.bezierCurveTo(12,15,6,11,8,8);ctx.stroke();ctx.beginPath();ctx.moveTo(17,5);ctx.bezierCurveTo(15,17,4,16,6,10);ctx.bezierCurveTo(8,5,14,9,12,12);ctx.stroke();
        }else if(tool==="mesh transform"){
            path([[3,3],[17,3],[17,17],[3,17]],true);path([[10,3],[10,17]],false);path([[3,10],[17,10]],false);for(const y of [3,10,17])for(const x of [3,10,17]){ctx.fillRect(x-1.2,y-1.2,2.4,2.4);}
        }else if(tool==="eraser"){
            path([[2,13],[12,3],[18,9],[8,19],[2,13]],true);
            path([[7,8],[13,14]],false);
            path([[9,19],[17,19]],false);
        }
    }
}
