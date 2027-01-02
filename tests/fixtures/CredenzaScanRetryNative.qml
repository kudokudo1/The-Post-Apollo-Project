import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import "widgets"
import "components" as C
ShellRoot {
    id:h
    property int phase:0
    property int ticks:0
    property int calls:0
    QtObject{
        id:provider
        property string currentDir:"/fixture"
        property string browseRowsDirectory:""
        property string scanActiveDir:currentDir
        property string homeDir:"/fixture"
        property bool scanLoading:false
        property string scanError:""
        property var entries:[]
        function parentPath(p){return "/"}
        function humanBytes(n){return n+" B"}
        function modifiedText(row){return ""}
        // Exact callback observation, never scans host directories.
        function refreshBrowse(){if(scanLoading)return false;h.calls++;scanLoading=true;scanError="";return true;}
    }
    Window{
        visible:true;width:1100;height:820
        CredenzaExplorerLayout{id:explorer;width:h.phase<7?520:1000;height:h.phase<7?460:720;filesView:true;gridMode:false;fileProvider:provider}
    }
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null;}
    function check(ok,msg){if(!ok){console.error("CREDENZA_RETRY_FAIL",phase,msg,calls);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(i){return pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(++h.ticks>120){h.check(false,"timeout");return;}
        const key=h.find(explorer,"shelfRefresh"),face=h.find(key,"shelfRefreshPlasticFace"),ink=h.find(key,"shelfRefreshPlasticInk"),art=h.find(key,"shelfRefreshRetryArtwork");
        if(!key||!face||!ink)return;
        if(h.phase===0){if(!art)return;if(!h.check(key.retryKey&&!ink.visible&&key.accessibleLabel==="Refresh current location"&&art.compactIconOnly&&art.glowEnabled&&art.artworkItem.phase==="idle"&&art.artworkItem.filledTailCount===0,"healthy rescan has shared hollow C10"))return;
            pointer.mouseMove(key,key.width/2,key.height/2,40,Qt.NoButton,Qt.NoModifier);
            if(!h.check(art.showToolTip&&Qt.colorEqual(art.ink,C.Colors.orange),"healthy rescan hover and tooltip"))return;
            h.click(key);if(!h.check(h.calls===1&&provider.scanLoading,"healthy physical click calls exact refresh"))return;h.phase=1;return;}
        if(h.phase===1){if(!h.check(!key.available&&art&&!art.glowEnabled&&art.visible&&art.artworkItem.animationActive&&art.artworkItem.filledTailCount===0,"scan busy guard holds unknown loading"))return;h.click(key);if(!h.check(h.calls===1,"busy click ignored"))return;provider.scanLoading=false;provider.scanError="FIXTURE COULD NOT READ";h.phase=2;return;}
        if(h.phase===2){if(!art)return;if(!h.check(key.retryKey&&!ink.visible&&key.available&&key.accessibleLabel==="Retry reading current location"&&art.compactIconOnly&&art.artworkItem.width>8&&art.glowEnabled&&art.artworkItem.phase==="failure"&&!art.artworkItem.animationActive,"true retry artwork only"))return;
            pointer.mouseMove(key,key.width/2,key.height/2,40,Qt.NoButton,Qt.NoModifier);h.phase=3;return;}
        if(h.phase===3){if(!h.check(art.showToolTip&&Qt.colorEqual(art.ink,C.Colors.orange),"retry hover orange and exact tooltip"))return;
            pointer.mousePress(key,key.width/2,key.height/2,Qt.LeftButton,Qt.NoModifier,0);h.phase=4;return;}
        if(h.phase===4){if(!h.check(face.pressed&&!art.glowEnabled&&Qt.colorEqual(art.ink,C.Colors.magenta)&&h.calls===1,"physical press, no early activation"))return;
            pointer.mouseRelease(key,key.width/2,key.height/2,Qt.LeftButton,Qt.NoModifier,0);h.phase=5;return;}
        if(h.phase===5){if(!h.check(h.calls===2&&provider.scanLoading&&key.retryKey&&art&&!art.glowEnabled&&art.artworkItem.animationActive&&art.artworkItem.filledTailCount===0&&key.accessibleLabel==="Refresh current location","exact retry invokes existing rescan, same loading glyph while busy"))return;provider.scanLoading=false;provider.scanError="FIXTURE RETRY";h.phase=7;return;}
        if(h.phase===7){if(!art)return;if(!h.check(key.retryKey&&art.artworkItem.width>8&&!ink.visible,"wide physical key has same artwork"))return;h.click(key);h.phase=8;return;}
        if(h.phase===8){if(!h.check(h.calls===3,"wide retry exact same owner"))return;provider.browseRowsDirectory=provider.currentDir;provider.scanError="";provider.scanLoading=false;h.phase=9;return;}
        if(h.phase===9){if(!h.check(art.artworkItem.phase==="success"&&art.artworkItem.filledTailCount===6&&!art.artworkItem.animationActive,"exact successful receipt stops filled"))return;console.info("CREDENZA_SCAN_RETRY_NATIVE_PASS healthy, busy, failed, hover, press, compact and wide");Qt.quit();}
    }}
}
