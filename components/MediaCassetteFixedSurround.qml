import QtQuick
import QtQuick.Shapes

// One molded intermediate chassis piece. The wide opening stays clear of
// the original tape wells and hinge sweep; the moving glass never lives here.
Shape {
    id: insert
    objectName: "mediaDeckCassetteFixedSurround"
    required property Item leftCover
    required property Item rightCover
    required property color plastic
    readonly property real seal: 1.35
    readonly property color matte: Qt.rgba(plastic.r,plastic.g,plastic.b,1)

    function coverBounds(cover) {
        if (!cover || cover.width <= 0 || cover.height <= 0) return Qt.rect(0,0,0,0);
        // Capture the live ancestor bindings which mapToItem alone doesn't
        // track, but use the closed geometry rather than the swinging lid.
        for (let node = cover; node; node = node.parent)
            if (!Number.isFinite(node.x + node.y + node.width + node.height + node.scale))
                return Qt.rect(0,0,0,0);
        const first = cover.mapToItem(insert,0,0);
        const last = cover.mapToItem(insert,cover.width,cover.height);
        return Qt.rect(first.x,first.y,last.x-first.x,last.y-first.y);
    }
    readonly property rect leftBounds: coverBounds(leftCover)
    readonly property rect rightBounds: coverBounds(rightCover)
    readonly property rect opening: {
        if (leftBounds.width <= 0 || rightBounds.width <= 0) return Qt.rect(0,0,0,0);
        const x = Math.max(0,Math.min(leftBounds.x,rightBounds.x)-seal);
        const y = Math.max(0,Math.min(leftBounds.y,rightBounds.y)-seal);
        const right = Math.min(width,Math.max(leftBounds.x+leftBounds.width,rightBounds.x+rightBounds.width)+seal);
        const bottom = Math.min(height,Math.max(leftBounds.y+leftBounds.height,rightBounds.y+rightBounds.height)+seal);
        return Qt.rect(x,y,Math.max(0,right-x),Math.max(0,bottom-y));
    }
    function contour(x,y,w,h,c) {
        const r=x+w,b=y+h,k=Math.min(c,w/2,h/2);
        return "M "+(x+k)+" "+y+" L "+(r-k)+" "+y+" L "+r+" "+(y+k)+" L "+r+" "+(b-k)
            +" L "+(r-k)+" "+b+" L "+(x+k)+" "+b+" L "+x+" "+(b-k)+" L "+x+" "+(y+k)+" Z ";
    }
    visible: opening.width > 0 && opening.height > 0
    ShapePath {
        fillRule: ShapePath.OddEvenFill
        strokeWidth: .85
        strokeColor: Qt.darker(insert.matte,1.7)
        fillGradient: LinearGradient {
            x1: 0; y1: 0; x2: 0; y2: insert.height
            GradientStop { position: 0; color: Qt.lighter(insert.matte,1.14) }
            GradientStop { position: .72; color: Qt.lighter(insert.matte,1.13) }
            GradientStop { position: .92; color: Qt.lighter(insert.matte,1.22) }
            GradientStop { position: 1; color: Qt.darker(insert.matte,1.11) }
        }
        PathSvg {
            path: insert.contour(0,0,insert.width,insert.height,5)
                + insert.contour(insert.opening.x,insert.opening.y,
                    insert.opening.width,insert.opening.height,2)
        }
    }
}
