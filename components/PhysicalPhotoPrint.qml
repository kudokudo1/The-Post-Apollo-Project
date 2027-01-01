import QtQuick
import "../widgets" as Deck
import "PhysicalPhotoPrintPolicy.js" as Photo
Item {
    id: photoPrint
    required property string fileName
    property var photo:null
    property real elevation:0
    readonly property string format:Photo.kind(fileName)
    readonly property bool coolPaper:Photo.valid(photo,fileName)&&photo.palette==="cool"
    readonly property color paperInk:coolPaper?Colors.white:"#FFF4DC"
    readonly property bool imageReady:Photo.valid(photo,fileName)&&image.status===Image.Ready
    readonly property var face:Photo.geometry(width,height,format,Photo.valid(photo,fileName)?photo:null)
    Accessible.ignored:true
    Deck.MediaDeckLooseMediaShadow {
        x:photoPrint.face.x;y:photoPrint.face.y
        width:photoPrint.face.width;height:photoPrint.face.height+photoPrint.face.depth
        round:false;elevation:photoPrint.elevation
    }
    Rectangle {
        objectName:"photoPaperUnderside"
        x:photoPrint.face.x;y:photoPrint.face.y+photoPrint.face.depth
        width:photoPrint.face.width;height:photoPrint.face.height
        radius:Math.min(1.6,width*.012);antialiasing:true
        color:photoPrint.coolPaper?"#bacbd3":"#c9b89f";border.color:photoPrint.coolPaper?"#8599a4":"#9b8f80";border.width:Math.min(.75,photoPrint.face.depth*.5)
    }
    Rectangle {
        id:paper
        objectName:"physicalPhotoPaper"
        x:photoPrint.face.x;y:photoPrint.face.y;width:photoPrint.face.width;height:photoPrint.face.height
        radius:Math.min(1.6,width*.012);antialiasing:true
        color:photoPrint.paperInk;border.color:photoPrint.coolPaper?"#c4d9e0":"#e6d9c4";border.width:Math.min(1,photoPrint.face.depth*.55)
        Rectangle {anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;height:Math.min(1,photoPrint.face.depth*.5);color:"#ffffff"}
        Rectangle {anchors.right:parent.right;anchors.top:parent.top;anchors.bottom:parent.bottom;width:Math.min(1,photoPrint.face.depth*.5);color:photoPrint.coolPaper?"#c5d9df":"#e4d7c1"}
        Rectangle {
            objectName:"physicalPhotoAperture"
            z:2
            readonly property real recessDepth:Math.max(.55,Math.min(1.35,photoPrint.face.depth*.58))
            x:photoPrint.face.apertureX;y:photoPrint.face.apertureY
            width:photoPrint.face.apertureWidth;height:photoPrint.face.apertureHeight
            color:"#302b34";clip:true
            Image {
                id:image
                objectName:"physicalPhotoImage"
                anchors.fill:parent;anchors.margins:Math.min(.35,photoPrint.face.depth*.16)
                source:Photo.valid(photoPrint.photo,photoPrint.fileName)?"data:image/png;base64,"+photoPrint.photo.png:""
                sourceSize:Qt.size(192,192)
                asynchronous:true;cache:false;smooth:true
                fillMode:Image.PreserveAspectFit
                visible:status===Image.Ready
            }
            // Clear glossy film across the actual photo, intentionally low
            // opacity; no alteration of the stored photographic pixels.
            Rectangle {
                objectName:"photoTransparentLaminate"
                anchors.fill:parent
                visible:photoPrint.imageReady
                gradient:Gradient {
                    GradientStop {position:0;color:"#1AFFFFFF"}
                    GradientStop {position:.18;color:"#06FFFFFF"}
                    GradientStop {position:.52;color:"#00FFFFFF"}
                    GradientStop {position:.92;color:"#08FFFFFF"}
                    GradientStop {position:1;color:"#10FFFFFF"}
                }
            }
            // The textured frame sits slightly ABOVE the smooth photo.
            // Cast narrow directional shadows inward, strongest at top/right,
            // with a visibly smaller bottom contact. Never wash the center.
            Rectangle {
                objectName:"photoRecessTopShadow"
                anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
                height:parent.recessDepth
                gradient:Gradient {
                    GradientStop {position:0;color:Qt.alpha(Colors.dark,.38)}
                    GradientStop {position:1;color:Qt.alpha(Colors.dark,0)}
                }
            }
            Rectangle {
                objectName:"photoRecessRightShadow"
                anchors.top:parent.top;anchors.right:parent.right;anchors.bottom:parent.bottom
                width:parent.recessDepth
                gradient:Gradient {
                    orientation:Gradient.Horizontal
                    GradientStop {position:0;color:Qt.alpha(Colors.dark,0)}
                    GradientStop {position:1;color:Qt.alpha(Colors.dark,.32)}
                }
            }
            Rectangle {
                objectName:"photoRecessBottomShadow"
                anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right
                height:parent.recessDepth*.38
                gradient:Gradient {
                    GradientStop {position:0;color:Qt.alpha(Colors.dark,0)}
                    GradientStop {position:1;color:Qt.alpha(Colors.dark,.16)}
                }
            }
            Text {
                anchors.centerIn:parent;width:parent.width-4
                visible:!photoPrint.imageReady;text:photoPrint.fileName;textFormat:Text.PlainText
                color:"#e5dee7";font.pixelSize:Math.max(6,Math.min(11,parent.width*.1))
                horizontalAlignment:Text.AlignHCenter;elide:Text.ElideMiddle
            }
        }
        // Instant-film lower laminate catches the light on the cream strip
        // only. The photographic pixels are never washed by this finish.
        Rectangle {
            objectName:"photoInstantGloss"
            z:2
            visible:photoPrint.format==="png"
            x:Math.min(1,photoPrint.face.depth*.5)
            y:photoPrint.face.apertureY+photoPrint.face.apertureHeight+photoPrint.face.margin
            width:Math.max(0,parent.width-2*x);height:Math.max(0,parent.height-y-1)
            gradient:Gradient {
                GradientStop {position:0;color:Qt.alpha(photoPrint.paperInk,.04)}
                GradientStop {position:.24;color:Qt.alpha(photoPrint.coolPaper?"#eefaff":"#FFF9E9",.48)}
                GradientStop {position:.48;color:Qt.alpha(photoPrint.paperInk,.04)}
                GradientStop {position:.84;color:Qt.alpha(photoPrint.coolPaper?"#ccE4eb":"#F5E8D1",.38)}
                GradientStop {position:1;color:Qt.alpha(photoPrint.coolPaper?"#ecfaff":"#FFF9E8",.48)}
            }
        }
        // Crease at the end of the normal narrow bottom margin, where the
        // extra instant-film laminate begins. Never over the image.
        Rectangle {
            objectName:"photoInstantSeam"
            z:3
            visible:photoPrint.format==="png"
            x:Math.min(1,photoPrint.face.depth*.5)
            y:photoPrint.face.apertureY+photoPrint.face.apertureHeight+photoPrint.face.margin
            width:Math.max(0,parent.width-2*x)
            height:Math.min(.85,photoPrint.face.depth*.43)
            color:Qt.alpha(photoPrint.coolPaper?"#92a8b1":"#b8a387",.36)
            Rectangle {
                anchors.left:parent.left;anchors.right:parent.right
                y:parent.height;height:Math.min(.8,photoPrint.face.depth*.4)
                color:Qt.alpha(photoPrint.coolPaper?"#eefaff":"#fff9ea",.53)
            }
        }
        // Deterministic relief tooth on the substrate UNDER the clear film.
        // Each small diagonal dimple has a short shaded edge and offset
        // highlight, rather than continuous crosshatching/printed stripes.
        // It extends across the lower instant-film strip, never the photo.
        Canvas {
            id:emboss
            objectName:"photoFrameEmboss"
            anchors.fill:parent
            z:1
            antialiasing:true
            readonly property string textureKey:JSON.stringify([photoPrint.face.margin,photoPrint.face.apertureWidth,photoPrint.face.apertureHeight,photoPrint.coolPaper])
            onTextureKeyChanged:requestPaint()
            onWidthChanged:requestPaint()
            onHeightChanged:requestPaint()
            onVisibleChanged:if(visible)requestPaint()
            function variation(col,row,salt) {
                const n=Math.sin(col*127.1+row*311.7+salt*73.19)*43758.5453;
                return n-Math.floor(n);
            }
            onPaint:{
                const ctx=getContext("2d");ctx.reset();
                if(width<=0||height<=0)return;
                const f=photoPrint.face,m=f.margin;
                if(m<1.5)return;
                const bottom=m+f.apertureHeight;
                const bands=[{x:1,y:1,w:width-2,h:m-1},
                    {x:1,y:m,w:m-1,h:f.apertureHeight},
                    {x:m+f.apertureWidth,y:m,w:m-1,h:f.apertureHeight},
                    {x:1,y:bottom,w:width-2,h:height-bottom-1}];
                ctx.save();ctx.beginPath();
                for(const b of bands)if(b.w>0&&b.h>0)ctx.rect(b.x,b.y,b.w,b.h);
                ctx.clip();
                // Broad directional face lighting, not merely an outline. The
                // top/right plane catches light; the lower-left falls into shade.
                const tone=ctx.createLinearGradient(width,0,0,height);
                tone.addColorStop(0,"rgba(255,255,255,.39)");
                tone.addColorStop(.28,"rgba(255,255,255,.14)");
                tone.addColorStop(.51,"rgba(255,255,255,0)");
                tone.addColorStop(.78,photoPrint.coolPaper?"rgba(113,141,153,.13)":"rgba(156,128,92,.13)");
                tone.addColorStop(1,photoPrint.coolPaper?"rgba(113,141,153,.31)":"rgba(156,128,92,.31)");
                ctx.fillStyle=tone;ctx.fillRect(0,0,width,height);
                // The laminate is sealed around its perimeter. Its compressed,
                // finer finish reads differently from the porous inner stock.
                const edging=Math.max(.7,Math.min(m*.34,2.5));
                const outer=Math.max(1,edging);
                function edge(x,y,w,h,light,horizontal,reverse) {
                    const g=horizontal?ctx.createLinearGradient(x,y,x+w,y):ctx.createLinearGradient(x,y,x,y+h);
                    const ink=light?"rgba(255,255,255,.55)":(photoPrint.coolPaper?"rgba(129,155,166,.32)":"rgba(151,129,101,.32)");
                    g.addColorStop(reverse?1:0,ink);
                    g.addColorStop(reverse?0:1,"rgba(255,255,255,0)");
                    ctx.fillStyle=g;ctx.fillRect(x,y,w,h);
                }
                edge(1,1,width-2,outer,true,false,false);
                edge(width-1-outer,1,outer,height-2,true,true,true);
                edge(1,1,outer,height-2,false,true,false);
                edge(1,height-1-outer,width-2,outer,false,false,true);
                const step=Math.max(1.45,Math.min(2.6,Math.min(width,height)/73));
                const shadow=photoPrint.coolPaper?"#718d99":"#9c805c";
                ctx.lineCap="round";
                for(let row=0;row<Math.ceil(height/step)+1;row++){
                    for(let col=0;col<Math.ceil(width/step)+1;col++){
                        // Staggered diagonal rows, jittered for diffuse
                        // handmade film grain rather than a perfect grid.
                        const x=(col+(row%2)*.5)*step+(variation(col,row,1)-.5)*step*.48;
                        const y=row*step+(variation(col,row,2)-.5)*step*.46;
                        if(x>m&&x<m+f.apertureWidth&&y>m&&y<bottom)continue;
                        const v=variation(col,row,3);
                        const top=y<m;
                        const side=!top&&y<bottom;
                        const edgeDistance=Math.min(x,width-x);
                        // Side seal is smooth on the exterior half of the
                        // margin; only the inside shoulder takes light tooth.
                        // Never let a raised ridge run into the outer rim.
                        if(side&&(edgeDistance<m*.58||variation(col,row,6)<.44))continue;
                        const chance=variation(col,row,7);
                        if(top&&chance<.30)continue;
                        if(!top&&!side&&chance<.12)continue;
                        const angle=.70+(variation(col,row,4)-.5)*.54;
                        const dot=variation(col,row,5)<(side?.17:top?.12:.27);
                        const length=step*(dot?.035:side?.10+.15*v:top?.20+.28*v:.07+.32*v);
                        const offset=Math.min(side?.27:.47,step*(side?.13:.22));
                        const lineWidth=Math.max(.34,step*(side?.15:.22+.06*v));
                        function relief(cx,cy,a,len,weight){
                            const dx=Math.cos(a)*len,dy=Math.sin(a)*len;
                            ctx.lineWidth=lineWidth;
                            ctx.globalAlpha=weight*(.34+.29*v);
                            ctx.strokeStyle=shadow;
                            ctx.beginPath();ctx.moveTo(cx-dx-offset,cy-dy+offset);ctx.lineTo(cx+dx-offset,cy+dy+offset);ctx.stroke();
                            ctx.globalAlpha=weight*(.43+.31*v);
                            ctx.strokeStyle="#ffffff";
                            ctx.beginPath();ctx.moveTo(cx-dx+offset,cy-dy-offset);ctx.lineTo(cx+dx+offset,cy+dy-offset);ctx.stroke();
                        }
                        relief(x,y,angle,length,side?.56:1);
                        // Top is irregular waffle-like raised intersecting
                        // hashes; bottom is mostly interrupted one-direction
                        // Morse-like dashes and dots, rarely crossed.
                        const cross=variation(col,row,8);
                        if(!dot&&!side&&cross<(top?.62:.09))
                            relief(x+(variation(col,row,9)-.5)*step*.28,
                                   y+(variation(col,row,10)-.5)*step*.28,
                                   angle-1.30+(variation(col,row,11)-.5)*.42,
                                   length*(.55+.45*v),top?.83:.55);
                        if(dot&&!side){
                            ctx.globalAlpha=.18+.15*v;
                            ctx.fillStyle="#ffffff";
                            ctx.beginPath();ctx.arc(x+offset*.45,y-offset*.45,step*(.09+.07*v),0,Math.PI*2);ctx.fill();
                        }
                    }
                }
                ctx.restore();
            }
        }
        // Film edge catch; no wash across the actual photograph.
        Rectangle {
            z:3
            x:photoPrint.face.apertureX;y:photoPrint.face.apertureY+photoPrint.face.apertureHeight
            width:photoPrint.face.apertureWidth;height:Math.min(.75,photoPrint.face.depth*.5)
            color:"#ffffff"
        }
    }
}
