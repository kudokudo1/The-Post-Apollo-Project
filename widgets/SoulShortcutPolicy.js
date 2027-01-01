// One Apollo Engine chord catalog and dispatcher. Linux Command = Control.
// Local editing never registers compositor/global shortcuts or executes code.
// Default row order is the intentional cycle order for shared tool chords.
var Shift=0x02000000, Control=0x04000000, Alt=0x08000000
var Delete=0x01000007
var Left=0x01000012, Up=0x01000013, Right=0x01000014, Down=0x01000015
function tool(id,label,available){return {id:id,label:label,available:available}}
function make(id,label,key,modifiers,kind,action,available){return {id:id,label:label,key:key,modifiers:modifiers,kind:kind,action:action,available:available,locked:false}}
function locked(id,label,key,modifiers,display){return {id:id,label:label,key:key,modifiers:modifiers,kind:"reserved",action:"",available:true,locked:true,display:display}}
// One shared visual order owns the rail, P menu and default numeric shortcuts.
// IDs remain durable mode identities; number positions can change only here.
function snapModes(){return [
    {mode:1,label:"Off",title:"Off"},
    {mode:2,label:"Parallel Lines",title:"Parallel lines"},
    {mode:6,label:"Vanishing Point",title:"Vanishing point from two reference lines"},
    {mode:4,label:"Diverging / Radial",title:"Diverging / radial lines"},
    {mode:5,label:"Concentric Circles",title:"Concentric circles"},
    {mode:3,label:"Hash Grid",title:"Hash grid"},
    {mode:7,label:"Arc",title:"Arc through three points"},
    {mode:9,label:"Room",title:"Room / horizon perspective"},
    {mode:8,label:"Point",title:"Point / perspective vanishing grid"},
    {mode:10,label:"Advanced 3D",title:"3D Perspective camera grid"},
    {mode:11,label:"3D Perspective Layer",title:"3D Perspective layer"}
].map((r,i)=>Object.assign({},r,{shortcut:"snap-mode-"+r.mode,key:i<9?49+i:i===9?48:0}));}
function defaults(){
    return [
        make("pencil","Pencil",80,0,"tool","1:1",true),
        make("pen","Pen",80,0,"tool","1:0",true),
        make("brush","Brush",66,0,"tool","1:2",true),
        make("decoration","Magick FX",66,0,"tool","1:5",true),
        make("eraser","Eraser",69,0,"tool","1:3",true),
        make("bucket","Bucket",86,0,"tool","2:2",true),
        make("gradient","Gradient",71,0,"tool","2:3",true),
        make("figure","Figure / Line",85,0,"tool","3:1",true),
        make("ruler","Ruler / Protractor",85,0,"tool","3:4",true),
        make("wand","Magick Wand",87,0,"tool","2:1",true),
        make("lasso","Lasso",77,0,"tool","2:0",true),
        make("text","Text",84,0,"tool","3:2",true),
        make("balloon","Text / balloon",84,0,"tool","3:3",true),
        make("select-layer","Select artwork layer",68,0,"tool","3:0",true),
        make("brush-size-smaller","Smaller brush size preset",91,0,"view","smallerBrushPreset",true),
        make("brush-size-larger","Larger brush size preset",93,0,"view","largerBrushPreset",true),
        make("subtool-previous","Previous active subtool",44,0,"view","previousSubtool",true),
        make("subtool-next","Next active subtool",46,0,"view","nextSubtool",true),
        make("eyedropper","Eyedropper · sample once",73,0,"view","temporaryEyedropper",true),
        make("hand","Hand / pan",72,0,"tool","3:6",true),
        make("distort","Mesh Transform",74,0,"view","meshTransformSelection",true),
        make("move","Move",75,0,"view","moveSelection",true),
        make("rotate-view","Rotate view",82,0,"view","rotateView",true),
        make("rotate-left","Rotate view left",Left,Control,"view","rotateLeft",true),
        make("rotate-right","Rotate view right",Right,Control,"view","rotateRight",true),
        make("flip-vertical","Flip view up / down",Up,Control,"view","flipVertical",true),
        make("flip-horizontal","Flip view left / right",Down,Control,"view","flipHorizontal",true),
        make("zoom-in","Zoom in",43,Control,"view","zoomIn",true),
        make("zoom-out","Zoom out",45,Control,"view","zoomOut",true),
        make("zoom-fit","Fit to Screen",48,Control,"view","fitScreen",true),
        make("zoom-reset","Reset Display",64,Control,"view","reset",true),
        make("zoom-actual","Zoom 100%",48,Control|Alt,"view","zoom",true),
        make("swap-ink","Switch foreground / sub color",88,0,"ink","swapSlots",true),
        make("transparent-ink","Toggle transparent ink",67,0,"ink","toggleTransparency",true),
        make("select-layer-above","Select Layer Above",93,Alt,"layer","selectLayerAbove",true),
        make("select-layer-below","Select Layer Below",91,Alt,"layer","selectLayerBelow",true),
        make("undo","Undo",90,Control,"command","undoStroke",true),
        make("redo-primary","Redo",90,Control|Shift,"command","redoStroke",true),
        make("redo-alt","Redo · alternate",90,Alt,"command","redoStroke",true),
        make("redo-legacy","Redo · existing alias",89,Control,"command","redoStroke",true),
        make("copy","Copy",67,Control,"view","copySelection",true),
        make("paste","Paste",86,Control,"view","pasteSelection",true),
        make("cut","Cut",88,Control,"view","cutSelection",true),
        make("scale-rotate","Scale / rotate",84,Control,"view","scaleRotateSelection",true),
        make("free-transform","Free transform",84,Control|Shift,"view","freeTransformSelection",true),
        make("select-all-region","All",65,Control,"view","selectAllRegion",true),
        make("deselect-region","Deselect region",68,Control,"command","clearRegion",true),
        make("invert-mask","Invert active layer mask",73,Control,"command","invertActiveMask",true),
        make("inverse-region","Inverse selection",73,Control|Shift,"view","inverseRegion",true),
        make("draw-region-border","Draw Selection Border",66,Control,"view","drawRegionBorder",true),
        make("delete-outside","Delete outside selection",Delete,Shift,"view","deleteOutsideSelection",true),
        make("duplicate-layer","Duplicate layer / folder",74,Control,"command","duplicateRow",true),
        make("raster-layer","New raster layer",78,Control|Shift,"command","addRasterLayer",true),
        make("folder-layer","New folder and group selected layers / folders",71,Control,"command","createFolderForSelectedLayer",true),
        make("clip-layer","Clip to layer below",71,Control|Alt,"command","toggleLayerClip",true),
        make("merge-below","Merge below",69,Control,"view","mergeBelow",true),
        make("merge-selected","Merge selected",69,Shift|Alt,"view","mergeSelected",true),
        make("merge-visible","Merge visible",69,Control|Shift,"view","mergeVisible",true),
        ...snapModes().filter(r=>r.key!==0).map(r=>make(r.shortcut,"Snap grid: "+r.label,r.key,Shift,"snap",String(r.mode),true)),
        make("open-hotkeys","Open Hotkeys",63,Control,"menu","openHotkeys",true),
        locked("help","Open Help",0x01000030,0,"F1"),
        locked("settings","Open Settings",44,Control,"Ctrl+,"),
        locked("close-panel","Close contextual panel",0x01000000,0,"Esc"),
        locked("zoom-wheel","Pointer zoom",0,Control,"Ctrl+wheel"),
        locked("straight-brush-gesture","Straight brush stroke",0,Shift,"Shift+drag"),
        locked("brush-size-gesture","Drag brush size",0,Control|Alt,"Ctrl+Alt+drag"),
        locked("layer-duplicate-alt-drag","Duplicate row to a destination",0,Alt,"Alt+drag (Layer list)"),
        locked("layer-duplicate-add-drag","Duplicate row to Add Layer",0,0,"Drag to Add Layer"),
        locked("layer-list-space-pan","Scroll the focused layer list",32,0,"Space+drag (Layer list)"),
        locked("layer-delete-context","Clear selected pixels / active layer ink",Delete,0,"Delete (Canvas / Layer list)"),
        locked("middle-undo-gesture","Undo on canvas (drag to pan)",0,0,"Middle click")
    ]
}
function normalizeChord(key,modifiers){
    // Qt may deliver a symbol, its unshifted physical key, or the shifted
    // modifier. One canonical chord governs capture, collision and dispatch.
    // Shift+number-row can arrive as the shifted symbol under real Wayland.
    // Normalize precisely the standard number-row symbols; plain punctuation
    // and Ctrl/Alt navigation retain their pre-existing semantics.
    if(modifiers===Shift){const symbols=[41,33,64,35,36,37,94,38,42,40],index=symbols.indexOf(key);if(index>=0)return {key:48+index,modifiers:Shift};}
    if(modifiers===Control||modifiers===(Control|Shift)){
        if(key===63||(key===47&&modifiers===(Control|Shift)))return {key:63,modifiers:Control}
        if(key===43||key===61)return {key:43,modifiers:Control}
        if(key===64||(key===50&&modifiers===(Control|Shift)))return {key:64,modifiers:Control}
    }
    return {key:key,modifiers:modifiers}
}
function chordLabel(key,modifiers){
    var c=normalizeChord(key,modifiers);key=c.key;modifiers=c.modifiers;
    var arrows={};arrows[Left]="Left";arrows[Right]="Right";arrows[Up]="Up";arrows[Down]="Down";
    var k=arrows[key]??(key===Delete?"Delete":(key>=48&&key<=57||key>=65&&key<=90||key===91||key===93||key===44||key===46||key===43||key===45||key===64||key===63)?String.fromCharCode(key):"")
    if(!k)return ""
    var prefix=[]
    if(modifiers&Control)prefix.push("Ctrl")
    if(modifiers&Shift)prefix.push("Shift")
    if(modifiers&Alt)prefix.push("Alt")
    return prefix.concat([k]).join("+")
}
function safeChord(key,modifiers){
    if(!Number.isInteger(key)||!Number.isInteger(modifiers))return false
    var c=normalizeChord(key,modifiers);key=c.key;modifiers=c.modifiers;
    if(![0,Shift,Control,Alt,Control|Shift,Shift|Alt].includes(modifiers)&&!([48,71].includes(key)&&modifiers===(Control|Alt)))return false
    if([43,45,64,63].includes(key)&&modifiers!==Control)return false
    if(key===Delete&&modifiers!==Shift)return false
    if([Left,Right,Up,Down].includes(key)&&modifiers!==Control)return false
    if(!chordLabel(key,modifiers))return false
    // Recovery chords stay protected; configurable navigation shares the ordinary collision policy.
    return !defaults().some(r=>r.locked&&r.key===key&&r.modifiers===modifiers)
}
function rows(overrides){
    var all=defaults().map(function(r){
        var v=overrides&&Object.prototype.hasOwnProperty.call(overrides,r.id)?overrides[r.id]:null
        var custom=!r.locked&&v&&safeChord(v.key,v.modifiers)
        var c=custom?normalizeChord(v.key,v.modifiers):{key:r.key,modifiers:r.modifiers},k=c.key,m=c.modifiers
        return Object.assign({},r,{defaultKey:r.key,defaultModifiers:r.modifiers,
            key:k,modifiers:m,chord:r.locked?r.display:chordLabel(k,m),
            customized:k!==r.key||m!==r.modifiers})
    })
    return all.map(function(r){
        var members=all.filter(q=>!r.locked&&!q.locked&&q.key===r.key&&q.modifiers===r.modifiers).sort((a,b)=>Number(a.customized)-Number(b.customized))
        var shared=members.filter(q=>q.id!==r.id)
        return Object.assign({},r,{shared:shared.map(q=>q.label),cycleOrder:members.map(q=>q.label),cycle:shared.length>0&&r.kind==="tool"&&shared.every(q=>q.kind==="tool")})
    })
}
function preview(id,key,modifiers,overrides){
    var c=normalizeChord(key,modifiers);key=c.key;modifiers=c.modifiers;
    var all=rows(overrides),row=all.find(r=>r.id===id)
    if(!row||row.locked)return {ok:false,reason:"RECOVERY / NAVIGATION KEY IS FIXED"}
    if(!safeChord(key,modifiers))return {ok:false,reason:"RESERVED OR UNSUPPORTED KEY"}
    var peers=all.filter(r=>!r.locked&&r.id!==id&&r.key===key&&r.modifiers===modifiers)
    if(key===row.key&&modifiers===row.modifiers)return {ok:true,share:false,unchanged:true,chord:row.chord,peers:[]}
    if(peers.length&&(row.kind!=="tool"||!peers.every(r=>r.kind==="tool")))
        return {ok:false,reason:"KEY ALREADY USED // "+peers.map(r=>r.label).join(", ")}
    var next=Object.assign({},overrides??{});next[id]={key:key,modifiers:modifiers}
    var candidate=rows(next).find(r=>r.id===id)
    return {ok:true,share:peers.length>0,chord:chordLabel(key,modifiers),peers:peers.map(r=>r.label),cycleOrder:candidate.cycleOrder}
}
function binding(key,modifiers,overrides){
    var c=normalizeChord(key,modifiers);key=c.key;modifiers=c.modifiers;
    var matches=rows(overrides).filter(r=>!r.locked&&r.key===key&&r.modifiers===modifiers).sort((a,b)=>Number(a.customized)-Number(b.customized))
    if(!matches.length)return null
    var first=matches[0]
    if(matches.every(r=>r.kind==="tool"))return {key:first.chord,kind:"tools",tools:matches.map(r=>tool(r.action,r.label,r.available))}
    if(matches.length!==1)return null // never invoke ambiguous command collisions
    if(first.kind==="command"||first.kind==="view"||first.kind==="ink"||first.kind==="layer"||first.kind==="snap"||first.kind==="menu")return {key:first.chord,kind:first.kind,action:first.action,label:first.label}
    return {key:first.chord,kind:"pending",label:first.label}
}
function cameraCommandFor(entry){
    if(!entry||entry.kind!=="view")return "";
    if(entry.action==="rotateView")return "rotate";
    return ["rotateLeft","rotateRight","flipVertical","flipHorizontal","zoomIn","zoomOut","fitScreen","reset","zoom"].includes(entry.action)?entry.action:"";
}
// Only actual Undo/Redo history actions admit native keyboard auto-repeat.
// Tool cycles and other operations remain single-press.
function allowsRepeat(entry){return !!entry&&entry.kind==="command"&&["undoStroke","redoStroke"].includes(entry.action)}
function nextTool(entry,lastGroup,activeTool) {
    if(!entry ||entry.kind!=="tools"||!entry.tools.length)return null
    if(entry.tools.length===1||lastGroup!==entry.key)return entry.tools[0]
    var index=entry.tools.findIndex(t=>t.id===activeTool)
    return entry.tools[(index+1)%entry.tools.length]
}
// Native text, chord capture and active drags keep ownership. An idle
// SelectorSlider is NOT a text editor; its own arrow handling runs first.
function protectedEditorFocus(item){
    var node=item,depth=0
    while(node&&depth++<64){
        if(node.menuKeyboardInputOwned===true||node.inputMethodComposing!==undefined||
           (typeof node.cursorPosition==="number"&&typeof node.select==="function")||
           (typeof node.undo==="function"&&typeof node.redo==="function")||
           node.dragging===true||node.activeDrag===true)return true
        node=node.parent
    }
    return false
}
function within(item,owner) {
    var node=item,depth=0
    while(node&&depth++<64){if(node===owner)return true;node=node.parent}
    return false
}
if(typeof module!=="undefined")module.exports={binding,allowsRepeat,nextTool,protectedEditorFocus,within,defaults,rows,preview,safeChord,chordLabel,normalizeChord,snapModes,cameraCommandFor,Shift,Control,Alt,Delete,Left,Right,Up,Down}
