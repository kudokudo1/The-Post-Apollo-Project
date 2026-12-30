import QtQuick
import "../components"

// A local, bounded visual rehearsal of existing artwork/state transitions.
// No app or cursor backend, no system-setting writes, no real action dispatch.
Item {
    id:preview
    objectName:"creationStationAnimatedIconPreview"
    required property var row
    property bool playing:false
    property int elapsed:0
    property bool started:false
    property date clockSample:new Date()
    property string familyOverride:""
    readonly property bool running:clock.running
    readonly property int pose:Math.floor(elapsed/33)%78
    // Rehearse the native pointer sequence: idle, hover/thumbs-up, press
    // feedback, idle. The App Control shot feedback is a 420ms pulse; the
    // preceding 420ms hover is a deliberate inspection hold. Favorites
    // uses the source blink intervals instead of its random idle scheduler.
    readonly property int eventState:!started?0:row.id==="animated-favorites"
        ? (elapsed<170||elapsed>=295&&elapsed<465?1:elapsed>=800&&elapsed<1220?2:0)
        : elapsed<420?1:elapsed<840?2:0
    readonly property var clockAngles:{
        const seconds=clockSample.getSeconds(),minutes=clockSample.getMinutes()+seconds/60;
        return {hour:(clockSample.getHours()%12+minutes/60)*30,minute:minutes*6,second:seconds*6};
    }
    function toggle(){
        if(!row)return false;
        if(!playing&&row.id==="animated-clock")clockSample=new Date();
        if(!playing)started=true;
        playing=!playing;return true;
    }
    function reset(){playing=false;started=false;elapsed=0;clockSample=new Date();}
    function nextInterval(){
        if(row.id==="animated-clock")return 1000;
        if(row.id==="animated-soul")return 33;
        const edges=row.id==="animated-favorites"?[170,295,465,800,1220,2000]:[420,840,1500];
        return edges.find(v=>v>elapsed)-elapsed;
    }
    onRowChanged:reset()
    onVisibleChanged:if(!visible)playing=false
    Timer {
        id:clock
        interval:preview.nextInterval()
        repeat:true
        running:preview.playing&&preview.visible
        onTriggered:{
            if(preview.row.id==="animated-clock")preview.clockSample=new Date();
            else preview.elapsed=(preview.elapsed+interval)%(preview.row.id==="animated-soul"?78*33:preview.row.id==="animated-favorites"?2000:1500);
        }
    }
    Item {
        id:viewport
        objectName:"creationStationAnimatedIconViewport"
        anchors.top:parent.top;anchors.bottom:controls.top;anchors.bottomMargin:3
        anchors.left:parent.left;anchors.right:parent.right;clip:true
        Loader {
            anchors.centerIn:parent
            width:Math.min(parent.width,parent.height,160);height:width
            active:preview.row.id==="animated-clock"
            sourceComponent:DockAnalogClockFace {angles:preview.clockAngles;open:false}
        }
        Loader {
            anchors.centerIn:parent
            width:Math.min(parent.width,parent.height*88/112,160);height:width*112/88
            active:preview.row.id==="animated-soul"
            sourceComponent:Item {
                clip:true
                // Original SC10J atlas layout: 13 by 6, 88×112 per pose.
                // Rasterize the existing trusted vector sheet once at its
                // bounded source resolution; move the one image behind clip.
                Image {
                    objectName:"creationStationSoulAtlas"
                    source:"../assets/prism/soul-sc10j-atlas.svg"
                    sourceSize:Qt.size(1144,672)
                    width:parent.width*13;height:parent.height*6
                    x:-(preview.pose%13)*parent.width
                    y:-Math.floor(preview.pose/13)*parent.height
                    smooth:true;cache:true
                }
            }
        }
        Text {
            id:stateGlyph
            objectName:"creationStationAnimatedStateGlyph"
            visible:!!preview.row.states
            anchors.fill:parent
            text:preview.row.states?.[preview.eventState]??""
            textFormat:Text.PlainText
            font.family:preview.familyOverride||preview.row.font||""
            font.pixelSize:Math.min(32,Math.max(10,parent.width/7))
            fontSizeMode:Text.HorizontalFit;minimumPixelSize:8
            color:Colors.cyan
            horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
        }
    }
    Row {
        id:controls
        anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
        height:24;spacing:3
        ModeButton {
            objectName:"creationStationIconAnimationPlay"
            width:(controls.width-controls.spacing)/2;height:parent.height
            textOnly:true;bordered:false;labelFontSize:9
            labelText:preview.playing?"PAUSE":"PLAY";selected:preview.playing
            Accessible.name:preview.playing?"Pause icon visual preview":"Play icon visual preview"
            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
            onTriggered:preview.toggle();Keys.onReturnPressed:preview.toggle();Keys.onSpacePressed:preview.toggle()
        }
        ModeButton {
            objectName:"creationStationIconAnimationReset"
            width:(controls.width-controls.spacing)/2;height:parent.height
            textOnly:true;bordered:false;labelFontSize:9;labelText:"RESET"
            Accessible.name:"Reset icon visual preview; no system action"
            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
            onTriggered:preview.reset();Keys.onReturnPressed:preview.reset();Keys.onSpacePressed:preview.reset()
        }
    }
}
