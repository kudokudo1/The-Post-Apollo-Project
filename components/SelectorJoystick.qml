import QtQuick
import QtQuick.Effects

Item {
    id: stick
    width: 136
    height: 160
    property bool interactive: true
    property color faceColor: "#777a80"
    property color hoverColor: Colors.orange
    property color selectionColor: Colors.magenta
    property color shadowColor: Colors.forestPlastic("post-apollo-black").base
    property real dx: 0
    property real dy: 0
    property real vx: 0
    property real vy: 0
    property real lastTime: 0
    property real lastAngle: 0
    property bool angleValid: false
    property real arc: 0
    property bool dragging: false
    property bool depressed: !interactive || alternate
    property bool alternate: false
    property bool flash: false
    readonly property real magnitude: Math.sqrt(dx*dx+dy*dy)
    readonly property real direction: Math.atan2(dy,dx)
    signal moved(real x, real y)
    signal stepped(int horizontal, int vertical)
    signal rotated(int steps)
    signal flicked(real x, real y)
    signal selectionRequested()
    activeFocusOnTab: interactive

    function sample(px,py) {
        const x = (px-art.width/2)/art.travel
        const y = (py-art.height/2)/art.travel
        const r = Math.max(1,Math.sqrt(x*x+y*y))
        const nx=x/r, ny=y/r
        const now=Date.now()
        const dt=Math.max(8,now-lastTime)/1000
        vx=0.5*vx+0.5*(nx-dx)/dt
        vy=0.5*vy+0.5*(ny-dy)/dt
        dx=nx; dy=ny; lastTime=now
        moved(dx,dy)
        if (magnitude>0.55) {
            if (angleValid) {
                const delta=Math.atan2(Math.sin(direction-lastAngle),Math.cos(direction-lastAngle))
                arc+=delta
                if (Math.abs(arc)>=Math.PI/3) {
                    rotated(arc>0?1:-1)
                    arc=0
                    repeatStep.restart()
                }
            }
            lastAngle=direction
            angleValid=true
            if (!repeatStep.running) repeatStep.start()
        } else { angleValid=false; arc=0; repeatStep.stop() }
    }
    function step() {
        if (magnitude<0.55) return
        if (Math.abs(dx)>Math.abs(dy)) stepped(dx>0?1:-1,0)
        else stepped(0,dy>0?1:-1)
    }
    function release(allowFlick) {
        if (allowFlick && Date.now()-lastTime<100 && Math.sqrt(vx*vx+vy*vy)>4)
            flicked(vx,vy)
        dragging=false
        repeatStep.stop()
        spring.start()
    }
    function cancel() {
        dragging=false; alternate=false; flash=false
        repeatStep.stop(); spring.stop(); flashTimer.stop()
        dx=0;dy=0;vx=0;vy=0;angleValid=false;arc=0
    }
    onInteractiveChanged: if (!interactive) cancel()
    onVisibleChanged: if (!visible) cancel()
    Timer {
        id: repeatStep
        interval: 190
        repeat: true
        onTriggered: if (stick.dragging && stick.interactive) stick.step()
    }
    Timer {
        id: spring
        interval: 16
        repeat: true
        onTriggered: {
            stick.vx=(stick.vx-stick.dx*4.2)*0.68
            stick.vy=(stick.vy-stick.dy*4.2)*0.68
            stick.dx+=stick.vx*0.016
            stick.dy+=stick.vy*0.016
            const r=stick.magnitude
            if (r>1) {stick.dx/=r;stick.dy/=r}
            if (r<0.008 && Math.abs(stick.vx)+Math.abs(stick.vy)<0.08) {
                stick.dx=0;stick.dy=0;stick.vx=0;stick.vy=0;stop()
            }
        }
    }
    Timer { id: flashTimer; interval: 180; onTriggered: stick.flash=false }
    function select() {
        if (!interactive) return
        flash=true;flashTimer.restart();selectionRequested()
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: 5
        radius: 7
        color: stick.shadowColor
        border.color: Qt.lighter(color,1.35)
    }
    Item {
        id: art
        width: Math.min(stick.width-16,stick.height-32)
        height: width
        anchors.horizontalCenter: parent.horizontalCenter
        y: 8
        readonly property real travel: width*0.19
        Rectangle {
            anchors.fill: parent
            radius: width/2
            color: "#101115"
            border.color: "#45474c"
            border.width: 2
        }
        Rectangle {
            anchors.centerIn: parent
            width: parent.width*0.88; height: width; radius: width/2
            color: "#090a0c"
            border.color: "#25272b"
        }
        // Rounded lower pivot, exposed beneath the cap as it deflects.
        Rectangle {
            anchors.centerIn: parent
            width: art.width*0.40
            height: art.width*0.33
            radius: height/2
            rotation: stick.direction*180/Math.PI
            gradient: Gradient {
                GradientStop {position:0;color:"#41444b"}
                GradientStop {position:0.5;color:"#24262b"}
                GradientStop {position:1;color:"#101115"}
            }
            border.color: "#151619"
        }
        Rectangle {
            width: art.width*0.21+stick.magnitude*art.travel
            height: art.width*0.18
            radius: height/2
            x: art.width/2-width/2+stick.dx*art.travel/2
            y: art.height/2-height/2+stick.dy*art.travel/2
            rotation: stick.direction*180/Math.PI
            gradient: Gradient {
                GradientStop {position:0;color:"#80838a"}
                GradientStop {position:0.45;color:"#474a50"}
                GradientStop {position:1;color:"#25272c"}
            }
        }
        Item {
            id: cap
            width: art.width*0.64
            height: width
            x: art.width/2-width/2+stick.dx*art.travel
            y: art.height/2-height/2+stick.dy*art.travel
            scale: stick.depressed?0.88:1
            Behavior on scale { NumberAnimation {duration:90} }
            transform: Scale {
                origin.x:cap.width/2; origin.y:cap.height/2
                xScale:1-Math.abs(stick.dx)*0.12
                yScale:1-Math.abs(stick.dy)*0.12
            }
            Rectangle {
                anchors.fill: parent; anchors.topMargin: 3
                radius: width/2; color:"#08090b"
            }
            Rectangle {
                id: face
                anchors.fill: parent
                radius: width/2
                gradient: Gradient {
                    GradientStop {position:0;color:Qt.lighter(stick.faceColor,1.16)}
                    GradientStop {position:1;color:Qt.darker(stick.faceColor,1.55)}
                }
                border.width: 2
                border.color: stick.flash?stick.selectionColor:(stick.interactive&&(mouse.containsMouse||stick.dragging)?stick.hoverColor:"#82858b")
                layer.enabled: stick.flash || (stick.interactive && (mouse.containsMouse||stick.dragging))
                layer.effect: MultiEffect { shadowEnabled:true;shadowColor:face.border.color;shadowBlur:0.65;shadowOpacity:0.85;shadowHorizontalOffset:0;shadowVerticalOffset:0 }
            }
            Rectangle {
                anchors.fill: parent; anchors.margins: cap.width*0.12
                radius: width/2
                border.color:"#44464b"
                gradient: Gradient {
                    GradientStop {position:0;color:Qt.darker(stick.faceColor,1.8)}
                    GradientStop {position:0.75;color:stick.faceColor}
                    GradientStop {position:1;color:Qt.lighter(stick.faceColor,1.2)}
                }
            }
            Rectangle {
                anchors.fill: parent;radius:width/2;color:stick.shadowColor
                opacity:stick.depressed?0.55:0
                Behavior on opacity {NumberAnimation {duration:90}}
            }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            enabled: stick.interactive
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            preventStealing: true
            onPressed: function(event) {
                stick.forceActiveFocus()
                if (event.button===Qt.RightButton) {stick.alternate=true;return}
                spring.stop();stick.dragging=true;stick.vx=0;stick.vy=0
                stick.lastTime=Date.now();stick.angleValid=false;stick.arc=0
                stick.sample(event.x,event.y)
            }
            onPositionChanged: function(event) {if (stick.dragging) stick.sample(event.x,event.y)}
            onReleased: function(event) {
                if (event.button===Qt.RightButton) {
                    if (stick.alternate) {stick.alternate=false;stick.select()}
                } else if (stick.dragging) {
                    if (repeatStep.running && stick.magnitude>0.55 && Date.now()-stick.lastTime<190 && Math.abs(stick.arc)<0.2)
                        stick.step()
                    stick.release(true)
                }
            }
            onCanceled: stick.cancel()
        }
    }
    GohuText {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        text:"TUNE"
        color:stick.interactive?stick.hoverColor:Qt.darker(stick.hoverColor,2.5)
        font.pixelSize:10
    }
    Keys.onPressed: function(event) {
        if (!interactive) return
        switch(event.key) {
        case Qt.Key_Up: stepped(0,-1);break
        case Qt.Key_Down: stepped(0,1);break
        case Qt.Key_Left: stepped(-1,0);break
        case Qt.Key_Right: stepped(1,0);break
        case Qt.Key_Return: case Qt.Key_Enter: select();break
        default:return
        }
        event.accepted=true
    }
}
