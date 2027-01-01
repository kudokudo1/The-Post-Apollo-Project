import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/tesseract" as Spatial
ShellRoot {
    id:h
    property int phase:0
    property int ticks:0
    property int routeCount:0
    property int unrelatedCount:0
    property string exactSettingsId:""
    Spatial.WidgetGeometryStore{id:store}
    // Real mounted launcher adapter; shell callback uses same actual owner
    // method as shell.qml. No service mutation or external app execution.
    QtObject {
        id:bindings
        property var output:Quickshell.screens[0]
        property var geometryStore:store
        property var registry:null
        property string earlyMode:""
        property var telemetry:null
        property var nameplates:null
        property var fan:null
        property bool relationshipActive:false
        property bool relationshipSelected:false
        property bool captureActive:false
        function openSystemSettings(){h.routeCount++;return cpu.openSettings();}
        function opening(a,b,c,d){}
        function killWork(a,b,c,d){}
        function work(a,b,c,d){}
    }
    AppControlShellMount{id:app;shellBindings:bindings;menuOpen:true}
    CpuPlusW{id:cpu;screen:Quickshell.screens[0];systemTelemetry:null;fanControl:null;appControlWindow:app;geometryStore:store}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const a=find(c,n);if(a)return a;}return null;}
    function check(ok,why){if(!ok){console.error("SETTINGS_ROUTE_FAIL",phase,why);Qt.exit(1);}return ok;}
    Timer{id:step;interval:300;repeat:true;running:true;onTriggered:{
        if(++h.ticks>100){h.check(false,"timeout");return;}
        if(h.phase===0) {
            const search=h.find(app.contentItem,"appControlSearchInput");if(!search)return;
            search.text="PA Settings Fixture";
            h.phase++;return;
        }
        if(h.phase===1){
            const row=app.selectedResult();
            if(!row||String(row.id||"").toLowerCase().replace(/\\.desktop$/,"")!=="org.gnome.settings"){
                if(app.resultCount()>0)app.selectedResultIndex=0;return;
            }
            h.exactSettingsId=row.id;
            const launch=h.find(app.contentItem,"appControlLaunchAction");if(!launch||!launch.available)return;
            const stars=launch.interactionItem.children.filter(item=>item.actionIndex===0&&item.actionFavorite!==undefined);
            if(!h.check(stars.length===1,"one exact independent Launch favorite overlay"))return;
            const star=stars[0];if(!star.actionAvailable)return;
            const prior=app.isDetailActionFavorite(0);
            if(!h.check(pointer.mouseClick(star,star.width/2,star.height/2,Qt.LeftButton,Qt.NoModifier,0)
                &&app.isDetailActionFavorite(0)!==prior&&app.menuOpen&&h.routeCount===0&&h.unrelatedCount===0,
                "actual independent Launch favorite pointer toggles without launch"))return;
            if(!h.check(pointer.mouseClick(star,star.width/2,star.height/2,Qt.LeftButton,Qt.NoModifier,0)
                &&app.isDetailActionFavorite(0)===prior&&h.routeCount===0&&app.menuOpen,
                "actual favorite pointer restores original isolated key"))return;
            if(!h.check(pointer.mouseClick(launch,launch.width/2,launch.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual Launch click"))return;
            h.phase++;return;
        }
        if(h.phase===2){
            if(!h.check(h.routeCount===1&&cpu.menuOpen&&cpu.selectedModeIndex===6&&!app.menuOpen,"real CPU++ SETTINGS selected once, App Control closed"))return;
            // Preserve previously selected Settings subpage on repeat.
            cpu.selectSettingsSubMode("TIME");cpu.close();app.menuOpen=true;
            app.launchApplication({id:"unrelated.settings",name:"Settings",command:"fixture",execute:()=>h.unrelatedCount++});
            if(!h.check(h.routeCount===1&&h.unrelatedCount===1&&!cpu.menuOpen,"other Settings label uses ordinary launcher"))return;
            app.menuOpen=true;
            app.launchApplication({id:"org.gnome.Settings.desktop",name:"Settings",command:"fixture",execute:()=>h.unrelatedCount++});
            if(!h.check(h.routeCount===2&&h.unrelatedCount===1&&cpu.menuOpen&&cpu.settingsSubMode==="TIME","exact desktop suffix, normal owner preserves subpage"))return;
            cpu.close();app.menuOpen=true;
            if(!h.check(app.acceptEarlyApplicationIntent({mode:"APPS",query:"PA Settings Fixture",desktopId:h.exactSettingsId,activate:false})
                &&app.selectedResult()?.id===h.exactSettingsId&&h.routeCount===2,"actual exact early preview selection does not launch"))return;
            if(!h.check(!app.acceptEarlyApplicationIntent({mode:"APPS",query:"PA Settings Fixture",desktopId:"org.fixture.absent",activate:true})
                &&app.menuOpen&&h.routeCount===2,"stale early identity cannot launch"))return;
            if(!h.check(app.acceptEarlyApplicationIntent({mode:"APPS",query:"PA Settings Fixture",desktopId:h.exactSettingsId,activate:true})
                &&h.routeCount===3&&cpu.menuOpen&&cpu.selectedModeIndex===6&&!app.menuOpen,"early explicit launch uses real CPU++ owner route once"))return;
            step.stop();console.info("APP_CONTROL_SETTINGS_ROUTE_PASS");Qt.quit();
        }
    }}
}
