import QtQuick
import QtQuick.Window
import "../../widgets/SoulRegionPolicy.js" as Region

Window {
    id:root
    width:96;height:64;visible:true
    property bool complete:false
    property string result:""
    Canvas {
        id:source
        width:16;height:16
        renderTarget:Canvas.Image
        onPaint:{
            const ctx=getContext("2d")
            ctx.clearRect(0,0,width,height)
            // The active-layer sample contains a real translucent red wall.
            ctx.fillStyle="rgba(255,0,0,0.5)"
            ctx.fillRect(7,0,1,16)
            const actual=ctx.getImageData(0,0,width,height).data
            const left=Region.flood(actual,width,height,0,0,0)
            const right=Region.flood(actual,width,height,15,0,0)
            const wall=Region.flood(actual,width,height,7,7,0)
            const lasso=Region.lasso(width,height,[[1,1],[9,1],[9,5],[5,5],[5,11],[1,11]])
            if(!left.ok||left.pixels!==112||!right.ok||right.pixels!==128||
                !wall.ok||wall.pixels!==16||!lasso.ok||lasso.pixels!==56||
                Region.contains(left.runs,7,7)||!Region.contains(wall.runs,7,7)||
                !Region.contains(lasso.runs,2,10)||Region.contains(lasso.runs,8,10)) {
                root.result="FAIL "+JSON.stringify([left,right,wall,lasso]);root.complete=true;return
            }
            resultCanvas.mask=lasso.runs
            resultCanvas.requestPaint()
        }
    }
    Canvas {
        id:resultCanvas
        objectName:"regionMaskNative"
        x:30;width:16;height:16;renderTarget:Canvas.Image
        property var mask:[]
        onPaint:{
            if(!mask.length)return
            const ctx=getContext("2d")
            ctx.clearRect(0,0,width,height)
            // Actual path and shared row-run geometry; logical pixels,
            // gradient paints only the mask, not the untouched region.
            ctx.beginPath()
            for(const run of mask)ctx.rect(run.x,run.y,run.w,1)
            const gradient=ctx.createLinearGradient(1,0,9,0)
            gradient.addColorStop(0,"red");gradient.addColorStop(1,"blue")
            ctx.fillStyle=gradient;ctx.globalAlpha=.5;ctx.fill();ctx.globalAlpha=1
            const actual=ctx.getImageData(0,0,width,height).data
            const pixel=(x,y)=>[actual[(y*width+x)*4],actual[(y*width+x)*4+1],actual[(y*width+x)*4+2],actual[(y*width+x)*4+3]]
            const a=pixel(1,2),b=pixel(8,2),outside=pixel(8,10)
            if(!(a[0]>a[2]&&b[2]>b[0]&&a[3]>=126&&a[3]<=129&&b[3]>=126&&b[3]<=129&&outside[3]===0)) {
                root.result="FAIL raster "+JSON.stringify([a,b,outside]);root.complete=true;return
            }
            root.result="PASS exact native Canvas RGBA sample → flood/lasso → clipped two-color gradient with transparency"
            root.complete=true
        }
    }
}
