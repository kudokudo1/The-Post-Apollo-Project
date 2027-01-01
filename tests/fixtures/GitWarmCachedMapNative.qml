import QtQuick
import QtTest
import Quickshell
import "widgets"
import qs.components
ShellRoot {
    id:h
    property var git:host.window
    property var loader:git ? find(git.contentItem,"gitControlMapViewportLoader") : null
    property var map:loader?.item??null
    property bool baseline:Quickshell.env("POST_APOLLO_GIT_WARM_MAP_PREVIEW")==="0"
    property int phase:0
    property int cycles:0
    property double started:0
    property double closedAt:0
    property double openedAt:0
    property double firstFrame:-1
    property double mapFrame:-1
    property var frameSamples:[]
    property var mapSamples:[]
    property string expectedSha:""
    TestEvent{id:pointer}
    LazyWidgetHost{id:host;widgetId:"git";asynchronousFirstOpen:true;component:Component{GitW{screen:Quickshell.screens[0]}}}
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children??[]){const r=find(c,name);if(r)return r;}return null;}
    function check(ok,msg){if(!ok){console.error("GIT_WARM_MAP_FAIL",phase,cycles,msg);Qt.exit(1);}return ok;}
    Connections {
        target:h.git?.contentItem?.Window.window??null
        function onFrameSwapped(){
            if(h.phase!==3||!h.git.visiblePageControlsReady)return;
            if(h.firstFrame<0)h.firstFrame=Date.now()-h.openedAt;
            if(h.mapFrame<0&&h.loader?.visible&&h.map?.viewport.presentationActive&&h.map.cachedViewportReady
                  &&h.map.viewport.rowAt(0)?.sha===h.expectedSha)
                h.mapFrame=Date.now()-h.openedAt;
        }
    }
    Timer{interval:15;repeat:true;running:true;onTriggered:{
        if(h.phase===0){h.started=Date.now();host.open();h.phase=1;return;}
        if(Date.now()-h.started>45000){h.check(false,"timeout");return;}
        if(!h.map||!h.git)return;
        if(h.phase===1){
            if(!h.git.firstLocalDataReady||!h.map.cachedViewportReady||!h.loader.visible||h.map.viewport.readerBusy)return;
            h.expectedSha=h.map.viewport.rowAt(0)?.sha??"";
            if(!h.check(h.expectedSha.length===40&&h.map.viewport.mapState.total>128,"real multi-page cached index"))return;
            host.close();h.closedAt=Date.now();h.phase=2;return;
        }
        if(h.phase===2){
            if(host.menuOpen||h.map.viewport.readerBusy||Date.now()-h.closedAt<160)return;
            const cache=h.map.viewport.mapState.cache;
            if(!h.check(Object.keys(cache).length===(h.baseline?0:1),"only prior top page retained; no hidden side-page rebuild"))return;
            h.firstFrame=-1;h.mapFrame=-1;h.openedAt=Date.now();h.phase=3;host.open();return;
        }
        if(h.phase===3){
            if(h.firstFrame<0||h.mapFrame<0)return;
            const row=h.find(h.map.viewport,"gitMapVisibleRow_0");
            if(!row||!row.visible)return;
            const prior=h.git.selectedGitCommitSha;
            if(!h.check(pointer.mouseClick(row,row.width*.75,row.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual cached row pointer"))return;
            if(!h.check(h.git.selectedGitCommitSha===(prior===h.expectedSha?"":h.expectedSha),"actual selected exact SHA"))return;
            h.frameSamples=h.frameSamples.concat(h.firstFrame);h.mapSamples=h.mapSamples.concat(h.mapFrame);h.cycles++;
            if(h.cycles===6){
                console.info("GIT_WARM_MAP_PASS",JSON.stringify({baseline:h.baseline,controls:h.frameSamples,map:h.mapSamples}));
                Qt.quit();return;
            }
            host.close();h.closedAt=Date.now();h.phase=2;
        }
    }}
}
