import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components"
ShellRoot {
    id:root
    // This isolated authoring fixture supplies explicit synthetic selections
    // after the actual import pointer. The separate common-picker native test
    // exercises the genuine Credenza browser and selection owner.
    QtObject {
        id: fixturePicker
        property var lease:null
        property int count:0
        function ownsGeneralPicker(owner){return !!lease&&lease.owner===owner}
        function cancelGeneralPick(owner,notify=true){
            if(!ownsGeneralPicker(owner))return false;
            const q=lease;lease=null;if(notify)q.canceled();return true;
        }
        function beginGeneralPick(owner,spec,accepted,canceled){
            if(lease||spec.mode!=="file"||!spec.extensions.includes("png"))return false;
            const n=count++,q={owner,accepted,canceled};lease=q;
            const directory=Quickshell.env("PA_CREATION_PICKER_ROOT")||Quickshell.env("HOME");
            const path=directory+"/"+(n===0?"selected.png":"invalid.png");
            const uri="file://"+path.split("/").map(encodeURIComponent).join("/");
            Qt.callLater(()=>{
                if(lease!==q)return;lease=null;
                if(n>=2)q.canceled();else q.accepted([uri]);
            });
            return true;
        }
    }
    Component.onCompleted:CredenzaFilePicker.endpoint=fixturePicker
    property int phase:0
    property int ticks:0
    property string method:"build"
    property string original:""
    property string imported:""
    property bool captureDone:false
    property var persistentCatalog:null
    property var persistentList:null
    property real savedScroll:0
    TestEvent {id:pointer}
    CreationStationTextureDraft {id:draft}
    CreationStationCanvasDraft {id:canvas}
    Window {
        id:window
        visible:true;width:980;height:430
        CreationStationTexturePane {
            id:pane;anchors.fill:parent;draft:draft;canvasDraft:canvas
            modes:[{id:"build",label:"Build"},{id:"generate",label:"Generate"},{id:"info",label:"Info"}]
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
                if(!root.check(!!build&&!!catalog&&catalog.verticalCatalog&&catalog.mapToItem(pane,catalog.width,0).x+7.9<=build.mapToItem(pane,0,0).x
                    &&panel.mapToItem(pane,0,0).x>build.mapToItem(pane,build.width,0).x
                    && !root.find(pane,"creationStationTextureMode_import")&&!root.find(pane,"creationStationTextureMode_draw"),"right panel distinct; Draw belongs to Canvas; existing left catalog"))return;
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
                if(!root.check(root.click("creationStationTextureImportType_2d")&&root.click("creationStationTextureMode_generate")
                    &&root.method==="generate"&&panel.visible&&JSON.stringify(draft.recipe)===root.original,"right panel retained across method"))return;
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
                if(!root.check(!!scroll&&scroll.contentHeight>scroll.height&&scrollbar.visible&&panel.mapToItem(pane,0,0).x>=narrowBuild.mapToItem(pane,narrowBuild.width,0).x+7.9,
                    "compact independent import scroll gutter"))return;
                window.width=980;window.height=430;root.phase++;break;
            case 7:
                root.persistentCatalog=root.find(pane,"creationStationMaterialCatalog");
                root.persistentList=root.find(pane,"creationStationMaterialCatalogScroll");
                const rail=root.find(pane,"creationStationMaterialCatalogScrollbar");
                if(!root.check(rail.scrollable&&pointer.mouseClick(rail,rail.width/2,rail.height-3,Qt.LeftButton,Qt.NoModifier,0),"actual catalog track scroll"))return;
                root.phase++;break;
            case 8:
                if(!root.check(root.persistentList.contentY>0&&root.click("creationStationTextureMode_generate"),"scrolled catalog then Generate pointer"))return;
                root.savedScroll=root.persistentList.contentY;
                root.phase++;break;
            case 9:
                if(!root.check(root.find(pane,"creationStationMaterialCatalog")===root.persistentCatalog
                    &&root.find(pane,"creationStationMaterialCatalogScroll")===root.persistentList
                    &&Math.abs(root.persistentList.contentY-root.savedScroll)<1&&!root.find(pane,"creationStationTextureBuild")
                    &&root.click("creationStationTexturePreset_post-apollo-black-plastic")&&draft.selectedPresetId==="post-apollo-black-plastic",
                    "same scrolled catalog in Generate; real source pointer edits same owner"))return;
                root.original=JSON.stringify(draft.recipe);root.savedScroll=root.persistentList.contentY;
                if(!root.check(root.click("creationStationTextureMode_info"),"Info pointer"))return;
                root.phase++;break;
            case 10:
                if(!root.check(root.find(pane,"creationStationMaterialCatalog")===root.persistentCatalog
                    &&Math.abs(root.persistentList.contentY-root.savedScroll)<1&&draft.selectedPresetId==="post-apollo-black-plastic"
                    &&root.method==="info","Info same catalog and selection after Generate"))return;
                root.phase++;break;
            case 11:
                if(!root.check(root.find(pane,"creationStationMaterialCatalog")===root.persistentCatalog
                    &&Math.abs(root.persistentList.contentY-root.savedScroll)<1&&root.click("creationStationTextureMode_build"),"Info same scroll, Build pointer"))return;
                root.phase++;break;
            case 12:
                if(!root.check(root.find(pane,"creationStationMaterialCatalog")===root.persistentCatalog
                    &&Math.abs(root.persistentList.contentY-root.savedScroll)<1&&JSON.stringify(draft.recipe)===root.original
                    &&root.find(pane,"creationStationTextureBuild")&&root.find(pane,"creationStationTexturePreview_form"),"Build controls return; same source and catalog"))return;
                window.width=620;window.height=260;root.phase++;break;
            case 13:
                const narrowRail=root.find(pane,"creationStationMaterialCatalogScrollbar");
                if(!root.check(root.find(pane,"creationStationMaterialCatalog")===root.persistentCatalog&&!root.persistentCatalog.verticalCatalog
                    &&narrowRail.scrollable&&pointer.mouseClick(narrowRail,narrowRail.width-3,narrowRail.height/2,Qt.LeftButton,Qt.NoModifier,0),"same object at narrow horizontal catalog and actual track"))return;
                root.phase++;break;
            case 14:
                root.savedScroll=root.persistentList.contentX;
                if(!root.check(root.savedScroll>0&&root.click("creationStationTextureMode_generate"),"narrow scrolled catalog then Generate"))return;
                root.phase++;break;
            case 15:
                if(!root.check(root.find(pane,"creationStationMaterialCatalog")===root.persistentCatalog
                    &&Math.abs(root.persistentList.contentX-root.savedScroll)<1&&root.click("creationStationTextureMode_build"),"narrow same catalog identity/scroll across modes"))return;
                window.width=980;window.height=430;root.phase++;break;
            case 16:
                if(!root.check(root.click("creationStationTextureImportClear")&&draft.importedTexture===null&&JSON.stringify(draft.recipe)===root.original,"explicit Clear, no procedural recipe mutation"))return;
                console.info("CREATION_TEXTURE_IMPORT_NATIVE_PASS");Qt.callLater(()=>Qt.exit(0));break;
            }
        }
    }
}
