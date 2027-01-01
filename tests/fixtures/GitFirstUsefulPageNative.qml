import QtQuick
import QtTest
import Quickshell
import "widgets"
import qs.components
ShellRoot {
    id: h
    property var git: host.window
    property bool baseline: Quickshell.env("POST_APOLLO_GIT_LOCAL_FIRST") === "0"
    property int phase: 0
    property double started: 0
    property double firstControls: -1
    property double firstData: -1
    property double remoteDone: -1
    property int initialItems: 0
    property double warmStart: 0
    property double warmFrame: -1
    TestEvent {id:pointer}
    LazyWidgetHost {
        id:host
        widgetId:"git"
        asynchronousFirstOpen:true
        component:Component {GitW {screen:Quickshell.screens[0]}}
    }
    function find(item,name) {
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children??[]){const r=find(child,name);if(r)return r;}
        return null;
    }
    function count(item){if(!item)return 0;let n=1;for(const c of item.children??[])n+=count(c);return n;}
    function check(ok,msg){if(!ok){console.error("GIT_FIRST_USEFUL_FAIL",phase,msg);Qt.exit(1);}return ok;}
    function click(item){return item&&item.visible&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    Connections {
        target: h.git?.contentItem?.Window.window ?? null
        function onFrameSwapped(){if(h.phase===5&&h.git.visiblePageControlsReady&&h.warmFrame<0)h.warmFrame=Date.now()-h.warmStart;}
    }
    Timer {
        interval:25;repeat:true;running:true
        onTriggered:{
            if(h.phase===0){h.started=Date.now();host.open();h.phase=1;return;}
            if(Date.now()-h.started>45000){h.check(false,"timeout");return;}
            if(!h.git)return;
            if(h.phase===1){
                if(h.firstControls<0&&h.git.firstOpenControlsFrame){
                    h.firstControls=Date.now()-h.started;
                    const rail=h.find(h.git.contentItem,"gitLocalModeRail");
                    const strip=h.find(h.git.contentItem,"gitRepositoryControlStrip");
                    const factory=h.find(h.git.contentItem,"gitGithubFactoryLoader");
                    if(!h.check(rail?.visible&&rail.width>0&&strip?.visible&&strip.height>0&&factory
                       && (h.baseline?factory.item!==null:factory.item===null),"actual visible Local controls, unrequested factory lifecycle"))return;
                    h.initialItems=h.count(h.git.contentItem);
                }
                if(h.firstData<0&&h.git.firstLocalDataReady)h.firstData=Date.now()-h.started;
                if(h.remoteDone<0&&h.firstData>=0&&!h.git.repositoryCatalogPending)h.remoteDone=Date.now()-h.started;
                if(h.firstControls<0||h.firstData<0||h.remoteDone<0)return;
                if(!h.check(h.baseline||h.firstData+500<h.remoteDone,"candidate local data before delayed remote catalog"))return;
                if(!h.check(h.click(h.find(h.git.contentItem,"gitPageGithub")),"actual GitHub navigation pointer"))return;
                h.phase=2;return;
            }
            if(h.phase===2){
                const factory=h.find(h.git.contentItem,"gitGithubFactoryLoader");
                if(h.git.activePage!=="github"||!factory?.item)return;
                if(!h.check(h.click(h.find(h.git.contentItem,"gitPageLocal")),"actual local navigation pointer"))return;
                h.phase=3;return;
            }
            if(h.phase===3){
                if(h.git.activePage!=="git")return;
                host.close();h.phase=4;return;
            }
            if(h.phase===4){
                if(host.menuOpen)return;
                h.warmStart=Date.now();h.phase=5;host.open();return;
            }
            if(h.phase===5){
                if(h.warmFrame<0||!host.menuOpen)return;
                if(!h.check(h.git.firstLocalDataReady,"warm local data retained"))return;
                console.info("GIT_FIRST_USEFUL_PASS",JSON.stringify({baseline:h.baseline,firstControlsMs:h.firstControls,firstDataMs:h.firstData,remoteDoneMs:h.remoteDone,initialItems:h.initialItems,warmFrameMs:h.warmFrame}));
                Qt.quit();
            }
        }
    }
}
