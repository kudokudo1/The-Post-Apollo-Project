import QtQuick

// Original geometric glyphs. No external icon font or network assets.
Canvas {
    id: root
    property string symbol: "play"
    property color ink: "#DCF3FA"
    property color stopColor: "#D16041"
    implicitWidth: 28
    implicitHeight: 24
    onSymbolChanged: requestPaint()
    onInkChanged: requestPaint()
    onStopColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    Component.onCompleted: requestPaint()
    function polygon(ctx,points,color) {
        ctx.beginPath();
        ctx.moveTo(points[0][0],points[0][1]);
        for(let i=1;i<points.length;i++) ctx.lineTo(points[i][0],points[i][1]);
        ctx.closePath();ctx.fillStyle=color;ctx.fill();
    }
    onPaint: {
        const ctx=getContext("2d");ctx.reset();
        const scale=Math.min(width/32,height/24);
        ctx.translate((width-32*scale)/2,(height-24*scale)/2);ctx.scale(scale,scale);
        ctx.fillStyle=ink;
        if(symbol==="play") polygon(ctx,[[9,3],[25,12],[9,21]],ink);
        else if(symbol==="pause"){ctx.fillRect(9,3,5,18);ctx.fillRect(18,3,5,18);}
        else if(symbol==="rewind"){
            polygon(ctx,[[15,3],[2,12],[15,21]],ink);
            polygon(ctx,[[29,3],[16,12],[29,21]],ink);
        } else if(symbol==="forward"){
            polygon(ctx,[[3,3],[16,12],[3,21]],ink);
            polygon(ctx,[[17,3],[30,12],[17,21]],ink);
        } else if(symbol==="previous"){
            polygon(ctx,[[24,3],[9,12],[24,21]],ink);
            ctx.fillRect(4,3,3,18);
        } else if(symbol==="next"){
            polygon(ctx,[[8,3],[23,12],[8,21]],ink);
            ctx.fillRect(25,3,3,18);
        } else if(symbol==="stop"){
            polygon(ctx,[[9,1],[23,1],[27,5],[27,19],[23,23],[9,23],[5,19],[5,5]],ink);
            polygon(ctx,[[10,2.5],[22,2.5],[25.5,6],[25.5,18],[22,21.5],[10,21.5],[6.5,18],[6.5,6]],stopColor);
            ctx.fillStyle=ink;ctx.fillRect(11,7,10,10);
        }
    }
}
