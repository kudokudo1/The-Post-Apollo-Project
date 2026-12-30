import QtQuick
import QtQuick.Window
import "../../widgets/SoulBlendPolicy.js" as Blend
Window {
    id: root
    width: 100
    height: 40
    visible: true
    color: "transparent"
    property bool completed: false
    property bool failed: false
    Canvas {
        anchors.fill: parent
        renderTarget: Canvas.Image
        onPaint: {
            const ctx=getContext("2d");
            ctx.clearRect(0,0,width,height);
            // Actual Canvas ImageData pixel buffers, not JS arrays posing
            // as rendered layers. Read two independently rasterized colors.
            ctx.fillStyle="#4080c0";ctx.fillRect(0,0,10,10);
            const bottom=ctx.getImageData(0,0,10,10);
            ctx.clearRect(0,0,width,height);
            ctx.fillStyle="#c08080";ctx.fillRect(0,0,10,10);
            const top=ctx.getImageData(0,0,10,10);
            ctx.clearRect(0,0,width,height);
            for(let i=0;i<Blend.modes.length;i++){
                const dest=ctx.createImageData(10,10);
                for(let j=0;j<dest.data.length;j++)dest.data[j]=bottom.data[j];
                if(!Blend.compose(dest.data,top.data,Blend.modes[i].id,.5)){root.failed=true;return;}
                // Qt Canvas.Image putImageData is not reliable in software
                // (see existing PrismArtworkBaseline fixture). Render the
                // exact computed pixels via its working fill path instead.
                const x0=(i%10)*10,y0=Math.floor(i/10)*10;
                for(let y=0;y<10;y++)for(let x=0;x<10;x++){
                    const j=(y*10+x)*4,d=dest.data;
                    ctx.fillStyle=Qt.rgba(d[j]/255,d[j+1]/255,d[j+2]/255,d[j+3]/255);
                    ctx.fillRect(x0+x,y0+y,1,1);
                }
            }
            root.completed=true;
        }
    }
}
