import QtQuick
import "../../widgets" as Widgets
Window {
    id:root
    width:1120;height:760;visible:true;color:"#16051f"
    property bool studioView:false
    Widgets.CreationStationSurface {
        id:surface
        x:8;y:8;width:root.width-16;height:root.height-16
        menuOpen:!root.studioView;visible:!root.studioView
    }
    Loader {
        anchors.fill:parent;anchors.margins:8
        active:root.studioView
        sourceComponent:Item {
            Widgets.CreationStationAnimationDraft{id:animationDraft}
            Widgets.CreationStationAnimationStudio{
                anchors.fill:parent;draft:animationDraft
            }
        }
    }
}
