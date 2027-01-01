import QtQuick

// One bounded CPU read of the same ICC LUT used by the artwork GPU.
// Numeric swatch/HSV/history values remain untouched; no per-color worker,
// no timer, no per-card texture tree or shader source lifetime.
Item {
    id:root
    property string lutUri:""
    property var texture:null
    property var samples:null
    readonly property bool ready:!!samples
    readonly property var displayTexture:lutUri&&texture?texture:null
    x:-1024;y:-1024;width:585;height:520
    visible:!!lutUri
    property string previous:""
    onLutUriChanged:{
        samples=null;
        if(previous)atlas.unloadImage(previous);
        previous=lutUri;
        if(lutUri){atlas.loadImage(lutUri);if(atlas.isImageLoaded(lutUri))atlas.requestPaint();}
    }
    function rgba(raw){
        if(typeof raw!=="string"&&raw?.r!==undefined)return [raw.r,raw.g,raw.b,raw.a];
        const hex=String(raw);
        if(/^#[0-9a-fA-F]{6}$/.test(hex))return [parseInt(hex.slice(1,3),16)/255,parseInt(hex.slice(3,5),16)/255,parseInt(hex.slice(5,7),16)/255,1];
        if(/^#[0-9a-fA-F]{8}$/.test(hex))return [parseInt(hex.slice(3,5),16)/255,parseInt(hex.slice(5,7),16)/255,parseInt(hex.slice(7,9),16)/255,parseInt(hex.slice(1,3),16)/255];
        return null;
    }
    function color(raw){
        const data=samples,p=rgba(raw);
        if(!data||!p)return raw;
        const rgb=p.slice(0,3).map(v=>Math.max(0,Math.min(64,v*64)));
        const lo=rgb.map(Math.floor),hi=lo.map(v=>Math.min(64,v+1)),f=rgb.map((v,i)=>v-lo[i]);
        const out=[0,0,0];
        for(let z=0;z<2;z++)for(let y=0;y<2;y++)for(let x=0;x<2;x++){
            const r=x?hi[0]:lo[0],g=y?hi[1]:lo[1],b=z?hi[2]:lo[2];
            const index=4*((Math.floor(b/9)*65+g)*585+(b%9)*65+r);
            const w=(x?f[0]:1-f[0])*(y?f[1]:1-f[1])*(z?f[2]:1-f[2]);
            for(let c=0;c<3;c++)out[c]+=data[index+c]*w/255;
        }
        return Qt.rgba(out[0],out[1],out[2],p[3]);
    }
    Canvas {
        id:atlas
        anchors.fill:parent
        renderTarget:Canvas.Image
        onAvailableChanged:if(available&&root.lutUri){loadImage(root.lutUri);if(isImageLoaded(root.lutUri))requestPaint()}
        onImageLoaded:if(root.lutUri&&isImageLoaded(root.lutUri))requestPaint()
        onPaint:{
            if(!root.lutUri||!isImageLoaded(root.lutUri))return;
            const ctx=getContext("2d");ctx.reset();ctx.clearRect(0,0,width,height);ctx.drawImage(root.lutUri,0,0);
            const data=ctx.getImageData(0,0,585,520).data;
            if(data.length===585*520*4)root.samples=data;
        }
    }
}
