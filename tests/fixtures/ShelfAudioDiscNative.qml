import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components/MediaFormatArtwork.js" as Formats
ShellRoot {
    id: witness
    TestEvent { id: pointer }
    MediaDeckW { id: deck; menuOpen:true; selectedOutput:Quickshell.screens[0]; panelWidth:360; panelLeftMargin:200; splitHifiPlayers:false; anchors.top:true; anchors.left:true; shelfMediaPortOwner:shelf }
    CredenzaW { id: shelf; menuOpen:true; sizeTick:33; screen:Quickshell.screens[0]; shelfMediaDeck:deck }
    property int ticks:0
    property int phase:0
    property int index:0
    readonly property var names:["Silent.mp3","Silent.flac","Silent.wav","Silent.ogg","Silent.oga"]
    function find(node,name,seen=[]) {
        if (!node || seen.includes(node)) return null;
        if (node.objectName===name) return node;
        seen.push(node);
        for (const list of [node.children,node.data,node.resources]) {
            try{for(let i=0;i<(list?.length??0);++i){const item=find(list[i],name,seen);if(item)return item;}}catch(_){}
        }
        return null;
    }
    Timer {
        id: timer; interval:250; running:true; repeat:true
        onTriggered:try {
            if (++witness.ticks>140) throw Error("timeout phase "+witness.phase+" "+shelf.topMediaFeedback);
            const layout=witness.find(shelf.contentItem,"shelfExplorerLayout"), owner=witness.find(deck,"mediaDeckLooseDiscOwner");
            if (!layout || !owner || layout.scanning || !shelf.topPort.visible || !deck.screen) return;
            if (witness.phase===0) {
                if (layout.currentPath!==layout.homePath+"/Music") { layout.go(layout.homePath+"/Music",0); return; }
                const row=layout.rows.find(r=>r.name===witness.names[witness.index]);
                if (!row) return;
                if(!layout.selectRow(row))throw Error("real provider selection failed");
                witness.phase=1;return;
            }
            if (witness.phase===1) {
                const key=witness.find(layout,"shelfSetOutEject");
                if (!key?.visible || !key.available || !key.width || layout.outletRoute!=="cd") return;
                if(!pointer.mouseClick(key,key.width/2,key.height/2,Qt.LeftButton,Qt.NoModifier,0))throw Error("actual CD key pointer failed");
                witness.phase=2;return;
            }
            if (witness.phase===2) {
                if(shelf.pendingCd) return;
                const surface=owner.windows.find(w=>w.disc?.name===witness.names[witness.index]);
                if(!surface) throw Error("did not issue selected disc: "+shelf.topMediaFeedback);
                const exact=surface.disc, format=Formats.formatFor(exact.name);
                if(exact.shelfSource.format!==format || !String(exact.artwork).endsWith(Formats.artworkName(format)+".svg") || exact.identity!==exact.shelfSource.identity
                        || Math.abs(exact.diameter-deck.physicalDiscFullDiameter*(format==="wav"?2/3:1))>.01
                        || !deck.shelfFileRefValid(exact) || deck.setOutCredenzaCd(exact.shelfSource,shelf.topPort))throw Error("format/identity/duplicate contract failed");
                if (!surface.retireExact(exact)) throw Error("fixture could not retire exact disc");
                if (++witness.index===witness.names.length){timer.running=false;console.info("SHELF_AUDIO_NATIVE_PASS");Qt.exit(0);return;}
                witness.phase=0;
            }
        }catch(e){timer.running=false;console.error("SHELF_AUDIO_NATIVE_FAIL",e,e.stack);Qt.exit(1);}
    }
}
