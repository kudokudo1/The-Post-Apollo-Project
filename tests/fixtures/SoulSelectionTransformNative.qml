import QtQuick
import QtQuick.Window
import "../../widgets/SoulSelectionTransform.js" as Transform
Window {
    width: 16; height: 8; visible: true; color:"transparent"
    property bool complete:false
    property string result:""
    Canvas {
        anchors.fill:parent
        onPaint:{
            if(complete)return
            try{
                const c=getContext("2d")
                c.clearRect(0,0,16,8)
                c.fillStyle="#ff0000";c.fillRect(1,1,1,1)
                c.fillStyle="rgba(0,0,255,0.5)";c.fillRect(2,1,1,1)
                c.fillStyle="#00ff00";c.fillRect(2,2,1,1) // excluded
                const src=c.getImageData(0,0,8,8).data
                const crop=Transform.crop(src,8,8,[{x:1,y:1,w:2},{x:1,y:2,w:1}])
                if(!crop.ok||crop.payload.rgba[7] < 126||crop.payload.rgba[7]>129)throw Error("source alpha")
                const p=Transform.transform(crop.payload,{a:0,b:1,c:-1,d:0,tx:4,ty:0},8,8)
                if(!p.ok||!Transform.validPayload(p.payload))throw Error("transform")
                const q=p.payload
                for(let y=0;y<q.height;y++)for(let x=0;x<q.width;x++){
                    const i=(y*q.width+x)*4
                    if(!q.rgba[i+3])continue
                    c.fillStyle="rgba("+q.rgba[i]+","+q.rgba[i+1]+","+q.rgba[i+2]+","+(q.rgba[i+3]/255)+")"
                    c.fillRect(8+q.x+x,q.y+y,1,1)
                }
                const sampled=c.getImageData(9,1,2,2).data
                if(sampled[3]!==0||sampled[4]!==255||sampled[7]!==255||
                  sampled[11]!==0||sampled[14]!==255||sampled[15]<126||sampled[15]>129)
                    throw Error("rotation alpha or excluded artwork: "+Array.from(sampled))
                result="PASS actual Canvas RGBA crop, rotation, half-alpha preservation, excluded green and selected transparent pixels"
            }catch(e){result=String(e)}
            complete=true
        }
    }
}
