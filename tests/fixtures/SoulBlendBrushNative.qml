import QtQuick
import QtQuick.Window
import "../../widgets/SoulBlendBrushPolicy.js" as Brush
Window {
    id:root;width:48;height:12;visible:true;color:"transparent"
    property bool complete:false
    property string result:""
    Canvas{
        anchors.fill:parent;renderTarget:Canvas.Image
        onPaint:{
            if(root.complete)return;
            try{
                const c=getContext("2d");c.clearRect(0,0,48,12);
                c.fillStyle="rgba(255,0,0,0.5)";c.fillRect(0,0,9,12);
                c.fillStyle="#00ff00";c.fillRect(1,0,2,1); // untouched artwork
                const raw=c.getImageData(0,0,24,12).data;
                const q=Brush.smudge(raw,24,12,[[5.5,5.5],[18.5,5.5]],3,100);
                if(!q.ok||!q.changedRuns.length)throw Error("native brush output");
                // Render exact output into isolated second artwork tile.
                // Use real Canvas source-over pixels; no putImageData shim.
                for(let y=0;y<12;y++)for(let x=0;x<24;x++){
                    const i=(y*24+x)*4;
                    if(q.rgba[i+3]){
                        c.fillStyle="rgba("+q.rgba[i]+","+q.rgba[i+1]+","+q.rgba[i+2]+","+(q.rgba[i+3]/255)+")";
                        c.fillRect(24+x,y,1,1);
                    }
                }
                const out=c.getImageData(24,0,24,12).data;
                const pixel=(x,y)=>{const i=(y*24+x)*4;return [out[i],out[i+1],out[i+2],out[i+3]];};
                const carried=pixel(11,5),trailing=pixel(14,5),outside=pixel(1,0),untouched=pixel(23,11);
                if(!(carried[0]>245&&carried[1]===0&&carried[2]===0&&carried[3]>0&&carried[3]<128&&
                     trailing[0]>245&&trailing[3]>0&&outside[1]===255&&outside[3]===255&&untouched[3]===0))
                    throw Error("native transported pigment "+JSON.stringify([carried,trailing,outside,untouched]));
                if(pixel(8,5)[3]>=128)throw Error("actual source opacity did not mix");
                // Validate each native output alpha against exact helper bytes
                // (RGB quantization is inherent in Qt's premultiplied target).
                for(let i=3;i<out.length;i+=4)if(Math.abs(out[i]-q.rgba[i])>1)throw Error("native alpha mismatch");
                root.result="PASS actual native half-alpha red pigment transported through clear pixels, source alpha mixed, green outside unchanged, exact output alpha";
            }catch(e){root.result=String(e);}
            root.complete=true;
        }
    }
}
