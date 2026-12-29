import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id:h
    TestEvent {id:p}
    Window {
        visible:true;width:1340;height:780
        CreationStationSurface {id:surface;x:30;y:105;width:860;height:620;menuOpen:true}
    }
    property int phase:0
    property string originalShapes:""
    property string originalRecipe:""
    property string selectedId:""
    property bool captureDone:false
    function capture(item,name) {
        captureDone=false;
        return item.grabToImage(result=>{
            captureDone=result.saveToFile(Quickshell.env("PA_TEXTURE_GEOMETRY_CAPTURE")+"/"+name+".png");
        });
    }
    function find(item,name) {
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children||[]){const result=find(child,name);if(result)return result;}
        return null;
    }
    function check(ok,label) {
        if(!ok){console.error("TEXTURE_GEOMETRY_FAIL",label);Qt.callLater(()=>Qt.exit(1));}
        return ok;
    }
    function click(name) {
        const item=find(surface,name);
        return !!item && p.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    function untouched() {
        return JSON.stringify(surface.canvasDraftLoader.item.shapes)===originalShapes
            && JSON.stringify(surface.textureDraftLoader.item.recipe)===originalRecipe;
    }
    Timer {
        id:driver;interval:180;repeat:false;running:true
        onTriggered:{
            const canvas=surface.canvasDraftLoader.item;
            const texture=surface.textureDraftLoader.item;
            switch(h.phase++) {
            case 0:
                if(!h.check(h.click("creationStationMode_surface"),"Canvas pointer"))return;
                break;
            case 1:
                if(!h.check(h.click("creationStationCanvasAddShape"),"new actual shape pointer"))return;
                break;
            case 2:
                h.selectedId=canvas.selectedShapeId;
                if(!h.check(h.selectedId!=="base" && canvas.setDimension("width",140)
                        && canvas.setDimension("height",100)&&canvas.setChamfer(24)
                        && canvas.setOffset("x",245)&&canvas.setOffset("y",30),"selected geometry fixture"))return;
                if(!h.check(canvas.addPositiveLayer("#E03020")&&canvas.addNegativeHole()
                        && canvas.updateSelected({format:{version:1,borderWidth:5,borderSwatchId:"red",borderColor:"#EE8030",
                            headerPlacement:"top",dividerVisible:true}}),"Positive, Negative and Format owner records"))return;
                h.originalShapes=JSON.stringify(canvas.shapes);
                h.originalRecipe=JSON.stringify(texture.recipe);
                if(!h.check(h.click("creationStationMode_textures"),"Magick pointer"))return;
                break;
            case 3:
                const build=h.find(surface,"creationStationTextureBuild");
                if(!h.check(!!build&&build.previewTarget===""&&h.find(surface,"creationStationTextureRenderer")
                        && h.click("creationStationTexturePreview_shape"),"normal specimen to Shape"))return;
                break;
            case 4:
                const shapePreview=h.find(surface,"creationStationTextureGeometryPreview");
                const shape=h.find(surface,"creationStationTextureGeometryShape_"+h.selectedId);
                const shapeRecipe=h.find(surface,"creationStationTextureGeometryRecipe_"+h.selectedId);
                if(!h.check(!!shapePreview&&shapePreview.target==="shape"&&shapePreview.shapes.length===1
                        && !!shape&&!h.find(surface,"creationStationTextureGeometryShape_base")
                        && Math.abs(shape.width-140*shapePreview.fitScale)<.01
                        && Math.abs(shape.chamferCut-24*shapePreview.fitScale)<.01
                        && !!shapeRecipe&&JSON.stringify(shapeRecipe.normalized)===h.originalRecipe
                        && !shape.masking && !h.find(surface,"creationStationPositiveSpecimen_"+h.selectedId+"_"+canvas.selectedShape.positiveLayers[0].id)
                        && !h.find(surface,"creationStationFormatHeading_"+h.selectedId)
                        && h.untouched(),"selected silhouette and actual recipe; other shape and all composition absent"))return;
                const strength=h.find(surface,"creationStationTextureSlider_strength");
                const old=texture.strength;
                if(!h.check(!!strength&&p.mouseClick(strength,strength.width*.84,strength.height/2,Qt.LeftButton,Qt.NoModifier,0)
                        && texture.strength!==old,"actual recipe slider edits current preview"))return;
                h.originalRecipe=JSON.stringify(texture.recipe);
                if(!h.check(JSON.stringify(shapeRecipe.normalized)===h.originalRecipe&&h.untouched(),
                        "current recipe propagates while Canvas remains untouched"))return;
                if(!h.check(h.capture(shape,"shape"),"grab rendered silhouette"))return;
                break;
            case 5:
                if(!h.captureDone){h.phase--;break;}
                if(!h.check(h.click("creationStationTexturePreview_form"),"switch to Form"))return;
                break;
            case 6:
                const form=h.find(surface,"creationStationTextureGeometryPreview");
                const base=h.find(surface,"creationStationTextureGeometryShape_base");
                const extra=h.find(surface,"creationStationTextureGeometryShape_"+h.selectedId);
                if(!extra || !extra.ready){h.phase--;break;}
                const positive=h.find(surface,"creationStationPositiveSpecimen_"+h.selectedId+"_"+canvas.selectedShape.positiveLayers[0].id);
                const heading=h.find(surface,"creationStationFormatHeading_"+h.selectedId);
                const divider=h.find(surface,"creationStationFormatDivider_"+h.selectedId);
                if(!h.check(!!form&&form.target==="form"&&form.shapes.length===2&&!!base&&!!extra
                        && Math.abs(extra.x-base.x-(245+(320-140)/2)*form.fitScale)<.02
                        && h.find(surface,"creationStationTextureGeometryRecipe_base")
                        && h.find(surface,"creationStationTexturePreview_form").selected
                        && !h.find(surface,"creationStationTexturePreview_shape").selected&&h.untouched()
                        && extra.masking && !!positive && !!heading && !!divider
                        && heading.visible && divider.visible,
                        "Form uses actual shapes, bounds, positive, true negative and format"))return;
                const strength2=h.find(surface,"creationStationTextureSlider_strength");
                const old2=texture.strength;
                if(!h.check(p.mouseClick(strength2,strength2.width*.3,strength2.height/2,Qt.LeftButton,Qt.NoModifier,0)
                        && texture.strength!==old2,"live recipe recomposes form"))return;
                h.originalRecipe=JSON.stringify(texture.recipe);
                break;
            case 7:
                const finished=h.find(surface,"creationStationTextureGeometryShape_"+h.selectedId);
                if(!finished||!finished.ready){h.phase--;break;}
                if(!h.check(h.untouched()&&h.capture(finished,"form"),"grab actual complete positive/negative composition"))return;
                break;
            case 8:
                if(!h.captureDone){h.phase--;break;}
                if(!h.check(h.click("creationStationTexturePreview_form"),"active Form toggles off"))return;
                break;
            case 9:
                if(!h.check(h.find(surface,"creationStationTextureRenderer")&&!h.find(surface,"creationStationTextureGeometryPreview")
                        && h.click("creationStationTexturePreview_shape"),"normal swatch restored; Shape on"))return;
                break;
            case 10:
                if(!h.check(h.click("creationStationTexturePreview_shape"),"active Shape toggles off"))return;
                break;
            case 11:
                if(!h.check(h.find(surface,"creationStationTextureRenderer")&&h.untouched(),"off/off and no draft mutation"))return;
                console.info("TEXTURE_GEOMETRY_NATIVE_PASS");
                Qt.callLater(()=>Qt.exit(0));return;
            }
            driver.restart();
        }
    }
}
