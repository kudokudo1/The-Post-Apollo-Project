import QtQuick
import "../components"

// Virtual document math only. Flickable owns the actual scroll ranges. The
// paint layer contains only viewport-sized intersections and a bounded grid,
// never a document-sized texture, even for a million logical units.
Flickable{
    id:view
    objectName:"soulWorkspaceViewport"
    required property var doc
    property bool syncingCamera:false
    property bool viewportReady:false
    property bool componentReady:false
    property bool initialCenterPending:false
    property real observedWidth:0
    property real observedHeight:0
    property var resizeAnchor:null
    property string draggingBoard:""
    readonly property real zoom:doc.zoom
    readonly property real worldWidth:doc.documentWidth*zoom
    readonly property real worldHeight:doc.documentHeight*zoom
    readonly property real originScreenX:Math.max(0,(width-worldWidth)/2)
    readonly property real originScreenY:Math.max(0,(height-worldHeight)/2)
    readonly property real gridStep:Math.pow(2,Math.floor(Math.log2(64/zoom)))
    readonly property real gridPixels:gridStep*zoom
    readonly property real firstGridX:Math.floor((contentX-originScreenX)/gridPixels)*gridPixels
    readonly property real firstGridY:Math.floor((contentY-originScreenY)/gridPixels)*gridPixels
    contentWidth:Math.max(width,worldWidth);contentHeight:Math.max(height,worldHeight)
    flickableDirection:Flickable.HorizontalAndVerticalFlick
    boundsBehavior:Flickable.StopAtBounds;clip:true
    activeFocusOnTab:true
    function clamp(value,max){return Math.max(0,Math.min(value,Math.max(0,max)));}
    function logicalAt(px,py){return Qt.point((contentX+px-originScreenX)/zoom,(contentY+py-originScreenY)/zoom);}
    function setPan(x,y){
        syncingCamera=true;contentX=clamp(x*zoom,contentWidth-width);contentY=clamp(y*zoom,contentHeight-height);syncingCamera=false;
        doc.cameraX=contentX/zoom;doc.cameraY=contentY/zoom;doc.cameraReady=true;
    }
    function restoreCamera(){
        if(width<=0||height<=0)return;
        if(doc.cameraReady)setPan(doc.cameraX,doc.cameraY);
        else centerSelected();
        viewportReady=true;
    }
    function noteCamera(){if(viewportReady&&!resizeAnchor&&!syncingCamera&&!doc.switchingCamera&&doc.cameraReady){doc.cameraX=contentX/zoom;doc.cameraY=contentY/zoom;}}
    Connections{target:view.doc;function onCameraRevisionChanged(){view.viewportReady=false;view.initialCenterPending=false;settleTimer.stop();Qt.callLater(view.activateCamera);}}
    onContentXChanged:noteCamera()
    onContentYChanged:noteCamera()
    function settleInitial(){if(!initialCenterPending||width<=0||height<=0)return;centerSelected();settleTimer.restart();}
    Timer{id:settleTimer;interval:120;onTriggered:{view.initialCenterPending=false;view.viewportReady=true;}}
    function activateCamera(){if(!componentReady||!visible)return;if(!doc.cameraReady){initialCenterPending=true;settleInitial();}else if(!viewportReady&&!initialCenterPending)restoreCamera();}
    Component.onCompleted:{observedWidth=width;observedHeight=height;componentReady=true;Qt.callLater(activateCamera);}
    Component.onDestruction:viewportReady=false
    onVisibleChanged:if(visible)Qt.callLater(activateCamera)
    function viewportSizeChanged(){
        if(componentReady&&visible&&viewportReady&&doc.cameraReady&&!doc.switchingCamera&&observedWidth>0&&observedHeight>0&&!resizeAnchor){
            const oldX=Math.max(0,(observedWidth-worldWidth)/2),oldY=Math.max(0,(observedHeight-worldHeight)/2);
            resizeAnchor=Qt.point(doc.cameraX+(observedWidth/2-oldX)/zoom,doc.cameraY+(observedHeight/2-oldY)/zoom);
            Qt.callLater(()=>{
                const anchor=resizeAnchor;
                if(anchor&&visible)setPan(anchor.x-(width/2-originScreenX)/zoom,anchor.y-(height/2-originScreenY)/zoom);
                resizeAnchor=null;
            });
        }
        observedWidth=width;observedHeight=height;
        if(componentReady&&visible&&initialCenterPending)settleInitial();
        else if(componentReady&&visible&&!viewportReady)Qt.callLater(activateCamera);
    }
    onWidthChanged:viewportSizeChanged()
    onHeightChanged:viewportSizeChanged()
    function centerSelected(){
        const b=doc.selectedBoard, x=b?b.x+doc.boardWidth(b)/2:doc.documentWidth/2,y=b?b.y+doc.boardHeight(b)/2:doc.documentHeight/2;
        setPan(x-(width/2-originScreenX)/zoom,y-(height/2-originScreenY)/zoom);
    }
    function zoomAt(value,px,py){
        if(draggingBoard||!Number.isFinite(value)||!Number.isFinite(px)||!Number.isFinite(py))return false;
        value=Math.max(doc.minZoom,Math.min(doc.maxZoom,value));if(value===zoom)return false;
        cancelFlick();const point=logicalAt(px,py);syncingCamera=true;doc.zoom=value;
        contentX=clamp(point.x*zoom+originScreenX-px,contentWidth-width);
        contentY=clamp(point.y*zoom+originScreenY-py,contentHeight-height);
        syncingCamera=false;noteCamera();return true;
    }
    function zoomCenter(value){return zoomAt(value,width/2,height/2);}
    function fitDocument(){return zoomCenter(Math.min(width/doc.documentWidth,height/doc.documentHeight));}
    function spawnHere(name){const p=logicalAt(width/2,height/2);return doc.spawn(p.x,p.y,120,name);}
    function createCanvas(width,height,metadata,name,skyGuide=null){const p=logicalAt(view.width/2,view.height/2);return doc.spawnCanvas(p.x,p.y,width,height,metadata,name,skyGuide);}
    Keys.onPressed:event=>{
        if(event.modifiers===Qt.ControlModifier){
            if(event.key===Qt.Key_Plus||event.key===Qt.Key_Equal){view.zoomCenter(view.zoom*1.25);event.accepted=true;}
            else if(event.key===Qt.Key_Minus){view.zoomCenter(view.zoom/1.25);event.accepted=true;}
            else if(event.key===Qt.Key_0){view.zoomCenter(1);event.accepted=true;}
        }
    }
    SoulSkyGuideReader{id:astro;objectName:"soulAstroGuideReader";guide:["fixed","live"].includes(view.doc.selectedBoard?.skyGuide?.mode)?view.doc.selectedBoard.skyGuide:null;sampling:view.visible&&!!guide&&!view.doc.selectedBoard?.metadata?.paperColor}
    GohuText{parent:view;z:6;visible:astro.sampling;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:3;text:astro.notice+" • "+Number(astro.guide?.lat??0).toFixed(2)+", "+Number(astro.guide?.lon??0).toFixed(2);width:Math.min(parent.width-6,implicitWidth);elide:Text.ElideRight;font.pixelSize:9;color:Colors.white;opacity:.8}
    WheelHandler{
        id:zoomWheel;parent:view
        target:null;acceptedModifiers:Qt.KeyboardModifierMask
        blocking:true
        acceptedDevices:PointerDevice.Mouse|PointerDevice.TouchPad
        onWheel:event=>{
            const delta=event.angleDelta.y||event.angleDelta.x||(event.pixelDelta.y||event.pixelDelta.x)*3;
            if(delta!==0){const p=zoomWheel.parent.mapToItem(view,point.position.x,point.position.y);view.zoomAt(view.zoom*Math.pow(1.25,delta/120),p.x,p.y);}
            event.accepted=true;
        }
    }
    Item{
        id:paintLayer
        parent:view;anchors.fill:parent;clip:true
        objectName:"soulVirtualArtboardPaint"
        Repeater{
            model:Math.min(80,Math.ceil(view.width/view.gridPixels)+3)
            Rectangle{
                required property int index
                readonly property real gx:view.firstGridX+index*view.gridPixels
                x:view.originScreenX+gx-view.contentX
                y:0
                width:1;height:view.height
                visible:x>=0&&x<=view.width
                color:Colors.rose;opacity:.10
            }
        }
        Repeater{
            model:Math.min(80,Math.ceil(view.height/view.gridPixels)+3)
            Rectangle{
                required property int index
                readonly property real gy:view.firstGridY+index*view.gridPixels
                x:0
                y:view.originScreenY+gy-view.contentY
                height:1;width:view.width
                visible:y>=0&&y<=view.height
                color:Colors.magenta;opacity:.10
            }
        }
        Repeater{
            model:view.doc.boardIds
            Item{
                id:boardHost
                required property string modelData
                readonly property var board:view.doc.board(modelData)
                readonly property real docLeft:board?view.originScreenX+board.x*view.zoom-view.contentX:0
                readonly property real docTop:board?view.originScreenY+board.y*view.zoom-view.contentY:0
                readonly property real docRight:docLeft+view.doc.boardWidth(board)*view.zoom
                readonly property real docBottom:docTop+view.doc.boardHeight(board)*view.zoom
                readonly property bool intersects:!!board&&view.doc.selectedId===modelData&&docRight>0&&docBottom>0&&docLeft<view.width&&docTop<view.height
                readonly property bool selected:view.doc.selectedId===modelData
                objectName:modelData==="square-1"?"soulWorkspaceSquare":"soulArtboard_"+modelData
                x:Math.max(0,docLeft);y:Math.max(0,docTop)
                width:Math.max(0,Math.min(view.width,docRight)-x)
                height:Math.max(0,Math.min(view.height,docBottom)-y)
                visible:intersects||view.draggingBoard===modelData
                clip:false
                z:selected?2:1
                // Keep the preview clipped to the exact fractional intersection,
                // but align the outline in viewport pixels independently of that clip.
                // Floor the leading edge and ceil the trailing edge inward; the
                // viewport itself clips the result, not the fractional content clip.
                readonly property real edgeLeft:Math.max(0,Math.floor(docLeft))
                readonly property real edgeTop:Math.max(0,Math.floor(docTop))
                readonly property real edgeRight:Math.min(view.width,Math.ceil(docRight))
                readonly property real edgeBottom:Math.min(view.height,Math.ceil(docBottom))
                readonly property color edgeInk:selected?Colors.yellow:Colors.white
                Loader{
                    anchors.fill:parent;clip:true;active:boardHost.intersects||view.draggingBoard===boardHost.modelData
                    sourceComponent:Item{
                        id:face
                        Rectangle{objectName:"soulArtboardPaper";anchors.fill:parent;visible:!!boardHost.board?.metadata?.paperColor;color:boardHost.board?.metadata?.paperColor??"transparent"}
                        Canvas{
                            id:checker
                            visible:!boardHost.board?.metadata?.paperColor
                            objectName:"soulArtboardTransparencyPreview"
                            anchors.fill:parent
                            // A viewport-only display aid, not part of the document.
                            readonly property int stride:Math.max(1,Math.pow(2,Math.ceil(Math.log2(14/(22*view.zoom)))))
                            readonly property real tile:22*stride*view.zoom
                            readonly property int seed:boardHost.board?.skySeed??0
                            onSeedChanged:requestPaint()
                            readonly property var astroGuide:boardHost.board?.skyGuide??null
                            readonly property var astroStars:astro.stars
                            onAstroGuideChanged:requestPaint()
                            onAstroStarsChanged:requestPaint()
                            readonly property real offsetX:boardHost.x-boardHost.docLeft
                            readonly property real offsetY:boardHost.y-boardHost.docTop
                            renderTarget:Canvas.Image
                            onTileChanged:requestPaint()
                            onOffsetXChanged:requestPaint()
                            onOffsetYChanged:requestPaint()
                            onWidthChanged:requestPaint()
                            onHeightChanged:requestPaint()
                            function hash(x,y,salt){
                                let v=Math.imul(x+137,374761393)^Math.imul(y+331,668265263)^Math.imul(salt+17,1274126177)^Math.imul(seed,1597334677);
                                v=Math.imul(v^(v>>>13),1274126177);
                                return ((v^(v>>>16))>>>0)/4294967296;
                            }
                            function star(ctx,x,y,r,points,inner){
                                ctx.beginPath();
                                for(let i=0;i<points*2;i++){
                                    const a=-Math.PI/2+i*Math.PI/points,rr=i%2===0?r:r*inner;
                                    const px=x+Math.cos(a)*rr,py=y+Math.sin(a)*rr;
                                    if(i===0)ctx.moveTo(px,py);else ctx.lineTo(px,py);
                                }
                                ctx.closePath();ctx.fill();
                            }
                            function curvedStar(ctx,x,y,r,variant){
                                ctx.beginPath();
                                for(let i=0;i<4;i++){
                                    const a=-Math.PI/2+i*Math.PI/2,b=a+Math.PI/2;
                                    const ox=x+Math.cos(a)*r,oy=y+Math.sin(a)*r;
                                    const nx=x+Math.cos(b)*r,ny=y+Math.sin(b)*r;
                                    const mid=a+Math.PI/4+(variant ? .15 : 0),depth=r*(variant ? .11 : .24);
                                    if(i===0)ctx.moveTo(ox,oy);
                                    ctx.quadraticCurveTo(x+Math.cos(mid)*depth,y+Math.sin(mid)*depth,nx,ny);
                                }
                                ctx.closePath();ctx.fill();
                            }
                            function pixelRing(ctx,x,y,r,compass){
                                const u=Math.max(1,Math.round(r/2.5)),px=Math.round(x/u)*u,py=Math.round(y/u)*u;
                                const rows=compass?["00100","00100","11011","00100","00100"]:["01110","10001","10001","10001","01110"];
                                for(let row=0;row<5;row++)for(let col=0;col<5;col++)
                                    if(rows[row][col]==="1")ctx.fillRect(px+(col-2)*u,py+(row-2)*u,u,u);
                            }
                            onPaint:{
                                const ctx=getContext("2d");
                                ctx.clearRect(0,0,width,height);
                                ctx.fillStyle="rgba(20,16,31,0.36)";ctx.fillRect(0,0,width,height);
                                if(astroGuide?.mode==="checker"){
                                    const cell=Math.max(8,Math.min(64,16*stride*view.zoom));
                                    // Pattern anchored in logical artboard coordinates, never content pixels.
                                    const ix0=Math.floor(offsetX/cell),iy0=Math.floor(offsetY/cell);
                                    for(let iy=iy0;iy*cell-offsetY<height;iy++)for(let ix=ix0;ix*cell-offsetX<width;ix++){
                                        ctx.fillStyle=(ix+iy)%2===0?"rgba(200,200,200,0.32)":"rgba(104,104,104,0.32)";
                                        ctx.fillRect(ix*cell-offsetX,iy*cell-offsetY,cell,cell);
                                    }
                                    return;
                                }
                                if(astroGuide){
                                    // Terminal cells are a sampled stereographic/azimuthal display receipt, not raw RA/Dec. Map its square field without stretching.
                                    const bw=boardHost.docRight-boardHost.docLeft,bh=boardHost.docBottom-boardHost.docTop,span=Math.min(bw,bh),ox=(bw-span)/2-offsetX,oy=(bh-span)/2-offsetY;
                                    for(const p of astroStars){
                                        const x=ox+p[0]*span,y=oy+p[1]*span;
                                        if(x<-14||y<-14||x>width+14||y>height+14||span<200&&p[2]<2)continue;
                                        const r=Math.max(.8,Math.min(14,(1.1+p[2]*.75)*Math.max(.65,Math.min(2.2,view.zoom))));
                                        ctx.fillStyle="rgba(222,211,245,"+(.27+p[2]*.09)+")";
                                        if(p[2]>=3)curvedStar(ctx,x,y,r,p[2]===5);else if(p[2]===2)star(ctx,x,y,r,4,.26);else{ctx.beginPath();ctx.arc(x,y,r*.55,0,Math.PI*2);ctx.fill();}
                                    }
                                    return;
                                }
                                if(tile<=0)return;
                                const x0=Math.floor(offsetX/tile)-1,y0=Math.floor(offsetY/tile)-1;
                                for(let iy=y0;iy*tile-offsetY<height+tile;iy++){
                                    for(let ix=x0;ix*tile-offsetX<width+tile;ix++){
                                        const gx=ix*stride,gy=iy*stride;
                                        if(gx<0||gy<0)continue;
                                        // At each LOD, distribute empty cells rather than permitting clusters.
                                        const blockX=Math.floor(ix/3),blockY=Math.floor(iy/3);
                                        if(ix%3===Math.floor(hash(blockX,blockY,31)*3)&&iy%3===Math.floor(hash(blockX,blockY,32)*3))continue;
                                        const x=(gx+.18+.64*hash(gx,gy,2))*22*view.zoom-offsetX;
                                        const y=(gy+.18+.64*hash(gx,gy,3))*22*view.zoom-offsetY;
                                        const choice=hash(gx,gy,5),size=hash(gx,gy,4);
                                        const regionX=Math.floor(ix/7),regionY=Math.floor(iy/7);
                                        const rare=ix%7===2+Math.floor(hash(regionX,regionY,21)*3)&&iy%7===2+Math.floor(hash(regionX,regionY,22)*3);
                                        const kind=rare?8:choice<.34?0:choice<.47?1:choice<.56?2:choice<.65?3:choice<.74?4:choice<.82?5:choice<.90?6:7;
                                        const tiers=kind===0?[1.4,2.4,3.7,5.2,7.2,10.5]:kind===1?[2.7,4.4]:kind===8?[9.5,13.5,17.5]:[1.3,2.1,3.0];
                                        const r=Math.max(1.0,Math.min(18,tiers[Math.min(tiers.length-1,Math.floor(Math.pow(size,kind===0?1.55:1)*tiers.length))]*Math.max(.65,Math.min(2.2,view.zoom))));
                                        ctx.fillStyle="rgba(222,211,245,"+(.28+.35*hash(gx,gy,6))+")";
                                        ctx.strokeStyle=ctx.fillStyle;ctx.lineWidth=Math.max(.7,r*.18);
                                        if(kind===0){if(hash(gx,gy,7)<.28)curvedStar(ctx,x,y,r,hash(gx,gy,8)<.5);else star(ctx,x,y,r,4,.26);}
                                        else if(kind===8)curvedStar(ctx,x,y,r,hash(gx,gy,8)<.5);
                                        else if(kind===6||kind===7)pixelRing(ctx,x,y,r,kind===7);
                                        else if(kind===1)star(ctx,x,y,r,5,.44);
                                        else if(kind===2||kind===3){
                                            ctx.beginPath();ctx.moveTo(x-r,y);ctx.lineTo(x+r,y);ctx.moveTo(x,y-r);ctx.lineTo(x,y+r);ctx.stroke();
                                            if(kind===2){ctx.beginPath();ctx.rect(x-r*.43,y-r*.43,r*.86,r*.86);ctx.stroke();}
                                        }else{
                                            ctx.beginPath();ctx.arc(x,y,r*.62,0,Math.PI*2);
                                            if(kind===4)ctx.fill();else {ctx.stroke();star(ctx,x+r*.62,y-r*.62,r*.48,4,.25);}
                                        }
                                    }
                                }
                            }
                        }
                        Repeater{
                            model:boardHost.board?.content??[]
                            Image{
                                required property var modelData
                                objectName:"soulArtboardImage_"+modelData.sha256
                                source:boardHost.board?.assetSources?.[modelData.sha256]??""
                                asynchronous:true;cache:false;smooth:true
                                x:boardHost.docLeft-boardHost.x;y:boardHost.docTop-boardHost.y
                                width:modelData.width*view.zoom;height:modelData.height*view.zoom
                                sourceSize.width:Math.min(4096,modelData.width);sourceSize.height:Math.min(4096,modelData.height)
                                fillMode:Image.Stretch;visible:status===Image.Ready
                            }
                        }
                        MouseArea{
                            id:grip
                            objectName:"soulArtboardGrip_"+boardHost.modelData
                            anchors.fill:parent;acceptedButtons:Qt.LeftButton;preventStealing:true
                            cursorShape:pressed?Qt.ClosedHandCursor:Qt.OpenHandCursor
                            property point start:Qt.point(0,0)
                            property point initial:Qt.point(0,0)
                            onPressed:mouse=>{
                                view.cancelFlick();view.forceActiveFocus();view.doc.select(boardHost.modelData);view.draggingBoard=boardHost.modelData;
                                start=mapToItem(paintLayer,mouse.x,mouse.y);initial=Qt.point(boardHost.board.x,boardHost.board.y);
                            }
                            onPositionChanged:mouse=>{
                                if(!pressed)return;const p=mapToItem(paintLayer,mouse.x,mouse.y);
                                view.doc.move(boardHost.modelData,initial.x+(p.x-start.x)/view.zoom,initial.y+(p.y-start.y)/view.zoom);
                            }
                            onReleased:view.draggingBoard=""
                            onCanceled:view.draggingBoard=""
                        }
                    }
                }
                Rectangle{objectName:"soulArtboardTopEdge";x:boardHost.edgeLeft-boardHost.x;y:boardHost.edgeTop-boardHost.y;width:Math.max(0,boardHost.edgeRight-boardHost.edgeLeft);height:1;visible:boardHost.intersects&&boardHost.docTop>=0;color:boardHost.edgeInk;z:2}
                Rectangle{objectName:"soulArtboardBottomEdge";x:boardHost.edgeLeft-boardHost.x;y:boardHost.edgeBottom-1-boardHost.y;width:Math.max(0,boardHost.edgeRight-boardHost.edgeLeft);height:1;visible:boardHost.intersects&&boardHost.docBottom<=view.height;color:boardHost.edgeInk;z:2}
                Rectangle{objectName:"soulArtboardLeftEdge";x:boardHost.edgeLeft-boardHost.x;y:boardHost.edgeTop-boardHost.y;width:1;height:Math.max(0,boardHost.edgeBottom-boardHost.edgeTop);visible:boardHost.intersects&&boardHost.docLeft>=0;color:boardHost.edgeInk;z:2}
                Rectangle{objectName:"soulArtboardRightEdge";x:boardHost.edgeRight-1-boardHost.x;y:boardHost.edgeTop-boardHost.y;width:1;height:Math.max(0,boardHost.edgeBottom-boardHost.edgeTop);visible:boardHost.intersects&&boardHost.docRight<=view.width;color:boardHost.edgeInk;z:2}
            }
        }
    }
}

