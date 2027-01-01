import QtQuick
import Quickshell
import "widgets"
ShellRoot {
    id: witness
    MediaDeckW {
        id: deck
        selectedOutput:Quickshell.screens[0]
        menuOpen:true; panelWidth:480; panelLeftMargin:200
        splitHifiPlayers:false; rightSidePanelOpen:true
        anchors.top:true; anchors.left:true
    }
    readonly property var proof: JSON.parse(Quickshell.env("PA_SHELF_TAPE_PROOF"))
    property int phase:0
    property int ticks:0
    property var original:null
    property var lease:null
    function find(node,name,seen=[]) {
        if (!node || seen.includes(node)) return null;
        if (node.objectName===name) return node;
        seen.push(node);
        for (const row of [node.children,node.data,node.resources]) {
            try {
                if (!row || typeof row.length!=="number") continue;
                for (let i=0;i<row.length;i++) {
                    const item=find(row[i],name,seen);
                    if (item) return item;
                }
            } catch (_) {} // non-countable QML resource list
        }
        return null;
    }
    function require(ok,why) { if (!ok) throw Error(why); }
    Timer {
        interval:250; running:true; repeat:true
        onTriggered:try {
            if (++witness.ticks>85) throw Error("timeout stage "+witness.phase);
            const tape=witness.find(deck.contentItem,"mediaDeckTapeB");
            const loose=witness.find(deck,"mediaDeckLooseCassette") ?? witness.find(deck.contentItem,"mediaDeckLooseCassette");
            if (!tape?.visible || tape.bay.fitScale<=0 || !loose || !deck.screen) {
                if (witness.ticks===10) console.warn("INTAKE_WITNESS_NODES",!!tape,!!loose,!!deck.screen,tape?.bay.fitScale);
                return;
            }
            switch(witness.phase) {
            case 0:
                witness.lease=deck.opticalPlaybackLease;
                witness.require(tape.bay.toggleLid(),"B lid unavailable");
                const reply=deck.setOutCredenzaCassette(witness.proof,({visible:true,screen:deck.screen,
                    point:Qt.point(1000,700),aperture:400}));
                witness.require(reply==="CASSETTE SET OUT / DRAG TO AN OPEN BAY","Shelf exact receipt refused "+reply);
                witness.phase=1; return;
            case 1:
                if (!loose.token || loose.departureProgress<1 || tape.bay.lidAngle<105) return;
                witness.original=loose.token;
                const target=deck.cassetteBayTarget("B",witness.original);
                witness.require(!!target,"silent Tape B did not admit exact Shelf receipt");
                // Deliver final pose without a preceding hover/drag signal.
                // Existing carrier release is the actual production entry;
                // the folder proof worker checks the private fixture inode.
                loose.position=Qt.point(target.rect.x,target.rect.y);
                deck.bayCassettePreview=null;
                loose.finish(true);
                witness.require(deck.bayCassetteAdmission?.object===witness.original
                    && deck.bayCassetteAdmission.target.which==="B","final release did not start exact proof");
                witness.phase=2; return;
            case 2:
                if (deck.bayCassetteAdmission) return;
                witness.require(tape.physicalCassette===witness.original && !loose.token,
                    "exact original receipt not seated by actual folder proof");
                witness.require(!deck.physicalTapeA && deck.opticalPlaybackLease===witness.lease,
                    "silent B intake crossed independent Library/Optical owner");
                console.warn("PX5_EXACT_SHELF_TAPE_B_NATIVE_PASS");
                Qt.quit();return;
            }
        } catch(e) {console.error("PX5_EXACT_SHELF_TAPE_B_NATIVE_FAIL",witness.phase,e,e.stack);Qt.exit(1);}
    }
}
