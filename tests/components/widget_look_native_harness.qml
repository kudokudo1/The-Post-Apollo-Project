import QtQuick
import "../../widgets" as Widgets
import "../../components" as Shared
import "../../services/hologram/WidgetLookPolicy.js" as LookPolicy

Window {
    id: scene
    width:1250;height:760;visible:true;color:"#303030"
    readonly property var canonicalPalette: {
        const p={};for (const role of ["red","orange","yellow","green","omnitrix","cyan","blue",
            "magenta","rose","purple","white","black","dark"])p[role]=String(Shared.Colors[role]).toUpperCase();
        return p;
    }
    function find(item,name) {
        if (!item) return null;
        if (item.objectName===name) return item;
        for (const child of item.children || []) { const v=find(child,name);if(v)return v; }
        return null;
    }
    function captureMatches() {
        const heading=find(referenceManaged,"managedDefaultHeading");
        return LookPolicy.exactOriginal(LookPolicy.captureShared(referenceManaged,heading,Shared.VisualLanguage,canonicalPalette));
    }
    function originalJson() {return JSON.stringify(LookPolicy.original());}
    Widgets.CreationStationSurface {
        objectName:"creationStationWidgetFrame"
        id: workshop;x:30;y:20;width:1160;height:450;
        menuOpen:true
    }
    Shared.WindowPanelFrame {
        id: reference
        objectName:"referenceSharedFrame"
        x:80;y:540;width:220;height:160
    }
    Widgets.CreationStationLookSpecimen {
        id: snapshot
        objectName:"referenceCapturedPreview"
        x:380;y:540;width:220;height:160
        look:LookPolicy.original().sections
        palette:scene.canonicalPalette
    }
    Shared.WindowPanelFrame {
        id:referenceManaged
        objectName:"referenceManagedFrame"
        x:700;y:540;width:440;height:160
        managed:true;widgetName:"REFERENCE"
    }
}
