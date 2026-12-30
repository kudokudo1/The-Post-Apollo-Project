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
    function noteCamera(){if(viewportReady&&!syncingCamera&&!doc.switchingCamera&&doc.cameraReady){doc.cameraX=contentX/zoom;doc.cameraY=contentY/zoom;}}
    Connections{target:view.doc;function onCameraRevisionChanged(){view.viewportReady=false;view.initialCenterPending=false;settleTimer.stop();Qt.callLater(view.activateCamera);}}
    onContentXChanged:noteCamera()
    onContentYChanged:noteCamera()
    function settleInitial(){if(!initialCenterPending||width<=0||height<=0)return;centerSelected();settleTimer.restart();}
    Timer{id:settleTimer;interval:120;onTriggered:{view.initialCenterPending=false;view.viewportReady=true;}}
    function activateCamera(){if(!componentReady||!visible)return;if(!doc.cameraReady){initialCenterPending=true;settleInitial();}else if(!viewportReady&&!initialCenterPending)restoreCamera();}
    Component.onCompleted:{componentReady=true;Qt.callLater(activateCamera);}
    Component.onDestruction:viewportReady=false
    onVisibleChanged:if(visible)Qt.callLater(activateCamera)
    onWidthChanged:if(componentReady&&visible&&initialCenterPending)settleInitial();else if(componentReady&&visible&&!viewportReady)Qt.callLater(activateCamera)
    onHeightChanged:if(componentReady&&visible&&initialCenterPending)settleInitial();else if(componentReady&&visible&&!viewportReady)Qt.callLater(activateCamera)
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
    function createCanvas(width,height,metadata,name){const p=logicalAt(view.width/2,view.height/2);return doc.spawnCanvas(p.x,p.y,width,height,metadata,name);}
    Keys.onPressed:event=>{
        if(event.modifiers===Qt.ControlModifier){
            if(event.key===Qt.Key_Plus||event.key===Qt.Key_Equal){view.zoomCenter(view.zoom*1.25);event.accepted=true;}
            else if(event.key===Qt.Key_Minus){view.zoomCenter(view.zoom/1.25);event.accepted=true;}
            else if(event.key===Qt.Key_0){view.zoomCenter(1);event.accepted=true;}
        }
    }
    WheelHandler{
        id:zoomWheel;parent:view
        target:null;acceptedModifiers:Qt.ControlModifier
        onWheel:event=>{
            const delta=event.angleDelta.y||event.angleDelta.x;
            if(delta!==0){const p=zoomWheel.parent.mapToItem(view,point.position.x,point.position.y);view.zoomAt(view.zoom*Math.pow(1.25,delta/120),p.x,p.y);event.accepted=true;}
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
                y:Math.max(0,view.originScreenY-view.contentY)
                width:1;height:Math.max(0,Math.min(view.height,view.originScreenY+view.worldHeight-view.contentY)-y)
                visible:gx>=0&&gx<=view.worldWidth&&x>=0&&x<=view.width
                color:Colors.rose;opacity:.10
            }
        }
        Repeater{
            model:Math.min(80,Math.ceil(view.height/view.gridPixels)+3)
            Rectangle{
                required property int index
                readonly property real gy:view.firstGridY+index*view.gridPixels
                x:Math.max(0,view.originScreenX-view.contentX)
                y:view.originScreenY+gy-view.contentY
                height:1;width:Math.max(0,Math.min(view.width,view.originScreenX+view.worldWidth-view.contentX)-x)
                visible:gy>=0&&gy<=view.worldHeight&&y>=0&&y<=view.height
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
                clip:true
                z:selected?2:1
                Loader{
                    anchors.fill:parent;active:boardHost.intersects||view.draggingBoard===boardHost.modelData
                    sourceComponent:Item{
                        id:face
                        Rectangle{objectName:"soulArtboardPaper";anchors.fill:parent;visible:!!boardHost.board?.metadata?.paperColor;color:boardHost.board?.metadata?.paperColor??"transparent"}
                        Canvas{
                            id:checker
                            visible:!boardHost.board?.metadata?.paperColor
                            objectName:"soulArtboardTransparencyPreview"
                            anchors.fill:parent
                            // A viewport-only display aid, not part of the document.
                            readonly property int stride:Math.max(1,Math.pow(2,Math.ceil(Math.log2(14/(24*view.zoom)))))
                            readonly property real tile:24*stride*view.zoom
                            readonly property real offsetX:boardHost.x-boardHost.docLeft
                            readonly property real offsetY:boardHost.y-boardHost.docTop
                            renderTarget:Canvas.Image
                            onTileChanged:requestPaint()
                            onOffsetXChanged:requestPaint()
                            onOffsetYChanged:requestPaint()
                            onWidthChanged:requestPaint()
                            onHeightChanged:requestPaint()
                            function hash(x,y,salt){
                                let v=Math.imul(x+137,374761393)^Math.imul(y+331,668265263)^Math.imul(salt+17,1274126177);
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
                            onPaint:{
                                const ctx=getContext("2d");
                                ctx.clearRect(0,0,width,height);
                                ctx.fillStyle="rgba(20,16,31,0.36)";ctx.fillRect(0,0,width,height);
                                if(tile<=0)return;
                                const x0=Math.floor(offsetX/tile)-1,y0=Math.floor(offsetY/tile)-1;
                                for(let iy=y0;iy*tile-offsetY<height+tile;iy++){
                                    for(let ix=x0;ix*tile-offsetX<width+tile;ix++){
                                        const gx=ix*stride,gy=iy*stride;
                                        if(gx<0||gy<0||hash(gx,gy,1)<.23)continue;
                                        const x=(gx+.18+.64*hash(gx,gy,2))*24*view.zoom-offsetX;
                                        const y=(gy+.18+.64*hash(gx,gy,3))*24*view.zoom-offsetY;
                                        const r=Math.max(1.2,Math.min(9,(1.2+3.7*hash(gx,gy,4))*Math.max(.65,view.zoom)));
                                        const kind=Math.floor(hash(gx,gy,5)*6);
                                        ctx.fillStyle="rgba(222,211,245,"+(.28+.35*hash(gx,gy,6))+")";
                                        ctx.strokeStyle=ctx.fillStyle;ctx.lineWidth=Math.max(.7,r*.18);
                                        if(kind===0)star(ctx,x,y,r,4,.26);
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
                        // Only real document edges that intersect the viewport
                        // are drawn; a huge board does not gain fake edges.
                        Rectangle{anchors.left:parent.left;anchors.top:parent.top;width:parent.width;height:1;visible:boardHost.docTop>=0;color:boardHost.selected?Colors.yellow:Colors.white}
                        Rectangle{anchors.left:parent.left;anchors.bottom:parent.bottom;width:parent.width;height:1;visible:boardHost.docBottom<=view.height;color:boardHost.selected?Colors.yellow:Colors.white}
                        Rectangle{anchors.left:parent.left;anchors.top:parent.top;width:1;height:parent.height;visible:boardHost.docLeft>=0;color:boardHost.selected?Colors.yellow:Colors.white}
                        Rectangle{anchors.right:parent.right;anchors.top:parent.top;width:1;height:parent.height;visible:boardHost.docRight<=view.width;color:boardHost.selected?Colors.yellow:Colors.white}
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
            }
        }
    }
}

