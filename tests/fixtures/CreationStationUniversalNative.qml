import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/tesseract" as Spatial

ShellRoot {
    id:h
    property int step:0
    property int ticks:0
    property bool capturing:false
    property real initialWidth:0
    property real initialHeight:0
    TestEvent {id:pointer}
    Spatial.WidgetGeometryStore {id:store}
    Spatial.SpatialWidgetRegistry {id:registry}
    Spatial.SpatialRequestRouter {id:router;registry:registry}
    CreationStationW {
        id:creation
        screen:Quickshell.screens[0]
        geometryStore:store;spatialRouter:router
        Spatial.SpatialWidgetRegistration {registry:registry;owner:creation;widgetId:"creation-station";displayName:"CREATION STATION"}
    }
    function find(item,name) {
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children||[]){const match=find(child,name);if(match)return match;}
        return null;
    }
    function require(ok,label){if(!ok){console.error("UNIVERSAL_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(item,button=Qt.LeftButton){return !!item&&pointer.mouseClick(item,item.width/2,item.height/2,button,Qt.NoModifier,0);}
    function capture(item,name) {
        capturing=true;
        if(!item.grabToImage(img=>{
            if(!require(img.saveToFile(Quickshell.env("PA_UNIVERSAL_OUT")+"/"+name+".png"),"save "+name))return;
            capturing=false;step++;
        }))require(false,"capture "+name);
    }
    Timer {
        repeat:true;running:true;interval:220
        onTriggered: {
            if(++h.ticks>180){h.require(false,"timeout "+h.step);return;}
            if(h.capturing||!creation.geometryRecovered||!creation.screen)return;
            if(h.step===0){creation.menuOpen=true;h.step=1;return;}
            const s=h.find(creation.contentItem,"creationStationWidgetFrame");
            if(!s)return;
            const p=h.find(s,"creationStationUniversalPane");
            const get=name=>h.find(p,"creationStationUniversal"+name);
            const select=name=>h.click(get("Family_"+name));
            switch(h.step) {
            case 1:
                creation.requestSizeTick(100);h.step++;return;
            case 2:
                h.initialWidth=creation.implicitWidth;h.initialHeight=creation.implicitHeight;
                if(h.require(h.click(h.find(s,"creationStationMode_actions")),"enter actual Machine"))h.step++;
                return;
            case 3:
                if(!p||!get("CloseSpecimen"))return;
                const header=h.find(creation.contentItem,"managedHeaderClose"), specimen=get("CloseSpecimen");
                if(!h.require(header&&specimen.width===header.width&&specimen.height===header.height
                        &&specimen.label===header.label&&specimen.label.charCodeAt(0)===0x0f12
                        &&specimen.useStandardActionFace===header.useStandardActionFace
                        &&specimen.washSafePerimeter===header.washSafePerimeter
                        &&specimen.labelPixelSize===header.labelPixelSize
                        &&specimen.labelCenterOffsetY===header.labelCenterOffsetY,
                        "actual managed header CrossCloseButton parity"))return;
                h.capture(header,"header-close-reference");return;
            case 4:
                h.capture(get("CloseSpecimen"),"close-reference");return;
            case 5:
                if(!h.require(h.click(get("CloseSpecimen"))&&p.closeRequests===1&&creation.menuOpen,"close local intent only"))return;
                if(h.require(h.click(get("Dimension_plus"))&&get("CloseSpecimen").width===35,"editable close width via actual control"))h.step++;
                return;
            case 6:
                h.capture(get("CloseSpecimen"),"close-edited");return;
            case 7:
                if(!h.require(h.click(get("Reset"))&&get("CloseSpecimen").width===34,"restore canonical close width"))return;
                if(h.require(select("size"),"select size family"))h.step++;
                return;
            case 8:
                if(!h.require(get("SizeSpecimen").width===34&&get("SizeSpecimen").height===32,"canonical size actual dimensions"))return;
                if(!h.require(h.click(get("SizeSpecimen"))&&p.resizeLevel===2,"cube local resize step"))return;
                if(!h.require(h.click(get("SizeSpecimen"),Qt.RightButton)&&p.resizeLevel===1,"cube reverse local step"))return;
                h.capture(get("Specimen"),"size");return;
            case 9:
                if(h.require(select("help"),"select soul"))h.step++;
                return;
            case 10:
                if(!h.require(get("HelpSpecimen").width===32,"managed chrome soul dimension"))return;
                if(!h.require(h.find(get("HelpSpecimen"),"soulArtwork")?.status===Image.Ready,"actual Soul SVG ready"))return;
                if(!h.require(h.click(get("HelpSpecimen"))&&get("HelpSpecimen").pinned,"actual Soul pin"))return;
                h.capture(get("Specimen"),"help");return;
            case 11:
                if(h.require(select("mode"),"select mode"))h.step++;
                return;
            case 12:
                if(!h.require(h.click(get("ModeSpecimen"))&&p.modeSelected,"actual ModeButton activation"))return;
                h.capture(get("Specimen"),"mode");return;
            case 13:
                if(h.require(select("scrollbar"),"select scrollbar"))h.step++;
                return;
            case 14: {
                const bar=get("ScrollBar"),contents=get("ScrollContents");
                if(!h.require(bar&&bar.scrollable&&bar.barHandleWidth===7&&contents.contentY===0,"actual scrollbar default"))return;
                if(!h.require(pointer.mouseClick(bar,bar.width/2,bar.height-8,Qt.LeftButton,Qt.NoModifier,0),"scrollbar pointer"))return;
                h.step++;return;
            }
            case 15:
                if(!h.require(get("ScrollContents").contentY>0,"real scrollbar changed local viewport"))return;
                if(!h.require(h.click(get("Dimension_plus"))&&get("ScrollBar").barHandleWidth===8,"real handle edit"))return;
                h.capture(get("Specimen"),"scrollbar");return;
            case 16:
                if(!h.require(creation.menuOpen&&creation.implicitWidth===h.initialWidth&&creation.implicitHeight===h.initialHeight,"no owner window mutation"))return;
                if(h.require(h.click(h.find(s,"creationStationMachineMode_action")),"independent Action mode"))h.step++;
                return;
            case 17:
                if(!h.require(!p,"Universal retired outside mode"))return;
                console.info("MACHINE_UNIVERSAL_NATIVE_PASS actual_components=5 pointer_families=5 editable_width=1 reset=1 scroll=1 isolated=1");
                Qt.quit();return;
            }
        }
    }
}
