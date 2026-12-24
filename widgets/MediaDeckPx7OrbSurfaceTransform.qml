import QtQuick
import "MediaDeckPx7OrbGeometry.js" as Orb

// An actual native item's tangent transform on the shared spherical skin.
// Logical layout remains the menu's own plane; no synthetic pointer routing.
Matrix4x4 {
    id: projection
    required property Item targetItem
    property var surface: null
    readonly property var coordinates: {
        if (!surface?.root || !targetItem) return null;
        let x=targetItem.x+targetItem.width/2,y=targetItem.y+targetItem.height/2;
        let p=targetItem.parent;
        while (p && p!==surface.root) { x+=p.x; y+=p.y; p=p.parent; }
        return p===surface.root ? {x:x-surface.root.width/2,y:y-surface.root.height/2} : null;
    }
    readonly property var frame: coordinates && surface
        ? Orb.curvedMenuFrame(surface,coordinates.x,coordinates.y,targetItem.width,targetItem.height) : null
    readonly property bool projected: !surface || !!frame
    readonly property real surfaceOpacity: !surface ? 1 : frame?.opacity ?? 0
    function contains(p) {
        return !surface ? p.x>=0 && p.x<targetItem.width && p.y>=0 && p.y<targetItem.height
            : !!frame && Orb.curvedMenuContains(frame.outline,p.x,p.y);
    }
    matrix: frame ? Qt.matrix4x4(frame.a,frame.b,0,frame.tx,
        frame.d,frame.e,0,frame.ty,0,0,1,0,0,0,0,1)
        : Qt.matrix4x4(1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1)
}
