import QtQuick
import "CreationStationNegativeRecipe.js" as Negative
import "CreationStationTextureRecipe.js" as TextureRecipe
import "CreationStationFormRecipe.js" as Form
import "CreationStationVectorContourRecipe.js" as Vector
import "../components/SurfaceContourGeometry.js" as Contour

// One temporary Canvas assembly document for all four views. Each independently
// registered shape owns its geometry and preview recipe; no live widget authority.
QtObject {
    id: draft
    objectName: "creationStationCanvasDraft"
    property var paletteDraft:null
    readonly property int minWidth: 80
    readonly property int maxWidth: 640
    readonly property int minHeight: 60
    readonly property int maxHeight: 420
    readonly property int maxOffsetX: 960
    readonly property int maxOffsetY: 630
    readonly property int maxShapes: 6
    readonly property int maxPositiveLayers: 6
    property int nextPositiveLayer: 1
    readonly property int maxNegativeHoles: Negative.maxHoles
    property int nextNegativeHole: 1
    property int nextShape: 1
    property var shapes: [newShape("base",320,180,0,0)]
    property string selectedShapeId: "base"
    readonly property var baseShape: shapes[0]
    readonly property var selectedShape: shapes.find(shape=>shape.id===selectedShapeId)||baseShape
    readonly property var vectorContour:selectedShape.vectorContour??null
    readonly property int logicalWidth: selectedShape.logicalWidth
    readonly property int logicalHeight: selectedShape.logicalHeight
    readonly property int centerX: selectedShape.centerX
    readonly property int centerY: selectedShape.centerY
    readonly property int cornerRadius: selectedShape.cornerRadius
    readonly property int chamferCut: selectedShape.chamferCut
    readonly property bool ellipse: selectedShape.ellipse===true
    readonly property int polygonSides: selectedShape.polygonSides||0
    readonly property int maxPolygonSides: Contour.maxSides
    readonly property int maxStarPoints: Contour.maxStarPoints
    readonly property int starPoints: selectedShape.starPoints||0
    readonly property int lastStarPoints: selectedShape.lastStarPoints||4
    readonly property int starInner: selectedShape.starInner||Contour.defaultStarInner
    readonly property bool starCurved: selectedShape.starCurved!==false
    readonly property int lastPolygonSides: selectedShape.lastPolygonSides||6
    readonly property int lastRadius: selectedShape.lastRadius
    readonly property int lastChamfer: selectedShape.lastChamfer
    readonly property var appliedTexture: selectedShape.appliedTexture
    readonly property bool textureEnabled: selectedShape.textureEnabled
    readonly property var positiveLayers: selectedShape.positiveLayers
    readonly property string selectedPositiveId: selectedShape.selectedPositiveId
    readonly property var selectedPositiveLayer: positiveLayers.find(layer=>layer.id===selectedPositiveId)||null
    readonly property int selectedPositiveIndex: positiveLayers.findIndex(layer=>layer.id===selectedPositiveId)
    readonly property var negativeHoles: Negative.normalize(selectedShape.negativeHoles)||[]
    readonly property string selectedNegativeId: selectedShape.selectedNegativeId
    readonly property var selectedNegativeHole: negativeHoles.find(h=>h.id===selectedNegativeId)||null
    readonly property int maxRadius: Math.floor(Math.min(logicalWidth,logicalHeight)/2)
    readonly property string cornerMode: vectorContour?"vector":starPoints>0?"star":ellipse?"ellipse":polygonSides>0?"polygon":chamferCut>0?"chamfered":cornerRadius>0?"rounded":"square"
    readonly property var bounds: {
        const left=Math.min(...shapes.map(s=>s.centerX-s.logicalWidth/2));
        const right=Math.max(...shapes.map(s=>s.centerX+s.logicalWidth/2));
        const top=Math.min(...shapes.map(s=>s.centerY-s.logicalHeight/2));
        const bottom=Math.max(...shapes.map(s=>s.centerY+s.logicalHeight/2));
        return {left:left,right:right,top:top,bottom:bottom,width:right-left,height:bottom-top,
            centerX:(left+right)/2,centerY:(top+bottom)/2};
    }
    // Form persistence is an explicit Hologram Archive operation; this
    // Canvas owner only snapshots and atomically replaces bounded drafts.
    property var formIngredients:[]
    property var formSourceRef:null
    property string formSourceName:""
    property string formNotice:""
    property string formBaseline:""
    readonly property var rawFormDocument:Form.document({shapes:shapes,selectedShapeId:selectedShapeId,
        nextShape:nextShape,nextPositiveLayer:nextPositiveLayer,nextNegativeHole:nextNegativeHole,ingredients:formIngredients})
    readonly property var currentFormDocument:rawFormDocument?Form.document(Object.assign({},rawFormDocument.assembly,{shapes:shapes.map(s=>{
        return Object.assign({},s,{appliedTexture:s.appliedTexture?TextureRecipe.resolve(s.appliedTexture,paletteDraft):null,
            positiveLayers:s.positiveLayers.map(l=>l.appliedTexture?Object.assign({},l,{appliedTexture:TextureRecipe.resolve(l.appliedTexture,paletteDraft)}):l)});
    })})):null
    readonly property bool formDirty:!rawFormDocument || Form.fingerprint(rawFormDocument.assembly)!==formBaseline
    property QtObject editHistory:CreationStationEditHistory {
        capture:()=>draft.rawFormDocument?.assembly??null
        restore:value=>draft.restoreAssembly(value)
        fingerprint:value=>Form.fingerprint(value)
    }
    readonly property bool canUndoEdit:editHistory.canUndo
    readonly property bool canRedoEdit:editHistory.canRedo
    function beginHistoryGesture(){return editHistory.begin();}
    function endHistoryGesture(){return editHistory.end();}
    function clearHistory(){editHistory.clearAll();}
    function undoEdit(){
        if(!editHistory.traverse(false))return false;
        formNotice=formDirty?"UNDO // UNSAVED FORM":"UNDO // SOURCE MATCH";return true;
    }
    function redoEdit(){
        if(!editHistory.traverse(true))return false;
        formNotice=formDirty?"REDO // UNSAVED FORM":"REDO // SOURCE MATCH";return true;
    }
    Component.onCompleted:formBaseline=Form.fingerprint(rawFormDocument?.assembly)
    function replaceForm(assembly){
        if(!restoreAssembly(assembly))return false;
        clearHistory();return true;
    }
    function restoreAssembly(assembly) {
        const normalized=Form.canonical(assembly);
        if(!normalized)return false;
        shapes=normalized.shapes;selectedShapeId=normalized.selectedShapeId;
        nextShape=normalized.nextShape;nextPositiveLayer=normalized.nextPositiveLayer;nextNegativeHole=normalized.nextNegativeHole;
        formIngredients=normalized.ingredients;
        return true;
    }
    function loadForm(entry, discard) {
        const a=Form.admitted(entry);
        if(!a||(!discard&&formDirty)){formNotice=formDirty?"UNSAVED FORM // EXPLICIT DISCARD OR SAVE":"INVALID FORM";return false;}
        if(!replaceForm(a))return false;
        formSourceRef=entry.ref;formSourceName=entry.name;
        formBaseline=Form.fingerprint(rawFormDocument.assembly);
        formNotice="LOADED // "+entry.name+" R"+entry.ref.revision;
        return true;
    }
    function combineForm(entry) {
        const before=editHistory.snap(),a=Form.combine(rawFormDocument?.assembly,entry);
        if(!a){formNotice="COMBINE REFUSED // LIMIT OR INCOMPATIBLE FORM";return false;}
        if(!restoreAssembly(a))return false;
        editHistory.record(before);formNotice="ADDED // "+entry.name+" // DRAFT NOT SAVED";return true;
    }
    function acceptVectorImport(receipt) {
        if(!receipt||Object.keys(receipt).sort().join(",")!=="assembly,sourceSha256,version"
                ||receipt.version!==1||typeof receipt.sourceSha256!=="string"
                ||!/^[0-9a-f]{64}$/.test(receipt.sourceSha256))return false;
        const imported=Form.canonical(receipt.assembly);
        const current=Form.canonical(rawFormDocument?.assembly);
        if(!imported||!current||imported.ingredients.length
                ||!imported.shapes.every((s,i)=>s.vectorContour?.sourceSha256===receipt.sourceSha256
                    &&s.vectorContour.sourcePart===i+1))return false;
        // Replace only the actual untouched blank; otherwise append beside
        // the current composition, preserving all prior parts and history.
        const blank=Form.canonical({shapes:[newShape("base",320,180,0,0)],selectedShapeId:"base",
            nextShape:1,nextPositiveLayer:1,nextNegativeHole:1,ingredients:[]});
        const replace=!formSourceRef&&!formDirty&&Form.same(current,blank);
        let next=imported;
        if(!replace){
            if(current.shapes.length+imported.shapes.length>maxShapes)return false;
            next=current;
            const right=Math.max(...current.shapes.map(s=>s.centerX+s.logicalWidth/2));
            const left=Math.min(...imported.shapes.map(s=>s.centerX-s.logicalWidth/2));
            const dx=Math.ceil(right+24-left);
            let first="";
            for(const raw of imported.shapes){
                if(next.nextShape>=1000000000||Math.abs(raw.centerX+dx)>maxOffsetX)return false;
                const part=Object.assign({},raw,{id:"shape-"+next.nextShape++,centerX:raw.centerX+dx});
                if(!first)first=part.id;
                next.shapes.push(part);
            }
            next.selectedShapeId=first;
        }
        const admitted=Form.canonical(next);
        if(!admitted||JSON.stringify(admitted).length>45000)return false;
        const before=editHistory.snap();
        if(!restoreAssembly(admitted))return false;
        editHistory.record(before);
        formNotice="SVG IMPORTED // "+imported.shapes.length+" EDITABLE VECTOR PARTS // DRAFT NOT SAVED";
        return true;
    }
    function commitDraw(part) {
        if(!part||part.vectorContour?.version!==2||part.vectorContour?.sourceKind!=="draw")return false;
        const current=Form.canonical(rawFormDocument?.assembly);
        if(!current)return false;
        const blank=Form.canonical({shapes:[newShape("base",320,180,0,0)],selectedShapeId:"base",
            nextShape:1,nextPositiveLayer:1,nextNegativeHole:1,ingredients:[]});
        const replace=!formSourceRef&&!formDirty&&Form.same(current,blank);
        if(!replace&&(current.shapes.length>=maxShapes||current.nextShape>=1000000000))return false;
        const id=replace?"base":"shape-"+current.nextShape++;
        const shape=Object.assign(newShape(id,part.logicalWidth,part.logicalHeight,part.centerX,part.centerY),
                                  {vectorContour:part.vectorContour});
        // Coordinates are the sketch's shared stage, not automatically
        // translated beside each existing part.
        if(replace)current.shapes=[shape];
        else current.shapes.push(shape);
        current.selectedShapeId=id;
        const admitted=Form.canonical(current);
        if(!admitted||JSON.stringify(admitted).length>45000)return false;
        const before=editHistory.snap();
        if(!restoreAssembly(admitted))return false;
        editHistory.record(before);formNotice="DRAWING COMMITTED // DRAFT NOT SAVED";return true;
    }
    function setVectorColor(color) {
        if(!vectorContour||!validLayerColor(color))return false;
        return updateSelected({vectorContour:Object.assign({},vectorContour,{color:color.toUpperCase()})});
    }
    function setVectorOpacity(value) {
        if(!vectorContour||!Number.isInteger(value)||value<1||value>1000)return false;
        return updateSelected({vectorContour:Object.assign({},vectorContour,{opacity:value})});
    }
    function newBlankForm() {
        if(!replaceForm({shapes:[newShape("base",320,180,0,0)],selectedShapeId:"base",
            nextShape:1,nextPositiveLayer:1,nextNegativeHole:1,ingredients:[]}))return false;
        formSourceRef=null;formSourceName="";
        formBaseline=Form.fingerprint(rawFormDocument.assembly);
        formNotice="BLANK FORM // DRAFT";return true;
    }
    function acceptArchivedForm(result,submitted) {
        const entry={kind:"form",ref:result?.published,document:result?.document,name:result?.displayName};
        const a=Form.admitted(entry);
        if(!a||!currentFormDocument||!Form.same(a,currentFormDocument.assembly)
            ||!Form.same(a,submitted?.draft?.assembly)){
            formNotice="SAVED SNAPSHOT // CURRENT FORM CHANGED; REFRESH AND LOAD";return false;
        }
        formSourceRef=entry.ref;formSourceName=entry.name;
        if(!replaceForm(a))return false;
        formBaseline=Form.fingerprint(a);clearHistory();formNotice="SAVED // "+entry.name+" R"+entry.ref.revision;
        return true;
    }
    function sameFormSnapshot(snapshot) {return Form.same(snapshot,currentFormDocument);}
    function newShape(id,width,height,x,y) {
        return {id:id,logicalWidth:width,logicalHeight:height,centerX:x,centerY:y,
            cornerRadius:0,chamferCut:0,lastRadius:24,lastChamfer:24,ellipse:false,polygonSides:0,lastPolygonSides:6,starPoints:0,lastStarPoints:4,starInner:Contour.defaultStarInner,starCurved:true,
            appliedTexture:null,textureEnabled:false,positiveLayers:[],selectedPositiveId:"base",negativeHoles:[],selectedNegativeId:""};
    }
    function selectShape(id) {
        if(!shapes.some(shape=>shape.id===id))return false;
        selectedShapeId=id;
        return true;
    }
    function addShape() {
        if(shapes.length>=maxShapes || nextShape>=1000000000)return false;
        const before=editHistory.snap(),number=nextShape++, id="shape-"+number;
        const sign=number%2?1:-1, slot=Math.floor((number-1)/2);
        const x=Math.max(-maxOffsetX,Math.min(maxOffsetX,baseShape.centerX+sign*(baseShape.logicalWidth/2+88+slot*168)));
        shapes=shapes.concat([newShape(id,160,120,Math.round(x),baseShape.centerY)]);
        selectedShapeId=id;
        editHistory.record(before);return true;
    }
    function removeShape() {
        if(selectedShapeId==="base")return false;
        const before=editHistory.snap(),id=selectedShapeId;
        selectedShapeId="base";
        shapes=shapes.filter(shape=>shape.id!==id);
        editHistory.record(before);return true;
    }
    function selectTransformTarget(kind,shapeId,id) {
        if(!selectShape(shapeId))return false;
        if(kind==="shape")return id===shapeId;
        return kind==="positive"?selectPositiveLayer(id):kind==="negative"?selectNegativeHole(id):false;
    }
    function transformTarget(kind,shapeId,id,patch) {
        if(selectedShapeId!==shapeId||!patch)return false;
        const s=selectedShape;
        let next=null;
        if(kind==="shape"&&id===shapeId)next=Object.assign({},s,patch);
        else if(kind==="positive"&&selectedPositiveId===id&&selectedPositiveLayer)
            next=Object.assign({},s,{positiveLayers:s.positiveLayers.map(l=>l.id===id?Object.assign({},l,patch):l)});
        else if(kind==="negative"&&selectedNegativeId===id&&selectedNegativeHole)
            next=Object.assign({},s,{negativeHoles:s.negativeHoles.map(l=>l.id===id?Object.assign({},l,patch):l)});
        if(!next)return false;
        const admitted=Form.canonicalShape(next,shapeId==="base");
        return admitted?updateSelected(admitted):false;
    }
    function updateSelected(changes) {
        if(vectorContour&&!Form.canonicalShape(Object.assign({},selectedShape,changes),selectedShapeId==="base"))return false;
        const before=editHistory.gesture===null?editHistory.snap():null;
        shapes=shapes.map(shape=>shape.id===selectedShapeId?Object.assign({},shape,changes):shape);
        editHistory.record(before);return true;
    }
    function addNegativeHole() {
        if(vectorContour||negativeHoles.length>=maxNegativeHoles || nextNegativeHole>=1000000000) return false
        const transaction=beginHistoryGesture(),id="negative-"+nextNegativeHole++
        const result=updateSelected({negativeHoles:negativeHoles.concat([Negative.newHole(id)]),selectedNegativeId:id});
        if(transaction)endHistoryGesture();return result;
    }
    function selectNegativeHole(id) {
        if(!negativeHoles.some(h=>h.id===id)) return false
        return updateSelected({selectedNegativeId:id})
    }
    function removeNegativeHole() {
        if(!selectedNegativeHole) return false
        const remaining=negativeHoles.filter(h=>h.id!==selectedNegativeId)
        return updateSelected({negativeHoles:remaining,selectedNegativeId:remaining.length?remaining[remaining.length-1].id:""})
    }
    function setNegativeParameter(key,value) {
        if(!selectedNegativeHole||!["kind","centerX","centerY","width","height","radius","cut","polygonSides","starPoints","starInner","starCurved","rotation"].includes(key)) return false
        const next=negativeHoles.map(h=>h.id===selectedNegativeId?Object.assign({},h,{[key]:value}):h)
        const valid=Negative.normalize(next)
        if(!valid) return false
        return updateSelected({negativeHoles:valid})
    }
    function validLayerColor(color) {
        return typeof color==="string"&&/^#[0-9A-Fa-f]{6}$/.test(color);
    }
    function selectPositiveLayer(id) {
        if(id!=="base"&&!positiveLayers.some(layer=>layer.id===id))return false;
        return updateSelected({selectedPositiveId:id});
    }
    function addPositiveLayer(color) {
        if(vectorContour||!validLayerColor(color)||positiveLayers.length>=maxPositiveLayers||nextPositiveLayer>=1000000000)return false;
        const transaction=beginHistoryGesture(),id="positive-"+nextPositiveLayer++;
        const inset=80+positiveLayers.length*50;
        const layer={id:id,insetX:inset,insetY:inset,opacity:1000,color:color.toLowerCase(),
            contour:"inherit",radius:150,cut:150,sides:6,starPoints:4,starInner:453,starCurved:true};
        const result=updateSelected({positiveLayers:positiveLayers.concat([layer]),selectedPositiveId:id});
        if(transaction)endHistoryGesture();return result;
    }
    function removePositiveLayer() {
        if(selectedPositiveIndex<0)return false;
        const id=selectedPositiveId;
        const remaining=positiveLayers.filter(layer=>layer.id!==id);
        return updateSelected({positiveLayers:remaining,selectedPositiveId:"base"});
    }
    function movePositiveLayer(direction) {
        if(direction!==-1&&direction!==1)return false;
        const from=selectedPositiveIndex,to=from+direction;
        if(from<0||to<0||to>=positiveLayers.length)return false;
        const next=positiveLayers.slice();
        next.splice(to,0,next.splice(from,1)[0]);
        return updateSelected({positiveLayers:next});
    }
    function setPositiveParameter(key,value) {
        if(!selectedPositiveLayer)return false;
        if(key==="color") {
            if(!validLayerColor(value))return false;
            value=value.toLowerCase();
        } else if(key==="contour") {
            if(!["inherit","radius","chamfer","ellipse","polygon","star"].includes(value))return false;
        } else if(key==="sides") {
            if(!Contour.validSides(value))return false;
        } else if(key==="starPoints") {
            if(!Contour.validStar(value,selectedPositiveLayer.starInner??Contour.defaultStarInner))return false;
        } else if(key==="starInner") {
            if(!Contour.validStar(selectedPositiveLayer.starPoints??4,value))return false;
        } else if(key==="starCurved") {
            if(typeof value!=="boolean")return false;
        } else if(!["centerX","centerY","insetX","insetY","opacity","radius","cut"].includes(key)||!Number.isInteger(value)
                ||value<0||value>(["opacity","centerX","centerY"].includes(key)?1000:key==="radius"||key==="cut"?500:450))return false;
        return updateSelected({positiveLayers:positiveLayers.map(layer=>layer.id===selectedPositiveId?
            Object.assign({},layer,["centerX","centerY"].includes(key)?{centerX:layer.centerX??500,centerY:layer.centerY??500}:{},{[key]:value}):layer)});
    }
    function setPositiveTextureEnabled(enabled,recipe) {
        if(!selectedPositiveLayer||typeof enabled!=="boolean")return false;
        const snapshot=enabled?TextureRecipe.normalize(recipe):selectedPositiveLayer.appliedTexture;
        if(enabled&&!snapshot)return false;
        if(!enabled&&!snapshot)return false;
        return updateSelected({positiveLayers:positiveLayers.map(layer=>layer.id===selectedPositiveId?
            Object.assign({},layer,{appliedTexture:snapshot,textureEnabled:enabled}):layer)});
    }
    function togglePositiveTexture(recipe) {
        return selectedPositiveLayer?setPositiveTextureEnabled(selectedPositiveLayer.textureEnabled!==true,recipe):false;
    }
    function applyTexture(recipe) {
        const normalized=TextureRecipe.normalize(recipe);
        if(!normalized) return false;
        // Snapshot the selected recipe; later Magick edits are independent.
        return updateSelected({appliedTexture:normalized,textureEnabled:true});
    }
    function clearTextureSnapshot() {
        return updateSelected({appliedTexture:null,textureEnabled:false});
    }
    function setTextureEnabled(enabled,recipe) {
        if(typeof enabled!=="boolean")return false;
        if(!enabled)return updateSelected({textureEnabled:false});
        return applyTexture(recipe);
    }
    function toggleTexture(recipe) {
        return setTextureEnabled(!textureEnabled,recipe);
    }
    function setDimension(which,value) {
        if(!Number.isInteger(value)) return false;
        const next=Object.assign({},selectedShape);
        if(which==="width") {
            if(value<minWidth||value>maxWidth) return false;
            next.logicalWidth=value;
        } else if(which==="height") {
            if(value<minHeight||value>maxHeight) return false;
            next.logicalHeight=value;
        } else return false;
        const limit=Math.floor(Math.min(next.logicalWidth,next.logicalHeight)/2);
        next.cornerRadius=Math.min(next.cornerRadius,limit);
        next.chamferCut=Math.min(next.chamferCut,limit);
        next.lastRadius=Math.min(next.lastRadius,limit);
        next.lastChamfer=Math.min(next.lastChamfer,limit);
        return updateSelected(next);
    }
    function setOffset(axis,value) {
        if(!Number.isInteger(value))return false;
        if(axis==="x"&&Math.abs(value)<=maxOffsetX)return updateSelected({centerX:value});
        if(axis==="y"&&Math.abs(value)<=maxOffsetY)return updateSelected({centerY:value});
        return false;
    }
    function setRadius(value) {
        if(!Number.isInteger(value)||value<0||value>maxRadius) return false;
        return updateSelected({ellipse:false,polygonSides:0,starPoints:0,chamferCut:0,cornerRadius:value,lastRadius:value>0?value:lastRadius});
    }
    function setChamfer(value) {
        if(!Number.isInteger(value)||value<0||value>maxRadius) return false;
        return updateSelected({ellipse:false,polygonSides:0,starPoints:0,cornerRadius:0,chamferCut:value,lastChamfer:value>0?value:lastChamfer});
    }
    function setPolygonSides(value) {
        if(!Contour.validSides(value))return false;
        return updateSelected({ellipse:false,polygonSides:value,lastPolygonSides:value,starPoints:0,cornerRadius:0,chamferCut:0});
    }
    function setStarPoints(value) {
        if(!Contour.validStar(value,starInner))return false;
        return updateSelected({ellipse:false,polygonSides:0,starPoints:value,lastStarPoints:value,cornerRadius:0,chamferCut:0});
    }
    function setStarInner(value) {
        if(!Contour.validStar(starPoints,value))return false;
        return updateSelected({starInner:value});
    }
    function setStarCurved(value) {
        if(starPoints<=0||typeof value!=="boolean")return false;
        return updateSelected({starCurved:value});
    }
    function chooseCorners(mode) {
        if(mode==="star")return setStarPoints(lastStarPoints);
        if(mode==="ellipse")return updateSelected({ellipse:true,polygonSides:0,starPoints:0,cornerRadius:0,chamferCut:0});
        if(mode==="polygon")return setPolygonSides(lastPolygonSides);
        if(mode==="square") return setRadius(0);
        if(mode==="rounded") return setRadius(Math.max(1,Math.min(lastRadius,maxRadius)));
        if(mode==="chamfered") return setChamfer(Math.max(1,Math.min(lastChamfer,maxRadius)));
        return false;
    }
}
