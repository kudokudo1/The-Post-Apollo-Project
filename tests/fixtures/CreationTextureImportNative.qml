import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:root
    property int phase:0
    property int ticks:0
    property string method:"build"
    property string original:""
    property string imported:""
    property bool captureDone:false
    TestEvent {id:pointer}
    CreationStationTextureDraft {id:draft}
    CreationStationCanvasDraft {id:canvas}
    Window {
        id:window
        visible:true;width:980;height:430
        CreationStationTexturePane {
            id:pane;anchors.fill:parent;draft:draft;canvasDraft:canvas
            modes:[{id:"build",label:"Build"},{id:"draw",label:"Draw"},{id:"generate",label:"Generate"},{id:"info",label:"Info"}]
            selectedModeId:root.method;onModeRequested:id=>root.method=id
        }
    }
    function find(item,name){
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children||[]){const found=find(child,name);if(found)return found;}
        return null;
    }
    function check(ok,label){if(!ok){console.error("TEXTURE_IMPORT_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(name){const item=find(pane,name);return !!item&&item.visible&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    Timer {
        interval:180;repeat:true;running:true
        onTriggered:{
            if(++root.ticks>120){root.check(false,"timeout");return;}
            const panel=root.find(pane,"creationStationTextureImportPanel");
            if(!panel)return;
            const preview=root.find(pane,"creationStationImportedTexturePreview");
            switch(root.phase){
            case 0:
                root.original=JSON.stringify(draft.recipe);
                const build=root.find(pane,"creationStationTextureBuild");
                const catalog=root.find(pane,"creationStationMaterialCatalog");
                if(!root.check(!!build&&!!catalog&&catalog.verticalCatalog&&panel.x>build.x+build.width
                    && !root.find(pane,"creationStationTextureMode_import"),"right panel distinct; existing left catalog"))return;
                if(!root.check(root.click("creationStationTextureImportChoose"),"real Import pointer"))return;
                root.phase++;break;
            case 1:
                if(panel.picking||preview.status===Image.Loading)return;
                if(!root.check(!!draft.importedTexture&&preview.status===Image.Ready&&draft.importedTexture.source.sha256===Quickshell.env("PA_TEXTURE_EXPECTED_SHA")
                    &&draft.importedTexture.source.width===200&&draft.importedTexture.preview.width===200
                    &&JSON.stringify(draft.recipe)===root.original,"actual GTK decoded exact source; no recipe mutation"))return;
                root.imported=JSON.stringify(draft.importedTexture);
                if(!root.check(preview.grabToImage(result=>{root.captureDone=result.saveToFile(Quickshell.env("PA_TEXTURE_IMPORT_CAPTURE")+"/texture.png")}),"capture actual texture image"))return;
                root.phase++;break;
            case 2:
                if(!root.captureDone)return;
                if(!root.check(root.click("creationStationTextureImportType_3d")&&draft.importType==="3d"
                    &&!root.find(pane,"creationStationTextureImportChoose").enabled&&!panel.chooseTexture()
                    &&JSON.stringify(draft.importedTexture)===root.imported,"3D distinctly unavailable; 2D retained"))return;
                if(!root.check(root.click("creationStationTextureImportType_2d")&&root.click("creationStationTextureMode_draw")
                    &&root.method==="draw"&&panel.visible&&JSON.stringify(draft.recipe)===root.original,"right panel retained across method"))return;
                root.phase++;break;
            case 3:
                if(!root.check(root.click("creationStationTextureMode_build")&&root.click("creationStationTextureImportChoose"),"second actual choose invalid"))return;
                root.phase++;break;
            case 4:
                if(panel.picking)return;
                if(!root.check(draft.importNotice==="INVALID TEXTURE // KEPT"&&JSON.stringify(draft.importedTexture)===root.imported
                    &&JSON.stringify(draft.recipe)===root.original,"invalid import preserves prior receipt and recipe"))return;
                window.width=860;window.height=430;root.phase++;break;
            case 5:
                const mediumCatalog=root.find(pane,"creationStationMaterialCatalog");
                if(!root.check(mediumCatalog.verticalCatalog&&root.click("creationStationTexturePreset_honeycomb")&&draft.selectedPresetId==="honeycomb", "860 keeps actual left catalog and late preset pointer"))return;
                draft.loadPreset("plastic");root.original=JSON.stringify(draft.recipe);
                window.width=620;window.height=145;root.phase++;break;
            case 6:
                const scroll=root.find(pane,"creationStationTextureImportScroll");
                const scrollbar=root.find(pane,"creationStationTextureImportScrollbar");
                const narrowBuild=root.find(pane,"creationStationTextureBuild");
                if(!root.check(!!scroll&&scroll.contentHeight>scroll.height&&scrollbar.visible&&panel.x>=narrowBuild.x+narrowBuild.width+7.9,
                    "compact independent import scroll gutter"))return;
                window.width=980;window.height=430;root.phase++;break;
            case 7:
                if(!root.check(root.click("creationStationTextureImportClear")&&draft.importedTexture===null&&JSON.stringify(draft.recipe)===root.original,"explicit Clear, no procedural recipe mutation"))return;
                console.info("CREATION_TEXTURE_IMPORT_NATIVE_PASS");Qt.callLater(()=>Qt.exit(0));break;
            }
        }
    }
}
