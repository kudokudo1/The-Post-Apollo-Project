import QtQuick
import QtQuick.Shapes
import "../widgets" as Deck
import "PhysicalPhotoPrintPolicy.js" as Photo
Item {
    id: photoPrint
    required property string fileName
    property var photo:null
    property var lookPhoto:null
    property real elevation:0
    // Authoring/witness switch; ordinary physical prints always start coated.
    property bool showClearFilm:true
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
                source:Photo.validLook(photoPrint.lookPhoto,photoPrint.fileName,photoPrint.photo)?"data:image/png;base64,"+photoPrint.lookPhoto.png
                    : Photo.valid(photoPrint.photo,photoPrint.fileName)?"data:image/png;base64,"+photoPrint.photo.png:""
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
                visible:photoPrint.imageReady&&photoPrint.showClearFilm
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
            visible:photoPrint.format==="png"&&photoPrint.showClearFilm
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
                if(photoPrint.format==="png"){
                    // Fade the same substrate plane at the side-to-bottom
                    // shoulder; do not terminate its shading into a hard
                    // horizontal seam or restore the broad dark strip.
                    ctx.globalCompositeOperation="destination-out";
                    const fade=ctx.createLinearGradient(0,bottom,0,bottom+m*.78);
                    fade.addColorStop(0,"rgba(0,0,0,0)");
                    fade.addColorStop(1,"rgba(0,0,0,1)");
                    ctx.fillStyle=fade;ctx.fillRect(0,bottom,width,height-bottom);
                    ctx.globalCompositeOperation="source-over";
                }
                // Measured frame-only reference values show a broad shaded
                // upper strip beneath the picture, then diffuse light rising
                // toward the lower edge and a localized lower-right sheen.
                // This is low-frequency laminate shading separate from tooth.
                if(photoPrint.format==="png"){
                    const cast=ctx.createLinearGradient(0,bottom,0,height);
                    cast.addColorStop(0,photoPrint.coolPaper?"rgba(113,141,153,.06)":"rgba(156,128,92,.06)");
                    cast.addColorStop(.24,"rgba(255,255,255,0)");
                    cast.addColorStop(.59,"rgba(255,255,255,0)");
                    cast.addColorStop(1,"rgba(255,255,255,.13)");
                    ctx.fillStyle=cast;ctx.fillRect(1,bottom,width-2,height-bottom-1);
                    const shine=ctx.createRadialGradient(width*.94,height*.98,0,width*.94,height*.98,Math.max(width*.34,m*5));
                    shine.addColorStop(0,"rgba(255,255,255,.42)");
                    shine.addColorStop(.34,"rgba(255,255,255,.25)");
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
                // Independent broad optical form: the lightly raised
                // laminate has a few diffuse asymmetric lobes, in addition
                // to the main top-right light. These are not fibre shadows.
                // Elliptical falloffs are clipped by the same frame aperture.
                // Shadows are neutral material-lit, not dark printed marks.
                function lobe(cx,cy,rx,ry,ink,strength){
                    if(rx<=0||ry<=0)return;
                    ctx.save();ctx.translate(cx,cy);ctx.scale(rx,ry);
                    const g=ctx.createRadialGradient(0,0,0,0,0,1);
                    g.addColorStop(0,ink.replace("ALPHA",String(strength)));
                    g.addColorStop(.36,ink.replace("ALPHA",String(strength*.74)));
                    g.addColorStop(.72,ink.replace("ALPHA",String(strength*.24)));
                    g.addColorStop(1,ink.replace("ALPHA","0"));
                    ctx.fillStyle=g;ctx.fillRect(-1,-1,2,2);ctx.restore();
                }
                const formShade=photoPrint.coolPaper?"rgba(74,91,107,ALPHA)":"rgba(94,76,61,ALPHA)";
                const formLight="rgba(255,255,255,ALPHA)";
                // Top rim is illuminated in a patch, with real soft falloff
                // across its left shoulder instead of a uniform white line.
                lobe(width*.24,m*.74,width*.30,m*2.3,formShade,.15);
                lobe(width*.83,m*.22,width*.26,m*2.7,formLight,.65);
                // Soft contact shadow where the left laminated edge recedes.
                lobe(m*.52,height*.57,m*2.2,height*.33,formShade,.11);
                lobe(width-m*.24,height*.39,m*2.2,height*.29,formLight,.43);
                if(photoPrint.format==="png"){
                    const strip=height-bottom;
                    // The raised aperture drops a diffuse, asymmetric shadow
                    // into the upper-left strip; its edge fades well before
                    // the brightest reflective lower-right film.
                    lobe(width*.30,bottom+strip*.19,width*.31,strip*.72,formShade,.25);
                    lobe(width*.79,bottom+strip*.29,width*.17,strip*.28,formShade,.08);
                    lobe(width*.04,height-strip*.05,width*.19,strip*.77,formShade,.24);
                    lobe(width*.90,height-strip*.14,width*.29,strip*.95,formLight,.63);
                    // A second, shallower reflective patch follows the right
                    // corner up toward the recess and top light.
                    lobe(width*.98,bottom+strip*.20,m*3.0,strip*1.8,formLight,.22);
                }else{
                    lobe(width*.12,height-m*.35,width*.30,m*2.2,formShade,.15);
                    lobe(width*.90,height-m*.35,width*.24,m*2.1,formLight,.44);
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
                const step=Math.max(1.35,Math.min(2.18,Math.min(width,height)/87));
                const shadow=photoPrint.coolPaper?"#718d99":"#9c805c";
                // A raised fibre is a tapering bent relief ribbon. Both
                // slopes use the same warped spine and variable-width ends,
                // with the light-facing upper/right slope and opposing
                // recessed shadow; never two unrelated straight pen marks.
                function ribbon(cx,cy,a,len,halfWidth,bend,asym,sideShift,ink,alpha){
                    const tx=Math.cos(a),ty=Math.sin(a),nx=-ty,ny=tx;
                    const mx=cx+nx*sideShift,my=cy+ny*sideShift;
                    const ax=mx-tx*len,ay=my-ty*len;
                    const bx=mx+tx*len*(.8+.35*asym),by=my+ty*len*(.8+.35*asym);
                    ctx.globalAlpha=alpha;ctx.fillStyle=ink;
                    ctx.beginPath();ctx.moveTo(ax,ay);
                    ctx.quadraticCurveTo(mx+nx*(bend+halfWidth)*2,my+ny*(bend+halfWidth)*2,bx,by);
                    ctx.quadraticCurveTo(mx+nx*(bend-halfWidth)*2,my+ny*(bend-halfWidth)*2,ax,ay);
                    ctx.closePath();ctx.fill();
                }
                function ridge(cx,cy,a,len,w,bend,asym,shadowAlpha,lightAlpha){
                    const shift=w*.85;
                    ribbon(cx,cy,a,len,w,bend,asym,shift,shadow,shadowAlpha);
                    ribbon(cx,cy,a,len,w*.86,bend,asym,-shift,"#ffffff",lightAlpha);
                }
                // Lay tooth in oblique staggered lanes so the ridges
                // remain coherent along the measured diagonal rather than
                // accidentally quantizing into a horizontal pixel grid.
                const alongStep=step*2.18,acrossStep=step*.87;
                const minLane=-Math.ceil(width*.707/acrossStep)-1;
                const maxLane=Math.ceil(height*.707/acrossStep)+1;
                const maxAlong=Math.ceil((width+height)*.707/alongStep)+1;
                for(let row=minLane;row<=maxLane;row++){
                    for(let col=0;col<=maxAlong;col++){
                        const u=(col+(Math.abs(row)%2)*.48)*alongStep+(variation(col,row,1)-.5)*step*.36;
                        const warp=Math.sin(row*.72+col*.47)*step*.16+Math.sin(col*.18+row*.31)*step*.09;
                        const vrow=row*acrossStep+warp+(variation(col,row,2)-.5)*step*.13;
                        const x=(u-vrow)*.70710678,y=(u+vrow)*.70710678;
                        if(x<-step||y<-step||x>width+step||y>height+step)continue;
                        if(x>m&&x<m+f.apertureWidth&&y>m&&y<bottom)continue;
                        const v=variation(col,row,3);
                        const top=y<m;
                        const side=!top&&y<bottom;
                        const edgeDistance=Math.min(x,width-x);
                        if(top){
                            // Dense top retains the approved diagonal fibres,
                            // now as smoothly tapered, coherent raised ridges.
                            const angle=Math.PI/4+(variation(col,row,4)-.5)*.23;
                            const sealed=Math.min(x,y,width-x,height-y)<outer+1;
                            const len=step*(sealed?.36+.17*v:.94+.42*v);
                            const w=step*(sealed?.09:.15+.035*v);
                            const bend=(variation(col,row,13)-.5)*step*.23;
                            ridge(x,y,angle,len,w,bend,v,
                                  sealed?.10+.08*v:.20+.15*v,
                                  sealed?.17+.12*v:.29+.19*v);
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
                        const angle=Math.PI/4+(variation(col,row,4)-.5)*.25;
                        const dot=variation(col,row,5)<(side?.09:.10);
                        const length=step*(dot?.22:side?.76+.37*v:.83+.48*v);
                        const offset=Math.min(side?.34:.41,step*(side?.16:.19));
                        const w=step*(side?.15+.02*v:.14+.03*v);
                        const bend=(variation(col,row,13)-.5)*step*.23;
                        function relief(cx,cy,a,len,weight){
                            ridge(cx,cy,a,len,w,bend,v,
                                  weight*(side?(.22+.18*v):(.15+.13*v)),
                                  weight*(side?(.33+.24*v):(.24+.21*v)));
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
        // Clear protective film is a genuine separate scene-graph layer
        // above frame, tooth, photograph and crease. Static tapered curved
        // lenses describe shallow film folds under the same upper-right
        // light. No canvas, layer texture, timer or pointer handler needed.
        Item {
            id:film
            objectName:"photoClearFilmSurface"
            anchors.fill:parent;anchors.margins:1
            z:4;visible:photoPrint.showClearFilm;clip:true
            // Each shallow fold shares one soft transparent lens. Its
            // upper-right slope catches light, opposite slope shades the
            // transmitted view. The radial gradients vanish before the
            // lens perimeter, so there is no hard painted triangle.
            component FilmFold: Shape {
                id:fold
                required property real diameter
                required property real flatness
                property real shine:.14
                property real shade:.045
                width:diameter;height:diameter
                antialiasing:true
                transform:Scale {origin.x:fold.width/2;origin.y:fold.height/2;yScale:fold.flatness}
                ShapePath {
                    strokeWidth:0;strokeColor:"transparent"
                    fillGradient:RadialGradient {
                        centerX:fold.width*.46;centerY:fold.height*.60
                        centerRadius:fold.width*.33
                        focalX:centerX;focalY:centerY
                        GradientStop {position:0;color:Qt.alpha(Colors.dark,fold.shade)}
                        GradientStop {position:.47;color:Qt.alpha(Colors.dark,fold.shade*.45)}
                        GradientStop {position:1;color:"transparent"}
                    }
                    startX:fold.width*.5;startY:0
                    PathAngleArc {centerX:fold.width*.5;centerY:fold.height*.5;radiusX:fold.width*.5;radiusY:fold.height*.5;startAngle:-90;sweepAngle:360}
                }
                ShapePath {
                    strokeWidth:0;strokeColor:"transparent"
                    fillGradient:RadialGradient {
                        centerX:fold.width*.54;centerY:fold.height*.42
                        centerRadius:fold.width*.40
                        focalX:centerX;focalY:centerY
                        GradientStop {position:0;color:Qt.alpha("#ffffff",fold.shine)}
                        GradientStop {position:.42;color:Qt.alpha("#ffffff",fold.shine*.60)}
                        GradientStop {position:1;color:"transparent"}
                    }
                    startX:fold.width*.5;startY:0
                    PathAngleArc {centerX:fold.width*.5;centerY:fold.height*.5;radiusX:fold.width*.5;radiusY:fold.height*.5;startAngle:-90;sweepAngle:360}
                }
            }
            FilmFold {
                diameter:film.width*.76;flatness:.28
                x:film.width*.73-width/2;y:film.height*.19-height/2
                rotation:18;shine:.16;shade:.065
            }
            FilmFold {
                diameter:film.width*.69;flatness:.27
                x:film.width*.78-width/2;y:film.height*.97-height/2
                rotation:-11;shine:.28;shade:.035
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
