import QtQuick
import QtTest
import "../../../widgets"

TestCase {
    id: test
    name: "ShelfOutletKey"
    width: 1100
    height: 820
    visible: true
    when:windowShown

    readonly property var folder: ({id:"folder",name:"Album",path:"/fixture/Album",kind:"d",isDir:true,mime:"inode/directory",permissions:"drwx------",_fileRecord:true})
    readonly property var unknown: ({id:"unknown",name:"Frozen.ZZZ",path:"/fixture/Frozen.ZZZ",kind:"f",mime:"application/octet-stream",permissions:"-rw-------",sizeBytes:0,_fileRecord:true})
    readonly property var script: ({id:"script",name:"Launcher",path:"/fixture/Launcher",kind:"f",mime:"application/octet-stream",permissions:"-rwx------",sizeBytes:13,_fileRecord:true})
    readonly property var aliasRow: ({id:"alias",name:"Shortcut",path:"/fixture/Shortcut",kind:"l",mime:"inode/symlink",permissions:"lrwxrwxrwx",sizeBytes:10,_fileRecord:true})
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
        function enterDirectory(row) {return true;}
        function openEntry(row) {return false;}
        function refreshBrowse() {}
    }
    ShelfExplorerLayout {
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
        explorer.selectedPath="";
        cassette.clear();
        carrier.clear();
    }
    function test_stable_hit_data() {return [{tag:"compact",w:520,h:460},{tag:"expanded",w:1000,h:720}];}
    function test_stable_hit(data) {
        explorer.width=data.w; explorer.height=data.h;
        wait(30);
        let key=findChild(explorer,"shelfSetOutFile");
        verify(key);
        const first=key.mapToItem(test,key.width/2,key.height/2);
        verify(!key.available);
        explorer.selectedPath=folder.path;
        wait(30);
        key=findChild(explorer,"shelfSetOutCassette");
        compare(key.mapToItem(test,key.width/2,key.height/2),first);
        mouseClick(test,first.x,first.y,Qt.LeftButton);
        compare(cassette.count,1);
        compare(cassette.signalArguments[0][0].path,folder.path);
        for(const row of [unknown,script,aliasRow]) {
            explorer.selectedPath=row.path;
            key=findChild(explorer,"shelfSetOutFile");
            compare(key.mapToItem(test,key.width/2,key.height/2),first);
            mouseClick(test,first.x,first.y,Qt.LeftButton);
        }
        compare(carrier.count,2);
        compare(carrier.signalArguments[0][0].path,unknown.path);
        compare(carrier.signalArguments[1][0].path,script.path);
    }
}
