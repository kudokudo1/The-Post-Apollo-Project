import QtQuick
import "MediaDeckPx7OrbGeometry.js" as Orb

// Native text on the orb's menu skin. Use individual true local tangent
// glyphs for the existing Latin control legends. Preserve native shaping
// for complex-script device names rather than split their grapheme runs.
Item {
    id: ink
    objectName:"mediaDeckPx7OrbCurvedInk"
    property var surfaceProjection:null
    property alias text: flat.text
    property alias font: flat.font
    property alias color: flat.color
    property alias horizontalAlignment:flat.horizontalAlignment
    property alias verticalAlignment:flat.verticalAlignment
    property alias elide:flat.elide
    readonly property real paintedHeight:flat.paintedHeight
    implicitWidth:flat.implicitWidth
    implicitHeight:flat.implicitHeight

    readonly property string visibleText: metrics.elidedText(text,elide,width)
    readonly property bool curved: !!surfaceProjection?.surface && surfaceProjection.projected
        && /^[\u0020-\u007e\u00b7\u2039\u203a\u2026\u2013\u2014]*$/.test(visibleText)
    readonly property point hostOffset: {
        let x=0,y=0,p=ink;
        const host=surfaceProjection?.targetItem;
        while(p && p!==host){x+=p.x;y+=p.y;p=p.parent;}
        return p===host ? Qt.point(x,y) : Qt.point(0,0);
    }
    readonly property var glyphs: {
        if (!curved) return [];
        const value=visibleText, full=metrics.advanceWidth(value);
        const left=horizontalAlignment===Text.AlignHCenter ? (width-full)/2
            : horizontalAlignment===Text.AlignRight ? width-full : 0;
        return Array.from(value).map((g,i)=>{
            const a=metrics.advanceWidth(value.slice(0,i)), b=metrics.advanceWidth(value.slice(0,i+1));
            return {glyph:g,center:left+(a+b)/2,span:Math.max(1,b-a)};
        }).filter(item=>item.glyph!==" ");
    }
    FontMetrics { id:metrics; font:flat.font }
    Text {
        id:flat
        anchors.fill:parent
        visible:!ink.curved
        textFormat:Text.PlainText
        verticalAlignment:Text.AlignVCenter
        elide:Text.ElideRight
    }
    Repeater {
        model:ink.glyphs
        Text {
            id:glyph
            required property var modelData
            text:modelData.glyph
            textFormat:Text.PlainText
            font:flat.font
            color:flat.color
            horizontalAlignment:Text.AlignHCenter
            verticalAlignment:flat.verticalAlignment
            width:modelData.span+2
            height:ink.height
            x:modelData.center-width/2
            y:0
            readonly property var curvedFrame: {
                const p=ink.surfaceProjection, c=p?.coordinates, host=p?.targetItem;
                return c && host ? Orb.curvedMenuChildFrame(p.surface,p.frame,c.x,c.y,host.width,host.height,
                    ink.hostOffset.x+x,ink.hostOffset.y+y,width,height) : null;
            }
            visible:!!curvedFrame
            transform: Matrix4x4 {
                matrix:glyph.curvedFrame ? Qt.matrix4x4(glyph.curvedFrame.a,glyph.curvedFrame.b,0,glyph.curvedFrame.tx,
                    glyph.curvedFrame.d,glyph.curvedFrame.e,0,glyph.curvedFrame.ty,0,0,1,0,0,0,0,1)
                    : Qt.matrix4x4(1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1)
            }
        }
    }
}
