import QtQuick
import QtQuick.Shapes

// A concave plastic cap whose inside edge curves away from the adjacent A.
// Socket paint and pointer containment use the same closed Bézier outline.
Item {
    id: surface
    required property var button
    readonly property alias hitShape: socket
    readonly property bool hiFiY: button.beanArcAroundNeighbor && button.beanFacesLeft

    function pairPoint(x, flat, curved, w, h, outerSocket) {
        // Lean the silhouette about its existing center; fold the outer
        // side of the lower bulb back toward A without rotating the label.
        const t = (x - .5)*2;
        const lower = Math.max(0,t);
        const axis = 2.4*t - 2.55*lower*lower*lower*(1.1-.32*flat);
        if (!outerSocket) {
            // Expose another half pixel of the existing A-facing trough.
            // Fade into the curved tips; the far edge and hit mask stay put.
            const leftRecess = .5*Math.max(0,Math.min(1,(flat-.52)/.26));
            return Qt.point((1-curved)*w + axis + leftRecess,x*h);
        }
        // Match the moving cap's bend in actual pixels instead of scaling
        // the bend up with the wider socket. The fixed trough gives the
        // curved shoulder a little extra room into the pressed position.
        const bendWidth = Math.min(w, surface.button.artworkFaceWidth);
        const trail = 1-x;
        const insetX = (1-flat)*w - (curved-flat)*bendWidth + axis;
        const insetY = x*h + 1.5*surface.button.plasticTravel*x*trail*trail;
        return Qt.point(insetX,insetY);
    }

    function controlPoints(w, h, outerSocket) {
        // Draft the upper shoulder with its shallow relief facing down
        // toward A, then mirror only the outline for the lower shoulder.
        function point(x, y) {
            // Rotate the socket/cap path only. Face travel, lighting and
            // the letter stay in screen coordinates.
            if (surface.button.beanArcAroundNeighbor) {
                // X's right end and Y's upper end visually continue around A.
                // Bend progressively toward the facing ends without moving either key box.
                const t = (x - .5)*2;
                const facing = surface.button.beanFacesLeft ? -t : t;
                const depth = y + t*t*(.185 + .095*facing)*(1-y);
                // Y follows a fuller lower arc rather than tapering to a
                // flat end. Keep the center and upper curl separate.
                const upperTip = surface.button.beanFacesLeft ? Math.max(0,-t) : 0;
                const lower = surface.button.beanFacesLeft ? Math.max(0,(t-.18)/.82) : 0;
                const fullness = (.92+.12*lower)*Math.sin(Math.PI*lower);
                const broad = depth + fullness*(2*depth-1)*Math.min(depth,1-depth);
                const curl = broad + (.54*upperTip*upperTip*upperTip
                    + .14*lower*lower*lower*lower)*(1-broad);
                return surface.button.beanFacesLeft
                    ? pairPoint(x,y,curl,w,h,outerSocket)
                    : Qt.point(x*w,depth*h);
            }
            if (surface.button.beanFacesLeft) {
                // Hi-Fi Y arcs gently toward the A key at its tips.
                // Apply the same outline to the cap and the pointer socket.
                const fromCenter = (x - .5)*2;
                return Qt.point((1-y - .085*fromCenter*fromCenter)*w,x*h);
            }
            return Qt.point(x*w,(surface.button.beanFacesUp ? 1-y : y)*h);
        }
        // Balance Y's end caps using X's broad shoulder as the reference.
        // This is a profile adjustment, before the established bend and lean.
        return [point(.24,.08),
            point(.40,.00),point(.60,.00),point(.76,.08),
            point(.91,.16),point(.99,.31),point(.98,.54),
            point(.97,.78),point(.88,.94),point(.71,.94),
            point(.57,.78),point(.43,.78),point(.29,.94),
            point(hiFiY ? .09 : .12,.94),point(hiFiY ? .029 : .03,.78),point(.02,.54),
            point(hiFiY ? .009 : .01,hiFiY ? .28 : .31),
            point(hiFiY ? .08 : .09,hiFiY ? .14 : .16),point(.24,.08)];

    }

    // The exact same control points own native paint, native FillContains
    // hit-testing and the tiny antialiased light-distance field.
    function outline(points) {
        let text="M "+points[0].x+" "+points[0].y;
        for (let i=1;i<points.length;i+=3)
            text+=" C "+points[i].x+" "+points[i].y+" "+points[i+1].x+" "+points[i+1].y+" "+points[i+2].x+" "+points[i+2].y;
        return text+" Z";
    }
    function contour(points,dx,dy) {
        const result=[Qt.point(points[0].x+dx,points[0].y+dy)];
        for(let i=1;i<points.length;i+=3) {
            const a=points[i-1],b=points[i],c=points[i+1],d=points[i+2];
            // Eight cubic subdivisions retain subpixel accuracy at these
            // physical 27–54px cap sizes, bounded independently of animation.
            for(let j=1;j<=8;j++) {
                const t=j/8,u=1-t;
                result.push(Qt.point(dx+u*u*u*a.x+3*u*u*t*b.x+3*u*t*t*c.x+t*t*t*d.x,
                    dy+u*u*u*a.y+3*u*u*t*b.y+3*u*t*t*c.y+t*t*t*d.y));
            }
        }
        return result;
    }
    Shape {
        id: socket
        objectName: "moldedBeanKeySocket"
        anchors.fill: parent
        containsMode: Shape.FillContains
        readonly property var points: surface.controlPoints(width,height,true)
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: surface.button.plasticFace ? surface.button.plasticMaterial.recess : surface.button.idleFillColor
            strokeColor: surface.button.moldedUnavailableInset
                ? surface.button.plasticMaterial.edge : surface.button.idleBorderColor
            strokeWidth: 1
            PathSvg { path: surface.outline(socket.points) }
        }
    }

    Loader {
        objectName:"moldedBeanSeamLight"
        anchors.fill:parent
        anchors.margins:-4
        active:surface.button.moldedSeamIllumination
        visible:active
        sourceComponent:RecessedLightSpill {
            objectName:"moldedBeanSpectralEmitter"
            capRect:Qt.rect(cap.x+4,cap.y+4,cap.width,cap.height)
            socketRect:Qt.rect(4,4,socket.width,socket.height)
            capContour:surface.contour(cap.points,cap.x+4,cap.y+4)
            socketContour:surface.contour(socket.points,4,4)
            housingSpill:true
            spectrum:surface.button.moldedSeamPalette
            strength:surface.button.moldedSeamStrength
        }
    }

    Shape {
        id: cap
        objectName: "moldedBeanKeyFace"
        x: surface.button.plasticSideInset
        y: surface.button.plasticFaceTop
        width: surface.button.artworkFaceWidth
        height: surface.button.artworkFaceHeight
        containsMode: Shape.FillContains
        readonly property var points: surface.controlPoints(width,height,false)
        preferredRendererType: Shape.CurveRenderer
        readonly property color ink: surface.button.plasticFace
            ? surface.button.plasticMaterial.base : surface.button.idleFillColor
        readonly property color reflection: surface.button.plasticFace
            ? surface.button.plasticMaterial.highlight : surface.button.idleBorderColor
        ShapePath {
            strokeWidth: 1
            strokeColor: surface.button.moldedUnavailableInset ? surface.button.plasticMaterial.edge
                : surface.button.moldedRimFeedbackActive ? surface.button.activeBorderColor : surface.button.idleBorderColor
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: 0; y2: cap.height
                GradientStop { position: 0; color: surface.button.moldedUnavailableInset ? Qt.darker(cap.ink, 1.65)
                    : Qt.tint(cap.ink, Qt.alpha(cap.reflection, surface.button.available && !surface.button.moldedFaceInset ? 0.24 : 0.09)) }
                GradientStop { position: surface.hiFiY ? 0.23 : 0.28; color: surface.button.moldedFaceInset ? Qt.darker(cap.ink, 1.48) : cap.ink }
                GradientStop { position: surface.hiFiY ? 0.81 : 0.85; color: Qt.darker(cap.ink, surface.button.moldedFaceInset ? 1.65 : surface.hiFiY ? 1.20 : 1.13) }
                GradientStop { position: 1; color: Qt.darker(cap.ink, 1.65) }
            }
            PathSvg { path: surface.outline(cap.points) }
        }
    }
}
