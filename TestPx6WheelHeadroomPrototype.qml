import QtQuick
import QtTest
import Quickshell
import "components"

// No PipeWire, no disk settings, no production wiring. One deliberately
// opt-in, ticketed mock owner per strip exercises the short physical fader.
ShellRoot {
    id: fixture
    TestEvent { id: pointer }

    component PrototypeStrip: Item {
        id: strip
        required property string name
        required property bool supportsHeadroom
        property bool online: true
        property string exactOwner: name
        property int generation: 1
        property int actualPercent: 99
        property int normalRemembered: -1
        property int volumeRemembered: -1
        property bool volumeMode: false
        property int accepted: 0
        property int rejected: 0
        property bool wheelReady: online && visible
        property alias control: fader
        property alias modeDot: dot
        readonly property int physicalPercent: Math.min(100, actualPercent)
        readonly property int maxVolume: 300
        readonly property color actualInk: Colors.volumeGlow(actualPercent)
        readonly property string status: volumeMode ? "VOLUME" : "NORMAL"

        function ticket() { return { owner: exactOwner, generation: generation }; }
        function readback(value) {
            actualPercent=value;
            if (volumeMode) volumeRemembered=value;
            else normalRemembered=value;
        }
        function request(raw, expected, useBoost) {
            const ceiling = useBoost && supportsHeadroom ? maxVolume : 100;
            if (!wheelReady || !expected || expected.owner !== exactOwner
                    || expected.generation !== generation || !Number.isInteger(raw)
                    || raw < 0 || raw > ceiling) {
                rejected++;
                return false;
            }
            accepted++;
            // This is an explicit mock owner confirmation, not optimistic UI.
            readback(raw);
            return true;
        }
        function toggleMode() {
            if (!wheelReady || !supportsHeadroom) return;
            const wantedMode = !volumeMode;
            const saved = wantedMode ? volumeRemembered : normalRemembered;
            // Switching into Volume for the first time preserves the reading
            // instead of raising audio merely because the mode dot was clicked.
            const next = saved >= 0 ? saved : physicalPercent;
            const oldMode = volumeMode;
            const expected = ticket();
            volumeMode=wantedMode;
            if (!request(next, expected, wantedMode))
                volumeMode=oldMode;
        }
        function wheelStep(direction) {
            if (direction === 0 || !wheelReady) return false;
            const ceiling = volumeMode && supportsHeadroom ? maxVolume : 100;
            const amount = Math.max(0, Math.min(ceiling, actualPercent + direction * 5));
            return amount === actualPercent || request(amount, ticket(), volumeMode);
        }
        function railJump(value) {
            const target = Math.round(value);
            // Clicking/dragging the physical upper stop does not erase a
            // wheel-only boost; moving below the stop returns to normal travel.
            if (target === 100 && actualPercent > 100 && volumeMode) return;
            request(target, ticket(), false);
        }
        function replaceOwner(owner, newPercent) {
            exactOwner=owner;
            generation++;
            volumeMode=false;
            normalRemembered=-1;
            volumeRemembered=-1;
            readback(newPercent);
        }

        SelectorSlider {
            id: fader
            x: 0; y: 0; width: 26; height: 86
            selectorProfile: "step"
            minimumValue: 0; maximumValue: 100; valueStep: 1
            currentValue: strip.physicalPercent
            enabledSlider: strip.wheelReady
            slimVerticalTrack: true; compactVerticalStep: true; compactVerticalRailInset: 0
            insetMetalVerticalTrack: true; quietVerticalGripLight: true
            responsiveHardware: true
            onValueRequested: value => strip.railJump(value)
        }
        MouseArea {
            anchors.fill: fader
            acceptedButtons: Qt.NoButton
            enabled: strip.wheelReady
            onWheel: event => {
                const ySteps = event.angleDelta.y;
                if (ySteps === 0) return;
                const steps = Math.max(1, Math.round(Math.abs(ySteps) / 120));
                for (let i=0; i<steps; i++) strip.wheelStep(Math.sign(ySteps));
                event.accepted = true;
            }
        }
        Rectangle {
            id: dot
            anchors.horizontalCenter: fader.horizontalCenter
            y: fader.height + 7
            width: 9; height: width; radius: width / 2
            color: strip.wheelReady && strip.volumeMode ? strip.actualInk : "#594a61"
            MouseArea {
                anchors.fill: parent
                enabled: strip.wheelReady && strip.supportsHeadroom
                onClicked: strip.toggleMode()
            }
        }
        Text {
            x: 36
            y: 0
            text: strip.name + " " + strip.status + "\n" + strip.actualPercent + "%"
            color: strip.wheelReady ? strip.actualInk : "#6f6377"
        }
    }

    function check(condition, label) { if (!condition) throw Error(label); }
    FloatingWindow {
        visible: true
        implicitWidth: 390; implicitHeight: 150
        Rectangle {
            id: stage
            anchors.fill: parent
            color: "#23182b"
            PrototypeStrip { id: first; name: "A"; supportsHeadroom: true; x: 14; y: 17 }
            PrototypeStrip { id: second; name: "B"; supportsHeadroom: true; x: 146; y: 17 }
            PrototypeStrip { id: unsupported; name: "MPD mock"; supportsHeadroom: false; x: 278; y: 17 }

            Timer {
                running: true
                interval: 300
                onTriggered: {
                    try {
                        const check=fixture.check;
                        function wheel(strip,direction) {
                            pointer.mouseWheel(stage,strip.x+13,strip.y+25,Qt.NoButton,Qt.NoModifier,0,direction*120,0);
                        }
                        function clickDot(strip) {
                            pointer.mouseClick(stage,strip.x+13,strip.y+strip.modeDot.y+4,Qt.LeftButton,Qt.NoModifier,0);
                        }
                        wheel(first,1);
                        check(first.actualPercent===100,"Normal 99 to 100");
                        wheel(first,1);
                        check(first.actualPercent===100 && !first.volumeMode,"Normal capped");
                        clickDot(first);
                        check(first.actualPercent===100 && first.volumeMode,"explicit Volume at unity");
                        const top=first.control.handleYForValue(first.physicalPercent);
                        wheel(first,1);
                        check(first.actualPercent===105 && first.physicalPercent===100
                            && first.control.handleYForValue(first.physicalPercent)===top,"wheel beyond the physical stop");
                        wheel(first,1);
                        check(first.actualPercent===110 && second.actualPercent===99,"each strip independent");
                        clickDot(first);
                        check(first.actualPercent===100 && !first.volumeMode,"restores that strip's Normal");
                        wheel(first,-1);
                        check(first.actualPercent===95,"Normal has its own remembered value");
                        clickDot(first);
                        check(first.actualPercent===110 && first.volumeMode,"restores that strip's Volume");
                        clickDot(second);
                        check(second.actualPercent===99 && second.volumeMode,"first activation does not raise another strip");
                        for(let i=0;i<50;i++)wheel(first,1);
                        check(first.actualPercent===300 && first.physicalPercent===100
                            && Qt.colorEqual(first.actualInk,Colors.red),"finite max and honest percent hue");
                        pointer.mouseClick(stage,first.x+13,first.y+85,Qt.LeftButton,Qt.NoModifier,0);
                        check(first.actualPercent===0 && first.physicalPercent===0,"physical rail bottom jumps to zero");
                        clickDot(unsupported);wheel(unsupported,1);wheel(unsupported,1);
                        check(!unsupported.volumeMode && unsupported.actualPercent===100,"unsupported owner cannot boost");
                        const stale=first.ticket();
                        first.replaceOwner("A replacement",42);
                        check(!first.request(105,stale,true) && first.actualPercent===42
                            && first.volumeRemembered===-1 && !first.volumeMode,"exact owner change discards remembered boost");
                        first.online=false;
                        const untouched=first.accepted;
                        wheel(first,1);clickDot(first);
                        check(first.accepted===untouched && first.actualPercent===42,"unavailable gestures do nothing");
                        first.online=true;first.visible=false;
                        wheel(first,1);
                        check(first.accepted===untouched,"hidden strip no boost");
                        console.warn("PX6_WHEEL_HEADROOM_PROTOTYPE_PASS");
                    } catch(error) { console.error("PX6_WHEEL_HEADROOM_PROTOTYPE_FAIL",error); }
                    Qt.quit();
                }
            }
        }
    }
}
