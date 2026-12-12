import QtQuick
import Quickshell
import qs.components
import "widgets/messanger" as Social

ShellRoot {
    FloatingWindow {
        id: lab
        visible: true
        width: 1000
        height: 700
        color: Colors.black
        property bool lose: Quickshell.env("SOCIAL_OWNER_FIXTURE_MODE")==="loss"
        property bool sawHeader: false
        property bool requestedLeave: false
        property int ticks: 0
        function check(ok,detail) {
            if (!ok) { console.error("SOCIAL_OWNER_PROCESS_FAIL "+detail); clock.stop(); Qt.quit(); return false; }
            return true;
        }
        Social.SocialExternalHeaderProcess {
            id: session
            receiptLeaseMs: 800
            heartbeatIntervalMs: 100
            operationDeadlineMs: 3000
        }
        mask: Social.SocialExternalInputRegion { id: region; layout: session.layout }
        WindowPanelFrame {
            id: frame
            anchors.fill: parent
            managed: true
            managedChrome.visible: session.layout.state==="V2"
            managedHeaderTop: 11
            managedDividerTopGap: 10
            managedBodyGap: 0
            managedHeaderTitleReserve: 64
            widgetName: "Messaging"
            widgetHeading: "SOCIAL // PROCESS FIXTURE"
            managedHeadingColor: Colors.magenta
            managedDividerColor: Colors.cyan
            currentSize: "sway"
            sizeOptions: [{id:"sway",label:"SWAY MANAGED"}]
            glowVisible: false
        }
        Component.onCompleted: {
            const s={open:true,external:true,epoch:1,requestId:2,hostId:81,guestId:92,
                hostVisible:true,guestVisible:true,hostShell:"xdg_shell",guestShell:"xdg_shell",
                rail:110,inset:1,host:{x:120,y:110,width:1000,height:700},
                guest:{x:231,y:111,width:888,height:698}};
            check(session.start(s),"start refused");
        }
        Timer {
            id: clock
            interval: 30
            repeat: true
            running: true
            onTriggered: {
                if (++lab.ticks>500) { lab.check(false,"deadline"); return; }
                if (session.layout.state==="V2") {
                    if (!lab.check(frame.managedChrome.visible && region.headerRegion.width===1000
                        && region.headerRegion.height===56 && region.y===56 && !session.maySwitch,"header binding")) return;
                    lab.sawHeader=true;
                }
                if (!lab.lose && lab.sawHeader && session.heartbeatCount>=2 && !lab.requestedLeave) {
                    lab.requestedLeave=true;
                    if (!lab.check(!session.leave(),"switch prematurely permitted")) return;
                }
                if (session.phase==="DONE" || session.phase==="HOLD") {
                    if (!lab.check(lab.sawHeader && !frame.managedChrome.visible
                        && region.headerRegion.width===0 && region.width===0,"terminal mask")) return;
                    if (!lab.check(lab.lose ? session.phase==="HOLD" && !session.maySwitch
                        : session.phase==="DONE" && session.maySwitch && lab.requestedLeave,"terminal phase "+session.phase)) return;
                    console.info("SOCIAL_OWNER_PROCESS_PASS "+(lab.lose?"loss":"roundtrip"));
                    clock.stop(); Qt.quit();
                }
            }
        }
    }
}
