import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: root
    TestEvent { id:pointer }
    MediaDeckW {
        id:deck; menuOpen:true; selectedOutput:Quickshell.screens[0]
        panelWidth:480; panelLeftMargin:460; splitHifiPlayers:false
        rightSidePanelOpen:true; anchors.top:true; anchors.left:true
    }
    readonly property var containerRow: ({id:"container",name:"Album.m4a",path:"/fixture/Album.m4a",kind:"f",mime:"audio/m4a",permissions:"-rw-------",sizeBytes:3,_fileRecord:true})
    readonly property var unknownRow: ({id:"unknown",name:"Other.txt",path:"/fixture/Other.txt",kind:"f",mime:"text/plain",permissions:"-rw-------",sizeBytes:3,_fileRecord:true})
    QtObject {
        id:provider
        property string browseRowsDirectory:"/fixture"
        property string currentDir:browseRowsDirectory
        property string homeDir:"/fixture"
        property bool scanLoading:false
        property string scanError:""
        property var entries:[root.containerRow,root.unknownRow]
        function parentPath(p){return "/";}
        function humanBytes(n){return n+" B";}
        function modifiedText(row){return "";}
        function enterDirectory(row){return true;}
        function openEntry(row){return false;}
        function refreshBrowse(){}
    }
    PanelWindow {
        id:shelfPanel
        screen:Quickshell.screens[0]
        anchors.top:true;anchors.right:true
        implicitWidth:800;implicitHeight:700
        visible:root.phase>=4
        CredenzaExplorerLayout {
            id:shelf
            anchors.fill:parent
            filesView:true;gridMode:false;fileProvider:provider
        }
    }
    property int phase:0
    property int attempts:0
    function named(item,name) {
        if (!item) return null;
        if(item.objectName===name)return item;
        for(const child of item.children ?? []){const hit=named(child,name);if(hit)return hit}
        return null;
    }
    function need(ok,why){if(!ok)throw Error(why)}
    Timer {
        interval:250; repeat:true; running:true
        onTriggered:try {
            if(++root.attempts>48)throw Error("timeout");
            const face=root.named(deck.contentItem,"mediaDeckRightPanelChassis");
            const t=root.named(face,"mediaDeckPx7FormatGuideToggle");
            const p=root.named(face,"mediaDeckPx7FormatExamples");
            const l=root.named(face,"mediaDeckPx7FormatGuideList");
            if(root.attempts%8===0)console.info("GUIDE_STATE",root.phase,!!t,t?.visible,!!p,!!l,deck.recorderControlsReady,deck.rightSidePanelCanOpen,deck.rightSidePanelOpen);
            if(!t?.visible||!p||!l||!deck.recorderControlsReady)return;
            switch(root.phase++){
            case 0:
                root.need(!p.visible,"guide cold closed");
                pointer.mouseClick(t,t.width/2,t.height/2,Qt.LeftButton,Qt.NoModifier,0);break;
            case 1:
                root.need(p.visible && l.visible && l.count===28,"actual opened guide + all reference rows "+l.count);
                root.need(l.model.find(row=>row.id==="m4a").tier==="CODEC CHECK REQUIRED","container row");
                root.need(l.model.find(row=>row.id==="midi").tier.includes("NOT RECORDED SOUND"),"MIDI instructions");
                l.positionViewAtIndex(l.count-1,ListView.End);break;
            case 2:
                root.need(l.contentY>0,"guide scrolls to reference rows");
                pointer.mouseClick(t,t.width/2,t.height/2,Qt.LeftButton,Qt.NoModifier,0);break;
            case 3:
                root.need(!p.visible,"guide closes");
                shelf.selectedPath=root.containerRow.path;break;
            case 4:{
                const help=root.named(shelf,"shelfSelectedFormatGuide");
                root.need(help?.visible && help.text.includes("M4A CONTAINER") && help.text.includes("CODEC CHECK REQUIRED"),"selected Shelf container help");
                shelf.selectedPath=root.unknownRow.path;break;
            }
            case 5:{
                const help=root.named(shelf,"shelfSelectedFormatGuide");
                root.need(help && !help.visible,"unrecognized file has no fictitious help");
                console.info("PX7_FORMAT_GUIDE_NATIVE_PASS");Qt.quit();break;
            }
            }
        } catch(e){console.error("PX7_FORMAT_GUIDE_NATIVE_FAIL",e,e.stack);Qt.exit(1)}
    }
}
