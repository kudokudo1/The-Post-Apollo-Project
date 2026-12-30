import QtQuick
import "CreationStationDistortionRecipe.js" as Recipe

// Local specimen only. No screen/image file read, no timer, no ownership of
// the animation clock. A small bounded capture is taken only on source edit.
Item {
    id:warp
    default property alias contentData: specimen.data
    property var recipe:Recipe.defaults()
    property real elapsedMs:0
    property var appearanceRevision:0
    readonly property var parsed:Recipe.normalize(recipe)
    readonly property real phase:parsed?Recipe.phase(parsed,elapsedMs):1
    readonly property bool neutral:!parsed||parsed.strength===0||phase>=1
    readonly property bool active:visible&&!neutral&&width>0&&height>0
    readonly property int sampleWidth:Math.max(1,Math.round(Math.min(192,width)))
    readonly property int sampleHeight:Math.max(1,Math.round(Math.min(128,height)))
    property int generation:0
    property bool grabbing:false
    property bool ready:false
    clip:true
    function invalidate(){
        generation++
        canvas.release()
        ready=false
        if(active)Qt.callLater(capture)
    }
    function capture(){
        if(!active||grabbing||ready)return
        grabbing=true
        const ticket=generation
        const started=specimen.grabToImage(result=>{
            grabbing=false
            if(!active)return
            if(ticket!==generation){Qt.callLater(capture);return}
            canvas.accept(result)
        },Qt.size(sampleWidth,sampleHeight))
        if(!started)grabbing=false
    }
    onActiveChanged:if(active){Qt.callLater(capture);canvas.requestPaint()}else{invalidate()}
    onPhaseChanged:if(active&&ready)canvas.requestPaint()
    onRecipeChanged:if(active&&ready)canvas.requestPaint()
    onAppearanceRevisionChanged:invalidate()
    onSampleWidthChanged:invalidate()
    onSampleHeightChanged:invalidate()
    Component.onCompleted:if(active)Qt.callLater(capture)
    Item {
        id:specimen
        width:warp.width;height:warp.height
        // Never capture a surface outside this component. Keep the authored
        // specimen renderable off the viewport for QQuickItem::grabToImage.
        x:warp.active&&warp.ready?-width-1:0
    }
    Canvas {
        id:canvas
        objectName:"creationStationDistortedPixels"
        width:warp.sampleWidth;height:warp.sampleHeight
        transformOrigin:Item.TopLeft
        transform:Scale {xScale:warp.width/canvas.width;yScale:warp.height/canvas.height}
        visible:warp.active&&warp.ready
        renderTarget:Canvas.Image
        renderStrategy:Canvas.Immediate
        property var retainedGrab:null
        property url sourceUrl:""
        function release(){
            if(sourceUrl.toString()!=="")unloadImage(sourceUrl)
            sourceUrl="";retainedGrab=null
        }
        function accept(result){
            release();retainedGrab=result;sourceUrl=result.url
            loadImage(sourceUrl)
            if(isImageLoaded(sourceUrl)){warp.ready=true;requestPaint()}
        }
        onImageLoaded:{
            if(warp.active&&sourceUrl.toString()!==""&&isImageLoaded(sourceUrl)){
                warp.ready=true;requestPaint()
            }
        }
        onPaint:{
            if(!warp.active||!warp.ready||!warp.parsed)return
            const ctx=getContext("2d"),w=width,h=height
            ctx.reset();ctx.clearRect(0,0,w,h)
            const a=Recipe.frame(warp.parsed,warp.phase)
            ctx.globalAlpha=a.opacity
            // Inverse UV sampling from a bounded capture. A two-pixel cell
            // caps work to 6,144 image draws per phase, independent of screen.
            // Each destination cell is covered once, including transparent
            // source bounds; no mesh seams or repeated accumulation.
            const step=2,aspect=w/h
            for(let y=0;y<h;y+=step){
                const dh=Math.min(step,h-y)
                for(let x=0;x<w;x+=step){
                    const dw=Math.min(step,w-x)
                    const uv=Recipe.sourceAt(warp.parsed.kind,(x+dw/2)/w,(y+dh/2)/h,a,aspect)
                    // Integer sample origins avoid fractional software Canvas tile seams.
                    const sx=Math.round(uv[0]*w-dw/2),sy=Math.round(uv[1]*h-dh/2)
                    const left=Math.max(0,sx),top=Math.max(0,sy),right=Math.min(w,sx+dw),bottom=Math.min(h,sy+dh)
                    if(right<=left||bottom<=top)continue
                    ctx.drawImage(sourceUrl,left,top,right-left,bottom-top,x+left-sx,y+top-sy,right-left,bottom-top)
                }
            }
        }
    }
}
