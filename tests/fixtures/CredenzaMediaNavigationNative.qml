import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/files"

ShellRoot {
    id: test
    property int phase:0
    property int sizeCase:0
    property int ticks:0
    property int busyTicks:0
    readonly property string home:provider.homeDir
    FileService {id:provider;shelfMediaBrowse:true}
    PanelWindow {
        screen:Quickshell.screens[0]
        anchors{top:true;left:true}
        implicitWidth:1000;implicitHeight:650
        color:"#100818"
        CredenzaExplorerLayout {
            id:explorer
            width:test.sizeCase===0?900:520;height:550
            fileProvider:provider
        }
    }
    TestEvent{id:pointer}
    function find(item,name){
        if(item.objectName===name&&item.visible)return item;
        for(const c of item.children??[]){const v=find(c,name);if(v)return v;}
        return null;
    }
    function check(ok,msg){
        if(!ok){console.error("CREDENZA_MEDIA_NAV_FAIL",sizeCase,phase,msg);Qt.exit(1);}
        return ok;
    }
    function place(name){
        if(explorer.compactLayout&&explorer.compactPane!=="places"){
            const tab=find(explorer,"shelfPane_places");
            if(!tab)return false;
            pointer.mouseClick(tab,tab.width/2,tab.height/2,Qt.LeftButton,Qt.NoModifier,0);
        }
        const item=find(explorer,"shelfPlace_"+name);
        if(!item||!item.available)return false;
        return pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    Component.onCompleted:provider.refreshBrowse()
    Timer {
        running:true;repeat:true;interval:80
        onTriggered:{
            if(++test.ticks>200){test.check(false,"timeout");return;}
            if(test.phase===0){
                if(provider.scanLoading||provider.browseRowsDirectory!==test.home)return;
                if(!test.check(test.place("Music"),"actual Music place click"))return;
                test.phase++;test.busyTicks=0;return;
            }
            if(test.phase===1){
                if(!test.check(provider.currentDir===test.home+"/Music"&&provider.scanLoading,"music remains busy through closed pipes"))return;
                // Wait at least 160ms during the fixture's bounded 600ms
                // delay after both output streams have actually been closed.
                if(++test.busyTicks<2)return;
                if(!test.check(test.place("Videos"),"Videos remains actionable while Music retires"))return;
                if(!test.check(explorer.pendingMediaPlace===test.home+"/Videos","latest exact Videos intent queued"))return;
                test.phase++;return;
            }
            if(test.phase===2){
                if(provider.scanLoading||provider.currentDir!==test.home+"/Videos")return;
                if(!test.check(provider.browseRowsDirectory===provider.currentDir&&explorer.rows.some(r=>r.name==="edit.mp4")
                        &&explorer.history.slice(-2).join("|")===[test.home+"/Music",test.home+"/Videos"].join("|")
                        &&!explorer.pendingMediaPlace,"exact readback and admitted history"))return;
                if(!test.check(test.place("Home"),"actual Home place"))return;
                test.phase++;return;
            }
            if(test.phase===3){
                if(provider.scanLoading||provider.browseRowsDirectory!==test.home)return;
                if(test.sizeCase===1){console.info("CREDENZA_MEDIA_NAV_NATIVE_PASS actual pointer and retired Quickshell process, wide/compact");Qt.quit();return;}
                test.sizeCase=1;test.phase=0;
            }
        }
    }
}
