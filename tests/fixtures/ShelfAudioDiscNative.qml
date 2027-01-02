import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components/MediaFormatArtwork.js" as Formats
import "components/MediaCassettePhysical.js" as Physical
ShellRoot {
    id: witness
    TestEvent { id: pointer }
    MediaDeckW { id: deck; menuOpen:true; selectedOutput:Quickshell.screens[0]; panelWidth:360; panelLeftMargin:200; splitHifiPlayers:false; anchors.top:true; anchors.left:true; shelfMediaPortOwner:shelf }
    CredenzaW { id: shelf; menuOpen:true; sizeTick:33; screen:Quickshell.screens[0]; shelfMediaDeck:deck }
    property int ticks:0
    property int phase:0
    onPhaseChanged: console.info("SHELF_AUDIO_PHASE",phase,index)
    property int index:0
    property var issued:[]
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
    function checkPrint(surface) {
        const exact=surface.disc;
        const print=witness.find(surface.contentItem,"mediaGalleryPrintOwner")?.item;
        if (!print) return false;
        if (print.fileName!==exact.name || print.fileSizeBytes!==exact.shelfSource.bytes
                || print.printMetadata!==Formats.extension(exact.name).toUpperCase()+" / "+Formats.fileSizeLabel(exact.shelfSource.bytes))
            throw Error("exact physical carrier print mismatch "+print.fileName+" "+print.printMetadata);
        return true;
    }
    Timer {
        id: timer; interval:250; running:true; repeat:true
        onTriggered:try {
            if (++witness.ticks>200) throw Error("timeout phase "+witness.phase+" "+shelf.topMediaFeedback);
            const layout=witness.find(shelf.contentItem,"shelfOrdinaryFiles"), owner=witness.find(deck,"mediaDeckLooseDiscOwner");
            if (witness.ticks%20===0) console.info("SHELF_AUDIO_PRECONDITIONS",!!layout,!!owner,layout?.scanning,
                shelf.topPort.visible,!!deck.screen,layout?.currentPath,layout?.homePath,layout?.rows?.length,layout?.scanError);
            if (!layout || !owner || layout.scanning || !shelf.topPort.visible || !deck.screen) return;
            if (witness.phase===0) {
                if (layout.currentPath!==layout.homePath+"/Music") { layout.go(layout.homePath+"/Music",0); return; }
                const row=layout.rows.find(r=>r.name===witness.names[witness.index]);
                if (!row) {if(witness.ticks%20===0) console.info("SHELF_AUDIO_ROWS",JSON.stringify(layout.rows.map(r=>r.name)));return;}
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
                if (!surface.loosePlacementIdle || !witness.checkPrint(surface)) return;
                if (owner.pileTop("credenza", shelf.topPort.point)!==surface || !surface.pilePickable)
                    throw Error("newest exact surface is not the top");
                if (witness.issued.some(w=>w.pilePickable || w.disc===exact || !w.disc || !witness.checkPrint(w)))
                    throw Error("underlying pile custody/pointer changed");
                if (witness.issued.length && Math.abs(witness.issued[0].parkedRect.x+witness.issued[0].parkedRect.width/2-surface.parkedRect.x-surface.parkedRect.width/2)>.1)
                    throw Error("pile moved horizontally");
                witness.issued=witness.issued.concat([surface]);
                if (++witness.index===witness.names.length){witness.phase=3;return;}
                witness.phase=0;
            }
            if (witness.phase===3) {
                const original=witness.issued[witness.issued.length-1];
                if (!original.disc || !original.pilePickable) throw Error("top disappeared");
                const exact=original.disc, r=original.parkedRect;
                if (!pointer.mousePress(original.contentItem,r.x+r.width/2,r.y+r.height/2,Qt.LeftButton,Qt.NoModifier,0)) throw Error("top grip press");
                if (!pointer.mouseMove(original.contentItem,shelf.topPort.point.x,shelf.topPort.point.y,30,Qt.LeftButton,Qt.NoModifier)) throw Error("top grip move");
                if (!pointer.mouseRelease(original.contentItem,shelf.topPort.point.x,shelf.topPort.point.y,Qt.LeftButton,Qt.NoModifier,0)) throw Error("top grip release");
                witness.phase=4;return;
            }
            if (witness.phase===4) {
                if (shelf.pendingDisc) return;
                const top=witness.issued[witness.issued.length-2];
                if (!shelf.topMediaPacket || shelf.topMediaPacket.media.name!==witness.names[witness.names.length-1] || !top.pilePickable)
                    throw Error("exact top carrier admission did not reveal previous: "+shelf.topMediaFeedback);
                const tape=witness.find(deck,"mediaDeckLooseCassette"), packet=shelf.topMediaPacket;
                const blocker=Physical.issue(layout.currentPath,.45);
                if (!tape?.park(blocker,Qt.point(shelf.topPort.point.x-blocker.width/2,shelf.topPort.point.y-blocker.height-2)))
                    throw Error("real cassette obstruction fixture unavailable");
                if (shelf.ejectCredenzaMedia(packet) || shelf.topMediaPacket!==packet || tape.token!==blocker)
                    throw Error("non-disc obstruction must retain both exact receipts");
                if (!tape.retire(blocker)) throw Error("fixture cassette could not be cleared");
                if (!shelf.ejectCredenzaMedia(packet)) throw Error("exact re-eject refused "+shelf.topMediaFeedback);
                witness.phase=5;return;
            }
            if (witness.phase===5) {
                const top=owner.pileTop("credenza",shelf.topPort.point);
                if (!top?.loosePlacementIdle || !witness.checkPrint(top)) return;
                if (top.disc.name!==witness.names[witness.names.length-1] || !top.pilePickable || owner.liveLoose.length!==witness.names.length)
                    throw Error("exact re-ejection or duplicate custody failure");
                timer.running=false;console.info("SHELF_AUDIO_NATIVE_PASS");Qt.exit(0);return;
            }
        }catch(e){timer.running=false;console.error("SHELF_AUDIO_NATIVE_FAIL",e,e.stack);Qt.exit(1);}
    }
}
