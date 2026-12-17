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
    SignalSpy { id: selection; target: joy; signalName: "selectionRequested" }
    TestCase {
        name: "SelectorJoystickScreenRate"
        when: testWindow.visible
        function init() { steps.clear();selection.clear();joy.cancel();joy.x=80;joy.y=80;joy.width=136 }
        function cleanup() { joy.cancel() }
        function test_heldBeyondCap() {
            mousePress(surface,148,148,Qt.LeftButton)
            verify(joy.dragging, "start visible=" + joy.visible + " window=" + joy.containingWindow + " screen=" + (joy.containingWindow ? joy.containingWindow.screen : null))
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
            mouseWheel(surface,148,148,120,0)
            compare(steps.count,2)
            compare(selection.count,0)
            joy.interactive=false
            mouseWheel(surface,148,148,0,-120)
            compare(steps.count,2)
            joy.interactive=true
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
