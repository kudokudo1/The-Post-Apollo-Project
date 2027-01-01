import QtQuick
import QtTest
import "../../../widgets"
import "../../../components/DaggerGlyph.js" as DaggerGlyph
import "../../../components" as Components

TestCase {
    id: test
    name: "ShelfOutletKey"
    width: 1100
    height: 820
    visible: true
    when:windowShown

    readonly property var folder: ({id:"folder",name:"Album",path:"/fixture/Album",kind:"d",isDir:true,mime:"inode/directory",permissions:"drwx------",identity:["276","101"],modifiedExact:"2020-01-01T00:00:00",_fileRecord:true})
    readonly property var unknown: ({id:"unknown",name:"Frozen.ZZZ",path:"/fixture/Frozen.ZZZ",kind:"f",mime:"application/octet-stream",permissions:"-rw-------",sizeBytes:0,identity:["276","101"],modifiedExact:"2020-01-01T00:00:00",_fileRecord:true})
    readonly property var script: ({id:"script",name:"Launcher",path:"/fixture/Launcher",kind:"f",mime:"application/octet-stream",permissions:"-rwx------",sizeBytes:13,identity:["276","101"],modifiedExact:"2020-01-01T00:00:00",_fileRecord:true})
    readonly property var aliasRow: ({id:"alias",name:"Shortcut",path:"/fixture/Shortcut",kind:"l",mime:"inode/symlink",permissions:"lrwxrwxrwx",sizeBytes:10,identity:["276","101"],modifiedExact:"2020-01-01T00:00:00",_fileRecord:true})
    QtObject {
        id: provider
        property string browseRowsDirectory:"/fixture"
        property string currentDir:browseRowsDirectory
        property string homeDir:"/fixture"
        property bool scanLoading:false
        property string scanError:""
        property var entries:[test.folder,test.unknown,test.script,test.aliasRow]
        function parentPath(p) {return "/";}
        function humanBytes(n) {return n+" B";}
        function modifiedText(row) {return "";}
        function enterDirectory(row) { currentDir=row.path; browseRowsDirectory=row.path; return true; }
        function openEntry(row) {return false;}
        function refreshBrowse() {}
    }
    CredenzaExplorerLayout {
        id: explorer
        width:520; height:550
        filesView:true; gridMode:false
        fileProvider:provider
        fileOutletAvailable:true
        cassetteAvailable:true
    }
    SignalSpy {id: cassette; target:explorer; signalName:"cassetteRequested"}
    SignalSpy {id: carrier; target:explorer; signalName:"fileOutletRequested"}
    function init() {
        explorer.selectedPath=""; explorer.selectedDirectory=null;
        cassette.clear();
        carrier.clear();
    }
    function test_history_back_data() {return [{tag:"compact",w:520,h:460},{tag:"expanded",w:1000,h:720}];}
    function test_history_back(data) {
        explorer.width=data.w; explorer.height=data.h;
        provider.currentDir="/fixture"; provider.browseRowsDirectory="/fixture";
        explorer.history=[]; explorer.historyIndex=-1;
        wait(40);
        const back=findChild(explorer,"shelfBack");
        const forward=findChild(explorer,"shelfForward");
        verify(back && forward);
        verify(!back.available);
        const backFace=findChild(back,"shelfBackPlasticFace");
        const forwardFace=findChild(forward,"shelfForwardPlasticFace");
        const backInk=findChild(back,"shelfBackPlasticInk");
        const forwardInk=findChild(forward,"shelfForwardPlasticInk");
        verify(backFace && forwardFace && backInk && forwardInk);
        compare(backInk.text,DaggerGlyph.cross);
        compare(backInk.rotation,90);
        compare(forwardInk.rotation,0);
        compare(backInk.color,Components.Colors.red);
        compare(forwardInk.color,Components.Colors.green);
        compare(backFace.plastic,forwardFace.plastic);
        compare(backFace.plasticEdge,forwardFace.plasticEdge);
        compare(backFace.plasticHighlight,forwardFace.plasticHighlight);
        compare(backFace.width,forwardFace.width);
        compare(backFace.height,forwardFace.height);
        compare(back.width,forward.width);
        compare(back.height,forward.height);
        const original=forward.mapToItem(test,forward.width/2,forward.height/2);
        verify(explorer.go(test.folder.path,0));
        tryCompare(back,"available",true);
        const at=back.mapToItem(test,back.width/2,back.height/2);
        mousePress(test,at.x,at.y,Qt.LeftButton);
        verify(backFace.pressed);
        mouseRelease(test,at.x,at.y,Qt.LeftButton);
        compare(provider.currentDir,"/fixture");
        compare(explorer.historyIndex,0);
        verify(!back.available);
        verify(forward.available);
        mouseClick(test,at.x,at.y,Qt.LeftButton);
        compare(explorer.historyIndex,0);
        mouseClick(test,original.x,original.y,Qt.LeftButton);
        compare(explorer.historyIndex,1);
        compare(provider.currentDir,test.folder.path);
        provider.currentDir="/fixture"; provider.browseRowsDirectory="/fixture";
        explorer.history=[]; explorer.historyIndex=-1;
    }
    function test_stable_hit_data() {return [{tag:"compact",w:520,h:460},{tag:"expanded",w:1000,h:720}];}
    function test_stable_hit(data) {
        explorer.width=data.w; explorer.height=data.h;
        wait(30);
        let key=findChild(explorer,"shelfSetOutEject");
        verify(key);
        const first=key.mapToItem(test,key.width/2,key.height/2);
        verify(!key.available);
        const glyph=findChild(key,"mediaDeckEjectArtwork");verify(glyph&&glyph.symbol==="eject");
        verify(explorer.selectRow(explorer.rows.find(r=>r.path===folder.path)));
        wait(30);
        key=findChild(explorer,"shelfSetOutEject");
        compare(key.mapToItem(test,key.width/2,key.height/2),first);
        mouseClick(test,first.x,first.y,Qt.LeftButton);
        compare(cassette.count,1);
        compare(cassette.signalArguments[0][0].path,folder.path);
        for(const row of [unknown,script,aliasRow]) {
            verify(explorer.selectRow(explorer.rows.find(r=>r.path===row.path)));
            key=findChild(explorer,"shelfSetOutEject");
            compare(key.mapToItem(test,key.width/2,key.height/2),first);
            mouseClick(test,first.x,first.y,Qt.LeftButton);
        }
        compare(carrier.count,2);
        compare(carrier.signalArguments[0][0].path,unknown.path);
        compare(carrier.signalArguments[1][0].path,script.path);
    }
}
