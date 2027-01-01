import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: root
    property int phase: 0
    property int ticks: 0
    property bool dispatching: false
    TestEvent { id: input }
    MediaDeckW {
        id: deck
        menuOpen: true; catalogSource:"radio-browser"
        selectedOutput: Quickshell.screens[0]
        panelWidth: 520; panelLeftMargin: 255
    }
    function find(item,name) {
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children??[]) {const hit=find(child,name);if(hit)return hit;}
        return null;
    }
    function check(ok,label) {if(!ok)throw Error(label);}
    function click(item) {dispatching=true;try {input.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,20);} finally {dispatching=false;}}
    Timer {
        interval:300; repeat:true; running:true
        onTriggered: try {
            if(root.dispatching)return;
            if(++root.ticks>85)throw Error('deadline phase '+root.phase);
            const key=root.find(deck.contentItem,'mediaDeckSearchKey'), entry=root.find(deck.contentItem,'mediaDeckSearchInput');
            const antenna=root.find(deck.contentItem,'mediaDeckTrayWifiAntenna');
            const controls=root.find(deck.contentItem,'mediaDeckBrowserControls');
            if(!key?.visible || !entry?.visible || !antenna || !controls)return;
            root.check(deck.playbackController.playbackState!=="play" && !deck.playbackController.ownsPlayback && !deck.cassetteView,"no audio or cassette acquisition");
            switch(root.phase) {
            case 0:
                root.check(!deck.hifiInternetReady && deck.browserRouteUnavailable.includes("INTERNET OFF"),"offline status visible");
                entry.text="fixture"; root.click(key);
                root.check(!deck.pendingManagedSearch && !deck.headless.activeRequest,"offline pointer dispatch refused");
                antenna.antennaSeated=true; antenna.shaftRaised=true; break;
            case 1:
                if(!deck.hifiInternetReady)return;
                root.check(!deck.headless.permittedRoute && key.available,"actual unloaded search key available"); root.click(key);break;
            case 2:
                if(deck.browseItems.length!==1)return;
                root.check(deck.browseItems[0].title==="Fixture Station" && !deck.pendingManagedSearch && !deck.headless.activeRequest,"directory row without playback owner");
                const result=root.find(deck.contentItem,'mediaDeckResultRow_0');
                if(!result?.visible)return;
                root.click(result);root.check(deck.highlightedItem?.ref?.id==="12345678-1234-1234-1234-123456789abc","mounted station selection");
                controls.activateFaceKey("X");
                root.check(!deck.pendingLoadController && !deck.headless.activeRequest,"station selection does not load player");
                entry.text="offline";
                const pt=deck.outputSocketPoint(entry,entry.width/2,entry.height/2);
                root.check(!!pt,"field output coordinates");console.info("RADIO_SEARCH_FOCUS_AT",Math.round(pt.x),Math.round(pt.y));break;
            case 3:
                if(!deck.browserStatus.includes("Fixture unavailable"))return;
                root.check(!deck.browseItems.length && !deck.pendingManagedSearch && !deck.headless.activeRequest,"keyboard search reports directory error honestly");
                antenna.shaftRaised=false;break;
            case 4:
                if(deck.hifiInternetReady)return;
                root.check(deck.browserRouteUnavailable.includes("INTERNET OFF") && !deck.browseItems.length,"grant revocation removes stale directory result");
                console.info('HIFI_UNLOADED_RADIO_NATIVE_PASS');Qt.exit(0);return;
            }
            root.phase++;
        } catch(e) {console.error('HIFI_UNLOADED_RADIO_NATIVE_FAIL',root.phase,String(e));Qt.callLater(()=>Qt.exit(1));}
    }
}
