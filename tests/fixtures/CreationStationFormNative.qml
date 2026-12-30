import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/tesseract" as Spatial
import "widgets/CreationStationCanvasFormatPolicy.js" as Format
import "widgets/CreationStationFormRecipe.js" as Form

ShellRoot {
    id:h
    readonly property bool reopen:Quickshell.env("PA_FORM_MODE")==="reopen"
    readonly property string title:"Celestial Panel"
    property int step:0
    property int ticks:0
    property bool capturing:false
    property int readyTicks:0
    property var firstSnapshot:null
    property var firstRef:null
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
    function require(ok,label){if(!ok){console.error("FORM_NATIVE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(item){return !!item&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function readyTree(item){
        if(!item)return false;
        if((item.objectName.startsWith("creationStationCanvasSpecimen")||item.objectName.startsWith("creationStationPositiveTexture_"))&&item.ready===false)return false;
        return (item.children||[]).every(c=>readyTree(c));
    }
    function capture(item,name){
        if(!readyTree(item)){readyTicks=0;return;}
        if(++readyTicks<3)return;readyTicks=0;
        capturing=true;
        if(!item.grabToImage(img=>{
            if(!h.require(img.saveToFile(Quickshell.env("PA_FORM_OUT")+"/"+name+".png"),"render "+name))return;
            h.capturing=false;h.step++;
        }))h.require(false,"capture "+name);
    }
    function makeForm(c,t) {
        if(!c.setOffset("x",12)||!c.setOffset("y",-8)||!c.setDimension("width",360)||!c.setDimension("height",220)||!c.setStarPoints(5)||!c.setStarInner(390)
           ||!c.setStarCurved(false)||!c.addPositiveLayer("#55CFCA")||!c.setPositiveParameter("contour","polygon")
           ||!c.setPositiveParameter("sides",7)||!c.setPositiveParameter("centerX",540)||!c.setPositiveParameter("centerY",470)||!c.setPositiveParameter("insetX",160)||!c.setPositiveParameter("opacity",800)
           ||!c.addNegativeHole()||!c.setNegativeParameter("kind","star")||!c.setNegativeParameter("starPoints",5)
           ||!c.setNegativeParameter("starInner",360)||!c.setNegativeParameter("rotation",37)||!t.loadPreset("aluminum")||!t.chooseTint("dark")||!t.setTintMode("linked")||!t.setTintParameter("variation",10)||!c.applyTexture(t.recipe)||!c.setTextureEnabled(false)||!c.setPositiveTextureEnabled(true,t.recipe))return false;
        const format=Format.edited(null,{borderWidth:3,borderSwatchId:"cyan",borderColor:"#55CFCA",
            dividerVisible:true,headerPlacement:"top",dividerPattern:"wave",headerSize:18,repeatCount:7,dividerGlow:true,verticalDividers:[
                Object.assign(Format.verticalDefaults("vertical-1"),{position:63,dividerThickness:3,dividerLength:85,color:"#F3AA55",dividerPattern:"double"}),
                Object.assign(Format.verticalDefaults("vertical-2"),{position:33,offset:70,dividerLength:50,endpoint:"star"})]});
        if(!format||!c.updateSelected({format:format})||!c.addShape()||!c.chooseCorners("ellipse")||
           !c.setOffset("x",260)||!c.setOffset("y",40)||!c.addPositiveLayer("#ED981A")||
           !c.addNegativeHole()||!c.setNegativeParameter("kind","ellipse")||
           !c.applyTexture(t.recipe)||!c.updateSelected({format:Format.edited(null,{subheaders:[
               {id:"subheader-1",title:"SECOND PANEL",placement:"top",size:12,gap:6,divider:true}]})})
           ||!c.selectShape("base"))return false;
        return !!c.currentFormDocument;
    }
    Timer {
        repeat:true;running:true;interval:260
        onTriggered:{
            if(++h.ticks>140){h.require(false,"timeout "+h.step);return;}
            if(h.capturing||!creation.geometryRecovered||!creation.screen)return;
            if(h.step===0){creation.menuOpen=true;creation.requestSizeTick(100);h.step=1;return;}
            const s=h.find(creation.contentItem,"creationStationWidgetFrame"),reader=s?.archiveOwner;
            if(!s||!reader||reader.busy||s.catalogReadState==="loading")return;
            const c=s.canvasDraftLoader.item,t=s.textureDraftLoader.item,pane=h.find(s,"creationStationFormArchivePane");
            if(!c||!t)return;
            switch(h.step){
            case 1:
                if(!h.require(h.click(h.find(s,"creationStationMode_surface")),"enter actual Canvas"))return;
                h.step++;return;
            case 2:
                if(h.reopen) {
                    if(!h.require(reader.snapshot.forms.length===1&&reader.snapshot.forms[0].name===h.title
                        &&reader.snapshot.forms[0].ref.revision===1&&!c.formDirty,"fresh catalog and blank draft"))return;
                    h.firstRef=reader.snapshot.forms[0].ref;
                    if(!h.require(h.click(h.find(s,"creationStationCanvasMode_forms")),"Canvas Forms pointer"))return;
                    h.step=10;return;
                }
                if(!h.require(makeForm(c,t)&&c.formDirty,"actual Canvas assembly draft "+c.formNotice))return;
                h.firstSnapshot=c.currentFormDocument;
                h.step++;return;
            case 3:
                h.capture(h.find(s,"creationStationCanvasPreviewArea"),"saved-form");return;
            case 4:
                if(h.require(h.click(h.find(s,"creationStationCanvasMode_forms")),"Canvas Forms catalog pointer"))h.step++;
                return;
            case 5: {
                if(!pane)return;
                const input=h.find(pane,"creationStationFormName");
                if(!h.require(h.click(input),"Form name input"))return;
                input.text=h.title;input.textEdited();
                if(!h.require(pane.title===h.title&&h.click(h.find(pane,"creationStationFormSave")),"explicit Form Save pointer"))return;
                h.step++;return;
            }
            case 6:
                if(!h.require(reader.snapshot.forms.length===1&&reader.snapshot.forms[0].ref.revision===1
                    &&reader.snapshot.forms[0].name===h.title&&c.formSourceRef?.sha256===reader.snapshot.forms[0].ref.sha256
                    &&!c.formDirty&&Form.same(c.currentFormDocument,h.firstSnapshot),"exact durable receipt "+reader.notice))return;
                console.info("FORM_NATIVE_SAVE_PASS");Qt.quit();return;
            case 10:
                if(!pane)return;
                if(!h.require(h.click(h.find(pane,"creationStationFormEntry_"+h.firstRef.id)),"single row pointer Load"))return;
                h.step++;return;
            case 11:
                if(!h.require(c.formSourceRef?.sha256===h.firstRef.sha256&&!c.formDirty&&c.shapes.length===2
                    &&c.baseShape.starPoints===5&&c.baseShape.centerX===12&&c.baseShape.centerY===-8&&c.baseShape.positiveLayers[0].centerX===540&&c.baseShape.positiveLayers[0].centerY===470&&c.baseShape.positiveLayers[0].sides===7
                    &&c.baseShape.negativeHoles[0].kind==="star"&&c.baseShape.negativeHoles[0].rotation===37&&c.baseShape.format.dividerPattern==="wave"
                    &&c.baseShape.format.version===4&&c.baseShape.format.verticalDividers.length===2&&c.baseShape.format.verticalDividers[0].color==="#F3AA55"
                    &&c.baseShape.format.verticalDividers[0].position===63&&c.baseShape.format.verticalDividers[1].endpoint==="star"
                    &&c.baseShape.positiveLayers[0].textureEnabled===true&&c.baseShape.positiveLayers[0].appliedTexture.layers[0].paletteTint.mode==="linked"&&c.baseShape.positiveLayers[0].appliedTexture.layers[0].paletteTint.variation===10
                    &&c.baseShape.appliedTexture!==null&&!c.baseShape.textureEnabled&&c.shapes[1].ellipse
                    &&c.shapes[1].textureEnabled&&c.shapes[1].centerY===40
                    &&c.shapes[1].format.version===3&&c.shapes[1].format.subheaders[0].title==="SECOND PANEL"
                    &&c.shapes[1].format.subheaders[0].divider===true,"fresh process exact supported fields"))return;
                h.firstSnapshot=c.currentFormDocument;
                if(h.require(h.click(h.find(s,"creationStationCanvasMode_shape")),"render reopened Form"))h.step++;
                return;
            case 12:
                h.capture(h.find(s,"creationStationCanvasPreviewArea"),"reopened-form");return;
            case 13:
                if(h.require(h.click(h.find(s,"creationStationCanvasMode_forms")),"return Form catalog"))h.step++;
                return;
            case 14:
                if(!pane)return;
                if(h.require(h.click(h.find(pane,"creationStationFormCombine"))&&h.click(h.find(pane,"creationStationFormEntry_"+h.firstRef.id)),"actual Combine arm and row pointer"))h.step++;
                return;
            case 15:{
                const old=h.firstSnapshot.assembly.shapes;
                if(!h.require(c.shapes.length===4&&c.formDirty&&Form.same(c.shapes.slice(0,2),old)
                    &&c.shapes[2].id!==old[0].id&&c.shapes[2].centerX>old[1].centerX
                    &&c.shapes[2].positiveLayers[0].id!==old[0].positiveLayers[0].id
                    &&c.shapes[2].negativeHoles[0].id!==old[0].negativeHoles[0].id
                    &&c.formIngredients[0].sha256===h.firstRef.sha256
                    &&!h.find(pane,"creationStationFormLoad").available&&h.find(pane,"creationStationFormDiscardLoad").available,
                    "combine preserves originals and remaps identities; dirty Load refusal"))return;
                const input=h.find(pane,"creationStationFormName");
                if(!h.require(h.click(input),"Save As name"))return;
                input.text="Combined Panel";input.textEdited();
                if(!h.require(h.click(h.find(pane,"creationStationFormSave")),"combined Save As pointer"))return;
                h.step++;return;
            }
            case 16:
                if(!h.require(reader.snapshot.forms.length===2&&c.formSourceName==="Combined Panel"&&!c.formDirty,
                    "independent durable combined Form"))return;
                if(!h.require(c.selectShape("base")&&c.setDimension("width",370)&&c.formDirty,"refine combined form"))return;
                if(!h.require(h.click(h.find(pane,"creationStationFormSave")),"explicit same-name revision Save"))return;
                h.step++;return;
            case 17:{
                const entry=reader.snapshot.forms.find(e=>e.id===c.formSourceRef?.id);
                if(!h.require(entry?.ref.revision===2&&!c.formDirty&&c.baseShape.logicalWidth===370,"durable revision"))return;
                console.info("FORM_NATIVE_REOPEN_COMBINE_PASS restart=1 exact=1 combine=1 dirty_refusal=1 revision=2");
                Qt.quit();return;
            }
            }
        }
    }
}
