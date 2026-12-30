import QtQuick
import "../components"
import "SoulTransparencyPaint.js" as Guide

// Pointer-adjacent display only; no input, document writes or extra sky request.
Canvas {
    id:preview
    objectName:"soulRightEyedropperPreview"
    width:48;height:48
    required property var original
    required property var sampled
    required property var board
    required property var stars
    onOriginalChanged:requestPaint()
    onSampledChanged:requestPaint()
    onBoardChanged:requestPaint()
    onStarsChanged:requestPaint()
    onVisibleChanged:if(visible)requestPaint()
    onPaint:{
        const c=getContext("2d"),r=width/2-1;
        c.reset();c.clearRect(0,0,width,height);
        function half(ink,top){
            c.save();c.beginPath();c.arc(width/2,height/2,r,0,Math.PI*2);c.clip();
            c.beginPath();c.rect(0,top?0:height/2,width,height/2);c.clip();
            if(!ink||ink[3]===0){
                c.fillStyle=Colors.black;c.fillRect(0,0,width,height);
                Guide.paint(c,width,height,.45,preview.board?.skySeed??1,preview.board?.skyGuide??null,preview.stars,0,0,width,height,4,0,true);
            }else{
                // Existing color selection preserves chroma for any nonzero alpha.
                c.fillStyle=Qt.rgba(ink[0]/255,ink[1]/255,ink[2]/255,1);c.fillRect(0,0,width,height);
            }
            c.restore();
        }
        half(original,true);half(sampled??original,false);
        c.strokeStyle=Colors.white;c.lineWidth=1;
        c.beginPath();c.arc(width/2,height/2,r,0,Math.PI*2);c.stroke();
        c.beginPath();c.moveTo(1,height/2);c.lineTo(width-1,height/2);c.stroke();
    }
}
