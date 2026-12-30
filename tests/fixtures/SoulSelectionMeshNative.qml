import QtQuick
import QtQuick.Window
import "../../widgets/SoulSelectionTransform.js" as Selection
import "../../widgets/SoulSelectionMesh.js" as Mesh
Window{
    id:root;width:16;height:8;visible:true;color:"transparent"
    property bool complete:false
    property string result:""
    Canvas{
        anchors.fill:parent;renderTarget:Canvas.Image
        onPaint:{
            if(root.complete)return;
            try{
                const c=getContext("2d");c.clearRect(0,0,width,height);
                c.fillStyle="rgba(255,0,0,0.5)";c.fillRect(2,2,1,1);
                c.fillStyle="#00ff00";c.fillRect(4,4,1,1); // excluded real artwork
                const sample=c.getImageData(0,0,8,8).data;
                const source=Selection.crop(sample,8,8,[{x:1,y:1,w:4},{x:1,y:2,w:4},{x:1,y:3,w:4},{x:1,y:4,w:3}]);
                if(!source.ok)throw Error("source crop");
                const grid=Mesh.defaultPoints(source.payload);grid[4]=[4,3];
                const out=Mesh.transform(source.payload,grid,8,8);
                if(!out.ok||!Selection.validPayload(out.payload))throw Error("actual mesh");
                const q=out.payload;
                for(let y=0;y<q.height;y++)for(let x=0;x<q.width;x++){
                    const i=(y*q.width+x)*4;if(!q.rgba[i+3])continue;
                    c.fillStyle="rgba("+q.rgba[i]+","+q.rgba[i+1]+","+q.rgba[i+2]+","+(q.rgba[i+3]/255)+")";
                    c.fillRect(8+q.x+x,q.y+y,1,1);
                }
                const raster=c.getImageData(8,0,8,8).data;
                const pixel=(x,y)=>{const i=(y*8+x)*4;return [raster[i],raster[i+1],raster[i+2],raster[i+3]];};
                const redA=pixel(2,2),redB=pixel(3,2),outside=pixel(4,4),clear=pixel(1,1);
                if(!(redA[0]===255&&redA[3]>=126&&redA[3]<=129&&redB[0]===255&&redB[3]===redA[3]&&outside[3]===0&&clear[3]===0))
                    throw Error("mesh raster "+JSON.stringify([redA,redB,outside,clear]));
                grid[4]=grid[0];if(Mesh.validateMesh(grid).ok)throw Error("fold admitted");
                root.result="PASS actual Qt RGBA sample, nonlinear 3×3 inverse red pixel duplication with half alpha, excluded green, selected transparent mask, fold refused";
            }catch(e){root.result=String(e);}
            root.complete=true;
        }
    }
}
