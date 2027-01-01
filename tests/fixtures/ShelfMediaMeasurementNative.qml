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
        id:panel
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
                if(r.find(explorer,"shelfEntryTypeValue")?.text!=="FOLDER // CASSETTE"){r.fail("folder type and representation");return;}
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
                if(art.faceTitle!=="Album"||art.faceArtist!==r.counts||art.filesystemParent!=="Music"
                        ||art.filesystemSize!=="SIZE NOT MEASURED"){r.fail("physical cassette label "+art.faceArtist+"/"+art.filesystemSize);return;}
                if(r.find(art,"mediaCassetteParentInk")?.text!=="Music"
                        ||r.find(art,"mediaCassetteTitleInk")?.text!=="Album"
                        ||r.find(art,"mediaCassetteSizeInk")?.text!=="SIZE NOT MEASURED"){r.fail("physical label ink");return;}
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
                const revision=String(row.changeExact).split(".");
                const ns=revision[0]+(revision[1]??"").padEnd(9,"0").slice(0,9);
                const receipt=explorer.cassetteLabelSnapshot(row,row.identity.join(":")+":"+ns);
                if(!receipt||receipt.allocation?.bytes<=0||receipt.contents?.items!==2){r.fail("exact measured issuance snapshot");return;}
                if(explorer.cassetteLabelSnapshot(row,row.identity.join(":")+":0")!==null){r.fail("stale issuance snapshot");return;}
                if(!r.click(r.find(explorer,"shelfViewGallery"))){r.fail("measured gallery pointer");return;}
                r.phase=62;return;
            }
            if(r.phase===62){
                const art=r.find(album,"shelfGalleryPhysicalCassette");
                if(!art||!art.visible)return;
                if(art.filesystemSize!==r.expected||art.faceArtist!==r.counts){r.fail("measured physical label "+art.filesystemSize);return;}
                const capture=Quickshell.env("PA_FOLDER_GALLERY_CAPTURE");
                if(capture){
                    r.phase=63;
                    if(!explorer.grabToImage(result=>{
                        if(!result.saveToFile(capture+".measured.png")){r.fail("measured gallery capture");return;}
                        r.phase=64;
                    })){r.fail("measured capture start");return;}
                    return;
                }
                r.phase=64;return;
            }
            if(r.phase===64){
                panel.implicitWidth=560;panel.implicitHeight=700;
                r.phase=65;return;
            }
            if(r.phase===65){
                if(!explorer.compactLayout)return;
                const art=r.find(album,"shelfGalleryPhysicalCassette");
                if(!art||!art.visible)return;
                const b=art.frontPaintBounds,s=art.paintScale;
                if(!(s>0&&art.x+b.x*s>=1&&art.y+b.y*s>=1
                        &&art.x+(b.x+b.width)*s<=art.parent.width-1
                        &&art.y+(b.y+b.height)*s<=art.parent.height-1)
                        ||art.filesystemParent!=="Music"||art.faceTitle!=="Album"||art.filesystemSize!==r.expected){
                    r.fail("compact cassette label or molded bounds");return;
                }
                const capture=Quickshell.env("PA_FOLDER_GALLERY_CAPTURE");
                if(capture){
                    r.phase=651;
                    if(!explorer.grabToImage(result=>{
                        if(!result.saveToFile(capture+".compact.png")){r.fail("compact gallery capture");return;}
                        r.phase=66;
                    })){r.fail("compact capture start");return;}
                    return;
                }
                r.phase=66;return;
            }
            if(r.phase===66){
                panel.implicitWidth=1100;panel.implicitHeight=820;
                r.phase=67;return;
            }
            if(r.phase===67){
                if(explorer.compactLayout)return;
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
                explorer.selectedPath="";explorer.selectedDirectory=null;explorer.folderClick=null;
                ordinary.currentDir=ordinary.homeDir+"/Music/Album";
                if(!ordinary.refreshBrowse()){r.fail("real file type listing");return;}
                r.phase=101;return;
            }
            if(r.phase===101){
                const audio=r.tile("first.wav");
                if(!audio||!audio.visible)return;
                if(!r.click(audio)){r.fail("real WAV selection");return;}
                r.phase=102;return;
            }
            if(r.phase===102){
                const value=r.find(explorer,"shelfEntryTypeValue");
                if(!value||value.text!=="WAV // CD"){r.fail("real WAV type "+value?.text);return;}
                const unknown={kind:"f",name:"raw.unknown",mime:"application/octet-stream"};
                if(explorer.formatLabel(unknown)!=="UNKNOWN // FILE CARRIER"
                        || explorer.formatLabel({kind:"f",name:"Info.txt",mime:"text/plain"})!=="TXT // DOCUMENT"
                        || explorer.formatLabel({kind:"l",name:"alias"})!=="SYMBOLIC LINK"){r.fail("passive type fallback");return;}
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
                console.warn("SHELF_MEDIA_MEASURE_PASS real immediate counts, compact/wide physical parent/name/size, Details actual types, scroll while selected, refresh, deliberate allocation, close canceled");
                Qt.callLater(()=>Qt.quit());
            }
        }
    }
}
