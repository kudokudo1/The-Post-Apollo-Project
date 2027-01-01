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
                GradientStop {position:.24;color:Qt.alpha(photoPrint.coolPaper?"#eefaff":"#FFF9E9",.12)}
                GradientStop {position:.48;color:Qt.alpha(photoPrint.paperInk,.08)}
                GradientStop {position:.84;color:Qt.alpha(photoPrint.coolPaper?"#eefaff":"#FFF9E9",.34)}
                GradientStop {position:1;color:Qt.alpha(photoPrint.coolPaper?"#ecfaff":"#FFF9E8",.58)}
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
            color:Qt.alpha(photoPrint.coolPaper?"#92a8b1":"#b8a387",.17)
            // A shallow light ramp climbs toward the normal border. The
            // two narrow light catches leave the underlying grain readable.
            Rectangle {
                anchors.left:parent.left;anchors.right:parent.right
                y:-height; height:Math.min(photoPrint.face.margin*.65,3.6)
                gradient:Gradient {
                    GradientStop {position:0;color:"transparent"}
                    GradientStop {position:.78;color:Qt.alpha("#ffffff",.18)}
                    GradientStop {position:1;color:Qt.alpha("#ffffff",.62)}
                }
            }
            Rectangle {
                anchors.left:parent.left;anchors.right:parent.right
                y:-Math.min(.65,photoPrint.face.depth*.33)
                height:Math.min(.65,photoPrint.face.depth*.33)
                color:Qt.alpha("#ffffff",.62)
            }
            Rectangle {
                anchors.left:parent.left;anchors.right:parent.right
                y:parent.height;height:Math.min(.8,photoPrint.face.depth*.4)
                color:Qt.alpha(photoPrint.coolPaper?"#eefaff":"#fff9ea",.76)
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
                // Measured frame-only reference values show a broad shaded
                // upper strip beneath the picture, then diffuse light rising
                // toward the lower edge and a localized lower-right sheen.
                // This is low-frequency laminate shading separate from tooth.
                if(photoPrint.format==="png"){
                    const cast=ctx.createLinearGradient(0,bottom,0,height);
                    cast.addColorStop(0,photoPrint.coolPaper?"rgba(113,141,153,.30)":"rgba(156,128,92,.30)");
                    cast.addColorStop(.24,photoPrint.coolPaper?"rgba(113,141,153,.20)":"rgba(156,128,92,.20)");
                    cast.addColorStop(.59,"rgba(255,255,255,0)");
                    cast.addColorStop(1,"rgba(255,255,255,.28)");
                    ctx.fillStyle=cast;ctx.fillRect(1,bottom,width-2,height-bottom-1);
                    const shine=ctx.createRadialGradient(width*.94,height*.98,0,width*.94,height*.98,Math.max(width*.34,m*5));
                    shine.addColorStop(0,"rgba(255,255,255,.70)");
                    shine.addColorStop(.34,"rgba(255,255,255,.38)");
                    shine.addColorStop(.70,"rgba(255,255,255,.10)");
                    shine.addColorStop(1,"rgba(255,255,255,0)");
                    ctx.fillStyle=shine;ctx.fillRect(1,bottom,width-2,height-bottom-1);
                    // Lift the right frame shoulder in a soft irregular
                    // lobe, without painting over or assuming image content
                    // is a photographed reflection.
                    const rising=ctx.createRadialGradient(width*.99,height*.65,0,width*.99,height*.65,height*.40);
                    rising.addColorStop(0,"rgba(255,255,255,.34)");
                    rising.addColorStop(.55,"rgba(255,255,255,.10)");
                    rising.addColorStop(1,"rgba(255,255,255,0)");
                    ctx.fillStyle=rising;ctx.fillRect(width-m,1,m-1,height-2);
                }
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
                        if(top){
                            // Preserve the original top-grain recipe exactly.
                            const angle=.70+(variation(col,row,4)-.5)*.48;
                            const sealed=Math.min(x,y,width-x,height-y)<outer+1
                                || (x>=m-edging&&x<=m+f.apertureWidth+edging
                                    &&y>=m-edging&&y<=bottom+edging);
                            const length=step*(sealed?.10+.08*v:.19+.17*v);
                            const dx=Math.cos(angle)*length,dy=Math.sin(angle)*length;
                            const offset=Math.min(sealed?.24:.47,step*(sealed?.11:.22));
                            ctx.lineWidth=Math.max(.34,step*(sealed?.14:.24+.05*v));
                            ctx.globalAlpha=sealed?.11+.08*v:.22+.18*v;
                            ctx.strokeStyle=shadow;
                            ctx.beginPath();ctx.moveTo(x-dx-offset,y-dy+offset);ctx.lineTo(x+dx-offset,y+dy+offset);ctx.stroke();
                            ctx.globalAlpha=sealed?.20+.14*v:.39+.25*v;
                            ctx.strokeStyle="#ffffff";
                            ctx.beginPath();ctx.moveTo(x-dx+offset,y-dy-offset);ctx.lineTo(x+dx+offset,y+dy-offset);ctx.stroke();
                            // A few rounded relief crowns sit between the paired
                            // grooves. The tiny highlight is the illuminated slope,
                            // not speckle deposited onto the photograph.
                            if(!sealed&&variation(col,row,5)>.66){
                                ctx.globalAlpha=.20+.20*v;
                                ctx.fillStyle="#ffffff";
                                ctx.beginPath();ctx.arc(x+offset*.45,y-offset*.45,step*(.11+.07*v),0,Math.PI*2);ctx.fill();
                            }
                            continue;
                        }
                        // The original denser tooth returns to the inner side
                        // margins, fading continuously into a flattened seal.
                        if(side&&edgeDistance<m*.30)continue;
                        const shoulder=Math.max(0,Math.min(1,(edgeDistance-m*.30)/(m*.44)));
                        if(side&&variation(col,row,6)<.035+.22*(1-shoulder))continue;
                        const chance=variation(col,row,7);
                        // Dense bottom tooth, interrupted into unequal
                        // dashes and sparse dots rather than uniform lines.
                        if(!side&&chance<.035)continue;
                        const angle=.70+(variation(col,row,4)-.5)*.54;
                        const dot=variation(col,row,5)<(side?.13:.18);
                        const length=step*(dot?.035:side?.15+.17*v:.13+.32*v);
                        const offset=Math.min(side?.40:.47,step*(side?.19:.22));
                        const lineWidth=Math.max(.34,step*(side?.20+.04*v:.24+.06*v));
                        function relief(cx,cy,a,len,weight){
                            const dx=Math.cos(a)*len,dy=Math.sin(a)*len;
                            ctx.lineWidth=lineWidth;
                            ctx.globalAlpha=weight*(side?(.31+.26*v):(.19+.20*v));
                            ctx.strokeStyle=shadow;
                            ctx.beginPath();ctx.moveTo(cx-dx-offset,cy-dy+offset);ctx.lineTo(cx+dx-offset,cy+dy+offset);ctx.stroke();
                            ctx.globalAlpha=weight*(side?(.46+.32*v):(.36+.26*v));
                            ctx.strokeStyle="#ffffff";
                            ctx.beginPath();ctx.moveTo(cx-dx+offset,cy-dy-offset);ctx.lineTo(cx+dx+offset,cy+dy-offset);ctx.stroke();
                        }
                        relief(x,y,angle,length,side?.25+.85*shoulder:1);
                        // Only occasional recessed pits have deep contact
                        // shadow. Deepest values live near the physical lower
                        // edge, not across the entire broad frame face.
                        const lowerEdge=!side&&y>height-Math.max(step*1.5,photoPrint.face.depth*2);
                        const pit=variation(col,row,12);
                        if((!side&&pit>(lowerEdge?.86:.988))||(side&&shoulder>.75&&pit>.992)){
                            const r=step*(lowerEdge?.13+.10*v:.10+.06*v);
                            ctx.fillStyle=shadow;
                            ctx.globalAlpha=lowerEdge?.57+.18*v:.38+.18*v;
                            ctx.beginPath();ctx.arc(x-offset*.4,y+offset*.4,r,0,Math.PI*2);ctx.fill();
                            ctx.fillStyle="#ffffff";ctx.globalAlpha=.42+.21*v;
                            ctx.beginPath();ctx.arc(x+offset*.45,y-offset*.35,r*.56,0,Math.PI*2);ctx.fill();
                        }
                        // Bottom is mostly interrupted one-direction
                        // Morse-like dashes and dots, rarely crossed.
                        const cross=variation(col,row,8);
                        if(!dot&&!side&&cross<.09)
                            relief(x+(variation(col,row,9)-.5)*step*.28,
                                   y+(variation(col,row,10)-.5)*step*.28,
                                   angle-1.30+(variation(col,row,11)-.5)*.42,
                                   length*(.55+.45*v),.55);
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
