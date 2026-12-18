import QtQuick
import QtQuick.Window
import GripTest
import "components"

Window {
    width: 560
    height: 350
    visible: true
    id: window
    Probe { id: pointer }
    SelectorSlider {
        id: horizontal
        x: 140; y: 40; width: 250; height: 32
        selectorProfile: "step"; horizontalLayout: true
        minimumValue: 0; maximumValue: 100; currentValue: 50
        handleColor: Colors.joystickFaceGray
    }
    SelectorSlider {
        id: vertical
        x: 25; y: 25; width: 48; height: 285
        selectorProfile: "value"
        minimumValue: 0; maximumValue: 100; currentValue: 50
        handleColor: Colors.joystickFaceGray
    }
    SelectorJoystick { id: stick; x: 210; y: 135 }
    function find(item, name) {
        if (item.objectName === name) return item;
        for (const child of item.children) { const result=find(child,name); if (result) return result; }
        return null;
    }
    function check(condition, name) { if (!condition) throw new Error(name); }
    function same(a,b) { return String(a) === String(b); }
    Timer {
        interval: 180; running: true
        onTriggered: {
            try {
                const rail = window.find(horizontal,"selectorHorizontalThumb");
                const upright = window.find(vertical,"selectorHardwareThumb");
                const socket = window.find(stick,"selectorJoystickSocket");
                for (const grip of [rail,upright]) {
                    window.check(window.same(grip.color,Colors.joystickFaceGray), "resting gray");
                    pointer.send(grip,0);
                    window.check(window.same(grip.color,Colors.yellow), "hover gold");
                    pointer.send(grip,1);
                    window.check(window.same(grip.color,Colors.magenta), "press magenta");
                    pointer.send(grip,2);
                    window.check(window.same(grip.color,Colors.magenta), "drag magenta");
                    pointer.send(grip,3);
                    window.check(!window.same(grip.color,Colors.magenta), "release clears pressed ink");
                    pointer.send(grip,4);
                    window.check(window.same(grip.color,Colors.joystickFaceGray), "leave restores gray");
                }
                pointer.send(socket,0);
                window.check(stick.socketLit && window.same(socket.border.color,Colors.yellow),"stick hover gold");
                pointer.send(socket,1);
                window.check(stick.dragging && window.same(socket.border.color,Colors.magenta),"stick press magenta");
                pointer.send(socket,2);
                window.check(stick.dragging && window.same(socket.border.color,Colors.magenta),"stick drag magenta");
                pointer.send(socket,3);
                window.check(!stick.dragging && window.same(socket.border.color,Colors.yellow),"stick release goes gold");
                stick.interactive = false;
                horizontal.enabledSlider = false;
                pointer.send(rail,0);
                window.check(window.same(rail.color,Colors.joystickFaceGray) && !stick.socketLit,"disabled has no active ink");
                console.info("SHARED_GRIP_COLORS_PASS");
                Qt.exit(0);
            } catch (error) {
                console.error("SHARED_GRIP_COLORS_FAIL", error);
                Qt.exit(1);
            }
        }
    }
}
