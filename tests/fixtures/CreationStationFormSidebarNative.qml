import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/tesseract" as Spatial

ShellRoot {
    id:h
    property int step:0
    property int ticks:0
    property var pinnedPane:null
    property real savedY:0
    property var observedMouse:null
    readonly property string target:"sidebar-24"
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
    function find(item,name){
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children||[]){const r=find(child,name);if(r)return r;}
        return null;
    }
    function trackMouse(item){
        if(!item)return null;
        if(item.pressed!==undefined && item.containsMouse!==undefined)return item;
        for(const child of item.children||[]){const found=trackMouse(child);if(found)return found;}
        return null;
    }
    function require(ok,label){if(!ok){console.error("FORM_SIDEBAR_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(item){return !!item&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function layout(s,tag) {
        const arrangement=find(s,"creationStationCanvasArrangement");
        const side=find(s,"creationStationCanvasFormSidebar"),editor=find(s,"creationStationCanvasEditorWorkspace");
        const pane=find(side,"creationStationFormArchivePane");
        const list=find(pane,"creationStationFormCatalogList"),bar=find(pane,"creationStationFormCatalogScrollbar");
        if(!arrangement||!side||!editor||!list||!bar)return false;
        const sideRight=side.mapToItem(arrangement,side.width,0).x;
        const editLeft=editor.mapToItem(arrangement,0,0).x;
        const listRight=list.mapToItem(pane,list.width,0).x,barLeft=bar.mapToItem(pane,0,0).x;
        const listTop=list.mapToItem(pane,0,0).y,barTop=bar.mapToItem(pane,0,0).y;
        const actions=find(pane,"creationStationFormCatalogActions");
        const buttons=["Blank","Combine","DiscardLoad","Load"].map(id=>find(actions,"creationStationForm"+id));
        const catalog=find(pane,"creationStationFormCatalogSection");
        const name=find(pane,"creationStationFormName"),save=find(pane,"creationStationFormSave");
        const nameRow=find(pane,"creationStationFormNameRow"),status=find(pane,"creationStationFormStatus");
        const inside=item=>item&&item.mapToItem(catalog,0,0).x>=catalog.leftInset-.5
            &&item.mapToItem(catalog,item.width,item.height).x<=catalog.width-catalog.rightInset+.5
            &&item.mapToItem(catalog,0,0).y>=catalog.topInset-.5
            &&item.mapToItem(catalog,item.width,item.height).y<=catalog.height-catalog.bottomInset+.5;
        const nameFit=catalog&&nameRow&&inside(name)&&inside(save)&&inside(status)
            &&name.width>=80&&name.height>=20&&nameRow.mapToItem(catalog,0,nameRow.height).y<=list.mapToItem(catalog,0,0).y-2.5
            &&!find(pane,"creationStationFormCatalogTools")&&!find(pane,"creationStationFormToolsScrollbar");
        const actionFit=catalog&&actions&&actions.columns===2&&actions.spacing===3&&actions.height===43
            &&Math.abs(actions.mapToItem(catalog,0,actions.height).y-status.mapToItem(catalog,0,0).y+2)<.5
            &&actions.mapToItem(catalog,0,0).y>=list.mapToItem(catalog,0,list.height).y+1.5
            &&buttons.every(b=>b&&b.height===20&&b.labelPixelSize>=8&&b.labelPixelSize<=10
                &&b.labelItem.width>=b.labelItem.contentWidth-.5&&!b.labelItem.truncated
                &&b.mapToItem(catalog,0,0).x>=catalog.leftInset-.5
                &&b.mapToItem(catalog,b.width,b.height).x<=catalog.width-catalog.rightInset+.5
                &&b.mapToItem(catalog,b.width,b.height).y<=catalog.height-catalog.bottomInset+.5
                &&Math.abs(b.width-(actions.width-3)/2)<.5
                &&b.mapToItem(actions,0,0).x>=-.5&&b.mapToItem(actions,b.width,b.height).x<=actions.width+.5);
        console.info("FORM_CATALOG_BUTTON_PARITY",tag,actionFit,actions?.width,buttons.map(b=>[b?.label,b?.labelItem.width,b?.labelItem.contentWidth,b?.labelItem.truncated]));
        console.info("FORM_SIDEBAR_LAYOUT",tag,arrangement.width,side.width,editor.width,editLeft-sideRight,listRight,barLeft,list.contentHeight,list.height,listTop,barTop,nameFit,name?.width,name?.height);
        return actionFit&&pane.sidebar&&side.width>=190&&editor.width>=570&&editLeft-sideRight>=9.5
            &&list.width>0&&list.height>=60&&bar.scrollable&&barLeft-listRight>=2.5
            &&Math.abs(barTop-listTop)<.5&&Math.abs(bar.height-list.height)<.5&&nameFit
            &&find(editor,"creationStationCanvasPreviewArea")?.width>0;
    }
    Timer {
        repeat:true;running:true;interval:260
        onTriggered:{
            if(++h.ticks>120){h.require(false,"timeout "+h.step);return;}
            if(!creation.geometryRecovered||!creation.screen)return;
            if(h.step===0){creation.menuOpen=true;creation.requestSizeTick(0);h.step=1;return;}
            const s=h.find(creation.contentItem,"creationStationWidgetFrame"),reader=s?.archiveOwner;
            if(!s||!reader||reader.busy||s.catalogReadState==="loading")return;
            const c=s.canvasDraftLoader.item,side=h.find(s,"creationStationCanvasFormSidebar");
            const pane=h.find(side,"creationStationFormArchivePane"),list=h.find(pane,"creationStationFormCatalogList");
            switch(h.step){
            case 1:
                if(!h.require(reader.snapshot.forms.length===26&&h.click(h.find(s,"creationStationMode_surface")),"real 26-Form catalog / enter Canvas"))return;
                h.step++;return;
            case 2: {
                if(!pane)return;
                if(!h.require(h.layout(s,"compact"),"compact left list and editor reserved gutters"))return;
                const bar=h.find(pane,"creationStationFormCatalogScrollbar");
                console.info("FORM_BAR_TRACK",bar.visible,bar.width,bar.height,bar.trackLength,bar.activeHandleExtent(),list.contentY,bar.contentStart);
                if(!h.require(bar.visible&&bar.trackLength>bar.activeHandleExtent(),"usable physical track travel"))return;
                h.observedMouse=h.trackMouse(bar);
                if(!h.require(!!h.observedMouse,"actual shared track MouseArea"))return;
                const px=bar.width/2,py=bar.height-4;
                pointer.mouseMove(bar,px,py,0,Qt.NoButton,Qt.NoModifier);
                if(!h.require(pointer.mousePress(bar,px,py,Qt.LeftButton,Qt.NoModifier,0),"real shared track pointer press"))return;
                console.info("FORM_BAR_HIT",h.observedMouse.pressed,h.observedMouse.containsMouse,list.contentY,bar.mapToItem(pane,0,0));
                if(!h.require(h.observedMouse.pressed,"actual track receives native press"))return;
                pointer.mouseRelease(bar,px,py,Qt.LeftButton,Qt.NoModifier,0);
                h.step++;return;
            }
            case 3: {
                console.info("FORM_BAR_SCROLL",list.contentY,list.contentHeight,list.height);
                if(!h.require(list.contentY>0,"actual compact scroll advanced"))return;
                const row=h.find(pane,"creationStationFormEntry_"+h.target);
                if(!row)return;
                if(!h.require(list.contentY>0&&h.click(row)&&s.formCatalogSelectedId===h.target,"scroll and exact catalog selection"))return;
                h.pinnedPane=pane;h.savedY=list.contentY;
                h.step++;return;
            }
            case 4:
                if(!h.require(h.click(h.find(s,"creationStationCanvasMode_layers")),"Positive pointer"))return;
                h.step++;return;
            case 5:
                if(!h.require(pane===h.pinnedPane&&s.formCatalogSelectedId===h.target&&Math.abs(list.contentY-h.savedY)<1
                    &&h.click(h.find(s,"creationStationCanvasMode_holes")),"Positive preserves live list/scroll, Negative pointer"))return;
                h.step++;return;
            case 6:
                if(!h.require(pane===h.pinnedPane&&s.formCatalogSelectedId===h.target&&Math.abs(list.contentY-h.savedY)<1
                    &&h.click(h.find(s,"creationStationCanvasMode_format")),"Negative preserves list/scroll, Format pointer"))return;
                h.step++;return;
            case 7:
                if(!h.require(pane===h.pinnedPane&&s.formCatalogSelectedId===h.target&&Math.abs(list.contentY-h.savedY)<1
                    &&c.formSourceRef?.id===h.target,"direct load retained across Canvas modes"))return;
                h.step++;return;
            case 8:
                if(!h.require(c.formSourceRef?.id===h.target&&c.shapes.length===2&&!c.formDirty
                    &&h.click(h.find(s,"creationStationCanvasMode_shape")),"loaded exact owner, return Shape"))return;
                h.step++;return;
            case 9:
                if(!h.require(pane===h.pinnedPane&&s.formCatalogSelectedId===h.target
                    &&h.click(h.find(pane,"creationStationFormCombine"))&&h.click(h.find(pane,"creationStationFormEntry_"+h.target)),"actual Shape left catalog Combine arm and row"))return;
                h.step++;return;
            case 10:
                if(!h.require(c.shapes.length===4&&c.formDirty&&!h.find(pane,"creationStationFormLoad").available
                    &&h.find(pane,"creationStationFormDiscardLoad").available
                    &&h.find(pane,"creationStationFormBlank").label==="Discard & New"&&h.layout(s,"compact-dirty"),"combine and explicit dirty refusal"))return;
                creation.requestSizeTick(100);h.step++;return;
            case 11:
                if(!h.require(h.layout(s,"large")&&pane===h.pinnedPane&&s.formCatalogSelectedId===h.target,
                    "large reserved layout and same selection"))return;
                if(h.require(h.click(h.find(s,"creationStationMode_saved")),"Library pointer"))h.step++;
                return;
            case 12:
                if(h.require(h.click(h.find(s,"creationStationLibraryMode_archive")),"Archive pointer"))h.step++;
                return;
            case 13:
                if(h.require(h.click(h.find(s,"creationStationArchiveKind_forms")),"Archive Forms pointer"))h.step++;
                return;
            case 14:{
                const archive=h.find(s,"creationStationFormArchivePane");
                if(!h.require(archive&&archive.selectedEntry.id===h.target&&!archive.sidebar,"same exact selection in Archive"))return;
                if(!h.require(h.click(h.find(archive,"creationStationFormDiscardLoad")),"actual shared Discard & Load pointer"))return;
                h.step++;return;
            }
            case 15:{
                const archive=h.find(s,"creationStationFormArchivePane");
                if(!h.require(c.shapes.length===2&&!c.formDirty&&c.formSourceRef?.id===h.target
                    &&h.click(h.find(archive,"creationStationFormBlank")),"actual exact discard load then New Blank pointer"))return;
                h.step++;return;
            }
            case 16:{
                if(!h.require(c.shapes.length===1&&!c.formSourceRef,"new blank action remains functional"))return;
                if(!h.require(h.click(h.find(s,"creationStationMode_surface")),"return to Canvas for compact named Save"))return;
                creation.requestSizeTick(0);h.step++;return;
            }
            case 17:{
                const input=h.find(pane,"creationStationFormName");
                if(!h.require(h.layout(s,"compact-save")&&h.click(input),"compact header name actual pointer"))return;
                input.text="Compact Catalog Form";input.textEdited();
                if(!h.require(pane.title==="Compact Catalog Form"&&h.click(h.find(pane,"creationStationFormSave")),"compact header actual named Save"))return;
                h.step++;return;
            }
            case 18:{
                if(!h.require(reader.snapshot.forms.length===27&&c.formSourceName==="Compact Catalog Form"&&!!c.formSourceRef&&!c.formDirty,"compact named Save persisted through existing owner"))return;
                console.info("FORM_SIDEBAR_NATIVE_PASS compact=1 large=1 mode_switches=4 actual_scroll=1 load=1 combine=1 shared_archive_selection=1");
                Qt.quit();return;
            }
            }
        }
    }
}
