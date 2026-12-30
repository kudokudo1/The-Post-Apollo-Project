import QtQuick
import QtQuick.Shapes
import "SurfaceContourGeometry.js" as Contour

Item {
    id: surfaceFrame

    // Structural surface only. Interaction, layout padding, rails and glow
    // compose around this component rather than becoming part of its contract.
    default property alias contentData: contentHost.data

    property color fillColor: Colors.black
    property real fillOpacity: 1.0
    property bool fillVisible: true
    property var fillCutouts: []
    readonly property bool rectangularFillCutouts: radius===0&&!chamfered&&!customContour&&Array.isArray(fillCutouts)&&fillCutouts.length>0
    property bool interiorGlowEnabled: false

    property color borderColor: Colors.cyan
    property real borderOpacity: 1.0
    property real borderWidth: 1.0
    property bool borderVisible: true

    property real radius: 0
    // Optional eight-segment straight corner cut. Zero retains the exact
    // existing Rectangle fill and border path for all current callers.
    property real chamferCut: 0
    property bool ellipse: false
    property int polygonSides: 0
    property int starPoints: 0
    property int starInner: Contour.defaultStarInner
    property bool starCurved: true
    readonly property bool starContour: Contour.validStar(starPoints,starInner)
    readonly property bool elliptical: ellipse && !starContour
    readonly property int effectivePolygonSides: !starContour && !elliptical && Contour.validSides(polygonSides) ? polygonSides : 0
    readonly property bool customContour: starContour || elliptical || effectivePolygonSides>0
    readonly property real effectiveChamferCut: !customContour && Number.isFinite(chamferCut)
        ? Math.max(0,Math.min(chamferCut,width/2,height/2)) : 0
    readonly property bool chamfered: effectiveChamferCut>0
    property bool clipContent: false

    // Clean visual sources for external effect composition.
    readonly property Item frameSource: frameVisual
    readonly property Item fillSource: fillLayer
    readonly property Item contentItem: contentHost

    // Shared material-independent geometry from the existing PlasticTopDeck
    // parallel chamfer outline: an inner stroke is inset perpendicularly,
    // not another unrelated diagonal pasted over the fill.
    component ChamferContour: Shape {
        id: contour
        anchors.fill:parent
        property real edgeWidth: 0
        property color ink: "transparent"
        property color edge: "transparent"
        readonly property real inset: Math.min(edgeWidth/2,width/2,height/2)
        readonly property real corner: Math.max(0,Math.min(
            surfaceFrame.effectiveChamferCut-(2-Math.SQRT2)*inset,
            width/2-inset,height/2-inset))
        ShapePath {
            fillColor:contour.ink
            strokeColor:contour.edge
            strokeWidth:contour.edgeWidth>0?contour.edgeWidth:-1
            joinStyle:ShapePath.MiterJoin
            startX:contour.inset+contour.corner
            startY:contour.inset
            PathLine { x:contour.width-contour.inset-contour.corner; y:contour.inset }
            PathLine { x:contour.width-contour.inset; y:contour.inset+contour.corner }
            PathLine { x:contour.width-contour.inset; y:contour.height-contour.inset-contour.corner }
            PathLine { x:contour.width-contour.inset-contour.corner; y:contour.height-contour.inset }
            PathLine { x:contour.inset+contour.corner; y:contour.height-contour.inset }
            PathLine { x:contour.inset; y:contour.height-contour.inset-contour.corner }
            PathLine { x:contour.inset; y:contour.inset+contour.corner }
            PathLine { x:contour.inset+contour.corner; y:contour.inset }
        }
    }

    // Separate native path only when explicitly enabled; the original
    // independent Rectangle sources remain unchanged for legacy callers.
    component CurvedContour: Canvas {
        id: curved
        anchors.fill:parent
        property real edgeWidth:0
        property color ink:"transparent"
        property color edge:"transparent"
        readonly property bool isEllipse:surfaceFrame.elliptical
        readonly property int sides:surfaceFrame.effectivePolygonSides
        readonly property int points:surfaceFrame.starPoints
        readonly property int inner:surfaceFrame.starInner
        readonly property bool starCurve:surfaceFrame.starCurved
        antialiasing:true
        onWidthChanged:requestPaint()
        onHeightChanged:requestPaint()
        onEdgeWidthChanged:requestPaint()
        onInkChanged:requestPaint()
        onEdgeChanged:requestPaint()
        onIsEllipseChanged:requestPaint()
        onSidesChanged:requestPaint()
        onPointsChanged:requestPaint()
        onInnerChanged:requestPaint()
        onStarCurveChanged:requestPaint()
        onAvailableChanged:if(available)requestPaint()
        onPaint: {
            const ctx=getContext("2d");ctx.reset();ctx.clearRect(0,0,width,height)
            // Concave vertices cannot use convex polygon inset math.
            // Stroke the exact shared perimeter and keep its inner half.
            if(surfaceFrame.starContour) {
                if(!Contour.path(ctx,width,height,false,0,0,points,inner,starCurve))return;
                if(edgeWidth>0) {
                    ctx.save();ctx.clip();ctx.strokeStyle=edge;ctx.lineWidth=2*Math.min(edgeWidth,Math.min(width,height)/2);
                    ctx.lineJoin="round";ctx.stroke();ctx.restore();
                } else {ctx.fillStyle=ink;ctx.fill();}
                return;
            }
            const limit=isEllipse?Math.min(width,height)/2:Contour.polygonInradius(width,height,sides)*.95
            const actualWidth=Math.min(edgeWidth,2*limit)
            if(!Contour.path(ctx,width,height,isEllipse,sides,actualWidth/2))return
            if(actualWidth>0) {
                ctx.strokeStyle=edge;ctx.lineWidth=actualWidth;ctx.lineJoin="miter";ctx.stroke()
            } else {ctx.fillStyle=ink;ctx.fill()}
        }
    }

    Rectangle {
        id: fillLayer

        anchors.fill: parent
        z: 0

        visible: surfaceFrame.fillVisible && surfaceFrame.fillOpacity > 0.0
        color: (surfaceFrame.chamfered || surfaceFrame.customContour || surfaceFrame.rectangularFillCutouts) ? "transparent" : surfaceFrame.fillColor
        opacity: surfaceFrame.fillOpacity
        radius: surfaceFrame.radius
        Loader {
            anchors.fill:parent
            active:surfaceFrame.rectangularFillCutouts&&fillLayer.visible
            sourceComponent:CutoutBackdrop{color:surfaceFrame.fillColor;cutouts:surfaceFrame.fillCutouts}
        }
        Loader {
            anchors.fill:parent
            active:surfaceFrame.chamfered && fillLayer.visible
            sourceComponent:ChamferContour { ink:surfaceFrame.fillColor }
        }
        Loader {
            anchors.fill:parent
            active:surfaceFrame.customContour && fillLayer.visible
            sourceComponent:CurvedContour { ink:surfaceFrame.fillColor }
        }
    }

    Loader {
        anchors.fill: parent
        // The legacy rounded-rectangle interior glow does not claim
        // chamfer contour support. The outline itself is exact.
        active: surfaceFrame.interiorGlowEnabled && surfaceFrame.visible && !surfaceFrame.chamfered && !surfaceFrame.customContour
        sourceComponent: InteriorStrokeGlow {
            tint: surfaceFrame.borderColor
            corner: surfaceFrame.radius
        }
    }

    Item {
        id: contentHost

        anchors.fill: parent
        z: 1
        // Existing clip contract is rectangular; chamfer currently adjusts
        // structural fill/outline only, not a content-contour mask.
        clip: surfaceFrame.clipContent
    }

    Rectangle {
        id: frameVisual

        anchors.fill: parent
        z: 2

        visible:
            surfaceFrame.borderVisible
            && surfaceFrame.borderWidth > 0.0
            && surfaceFrame.borderOpacity > 0.0

        color: "transparent"
        radius: surfaceFrame.radius

        border.width: (surfaceFrame.chamfered || surfaceFrame.customContour) ? 0 : surfaceFrame.borderWidth
        border.color: Qt.rgba(
            surfaceFrame.borderColor.r,
            surfaceFrame.borderColor.g,
            surfaceFrame.borderColor.b,
            surfaceFrame.borderColor.a * surfaceFrame.borderOpacity
        )
        Loader {
            anchors.fill:parent
            active:surfaceFrame.chamfered && frameVisual.visible
            sourceComponent:ChamferContour {
                edgeWidth:Math.min(surfaceFrame.borderWidth,width,height)
                edge:frameVisual.border.color
            }
        }
        Loader {
            anchors.fill:parent
            active:surfaceFrame.customContour && frameVisual.visible
            sourceComponent:CurvedContour {
                edgeWidth:Math.min(surfaceFrame.borderWidth,width,height)
                edge:frameVisual.border.color
            }
        }
    }
}
