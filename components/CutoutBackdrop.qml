import QtQuick
import QtQuick.Shapes

// A backing fill only. The optional bounded holes reveal actual lower
// compositing layers without touching content, borders, glow or pointer masks.
Item {
    id:root
    property color color:"transparent"
    property var cutouts:[]
    readonly property bool hasCutouts:Array.isArray(cutouts)&&cutouts.length>0
    function outline(){
        let value="M 0 0 H "+width+" V "+height+" H 0 Z";
        for(const hole of cutouts.slice(0,8)){
            if(!hole||![hole.x,hole.y,hole.width,hole.height].every(Number.isFinite)||hole.width<=0||hole.height<=0)continue;
            const x=hole.x,y=hole.y,w=hole.width,h=hole.height;
            if(hole.ellipse){
                const rx=w/2,ry=h/2,cx=x+rx,cy=y+ry;
                value+=" M "+x+" "+cy+" A "+rx+" "+ry+" 0 1 0 "+(cx+rx)+" "+cy+" A "+rx+" "+ry+" 0 1 0 "+x+" "+cy+" Z";
            }else value+=" M "+x+" "+y+" H "+(x+w)+" V "+(y+h)+" H "+x+" Z";
        }
        return value;
    }
    Rectangle{anchors.fill:parent;color:root.color;visible:!root.hasCutouts}
    Shape{
        anchors.fill:parent;visible:root.hasCutouts
        ShapePath{
            fillColor:root.color;strokeWidth:-1;fillRule:ShapePath.OddEvenFill
            PathSvg{path:root.hasCutouts?root.outline():""}
        }
    }
}
