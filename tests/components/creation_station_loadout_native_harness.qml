import QtQuick
import "../../widgets" as W
import "../../components" as C
import "../../modules" as M
import "../../services/hologram/LoadoutCapture.js" as Loadout

Window {
    id:scene
    width:1340;height:760;visible:true;color:"#16051F"
    property var archiveOwner:null
    property int captures:0
    C.WindowPanelFrame {
        id:liveFrame
        objectName:"loadoutLiveFrame"
        x:10;y:10;width:230;height:120;managed:true
        widgetName:"PRIVATE TEST HEADING OMITTED"
        fillColor:"#123456";borderColor:"#654321";borderWidth:3
        managedHeaderPlasticMaterial:({base:"#112233",edge:"#223344",highlight:"#334455",recess:"#001122"})
    }
    C.ProjectorPanelFrame {
        id:optical;x:250;y:10;width:130;height:100;managed:true
        borderColor:"#1122EE";widgetName:"OPTICAL"
    }
    M.ProjectorDock {id:projector;x:420;y:0;Component.onCompleted:buttonItem.idleBorderColor="#A1B2C3"}
    M.CreationStationDock {id:creationDock;x:500;y:0}
    M.MusicCreationStationDock {id:musicDock;x:580;y:0}
    QtObject {
        id:registry
        property var entries:[{widgetId:"test-actual",owner:liveFrame},
            {widgetId:"test-optical",owner:optical},{widgetId:"not-mounted",owner:null},
            {widgetId:"creation-station",owner:surface}]
    }
    W.CreationStationSurface {
        id:surface
        x:12;y:155;width:1120;height:570;menuOpen:true
        archiveOwner:scene.archiveOwner
        catalogSnapshot:scene.archiveOwner?.snapshot??null
        catalogReadState:catalogSnapshot?"ready":"unavailable"
        loadoutCapture:()=>{
            scene.captures++;
            return Loadout.snapshot(registry,[{id:"projector",owner:projector},{id:"creation-station",owner:creationDock},
                {id:"music-creation-station",owner:musicDock}],C.Colors,C.VisualLanguage);
        }
    }
}
