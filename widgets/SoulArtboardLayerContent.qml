import QtQuick
// Paint actual ordered document layers. This is reused by the artboard and
// miniature; the owner supplies exact content and admitted local asset sources.
Item{
    id:root
    required property var board
    required property var layers
    required property real zoom
    property real offsetX:0
    property real offsetY:0
    property int sourceLimit:4096
    property string objectPrefix:"soulArtboard"
    property var pendingStroke:null
    clip:true
    Repeater{
        model:root.layers
        Item{
            id:layerHost
            required property var modelData
            objectName:root.objectPrefix+"Layer_"+modelData.id
            anchors.fill:parent
            visible:modelData.visible
            opacity:modelData.opacity/100
            Repeater{
                model:layerHost.modelData.content.filter(mark=>mark.kind==="image")
                Image{
                    required property var modelData
                    objectName:root.objectPrefix+"Image_"+modelData.sha256
                    source:root.board?.assetSources?.[modelData.sha256]??""
                    asynchronous:true;cache:false;smooth:true
                    x:-root.offsetX;y:-root.offsetY
                    width:modelData.width*root.zoom;height:modelData.height*root.zoom
                    sourceSize.width:Math.min(root.sourceLimit,modelData.width);sourceSize.height:Math.min(root.sourceLimit,modelData.height)
                    fillMode:Image.Stretch;visible:status===Image.Ready
                }
            }
            Loader{
                id:strokePaint
                anchors.fill:parent
                readonly property var marks:layerHost.modelData.content.filter(mark=>mark.kind==="stroke")
                readonly property var pending:root.pendingStroke?.boardId===root.board?.id&&root.pendingStroke?.layerId===layerHost.modelData.id?root.pendingStroke.mark:null
                active:layerHost.visible&&layerHost.opacity>0&&(marks.length>0||pending!==null)
                sourceComponent:Canvas{
                    id:ink
                    objectName:root.objectPrefix+"StrokePaint_"+layerHost.modelData.id
                    anchors.fill:parent
                    renderTarget:Canvas.Image
                    readonly property var marks:strokePaint.marks
                    readonly property var preview:strokePaint.pending
                    readonly property real scale:root.zoom
                    readonly property real panX:root.offsetX
                    readonly property real panY:root.offsetY
                    onMarksChanged:requestPaint()
                    onPreviewChanged:requestPaint()
                    onScaleChanged:requestPaint()
                    onPanXChanged:requestPaint()
                    onPanYChanged:requestPaint()
                    onWidthChanged:requestPaint()
                    onHeightChanged:requestPaint()
                    function mark(ctx,m){
                        if(!m?.points?.length||scale<=0)return;
                        const radius=m.width*scale/2;
                        // Reject marks outside this clipped viewport; no document-size bitmap.
                        let left=Infinity,right=-Infinity,top=Infinity,bottom=-Infinity;
                        for(const p of m.points){const x=p[0]*scale-panX,y=p[1]*scale-panY;left=Math.min(left,x);right=Math.max(right,x);top=Math.min(top,y);bottom=Math.max(bottom,y);}
                        if(right+radius<0||left-radius>width||bottom+radius<0||top-radius>height)return;
                        const tool=m.tool??"pencil";
                        ctx.globalCompositeOperation=tool==="eraser"?"destination-out":"source-over";
                        ctx.strokeStyle=m.color;ctx.fillStyle=m.color;
                        function band(fraction,alpha){
                            ctx.globalAlpha=alpha;
                            const r=radius*fraction;ctx.lineWidth=m.width*scale*fraction;
                            ctx.lineCap=tool==="pen"?"square":"round";ctx.lineJoin="round";
                            ctx.beginPath();const first=m.points[0],x=first[0]*scale-panX,y=first[1]*scale-panY;
                            if(m.points.length===1){ctx.arc(x,y,r,0,Math.PI*2);ctx.fill();}
                            else{ctx.moveTo(x,y);for(let i=1;i<m.points.length;i++)ctx.lineTo(m.points[i][0]*scale-panX,m.points[i][1]*scale-panY);ctx.stroke();}
                        }
                        const alpha=m.opacity/100;
                        if(tool==="brush"){
                            band(1,alpha*.16);band(.80,alpha*.22);band(.60,alpha*.30);
                            const prior=1-(1-alpha*.16)*(1-alpha*.22)*(1-alpha*.30);
                            band(.42,(alpha-prior)/(1-prior));
                        } else band(1,alpha);
                        ctx.globalCompositeOperation="source-over";
                    }
                    onPaint:{
                        const ctx=getContext("2d");ctx.clearRect(0,0,width,height);
                        for(const m of marks)mark(ctx,m);
                        if(preview)mark(ctx,preview);
                        ctx.globalAlpha=1;
                    }
                }
            }
        }
    }
}
