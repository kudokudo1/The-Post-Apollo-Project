import QtQuick

// Original geometric glyphs. No external icon font or network assets.
Canvas {
    id: root
    property string symbol: "play"
    property color ink: "#DCF3FA"
    property color stopColor: "#D16041"
    property color engravedCut: "transparent"
    property color engravedLip: "transparent"
    property real engravedDepth: 0.80
    property real engravedLeftDepth: 0.55
    implicitWidth: 28
    implicitHeight: 24
    onSymbolChanged: requestPaint()
    onInkChanged: requestPaint()
    onStopColorChanged: requestPaint()
    onEngravedCutChanged: requestPaint()
    onEngravedLipChanged: requestPaint()
    onEngravedDepthChanged: requestPaint()
    onEngravedLeftDepthChanged: requestPaint()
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
        if (scale <= 0) return;
        ctx.translate((width-32*scale)/2,(height-24*scale)/2);ctx.scale(scale,scale);
        // Paint both walls of the incision in the same glyph texture.
        if (engravedCut.a > 0) {
            ctx.save(); ctx.translate(-engravedLeftDepth/scale, -engravedDepth/scale);
            drawSymbol(ctx, engravedCut, engravedCut);
            ctx.restore();
        }
        if (engravedLip.a > 0) {
            ctx.save(); ctx.translate(0.55/scale, 1.45/scale);
            drawSymbol(ctx, engravedLip, engravedLip);
            ctx.restore();
        }
        drawSymbol(ctx, ink, stopColor);
    }
    function drawSymbol(ctx, tone, stopFill) {
        ctx.fillStyle=tone;
        if(symbol==="play") polygon(ctx,[[9,3],[25,12],[9,21]],tone);
        else if(symbol==="pause"){ctx.fillRect(9,3,5,18);ctx.fillRect(18,3,5,18);}
        else if(symbol==="rewind"){
            polygon(ctx,[[15,3],[2,12],[15,21]],tone);
            polygon(ctx,[[29,3],[16,12],[29,21]],tone);
        } else if(symbol==="forward"){
            polygon(ctx,[[3,3],[16,12],[3,21]],tone);
            polygon(ctx,[[17,3],[30,12],[17,21]],tone);
        } else if(symbol==="previous"){
            polygon(ctx,[[24,3],[9,12],[24,21]],tone);
            ctx.fillRect(4,3,3,18);
        } else if(symbol==="next"){
            polygon(ctx,[[8,3],[23,12],[8,21]],tone);
            ctx.fillRect(25,3,3,18);
        } else if(symbol==="hush"){
            // A compact original profile and finger-to-lips gesture.
            // The round button cap supplies the enclosing circle.
            ctx.strokeStyle=tone;
            ctx.lineWidth=2.15;
            ctx.lineJoin="round";
            ctx.lineCap="round";
            ctx.beginPath();
            ctx.moveTo(10.5,2.4);
            ctx.lineTo(10.1,6.5);
            ctx.lineTo(14.5,10.2);
            ctx.lineTo(11.6,11.7);
            ctx.lineTo(12.8,14);
            ctx.lineTo(10.5,15);
            ctx.quadraticCurveTo(10.6,20.7,4.5,21.2);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(17.7,21.5);
            ctx.lineTo(17.7,10);
            ctx.quadraticCurveTo(17.7,7.4,20.2,7.7);
            ctx.quadraticCurveTo(22.2,7.9,22.2,10.1);
            ctx.lineTo(22.2,14.7);
            ctx.quadraticCurveTo(28.1,14.7,28.1,18.7);
            ctx.lineTo(27,21.5);
            ctx.stroke();
        } else if(symbol==="four-point-star"){
            polygon(ctx,[[16,2],[19.25,8.75],[26,12],[19.25,15.25],[16,22],
                         [12.75,15.25],[6,12],[12.75,8.75]],tone);
        } else if(symbol==="eject"){
            // Same 15x18 triangular arrow and 3x18 bar as Next,
            // stood upright with the bar behind the arrow.
            polygon(ctx,[[7,17],[16,2],[25,17]],tone);
            ctx.fillStyle=tone;ctx.fillRect(7,19,18,3);
        } else if(symbol==="record"){
            ctx.beginPath();
            ctx.arc(16,12,8,0,2*Math.PI);
            ctx.fill();
        } else if(symbol==="stop"){
            polygon(ctx,[[9,1],[23,1],[27,5],[27,19],[23,23],[9,23],[5,19],[5,5]],tone);
            polygon(ctx,[[10,2.5],[22,2.5],[25.5,6],[25.5,18],[22,21.5],[10,21.5],[6.5,18],[6.5,6]],stopFill);
            ctx.fillStyle=tone;ctx.fillRect(11,7,10,10);
        }
    }
}
