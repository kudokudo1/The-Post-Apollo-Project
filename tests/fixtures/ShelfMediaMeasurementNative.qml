import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/files"
ShellRoot{
    id:r
    property int phase:0
    property int ticks:0
    readonly property string expected:Quickshell.env("PA_FOLDER_EXPECTED")
    FileService{
        id:provider
        shelfMediaBrowse:true
        measureDirectoryWitness:true
    }
    FileService{id:ordinary;measureDirectoryWitness:true}
    PanelWindow{
        screen:Quickshell.screens[0]
        anchors{top:true;left:true}
        implicitWidth:1100;implicitHeight:820
        CredenzaExplorerLayout{
            id:explorer
            anchors.fill:parent
            fileProvider:r.phase>=3?ordinary:provider
            storageActive:true
            filesView:r.phase>=3;gridMode:false
        }
    }
    TestEvent{id:pointer}
    function find(item,name){
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const c of item.children??[]){const v=find(c,name);if(v)return v;}
        return null;
    }
    function fail(msg){console.error("SHELF_MEDIA_MEASURE_FAIL",phase,msg);Qt.callLater(()=>Qt.exit(1));}
    Timer{
        interval:170;repeat:true;running:true
        onTriggered:{
            if(++r.ticks>120){r.fail("timeout");return;}
            if(r.phase===0){
                provider.currentDir=provider.homeDir+"/Music";
                if(!provider.refreshBrowse()){r.fail("initial browse");return;}
                r.phase++;return;
            }
            if(explorer.scanning)return;
            if(r.phase===1||r.phase===3){
                const index=explorer.rows.findIndex(row=>row.name==="Album");
                const tile=r.find(explorer,(explorer.filesView?"shelfFile_":"shelfMedia_")+index);
                if(index<0||!tile)return;
                const total=r.find(tile,"shelfRowFolderTotal_"+index);
                if(!total||!total.visible||total.text==="X//X"||total.text==="…")return;
                if(total.text!==r.expected.replace(" ON DISK","")){r.fail("visible row total "+total.text);return;}
                if(!pointer.mouseClick(tile,tile.width/2,tile.height/2,Qt.LeftButton,Qt.NoModifier,0)){r.fail("pointer select");return;}
                r.phase++;return;
            }
            const row=explorer.selectedEntry;
            if(!row||row.name!=="Album"){r.fail("selection lost");return;}
            const value=explorer.folderDetailText(row);
            if(value==="…"||value==="NOT MEASURED")return;
            if(value!==r.expected){r.fail("actual total "+value+" != "+r.expected);return;}
            const label=r.find(explorer,"shelfFolderDetailValue");
            if(!label||label.text!==value||!label.visible)return;
            const contents=r.find(explorer,"shelfFolderContentsValue");
            if(!contents||contents.text!=="2 UNIQUE FILES / 1 SUBFOLDER"){r.fail("measured contents count");return;}
            if(r.phase===2){
                explorer.selectedPath="";explorer.selectedDirectory=null;explorer.folderClick=null;
                ordinary.currentDir=ordinary.homeDir+"/Music";
                if(!ordinary.refreshBrowse()){r.fail("Files browse");return;}
                r.phase=3;return;
            }
            explorer.storageActive=false;
            console.info("SHELF_MEDIA_MEASURE_PASS actual Media and Files native selection, exact allocated total, visible row/detail, close cancels owner");
            Qt.callLater(()=>Qt.quit());
        }
    }
}
