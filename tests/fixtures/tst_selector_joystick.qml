import QtQuick
import QtTest
import QtQuick.Window
import "../../components" as Post

Item {
    Window {
        id: testWindow
        visible: true
        width: 850; height: 950
        Item {
            id: surface
            anchors.fill: parent
    Post.SelectorJoystick {
        id: joy
        x: 80; y: 80
    }
        }
    }
    SignalSpy { id: steps; target: joy; signalName: "stepped" }
    SignalSpy { id: flick; target: joy; signalName: "flicked" }
    SignalSpy { id: selection; target: joy; signalName: "selectionRequested" }
    TestCase {
        name: "SelectorJoystickScreenRate"
        when: testWindow.visible
        function init() { steps.clear();selection.clear();flick.clear();joy.cancel();joy.x=80;joy.y=80;joy.width=136 }
        function cleanup() { joy.cancel() }
        function find(item,n) {
            if (item.objectName===n) return item
            for (const child of item.children || []) { const hit=find(child,n); if (hit) return hit }
            return null
        }
        function test_backingDiameter() {
            const socket=find(joy,"selectorJoystickSocket")
            const plate=find(joy,"selectorJoystickSocketBacking")
            verify(socket && plate)
            compare(plate.width,socket.width+1)
            compare(plate.height,socket.height+1)
            compare(plate.x,socket.x-0.5)
            compare(plate.y,socket.y-0.5)
            compare(plate.radius,plate.width/2)
        }
        function test_heldBeyondCap() {
            const wash=find(joy,"selectorJoystickGrabWash")
            const socket=find(joy,"selectorJoystickSocket")
            verify(wash && socket)
            compare(wash.visible,false)
            verify(!joy.dragging)
            mousePress(surface,148,148,Qt.LeftButton)
            verify(joy.dragging, "start output=" + joy.outputName + " width=" + joy.outputWidth)
            compare(wash.visible,true)
            verify(joy.socketLit)
            compare(socket.border.color.toString(), Post.Colors.orange.toString())
            compare(wash.color.toString(), Qt.alpha(Post.Colors.yellow,0.80).toString())
            compare(wash.border.color.toString(), Post.Colors.orange.toString())
            mouseMove(surface,148,165,20,Qt.LeftButton)
            compare(joy.repeatRate,0)
            wait(510)
            compare(steps.count,0)
            mouseMove(surface,148,210,20,Qt.LeftButton)
            verify(joy.repeatRate>2 && joy.repeatRate<4)
            const capNear=joy.dy, nearRate=joy.repeatRate
            verify(Math.abs(capNear-1)<.03)
            wait(740)
            verify(steps.count>=1 && steps.count<=3)
            const before=steps.count
            mouseMove(surface,148,700,20,Qt.LeftButton)
            verify(joy.dragging)
            compare(joy.dy,capNear)
            verify(joy.repeatRate>nearRate*4)
            wait(590)
            verify(steps.count-before>=6)
            const held=steps.count
            mouseRelease(surface,148,700,Qt.LeftButton)
            compare(joy.dragging,false)
            compare(wash.visible,false)
            verify(!joy.socketLit)
            wait(230)
            compare(steps.count,held)
            compare(selection.count,0)
        }
        function test_verticalWheel() {
            mouseWheel(surface,148,148,0,120)
            compare(steps.count,1)
            compare(steps.signalArguments[0][0],0)
            compare(steps.signalArguments[0][1],-1)
            mouseWheel(surface,148,148,0,-120)
            compare(steps.count,2)
            compare(steps.signalArguments[1][0],0)
            compare(steps.signalArguments[1][1],1)
            mouseWheel(surface,148,148,0,120,Qt.NoButton,Qt.ShiftModifier)
            compare(steps.count,3)
            compare(steps.signalArguments[2][0],-1)
            compare(steps.signalArguments[2][1],0)
            mouseWheel(surface,148,148,0,-120,Qt.NoButton,Qt.ShiftModifier)
            compare(steps.count,4)
            compare(steps.signalArguments[3][0],1)
            compare(steps.signalArguments[3][1],0)
            mouseWheel(surface,148,148,120,0)
            compare(steps.count,4)
            compare(selection.count,0)
            joy.interactive=false
            mouseWheel(surface,148,148,0,-120)
            compare(steps.count,4)
            joy.interactive=true
        }
        function test_deliberateFlickOnly() {
            mousePress(surface,148,148,Qt.LeftButton)
            mouseMove(surface,183,148,45,Qt.LeftButton)
            mouseMove(surface,148,183,45,Qt.LeftButton)
            mouseMove(surface,113,148,45,Qt.LeftButton)
            mouseMove(surface,148,113,45,Qt.LeftButton)
            mouseMove(surface,148,285,25,Qt.LeftButton)
            mouseRelease(surface,148,285,Qt.LeftButton)
            compare(flick.count,1)
            verify(flick.signalArguments[0][1] > 800)
            compare(selection.count,0)
            wait(380)
            joy.cancel()
            mousePress(surface,148,148,Qt.LeftButton)
            mouseMove(surface,148,225,20,Qt.LeftButton)
            mouseMove(surface,148,155,20,Qt.LeftButton)
            mouseRelease(surface,148,155,Qt.LeftButton)
            compare(flick.count,1)
            wait(380)
            joy.cancel()
            mousePress(surface,148,148,Qt.LeftButton)
            mouseMove(surface,148,230,25,Qt.LeftButton)
            wait(170)
            mouseRelease(surface,148,230,Qt.LeftButton)
            compare(flick.count,1)
            compare(selection.count,0)
        }
        function test_cancelAndGeometry() {
            wait(400)
            joy.x=80;joy.y=80;joy.interactive=true
            mousePress(surface,148,148,Qt.LeftButton)
            mouseMove(surface,148,430,20,Qt.LeftButton)
            verify(joy.dragging && joy.repeatRate>0)
            const saved=joy.repeatRate
            joy.x=95;joy.y=90;joy.width=150
            // Repeat at the same pointer coordinates after relocating the widget;
            // logical origin remains the original press, not the current widget center.
            mouseMove(surface,148,431,20,Qt.LeftButton)
            verify(Math.abs(joy.repeatRate-saved)<0.25)
            joy.interactive=false
            const held=steps.count
            wait(240)
            compare(steps.count,held)
            compare(joy.repeatRate,0)
            mouseRelease(surface,148,431,Qt.LeftButton)
            joy.interactive=true
            testWindow.requestActivate()
            joy.forceActiveFocus()
            tryVerify(() => testWindow.active && joy.activeFocus, 1500)
            keyClick(Qt.Key_Down)
            compare(steps.count,held+1)
            keyClick(Qt.Key_Return)
            compare(selection.count,1)
        }
    }
}
