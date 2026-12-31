import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/tesseract" as Spatial

ShellRoot {
    id:h
    readonly property bool reopen:Quickshell.env("PA_MATERIAL_MODE")==="reopen"
    readonly property string title:"Weathered Copper"
    property int step:0
    property int ticks:0
    property bool capturing:false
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
    function require(ok,label){if(!ok){console.error("MATERIAL_ARCHIVE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(item){return !!item&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function capture(item,name){
        capturing=true;
        if(!item.grabToImage(img=>{
            if(!h.require(img.saveToFile(Quickshell.env("PA_MATERIAL_OUT")+"/"+name+".png"),"render "+name))return;
            h.capturing=false;h.step++;
        }))h.require(false,"capture "+name);
    }
    Timer {
        repeat:true;running:true;interval:260
        onTriggered:{
            if(++h.ticks>140){h.require(false,"timeout "+h.step);return;}
            if(h.capturing||!creation.geometryRecovered||!creation.screen)return;
            if(h.step===0){creation.menuOpen=true;creation.requestSizeTick(100);h.step=1;return;}
            const s=h.find(creation.contentItem,"creationStationWidgetFrame"),reader=s?.archiveOwner;
            if(!s||!reader||reader.busy||s.catalogReadState==="loading")return;
            const d=s.textureDraftLoader.item, catalog=h.find(s,"creationStationMaterialCatalog");
            if(!d)return;
            switch(h.step){
            case 1:
                if(h.require(h.click(h.find(s,"creationStationMode_textures")),"Magick pointer"))h.step++;
                return;
            case 2:
                if(h.require(h.click(h.find(s,"creationStationMagickMode_textures")),"Textures pointer"))h.step++;
                return;
            case 3:
                if(!catalog)return;
                if(h.reopen){
                    if(!h.require(reader.snapshot.assets["authoring-material"].length===1&&!d.materialDirty,"fresh catalog and clean draft"))return;
                    const row=reader.snapshot.assets["authoring-material"][0];
                    if(h.require(h.click(h.find(catalog,"creationStationMaterialEntry_"+row.id)),"choose saved Material"))h.step=10;
                }else{
                    if(!h.require(d.loadFactoryMaterial("copper")&&d.setParameter("oxidation",537)&&d.setParameter("pixelArt",true)&&d.addLayer()&&d.setPattern("aluminum")&&d.chooseTint("dark")&&d.setTintMode("linked")&&d.setTintParameter("brightness",12)&&d.setTintParameter("variation",8),"typed copper and linked alloy draft"))return;
                    h.step++;
                }
                return;
            case 4:
                h.capture(h.find(s,"creationStationTextureSpecimen"),"saved-material");return;
            case 5:{
                const input=h.find(catalog,"creationStationMaterialName");
                if(!h.require(h.click(input),"actual name pointer"))return;
                input.text=h.title;input.textEdited();
                if(h.require(d.materialName===h.title&&h.click(h.find(catalog,"creationStationMaterialSave")),"actual SD Save pointer"))h.step++;
                return;
            }
            case 6:
                if(!h.require(!d.materialDirty&&d.materialSourceRef?.revision===1
                    &&reader.snapshot.assets["authoring-material"][0].name===h.title&&h.find(catalog,"creationStationMaterialSave").saved&&h.find(catalog,"creationStationMaterialSave").cardRotation===180,"owner readback "+reader.notice))return;
                console.info("MATERIAL_ARCHIVE_SAVE_PASS");Qt.quit();return;
            case 10:
                if(h.require(d.materialSourceRef?.revision===1,"single row pointer cold Load"))h.step++;
                return;
            case 11:
                if(!h.require(d.materialSourceRef?.revision===1&&!d.materialDirty&&d.pattern==="aluminum"&&d.selectedTint?.mode==="linked"&&d.selectedTint?.swatchId==="dark"&&d.selectedTint.brightness===12&&d.selectedTint.variation===8&&d.recipe.layers[0].oxidation===537&&d.recipe.layers[0].pixelArt&&h.find(catalog,"creationStationMaterialSave").saved,"exact reopened recipe and saved receipt"))return;
                h.capture(h.find(s,"creationStationTextureSpecimen"),"reopened-material");return;
            case 12:
                if(!h.require(d.selectLayer("layer-1")&&d.setParameter("oxidation",805)&&!h.find(catalog,"creationStationMaterialSave").saved&&h.click(h.find(catalog,"creationStationMaterialSave")),"revision actual Save"))return;
                h.step++;return;
            case 13:
                if(!h.require(d.materialSourceRef?.revision===2&&!d.materialDirty&&reader.snapshot.assets["authoring-material"].length===1,"same identity revision"))return;
                console.info("MATERIAL_ARCHIVE_REOPEN_PASS");Qt.quit();return;
            }
        }
    }
}
