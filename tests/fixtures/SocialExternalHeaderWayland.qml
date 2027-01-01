import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import "widgets/messanger" as Social

ShellRoot {
    FloatingWindow {
        id: lab
        title: "QS_SOCIAL_MENU"
        visible: true
        width: 1000
        height: 700
        color: "#301466"
        property int headerClicks: 0
        property int nativeMoves: 0
        property bool sawHeader: false
        property bool left: false
        function findItem(item, name) {
            if (!item) return null;
            if (item.objectName===name) return item;
            for (const child of item.children || []) {
                const hit=findItem(child,name);
                if (hit) return hit;
            }
            return null;
        }
        function fail(reason) {
            console.error("SOCIAL_WAYLAND_FAIL "+reason);
            Qt.quit();
        }
        Social.SocialExternalHeaderProcess {
            id: session
            operationDeadlineMs: 5000
            receiptLeaseMs: 1500
            heartbeatIntervalMs: 150
            onRecoveryRequired: function(reason) { lab.fail(reason); }
        }
        mask: Social.SocialExternalInputRegion { layout: session.layout }
        WindowPanelFrame {
            anchors.fill: parent
            managed: true
            managedChrome.visible: session.layout.state==="V2"
            managedTitleDragObjectName: "socialPairTitleGrip"
            managedNativeTitleMoveAvailable: session.layout.state==="V2" && session.phase==="OWNING" && !session.leaving
            managedNativeTitleMove: function() {
                const w=lab.contentItem.Window.window;
                const ok=!!w && typeof w.startSystemMove==="function" && w.startSystemMove()===true;
                if (ok) lab.nativeMoves++;
                console.info("SOCIAL_WAYLAND_NATIVE_MOVE "+ok);
                return ok;
            }
            managedHeaderTop: 11
            managedDividerTopGap: 10
            managedBodyGap: 0
            managedHeaderTitleReserve: 64
            widgetName: "Messaging"
            widgetHeading: "SOCIAL // WAYLAND FIXTURE"
            managedHeadingColor: Colors.magenta
            managedDividerColor: Colors.cyan
            currentSize: "sway"
            sizeOptions: [{id:"sway",label:"SWAY MANAGED"}]
            glowVisible: false
        }
        // Test-only witness, above the artwork, well away from the rail.
        MouseArea {
            x: 240; y: 12; width: 100; height: 30; z: 100
            enabled: session.layout.state==="V2"
            onClicked: {
                lab.headerClicks++;
                console.info("SOCIAL_WAYLAND_HEADER_CLICK "+lab.headerClicks);
            }
        }
        Process {
            id: control
            running: true
            command: ["/usr/bin/python3","-B","-c",
                "import pathlib,time,sys; p=pathlib.Path(sys.argv[1]); q=pathlib.Path(sys.argv[2]); d=time.monotonic()+35\nwhile not p.exists():\n if time.monotonic()>d: sys.exit(2)\n time.sleep(.03)\nprint(p.read_text().strip(),flush=True)\nwhile not q.exists():\n if time.monotonic()>d: sys.exit(2)\n time.sleep(.03)\nprint('leave',flush=True)",
                Quickshell.env("SOCIAL_WAYLAND_START"),Quickshell.env("SOCIAL_WAYLAND_LEAVE")]
            stdout: SplitParser {
                onRead: function(data) {
                    if(String(data).trim()==="leave") {
                        if (!lab.sawHeader || lab.headerClicks!==1 || session.maySwitch)
                            lab.fail("leave before input witness");
                        else { lab.left=true; session.leave(); }
                    } else {
                        try {
                            if(!session.start(JSON.parse(String(data)))) lab.fail("start refused");
                        } catch(e) { lab.fail("bad control frame"); }
                    }
                }
            }
            onExited: function(code,status) { if(code!==0) lab.fail("control exit "+code); }
        }
        Timer {
            interval: 50
            repeat: true
            running: true
            onTriggered: {
                if (!lab.sawHeader && session.layout.state==="V2" && session.heartbeatCount>=2) {
                    lab.sawHeader=true;
                    const grip=lab.findItem(lab.contentItem,"socialPairTitleGrip");
                    if (!grip || grip.width<100 || grip.height<10) {
                        lab.fail("native title grip missing"); return;
                    }
                    // The separate click witness overlays local x=240..340.
                    // This point uses the actual native heading's left region.
                    const pt=grip.mapToItem(lab.contentItem,Math.min(145,grip.width/2),grip.height/2);
                    console.info("SOCIAL_WAYLAND_TITLE_POINT "+Math.round(pt.x)+" "+Math.round(pt.y));
                    console.info("SOCIAL_WAYLAND_ACTIVE");
                }
                if (session.phase==="DONE") {
                    if (!lab.left || lab.headerClicks!==1 || session.layout.state==="V2" || !session.maySwitch)
                        lab.fail("incorrect terminal state");
                    else {
                        console.info("SOCIAL_WAYLAND_RESTORED");
                        stop();
                        // Remain mapped until the harness independently
                        // verifies final V1 geometry and absence of a pair.
                    }
                }
                if (session.phase==="HOLD") lab.fail("owner hold");
            }
        }
    }
}
