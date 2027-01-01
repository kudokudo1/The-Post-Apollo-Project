import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "widgets"
import "services/files"
ShellRoot{
    id:r
    property int phase:0
    property int ticks:0
    readonly property string expected:Quickshell.env("PA_FOLDER_EXPECTED")
    readonly property string counts:"2 ITEMS / 1 FOLDER"
    FileService{id:provider;shelfMediaBrowse:true;measureDirectoryWitness:true}
    FileService{id:ordinary;measureDirectoryWitness:true}
    PanelWindow{
        screen:Quickshell.screens[0];anchors{top:true;left:true}
        implicitWidth:1100;implicitHeight:820
        CredenzaExplorerLayout{
            id:explorer;anchors.fill:parent
            fileProvider:r.phase>=4?ordinary:provider
            storageActive:true;filesView:r.phase>=4;gridMode:false
        }
    }
    TestEvent{id:pointer}
    Process {
        id:changeFixture;running:false
        onExited: function(code){
            if(code!==0||!ordinary.refreshBrowse()){r.fail("fixture refresh");return;}
            r.phase=10;
        }
    }
    function find(item,name){
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const c of item.children??[]){const v=find(c,name);if(v)return v;}
        return null;
    }
    function folder(name){return explorer.rows.find(row=>row.name===name);}
    function tile(name){
        const index=explorer.rows.findIndex(row=>row.name===name);
        return index<0?null:find(explorer,(explorer.filesView?"shelfFile_":"shelfMedia_")+index);
    }
    function click(item){return item&&item.visible&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function fail(msg){console.error("SHELF_MEDIA_MEASURE_FAIL",phase,msg);Qt.callLater(()=>Qt.exit(1));}
    Timer{
        interval:170;repeat:true;running:true
        onTriggered:{
            if(++r.ticks>180){r.fail("timeout");return;}
            if(r.phase===0){
                provider.currentDir=provider.homeDir+"/Music";
                if(!provider.refreshBrowse()){r.fail("initial browse");return;}
                r.phase=1;return;
            }
            if(explorer.scanning)return;
            const row=r.folder("Album"), album=r.tile("Album");
            if(r.phase===1){
                if(!row||!album||explorer.folderContentsText(row)!==r.counts)return;
                if(explorer.folderDetailText(row)!=="NOT MEASURED"){r.fail("recursive count started automatically");return;}
                const label=r.find(album,"shelfFolderCount_"+explorer.rows.indexOf(row));
                if(!label||!label.visible||!label.text.includes("2"))return;
                if(!r.click(album)){r.fail("pointer select");return;}
                r.phase=2;return;
            }
            if(r.phase===2){
                if(explorer.selectedEntry?.name!=="Album"){r.fail("selection lost");return;}
                const contents=r.find(explorer,"shelfFolderContentsValue");
                if(!contents||contents.text!==r.counts||!contents.visible)return;
                const action=r.find(explorer,"shelfDetailMeasureSelected");
                if(!action||!action.visible)return;
                if(!r.click(action)){r.fail("deliberate allocation measurement");return;}
                r.phase=3;return;
            }
            if(r.phase===3){
                const value=explorer.folderDetailText(row);
                if(value==="…"||value==="NOT MEASURED")return;
                if(value!==r.expected){r.fail("actual allocation "+value+" != "+r.expected);return;}
                const desc=r.find(explorer,"shelfFolderDescendantsValue");
                if(!desc||desc.text!=="2 UNIQUE FILES / 1 SUBFOLDER")return;
                explorer.selectedPath="";explorer.selectedDirectory=null;explorer.folderClick=null;
                ordinary.currentDir=ordinary.homeDir+"/Music";
                if(!ordinary.refreshBrowse()){r.fail("ordinary listing");return;}
                r.phase=4;return;
            }
            if(r.phase===4){
                if(!row||!album||explorer.folderContentsText(row)!==r.counts)return;
                if(!r.click(album)||!r.click(r.find(explorer,"shelfViewGallery"))){r.fail("gallery pointer");return;}
                r.phase=5;return;
            }
            if(r.phase===5){
                const art=r.find(album,"shelfGalleryPhysicalCassette");
                if(!art||!art.visible)return;
                if(art.faceTitle!=="Album"||art.faceArtist!==r.counts){r.fail("physical cassette count "+art.faceArtist);return;}
                const capture=Quickshell.env("PA_FOLDER_GALLERY_CAPTURE");
                if(capture){
                    r.phase=51;
                    if(!explorer.grabToImage(result=>{
                        if(!result.saveToFile(capture)){r.fail("gallery capture");return;}
                        r.phase=52;
                    })){r.fail("gallery capture start");return;}
                    return;
                }
                r.phase=52;return;
            }
            if(r.phase===52){
                if(!r.click(r.find(explorer,"shelfViewGrid"))){r.fail("grid pointer");return;}
                r.phase=6;return;
            }
            if(r.phase===6){
                const label=r.find(album,"shelfFolderCount_"+explorer.rows.indexOf(row));
                if(!label||!label.visible||!label.text.includes("2"))return;
                if(!r.click(r.find(explorer,"shelfDetailMeasureSelected"))){r.fail("ordinary deliberate allocation");return;}
                r.phase=61;return;
            }
            if(r.phase===61){
                const value=explorer.folderDetailText(row);
                if(value==="…"||value==="NOT MEASURED")return;
                if(value!==r.expected){r.fail("ordinary actual allocation "+value);return;}
                if(!r.click(r.find(explorer,"shelfViewList"))){r.fail("list pointer");return;}
                r.phase=7;return;
            }
            if(r.phase===7){
                const listing=r.find(explorer,"shelfOrdinaryEntries");
                const last=explorer.rows.findIndex(row=>row.name==="ZZ-31");
                if(last<0||!listing){r.fail("many-row fixture missing");return;}
                listing.positionViewAtIndex(last,GridView.Contain);
                r.phase=8;return;
            }
            if(r.phase===8){
                const last=r.folder("ZZ-31"),lastTile=r.tile("ZZ-31");
                if(!last||!lastTile||explorer.folderContentsText(last)!==r.counts)return;
                if(explorer.selectedEntry?.name!=="Album"){r.fail("selected folder blocked visible backlog");return;}
                if(explorer.folderDetailText(last)!=="NOT MEASURED"){r.fail("offscreen recursive allocation");return;}
                const label=r.find(lastTile,"shelfFolderCount_"+explorer.rows.indexOf(last));
                if(!label||!label.visible)return;
                changeFixture.exec(["/usr/bin/python3","-B","-c","import pathlib,sys; pathlib.Path(sys.argv[1]).touch()",last.path+"/new-item"]);
                r.phase=9;return;
            }
            if(r.phase===10){
                const listing=r.find(explorer,"shelfOrdinaryEntries"),last=explorer.rows.findIndex(row=>row.name==="ZZ-31");
                if(last<0||!listing)return;
                listing.positionViewAtIndex(last,GridView.Contain);
                const changed=r.folder("ZZ-31");
                if(explorer.folderContentsText(changed)!=="3 ITEMS / 1 FOLDER")return;
                explorer.storageActive=false;
                r.phase=11;return;
            }
            if(r.phase===11){
                // FolderMeasurements is a nonvisual Scope; data includes the
                // actual QObject even when Item.children does not.
                const meter=Array.from(explorer.data).find(item=>item.objectName==="credenzaFolderMeter")
                    ??r.find(explorer,"credenzaFolderMeter");
                if(!meter){r.fail("nonvisual meter missing");return;}
                if(meter.active||Object.keys(meter.countResults).length!==0){r.fail("close retained active/cache "+meter.active+"/"+Object.keys(meter.countResults).length);return;}
                if(explorer.folderCountScope!==""||explorer.automaticFolderCountReady){r.fail("closed scope still admitted");return;}
                console.warn("SHELF_MEDIA_MEASURE_PASS immediate real list/grid/gallery physical count, scroll beyond prior cap while selected, refreshed count, deliberate recursive allocation, close canceled");
                Qt.callLater(()=>Qt.quit());
            }
        }
    }
}
