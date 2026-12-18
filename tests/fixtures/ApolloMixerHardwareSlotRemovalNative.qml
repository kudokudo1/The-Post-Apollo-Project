// Stage at checkout root in private Qt/Wayland. No audio backend is required.
import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: test
    TestEvent { id: input }
    QtObject {
        id: phones
        property string name: "alsa_output.fixture"
        property string nickname: "Fixture headphones"
        property bool ready: true
        property var audio: ({volume: 0.6, muted: false})
    }
    FloatingWindow {
        implicitWidth: 230
        implicitHeight: 300
        visible: true
        ApolloMixerHardwareOutputs {
            id: hardware
            anchors { top: parent.top; right: parent.right; margins: 12 }
            availableWidth: 154
            options: [phones]
            settingsPath: Quickshell.env("MIXER_HARDWARE_TEST_PREFS")
        }
    }
    property int phase: 0
    property int ticks: 0
    function find(item,name) {
        if (item.objectName === name) return item
        for (const child of item.children || []) {
            const hit = find(child,name)
            if (hit) return hit
        }
        return null
    }
    function tap(item) {
        return item && input.mouseClick(item, item.width/2, item.height/2, Qt.LeftButton, Qt.NoModifier, 20)
    }
    function check(ok, message) {
        if (!ok) { console.error("MIXER_REMOVE_FAIL",phase,message); Qt.exit(1) }
        return ok
    }
    Timer {
        interval: 160; repeat: true; running: true
        onTriggered: {
            if (++test.ticks > 50) { test.check(false,"timeout"); return }
            const strip = test.find(hardware,"mixer-hardware-slot-strip")
            const add = test.find(hardware,"mixer-hardware-add-slot")
            const remove = test.find(hardware.deviceList.parent,"mixer-hardware-remove-slot")
            if (!hardware.settingsReady || (test.phase === 0 && Quickshell.env("MIXER_HARDWARE_TEST_RESTORE") !== "1" && !strip.itemAtIndex(0))) return
            if (Quickshell.env("MIXER_HARDWARE_TEST_RESTORE") === "1") {
                if (test.check(hardware.visibleSlots.join(",")==="0,1,2,4" && hardware.slots[3]===false
                        && hardware.slots[4]?.key===phones.name, "reload stable gap and A5 assignment")) {
                    console.info("MIXER_REMOVE_RESTORE_PASS"); Qt.quit()
                }
                return
            }
            switch (test.phase) {
            case 0:
                if (!test.check(hardware.loadRecord('{"version":1,"slots":[null,null,null]}')
                        && !hardware.loadRecord('{"version":2,"slots":[false,null,null]}')
                        && test.tap(strip.itemAtIndex(0)),"legacy state accepted, baseline hole refused, A1 opened")) return
                break
            case 1:
                if (!test.check(hardware.opened && !remove.visible && !hardware.canRemove, "A1 has no Remove")) return
                input.keyClick(Qt.Key_Escape,Qt.NoModifier,10)
                break
            case 2:
                if (!test.check(!hardware.opened && test.tap(add), "add A4")) return
                break
            case 3:
                if (!test.check(hardware.selectedSlot===3 && hardware.slots[3]===null && remove.visible
                        && test.tap(hardware.deviceList.itemAtIndex(0)),"assign A4")) return
                input.keyClick(Qt.Key_Escape,Qt.NoModifier,10)
                break
            case 4:
                if (!test.check(hardware.slots[3]?.key===phones.name && test.tap(add),"add A5")) return
                break
            case 5:
                if (!test.check(hardware.selectedSlot===4 && test.tap(hardware.deviceList.itemAtIndex(0)),
                        "assign distinct A5 slot")) return
                hardware.openSlot(3)
                break
            case 6:
                if (!test.check(hardware.selectedSlot===3 && remove.label==="REMOVE A4" && test.tap(remove),
                        "request removal by pointer")) return
                break
            case 7:
                if (!test.check(remove.label==="CONFIRM REMOVE A4" && hardware.slots[3]?.key===phones.name,
                        "first click cannot remove assigned slot")) return
                remove.forceActiveFocus()
                input.keyClick(Qt.Key_Return,Qt.NoModifier,10)
                break
            case 8:
                if (!test.check(!hardware.opened && hardware.visibleSlots.join(",")==="0,1,2,4"
                        && hardware.slots[4]?.key===phones.name && test.tap(add),"remove only A4; then reuse its number")) return
                break
            case 9:
                if (!test.check(hardware.selectedSlot===3 && hardware.slots[3]===null && test.tap(remove),
                        "new A4 is empty; remove on one click")) return
                break
            case 10:
                if (!test.check(!hardware.opened && hardware.visibleSlots.join(",")==="0,1,2,4"
                        && hardware.slots[4]?.key===phones.name && phones.audio.volume===0.6 && !phones.audio.muted,
                        "gap remains, other assignment and audio unchanged")) return
                console.info("MIXER_REMOVE_NATIVE_PASS"); Qt.quit()
                return
            }
            test.phase++
        }
    }
}
