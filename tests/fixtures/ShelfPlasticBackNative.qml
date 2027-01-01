import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components" as Components
import "components/DaggerGlyph.js" as DaggerGlyph

ShellRoot {
    id: test
    property int phase: 0
    property int sizeCase: 0
    property int ticks: 0
    property int moves: 0
    property bool capturing: false
    readonly property var folder: ({id:"folder",name:"Album",path:"/fixture/Album",kind:"d",isDir:true,mime:"inode/directory",permissions:"drwx------",_fileRecord:true})
    QtObject {
        id: provider
        property string currentDir:"/fixture"
        property string browseRowsDirectory:currentDir
        property string homeDir:"/fixture"
        property bool scanLoading:false
        property string scanError:""
        property var entries:[test.folder]
        function parentPath(p){return "/"}
        function humanBytes(n){return n+" B"}
        function modifiedText(row){return ""}
        function enterDirectory(row){test.moves++;currentDir=row.path;return true}
        function openEntry(row){throw Error("unexpected external file action")}
        function refreshBrowse(){}
    }
    PanelWindow {
        screen:Quickshell.screens[0]
        anchors{top:true;left:true}
        implicitWidth:1100;implicitHeight:820
        color:"#100818"
        CredenzaExplorerLayout {
            id:explorer
            width:test.sizeCase===0?520:1000
            height:test.sizeCase===0?460:720
            filesView:true;gridMode:false;fileProvider:provider
        }
    }
    TestEvent{id:pointer}
    function find(item,name){
        if(item.objectName===name)return item;
        for(const c of item.children??[]){const v=find(c,name);if(v)return v;}
        return null;
    }
    function check(ok,msg){
        if(!ok){console.error("SHELF_PLASTIC_BACK_FAIL",sizeCase,phase,msg);Qt.exit(1);}
        return ok;
    }
    function click(item){return pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    Timer {
        running:true;repeat:true;interval:200
        onTriggered:{
            if(++test.ticks>80){test.check(false,"timeout");return;}
            if(test.capturing)return;
            const back=test.find(explorer,"shelfBack"),forward=test.find(explorer,"shelfForward");
            const bf=test.find(explorer,"shelfBackPlasticFace"),ff=test.find(explorer,"shelfForwardPlasticFace");
            const bi=test.find(explorer,"shelfBackPlasticInk"),fi=test.find(explorer,"shelfForwardPlasticInk");
            if(!back||!forward||!bf||!ff||!bi||!fi)return;
            if(test.phase===0){
                if(!test.check(bi.text===DaggerGlyph.cross&&bi.rotation===90&&fi.rotation===0&&Qt.colorEqual(bi.color,Components.Colors.red)&&Qt.colorEqual(fi.color,Components.Colors.green)&&Qt.colorEqual(bf.plastic,ff.plastic)&&Qt.colorEqual(bf.plasticEdge,ff.plasticEdge)&&Qt.colorEqual(bf.plasticHighlight,ff.plasticHighlight)&&bf.width===ff.width&&bf.height===ff.height&&bf.uiScale===ff.uiScale,"same molded body, canonical dagger ink, independent semantic colors"))return;
                if(!test.check(!back.available&&!forward.available&&test.click(back)&&test.moves===0&&explorer.go(test.folder.path,0),"unavailable key and real history creation"))return;
                test.phase++;return;
            }
            if(test.phase===1){
                if(!test.check(back.available&&!forward.available,"actual Back/Forward gates"))return;
                test.capturing=true;
                back.parent.grabToImage(img=>{if(!test.check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/shelf-back-"+test.sizeCase+".png"),"rendered actual molded Back"))return;test.capturing=false;test.phase++;});
                return;
            }
            if(test.phase===2){
                if(!test.check(pointer.mousePress(back,back.width/2,back.height/2,Qt.LeftButton,Qt.NoModifier,0)&&bf.pressed&&explorer.historyIndex===1,"physical depressed key before navigation"))return;
                if(!test.check(pointer.mouseRelease(back,back.width/2,back.height/2,Qt.LeftButton,Qt.NoModifier,0),"physical release"))return;
                test.phase++;return;
            }
            if(test.phase===3){
                if(!test.check(provider.currentDir==="/fixture"&&explorer.historyIndex===0&&test.moves===2&&!back.available&&forward.available&&test.click(back)&&test.moves===2&&test.click(forward),"exact Back and disabled Back, actual Forward"))return;
                test.phase++;return;
            }
            if(test.phase===4){
                if(!test.check(provider.currentDir===test.folder.path&&explorer.historyIndex===1&&test.moves===3,"exact forward readback"))return;
                provider.scanLoading=true;test.phase++;return;
            }
            if(test.phase===5){
                if(!test.check(!back.available&&test.click(back)&&test.moves===3,"scanning suppresses history navigation"))return;
                provider.scanLoading=false;test.phase++;return;
            }
            if(test.phase===6){
                if(!test.check(back.available,"availability restored"))return;
                if(test.sizeCase===1){console.info("SHELF_PLASTIC_BACK_NATIVE_PASS");Qt.quit();return;}
                provider.currentDir="/fixture";explorer.history=[];explorer.historyIndex=-1;test.moves=0;test.sizeCase=1;test.phase=0;
            }
        }
    }
}
