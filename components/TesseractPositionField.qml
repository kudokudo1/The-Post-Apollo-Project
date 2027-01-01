import QtQuick
import "../widgets/WidgetTitleDragPolicy.js" as TitleDrag
import "../widgets/WidgetPositionPolicy.js" as Position

// Real owner geometry only. A held gesture previews in output coordinates;
// the single existing move transaction is sent on release. Moving the
// layer-shell window during its own pointer grab would invalidate that
// coordinate frame, just as the canonical title-drag gesture guards.
FocusScope {
    id: field
    objectName:"tesseractPositionField"
    property var snapshot:null
    property bool available:false
    readonly property bool admitted:TitleDrag.valid(snapshot)
    readonly property var observed: admitted ? ({x:snapshot.outputX+snapshot.left,
        y:snapshot.outputY+snapshot.screenHeight-snapshot.bottom-snapshot.height}) : null
    property var captured:null
    property var candidate:null
    property point grabOffset:Qt.point(0,0)
    readonly property var displaySnapshot:captured||snapshot
    readonly property var displayPosition:candidate||observed
    readonly property bool dragging:!!captured
    signal moveRequested(var original,real x,real y)
    width:parent?parent.width:300
    height:Math.max(112,Math.min(196,width*.56))
    activeFocusOnTab:true
    enabled:available&&admitted
    Accessible.role:Accessible.Pane
    Accessible.name:"Widget position on "+(admitted?snapshot.output:"unavailable output")
    Accessible.description:"Drag the widget footprint or click the display to place it. Arrow keys move 16 logical pixels; Shift moves 64. Moves on release; save geometry separately."
    function retire(){captured=null;candidate=null}
    function resolve(s,x,y){
        if(!TitleDrag.valid(s))return null;
        const p=Position.resolve({x:s.areaX,y:s.areaY,width:s.areaWidth,height:s.areaHeight},
            {width:s.width,height:s.height},{x:Math.round(x),y:Math.round(y)});
        return p.ok?{x:p.x,y:p.y}:null;
    }
    function update(px,py){
        const s=captured;
        if(!s||display.scaleFactor<=0)return;
        candidate=resolve(s,s.outputX+px/display.scaleFactor-grabOffset.x,
                            s.outputY+py/display.scaleFactor-grabOffset.y);
    }
    onAvailableChanged:if(!available)retire()
    onSnapshotChanged:if(captured&&!TitleDrag.same(captured,snapshot))retire()
    Keys.onPressed:event=>{
        if(!available||!admitted||dragging)return;
        let dx=0,dy=0;const step=event.modifiers&Qt.ShiftModifier?64:16;
        if(event.key===Qt.Key_Left)dx=-step;else if(event.key===Qt.Key_Right)dx=step;
        else if(event.key===Qt.Key_Up)dy=-step;else if(event.key===Qt.Key_Down)dy=step;else return;
        const p=resolve(snapshot,observed.x+dx,observed.y+dy);
        if(p&&(p.x!==observed.x||p.y!==observed.y))moveRequested(snapshot,p.x,p.y);
        event.accepted=true;
    }
    Rectangle{
        anchors.fill:parent;color:Colors.black;border.width:1;border.color:field.activeFocus?Colors.magenta:Colors.dark;radius:4
    }
    Item{
        id:display;objectName:"tesseractPositionDisplay"
        readonly property var s:field.displaySnapshot
        readonly property real scaleFactor:TitleDrag.valid(s)?Math.max(0,Math.min((field.width-12)/s.screenWidth,(field.height-12)/s.screenHeight)):0
        width:scaleFactor>0?s.screenWidth*scaleFactor:0
        height:scaleFactor>0?s.screenHeight*scaleFactor:0
        anchors.centerIn:parent;clip:true
        visible:scaleFactor>0
        Rectangle{anchors.fill:parent;color:Colors.dark;border.width:1;border.color:Colors.cyan;radius:2}
        Image{
            objectName:"tesseractSoulWatermark"
            anchors.centerIn:parent;width:Math.min(parent.width,parent.height)*.88;height:width
            source:Qt.resolvedUrl("../assets/prism/soul-kudo-compact.svg")
            fillMode:Image.PreserveAspectFit;opacity:.13;smooth:true
            sourceSize.width:Math.max(1,Math.ceil(width*Screen.devicePixelRatio))
            sourceSize.height:Math.max(1,Math.ceil(height*Screen.devicePixelRatio))
            Accessible.ignored:true
        }
        Rectangle{
            objectName:"tesseractUsableArea"
            x:display.s?(display.s.areaX-display.s.outputX)*display.scaleFactor:0
            y:display.s?(display.s.areaY-display.s.outputY)*display.scaleFactor:0
            width:display.s?display.s.areaWidth*display.scaleFactor:0;height:display.s?display.s.areaHeight*display.scaleFactor:0
            color:"transparent";border.width:1;border.color:Qt.rgba(Colors.cyan.r,Colors.cyan.g,Colors.cyan.b,.5)
        }
        Rectangle{
            id:footprint;objectName:"tesseractWidgetFootprint"
            property var p:field.displayPosition
            visible:!!p&&display.scaleFactor>0
            x:p?(p.x-display.s.outputX)*display.scaleFactor:0
            y:p?(p.y-display.s.outputY)*display.scaleFactor:0
            width:display.s?display.s.width*display.scaleFactor:0
            height:display.s?display.s.height*display.scaleFactor:0
            color:Qt.rgba(Colors.magenta.r,Colors.magenta.g,Colors.magenta.b,field.dragging?.34:.19)
            border.width:2;border.color:field.dragging?Colors.yellow:Colors.magenta
            radius:2
            GohuText{
                anchors.centerIn:parent;width:Math.max(0,parent.width-4)
                visible:parent.width>68&&parent.height>18
                horizontalAlignment:Text.AlignHCenter;text:"WIDGET";color:Colors.white;font.pixelSize:9;elide:Text.ElideRight
                documentSelectionRole:"control"
            }
        }
        MouseArea{
            objectName:"tesseractPositionPointer"
            anchors.fill:parent;enabled:field.available&&field.admitted
            acceptedButtons:Qt.LeftButton;preventStealing:true
            cursorShape:pressed?Qt.ClosedHandCursor:Qt.OpenHandCursor
            onPressed:mouse=>{
                field.forceActiveFocus();
                const s=field.snapshot,p=field.observed;
                if(!TitleDrag.valid(s)||!p||display.scaleFactor<=0){mouse.accepted=false;return;}
                field.captured=s;
                const px=s.outputX+mouse.x/display.scaleFactor,py=s.outputY+mouse.y/display.scaleFactor;
                const inside=px>=p.x&&px<=p.x+s.width&&py>=p.y&&py<=p.y+s.height;
                field.grabOffset=inside?Qt.point(px-p.x,py-p.y):Qt.point(s.width/2,s.height/2);
                field.update(mouse.x,mouse.y);
            }
            onPositionChanged:mouse=>{if(pressed&&field.captured)field.update(mouse.x,mouse.y)}
            onCanceled:field.retire()
            onReleased:mouse=>{
                const original=field.captured;
                if(!original||!TitleDrag.same(original,field.snapshot)||!field.available){field.retire();return;}
                field.update(mouse.x,mouse.y);const p=field.candidate,o=field.observed;field.retire();
                if(p&&o&&(p.x!==o.x||p.y!==o.y))field.moveRequested(original,p.x,p.y);
            }
        }
    }
    GohuText{
        anchors.centerIn:parent;visible:!field.admitted
        text:"DISPLAY POSITION UNAVAILABLE";color:Colors.white;font.pixelSize:10
        documentSelectionRole:"control"
    }
}
