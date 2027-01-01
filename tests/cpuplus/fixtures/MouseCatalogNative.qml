import QtQuick
import Quickshell
import qs.services.input
import "widgets/cpuplus"

ShellRoot {
    id: root
    property bool wide:false
    property bool savedOnce:false
    property bool closedOnce:false
    property string last:""
    FloatingWindow {
        id: window
        visible:true
        title:"CPU-MOUSE-CATALOG-NATIVE"
        implicitWidth:1050
        implicitHeight:700
        Rectangle {
            id: scene
            anchors.fill:parent
            color:"#160c20"
            CpuPlusSettingsMouseScrollPane {
                id:left
                x:8;y:8;width:340;height:scene.height-16
                area:"factor"
                buttonControlsOpen:middle.buttonControlsOpen
                cursorControlsOpen:middle.cursorControlsOpen
            }
            CpuPlusSettingsMouseScrollPane {
                id:middle
                x:356;y:8;width:root.wide?300:186;height:scene.height-16
                area:"devices"
                buttonsControlHost:left.buttonControlsHost
                buttonsProfileHost:right.buttonControlsHost
                buttonsProfileActionsHost:right.buttonActionsHost
            }
            CpuPlusSettingsMouseScrollPane {
                id:right
                x:middle.x+middle.width+8;y:8;width:scene.width-x-8;height:scene.height-16
                area:"apply"
                buttonControlsOpen:middle.buttonControlsOpen
                cursorControlsOpen:middle.cursorControlsOpen
            }
        }
    }
    function find(item,name) {
        if(item.objectName===name&&item.visible)return item;
        for(const child of (item.children||[])){
            const result=find(child,name);if(result)return result;
        }
        return null;
    }
    function point(name) {
        const item=find(scene,name);
        if(!item||!item.visible||item.width<=0||item.height<=0)return null;
        const p=item.mapToItem(scene,item.width/2,item.height/2);
        return {x:p.x,y:p.y,w:item.width,h:item.height};
    }
    Timer {
        interval:120;repeat:true;running:true
        onTriggered:{
            const owner=middle.buttonOwner;
            if(owner&&owner.savedProfile)root.savedOnce=true;
            if(root.savedOnce&&!middle.buttonControlsOpen){root.closedOnce=true;root.wide=true;}
            const state={wide:root.wide,open:middle.buttonControlsOpen,
                group:owner?.groupKey??"",endpoint:owner?.endpointId??"",
                store:owner?.storeState??"",query:owner?.queryState??"",slot:owner?.selectedSlot??-1,learning:owner?.learning??false,
                candidate:owner?.candidate??null,rows:owner?.rows??[],dirty:owner?.dirty??false,
                saved:owner?.savedProfile??false,message:owner?.message??"",
                controls:point("cpuMouseButtonControls"),catalog:point("cpuMouseButtonCatalog"),
                profile:point("cpuMouseButtonProfile"),footer:point("cpuMouseButtonProfileFooter"),scroll:point("mouseScrollFactorSlider"),
                left:[left.x,left.x+left.width],middle:[middle.x,middle.x+middle.width],
                right:[right.x,right.x+right.width],bottom:right.y+right.height,targets:{}};
            for(const name of ["cpuMouseButtonsOpen","cpuMouseGroup_fixture","cpuMouseEndpoint_fixture:mouse",
                "cpuMouseSlot_1","cpuMouseButtonLearn","cpuMouseButtonCapture","cpuMouseButtonAccept",
                "cpuMouseButtonAction","cpuMouseButtonSave","cpuMouseButtonBack","cpuPlusMouseFilterFooter"])
                state.targets[name]=point(name);
            const raw=JSON.stringify(state);
            if(raw!==root.last){root.last=raw;console.log("MOUSE_CATALOG_STATE "+raw);}
        }
    }
}
