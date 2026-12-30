import QtQuick
import QtQuick.Effects
import QtQuick.Window

Item {
    id: stick
    property string documentSelectionRole:"exclude"
    property string legend: "TUNE"
    property int legendPixelSize: 10
    property Component legendFace: null
    readonly property color legendInk: interactive ? hoverColor : Qt.darker(hoverColor, 2.5)
    property bool exposedGrabOutline: false
    property bool standardInteractionInk: true
    property color interactionHoverColor: Colors.yellow
    property bool litAtRest: false
    property real idleWashOpacity: 0.26
    property real hoverWashOpacity: 0.26
    property real heldWashOpacity: 0.80
    readonly property bool interactionHeld: interactive && (dragging || alternate || keyDeflected)
    readonly property color interactionInk: !standardInteractionInk ? hoverColor
        : interactionHeld ? selectionColor : mouse.containsMouse && interactive ? interactionHoverColor : hoverColor
    // Paint only; keep the thumb cap, travel, real pointer area and layout
    // registration the same for hosts that use a narrower socket.
    property int socketDiameterReduction: 0
    width: 136
    height: 160
    property bool interactive: true
    // Neutral socket center, independent of visual cap deflection.
    readonly property real restCenterY: art.y + art.height / 2
    readonly property real socketPaintRight: art.x + socketBacking.x + socketBacking.width
    readonly property real socketLayoutRight: art.x + art.width + 0.5
    readonly property color backplateColor: "#101115"
    property color faceColor: Colors.joystickFaceGray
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
    // Keyboard paint is independent of pointer drag/repeat accounting.
    property point keyDirection: Qt.point(0,0)
    property bool focusedKeyFeedback: false
    property var ownArrows: ({})
    readonly property point ownDirection: Qt.point(
        (ownArrows[Qt.Key_Right] ? 1 : 0) - (ownArrows[Qt.Key_Left] ? 1 : 0),
        (ownArrows[Qt.Key_Down] ? 1 : 0) - (ownArrows[Qt.Key_Up] ? 1 : 0))
    readonly property point visibleKeyDirection: activeFocus && focusedKeyFeedback ? ownDirection : keyDirection
    property real keyThrowX: 0.8 * visibleKeyDirection.x / Math.max(1, Math.hypot(visibleKeyDirection.x,visibleKeyDirection.y))
    property real keyThrowY: 0.8 * visibleKeyDirection.y / Math.max(1, Math.hypot(visibleKeyDirection.x,visibleKeyDirection.y))
    onActiveFocusChanged: if (!activeFocus) ownArrows = ({})
    readonly property bool keyboardWindowActive: Window.active
    onKeyboardWindowActiveChanged: if (!keyboardWindowActive) ownArrows = ({})
    Behavior on keyThrowX { NumberAnimation { duration: 65 } }
    Behavior on keyThrowY { NumberAnimation { duration: 65 } }
    readonly property bool keyDeflected: interactive && !dragging && (Math.abs(keyThrowX) > 0.001 || Math.abs(keyThrowY) > 0.001)
    readonly property real visibleX: keyDeflected ? keyThrowX : dx
    readonly property real visibleY: keyDeflected ? keyThrowY : dy
    readonly property real visibleMagnitude: Math.hypot(visibleX,visibleY)
    readonly property real visibleDirection: Math.atan2(visibleY,visibleX)

    readonly property bool socketLit: interactive && (mouse.containsMouse || dragging || keyDeflected || (standardInteractionInk && (alternate || litAtRest)))
    signal moved(real x, real y)
    signal stepped(int horizontal, int vertical)
    signal rotated(int steps)
    signal flicked(real x, real y)
    signal selectionRequested()
    property bool distinctAlternateSelection: false
    // Only explicit owners can use the center cap as a confirmation key.
    property bool selectOnStationaryRelease: false
    property bool traveledDuringPress: false
    signal alternateSelectionRequested()
    activeFocusOnTab: interactive

    // The short cap throw is only visual. Scroll pressure follows the grabbed
    // pointer in global logical coordinates, frozen to the starting output.
    readonly property real scrollDeadZone: 28
    // PanelWindow exposes a Quickshell proxy as Window.window; its .screen
    // property is not a native QScreen. Qt's item-attached Screen works for both.
    // Unnamed platform-test outputs still have an attached logical origin.
    readonly property string outputName: Screen.name || ("qt-screen@" + Screen.virtualX + ":" + Screen.virtualY)
    readonly property real outputWidth: Screen.width
    readonly property real outputHeight: Screen.height
    property point dragOrigin: Qt.point(0,0)
    property string dragScreen: ""
    property real dragWidth: 0
    property real dragHeight: 0
    property real dragX: 0
    property real dragY: 0
    property real stepProgress: 0
    property real repeatTime: 0
    property bool emittedStep: false
    property real wheelRemainder: 0
    property real wheelTime: 0
    property bool wheelPixels: false
    property bool wheelHorizontal: false
    property real flickVx: 0
    property real flickVy: 0
    readonly property real repeatRate: {
        const distance = Math.hypot(dragX,dragY)
        if (!dragging || distance <= scrollDeadZone) return 0
        const radius = Math.hypot(dragX/Math.max(1,dragWidth*0.52),
                                  dragY/Math.max(1,dragHeight*0.52))
        const pressure = Math.min(1, radius * (distance-scrollDeadZone)/distance)
        return 2.2 + 17.8 * pressure * pressure
    }

    function beginDrag(px,py) {
        if (!interactive || !visible || !outputName || outputWidth <= 0 || outputHeight <= 0)
            return false
        spring.stop()
        dragOrigin=art.mapToGlobal(px,py)
        dragScreen=outputName; dragWidth=outputWidth; dragHeight=outputHeight
        dx=0;dy=0;dragX=0;dragY=0;vx=0;vy=0;arc=0;angleValid=false
        lastTime=Date.now();stepProgress=0;repeatTime=0;emittedStep=false;traveledDuringPress=false
        flickVx=0;flickVy=0
        dragging=true
        return true
    }
    function sample(px,py) {
        if (!dragging || !outputName || outputName !== dragScreen) {
            cancel()
            return
        }
        const current = art.mapToGlobal(px,py)
        const previousX=dragX, previousY=dragY
        dragX=current.x-dragOrigin.x
        dragY=current.y-dragOrigin.y
        if (selectOnStationaryRelease && Math.hypot(dragX,dragY)>8) traveledDuringPress=true
        const x=dragX/Math.max(1,art.travel), y=dragY/Math.max(1,art.travel)
        const r=Math.max(1,Math.hypot(x,y))
        const nx=x/r, ny=y/r
        const now=Date.now()
        const dt=Math.max(8,now-lastTime)/1000
        // Screen velocity is separate from the capped artwork; a sharp flick
        // can still be recognized after the cap is already bottomed out.
        const carry=now-lastTime<100 ? 0.3 : 0
        flickVx=carry*flickVx+(1-carry)*(dragX-previousX)/dt
        flickVy=carry*flickVy+(1-carry)*(dragY-previousY)/dt
        vx=0.5*vx+0.5*(nx-dx)/dt
        vy=0.5*vy+0.5*(ny-dy)/dt
        dx=nx;dy=ny;lastTime=now
        moved(dx,dy)
        if (magnitude>0.55) {
            if (angleValid) {
                const delta=Math.atan2(Math.sin(direction-lastAngle),Math.cos(direction-lastAngle))
                arc+=delta
                if (Math.abs(arc)>=Math.PI/3) {
                    rotated(arc>0?1:-1)
                    arc=0
                    emittedStep=true
                    stepProgress=0
                    repeatTime=now
                }
            }
            lastAngle=direction
            angleValid=true
        } else { angleValid=false;arc=0 }
        if (repeatRate>0) {
            if (!repeatStep.running) {
                repeatTime=now
                repeatStep.start()
            }
        } else {
            repeatStep.stop()
            stepProgress=0
        }
    }
    function step() {
        if (repeatRate <= 0) return
        emittedStep=true
        if (Math.abs(dragX)>Math.abs(dragY)) stepped(dragX>0?1:-1,0)
        else stepped(0,dragY>0?1:-1)
    }
    function isVerticalFlick(now) {
        return repeatRate>0 && now-lastTime<90
            && Math.abs(flickVy)>=800 && Math.abs(flickVy)>Math.abs(flickVx)*1.25
            && flickVy*dragY>0
    }
    function release(flick) {
        if (flick) flicked(flickVx,flickVy)
        dragging=false;dragScreen="";dragX=0;dragY=0
        repeatStep.stop()
        spring.start()
    }
    function cancel() {
        wheelRemainder=0;wheelTime=0
        dragging=false;alternate=false;flash=false
        repeatStep.stop();spring.stop();flashTimer.stop()
        dragScreen="";dragX=0;dragY=0;stepProgress=0;repeatTime=0
        flickVx=0;flickVy=0
        dx=0;dy=0;vx=0;vy=0;angleValid=false;arc=0
    }
    function wheelScroll(event) {
        if (!interactive || dragging) return false
        const pixels = event.pixelDelta.x !== 0 || event.pixelDelta.y !== 0
        const delta = pixels ? event.pixelDelta : event.angleDelta
        if (Math.abs(delta.y) <= Math.abs(delta.x)) return false
        const now = Date.now()
        const horizontal = (event.modifiers & Qt.ShiftModifier) !== 0
        if (now-wheelTime>260 || pixels!==wheelPixels || horizontal!==wheelHorizontal
                || wheelRemainder*delta.y<0)
            wheelRemainder=0
        wheelPixels=pixels;wheelHorizontal=horizontal;wheelTime=now
        const unit = pixels ? 28 : 120
        wheelRemainder+=delta.y
        const count = Math.min(4,Math.floor(Math.abs(wheelRemainder)/unit))
        const direction = wheelRemainder>0 ? -1 : 1
        wheelRemainder=(Math.abs(wheelRemainder)%unit)*(-direction)
        for (let i=0;i<count && interactive && visible;i++)
            stepped(horizontal ? direction : 0,horizontal ? 0 : direction)
        return true
    }
    onInteractiveChanged: if (!interactive) cancel()
    onVisibleChanged: if (!visible) cancel()
    onOutputNameChanged: if (dragging) cancel()
    Timer {
        id: repeatStep
        interval: 16
        repeat: true
        onTriggered: {
            if (!stick.dragging || !stick.interactive || !stick.visible || stick.repeatRate<=0) {
                stop()
                return
            }
            const now=Date.now()
            // No catch-up burst after scheduler stalls or a suspended session.
            const elapsed=Math.max(0,Math.min(40,now-stick.repeatTime))
            stick.repeatTime=now
            stick.stepProgress+=elapsed*stick.repeatRate/1000
            if (stick.stepProgress>=1) {
                stick.stepProgress-=1
                stick.step()
            }
        }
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
    function select(alternateActivation) {
        if (!interactive) return
        flash=true;flashTimer.restart()
        if (alternateActivation && distinctAlternateSelection) alternateSelectionRequested()
        else selectionRequested()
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
        readonly property real socketDiameter: Math.max(2, width - stick.socketDiameterReduction)
        // The rim and its half-pixel backing lip stay concentric and the
        // halo contracts with that same rim; this does not resize the art.
        Rectangle {
            id: socketBacking
            objectName: "selectorJoystickSocketBacking"
            x: (art.width - width) / 2
            y: (art.height - height) / 2
            width: art.socketDiameter + 1
            height: width
            radius: width/2
            color: socket.color
            antialiasing: true
        }
        Rectangle {
            id: socket
            objectName: "selectorJoystickSocket"
            x: (art.width - width) / 2
            y: (art.height - height) / 2
            width: art.socketDiameter
            height: width
            radius: width/2
            color: stick.backplateColor
            border.color: stick.socketLit ? stick.interactionInk : "#45474c"
            border.width: 2
            // Keep the real rim visible with or without shader support.
            // Sample a matching outline behind it, never the socket fill.
            Loader {
                anchors.fill: parent
                z: -1
                active: stick.socketLit && stick.visible
                sourceComponent: Rectangle {
                    radius: width/2
                    color: "transparent"
                    border.color: stick.interactionInk
                    border.width: 2
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowColor: stick.interactionInk
                        shadowBlur: 0.65
                        shadowOpacity: 0.85
                        shadowHorizontalOffset: 0
                        shadowVerticalOffset: 0
                    }
                }
            }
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
            rotation: stick.visibleDirection*180/Math.PI
            gradient: Gradient {
                GradientStop {position:0;color:"#41444b"}
                GradientStop {position:0.5;color:"#24262b"}
                GradientStop {position:1;color:"#101115"}
            }
            border.color: "#151619"
        }
        Rectangle {
            width: art.width*0.21+stick.visibleMagnitude*art.travel
            height: art.width*0.18
            radius: height/2
            x: art.width/2-width/2+stick.visibleX*art.travel/2
            y: art.height/2-height/2+stick.visibleY*art.travel/2
            rotation: stick.visibleDirection*180/Math.PI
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
            x: art.width/2-width/2+stick.visibleX*art.travel
            y: art.height/2-height/2+stick.visibleY*art.travel
            scale: stick.depressed?0.88:1
            Behavior on scale { NumberAnimation {duration:90} }
            transform: Scale {
                origin.x:cap.width/2; origin.y:cap.height/2
                xScale:1-Math.abs(stick.visibleX)*0.12
                yScale:1-Math.abs(stick.visibleY)*0.12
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
                border.color: stick.flash ? stick.selectionColor : "#82858b"
                layer.enabled: stick.flash
                layer.effect: MultiEffect { shadowEnabled:true;shadowColor:face.border.color;shadowBlur:0.65;shadowOpacity:0.85;shadowHorizontalOffset:0;shadowVerticalOffset:0 }
            }
            Rectangle {
                id: innerPad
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
                objectName: "selectorJoystickGrabWash"
                anchors.fill: innerPad
                anchors.margins: 1
                radius: width/2
                color: Qt.alpha(stick.standardInteractionInk ? stick.interactionInk : Colors.yellow,
                                !stick.standardInteractionInk || stick.interactionHeld ? stick.heldWashOpacity
                                : mouse.containsMouse ? stick.hoverWashOpacity : stick.idleWashOpacity)
                border.color: stick.standardInteractionInk ? stick.interactionInk : Colors.orange
                border.width: stick.exposedGrabOutline ? 0 : 1
                visible: stick.standardInteractionInk ? stick.socketLit : stick.dragging
            }
            Rectangle {
                anchors.fill: parent;radius:width/2;color:stick.shadowColor
                opacity:stick.depressed?0.55:0
                Behavior on opacity {NumberAnimation {duration:90}}
            }
            // The deck's edge remains visible above the depressed cap tint.
            Rectangle {
                objectName: "selectorJoystickExposedGrabOutline"
                anchors.fill: innerPad
                anchors.margins: 1
                radius: width / 2
                color: "transparent"
                border.color: stick.standardInteractionInk ? stick.interactionInk : Colors.orange
                border.width: 1
                visible: stick.exposedGrabOutline && (stick.standardInteractionInk ? stick.socketLit : stick.dragging)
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
                const hit=cap.mapFromItem(art,event.x,event.y)
                if (Math.hypot(hit.x-cap.width/2,hit.y-cap.height/2)>cap.width/2) {
                    event.accepted=false
                    return
                }
                stick.forceActiveFocus()
                if (event.button===Qt.RightButton) {stick.alternate=true;return}
                if (!stick.beginDrag(event.x,event.y)) event.accepted=false
            }
            onPositionChanged: function(event) {if (stick.dragging) stick.sample(event.x,event.y)}
            onReleased: function(event) {
                if (event.button===Qt.RightButton) {
                    if (stick.alternate) {stick.alternate=false;stick.select(true)}
                } else if (stick.dragging) {
                    const now=Date.now()
                    const flick=stick.isVerticalFlick(now)
                    if (!flick && !stick.emittedStep && stick.repeatRate>0
                            && now-stick.lastTime<190 && Math.abs(stick.arc)<0.2)
                        stick.step()
                    const up = art.mapToGlobal(event.x,event.y)
                    const confirm = stick.selectOnStationaryRelease && !flick
                        && !stick.emittedStep && !stick.traveledDuringPress
                        && Math.hypot(up.x-stick.dragOrigin.x,up.y-stick.dragOrigin.y) <= 8
                    stick.release(flick)
                    if (confirm) stick.select()
                }
            }
            onWheel: function(event) {event.accepted=stick.wheelScroll(event)}
            onCanceled: stick.cancel()
        }
    }
    GohuText {
        visible: !stick.legendFace
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        objectName: visible ? "selectorJoystickLegend" : ""
        text: stick.legend
        color: stick.legendInk
        font.pixelSize: stick.legendPixelSize
    }
    Loader {
        active: visible && !!stick.legendFace
        visible: !!stick.legendFace
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        sourceComponent: stick.legendFace
    }
    Keys.onPressed: function(event) {
        if (!interactive) return
        if (focusedKeyFeedback && !event.isAutoRepeat &&
                [Qt.Key_Up,Qt.Key_Down,Qt.Key_Left,Qt.Key_Right].includes(event.key))
            ownArrows = Object.assign({}, ownArrows, {[event.key]: true})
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
    Keys.onReleased: event => {
        if (!focusedKeyFeedback || !ownArrows[event.key]) return
        if (!event.isAutoRepeat)
            ownArrows = Object.assign({}, ownArrows, {[event.key]: false})
        event.accepted = true
    }
}
