import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: witness
    TestEvent { id: pointer }
    property int phase: 0
    property int ticks: 0
    MediaDeckW {
        id: deck
        menuOpen: true
        selectedOutput: Quickshell.screens[0]
        panelLeftMargin: 500
        panelWidth: Number(Quickshell.env("PA_PX6_MODE_WIDTH"))
        splitHifiPlayers: false
        anchors.top: true
        anchors.left: true
        sideMixerOpen: true
    }
    function find(i,n) {
        if (!i) return null;
        if (i.objectName === n) return i;
        for (const c of i.children ?? []) { const f = find(c,n); if (f) return f; }
        return null;
    }
    function require(ok,msg) { if (!ok) throw Error(msg); }
    Timer {
        interval: 180
        repeat: true
        running: true
        onTriggered: try {
            if (++witness.ticks > 80) throw Error("timeout phase "+witness.phase);
            const bank = deck.px6ChannelSurface;
            if (!bank?.monitoring || !deck.mixerControlsReady) return;
            const menu = witness.find(deck.contentItem,"mediaDeckPx6SystemMenu");
            const select = witness.find(deck.contentItem,"mediaDeckPx6SelectorPush");
            const shift = witness.find(deck.contentItem,"mediaDeckPx6ShiftKey");
            const panel = witness.find(menu,"mediaDeckPx6InputReadout");
            if (!menu || !select || !shift || !panel) return;
            if (witness.phase === 0) {
                require(menu.page === "home" && !panel.visible, "default home");
                for (const channel of ["recorder","library","radio","weather","empress","system"])
                    require(witness.find(bank,"mediaDeckPx6Mute_"+channel)?.symbol === "four-point-star", "six existing channel keys: "+channel);
                pointer.mouseClick(shift,shift.width/2,shift.height/2,Qt.LeftButton,Qt.NoModifier,20);
            } else if (witness.phase === 1) {
                require(deck.mixerPhysicalShiftArmed,"real shift click");
                pointer.mouseClick(select,select.width/2,select.height/2,Qt.LeftButton,Qt.NoModifier,20);
            } else if (witness.phase === 2) {
                require(menu.page === "system" && menu.systemIndex===0,"real Shift + Select");
                menu.ringTurn(22);
                pointer.mouseClick(select,select.width/2,select.height/2,Qt.LeftButton,Qt.NoModifier,20);
            } else if (witness.phase === 3) {
                require(panel.visible&&menu.page==="input-mode"&&panel.mode==="STEREO"&&panel.status==="NO LINK","manual input page real stereo but no link");
                require(panel.width>=25&&panel.height>=25,"display geometry");
                menu.ringTurn(-22);
                pointer.mouseClick(select,select.width/2,select.height/2,Qt.LeftButton,Qt.NoModifier,20);
            } else if (witness.phase === 4) {
                require(deck.px6PatchInputMode==="mono"&&!deck.px6PatchLinked&&!panel.visible,"mono request without a physical route stays unlinked");
                menu.openInputMode();
                require(panel.mode==="MONO"&&panel.status==="NO LINK"&&panel.visible,"actual mono requested, no fabricated link");
                menu.ringTurn(-22);
                pointer.mouseClick(select,select.width/2,select.height/2,Qt.LeftButton,Qt.NoModifier,20);
            } else if (witness.phase === 5) {
                require(menu.inputBalancePage&&panel.visible&&panel.status==="NO LINK"&&!panel.balanceReady&&deck.px6PatchInputMode==="split","split selected but no fabricated balance or route");
                menu.ringTurn(44);require(deck.px6SplitBalance===null,"no link balance request denied");
                menu.openInputMode();menu.inputIndex=1;menu.select();menu.reset();
                require(deck.patchRegistry.attach("fixture-head","px6:patch-in","cable"),"exact physical reservation");
            } else if (witness.phase === 6) {
                require(panel.visible&&menu.inputSeat==="fixture-head"&&panel.mode==="STEREO"&&!deck.px6PatchLinked,"actual seat opens same screen without asserting audio");
                menu.reset();
                deck.patchRegistry.publishGeometry(deck.patchRegistry.rows);
            } else if (witness.phase === 7) {
                require(!panel.visible&&menu.page==="home","geometry unchanged does not reopen");
                deck.patchRegistry.detach("fixture-head");
                require(deck.patchRegistry.attach("fixture-second-head","px6:patch-in","cable"),"new exact physical seat");
            } else if (witness.phase === 8) {
                require(panel.visible&&menu.inputSeat==="fixture-second-head","reinsert reopens");
                deck.patchRegistry.detach("fixture-second-head");
                console.info("PX6_INPUT_MODE_NATIVE_PASS",deck.panelWidth,panel.width,panel.height);
                Qt.exit(0); return;
            }
            witness.phase++;
        } catch (e) { console.error("PX6_INPUT_MODE_NATIVE_FAIL "+e); Qt.exit(1); }
    }
}
