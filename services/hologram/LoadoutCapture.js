.pragma library

// Capture only explicitly exposed appearance receipts. No geometry, titles,
// content, paths, input state, external reads, or activation authority.
var paletteKeys=["red","orange","yellow","green","omnitrix","cyan","blue","purple","magenta","rose","black","dark","white"];
var visualKeys=["modeCloseSpread","modeCloseActiveOpacity","modeWideSpread","modeWideActiveOpacity",
    "modeHaloHoverStrength","modeHaloSelectedStrength","modeHaloPressedStrength",
    "actionContentGlowRadius","actionContentGlowSamples","actionContentIdleOpacity","actionContentHoverOpacity",
    "actionContentPressedOpacity","actionContentSelectedOpacity","metalCapIdleWashOpacity","metalCapActiveWashOpacity",
    "modeIconIdleOpacity","modeIconHoverOpacity","modeIconPressedOpacity","modeIconSelectedOpacity",
    "modeIconIdleRadius","modeIconHoverRadius","modeIconSelectedRadius","modeIconIdleSamples","modeIconHoverSamples",
    "modeIconSelectedSamples","modeLabelIdleOpacity","modeLabelActiveOpacity","modeLabelPressedOpacity",
    "modeLabelGlowIdleOpacity","modeLabelGlowActiveOpacity","modeLabelGlowRadius","modeLabelGlowSamples",
    "chassisCloseSpread","chassisCloseOpacity","chassisWideSpread","chassisWideOpacity",
    "actionHaloSpread","actionIdleOpacity","actionHoverOpacity","actionSelectedOpacity","actionPressedOpacity",
    "textHashRadius","textHashSamples","textHashOpacity","quietTextOpacity","secondaryTextOpacity"];
var omissions=["unregistered-widgets","unmounted-or-unsupported-widget-frames","widget-internal-content-and-custom-paint",
    "non-projector-family-module-appearance","artwork-assets-and-font-files","event-fx-and-animation",
    "wallpaper-and-other-apps","window-placement-and-input-state"];
function color(v) {
    const s=String(v).toUpperCase();
    return /^#[0-9A-F]{6}([0-9A-F]{2})?$/.test(s)?s:null;
}
function material(value) {
    if(!value)return null;
    const out={base:color(value.base),edge:color(value.edge),highlight:color(value.highlight),recess:color(value.recess),grain:null};
    if(!out.base||!out.edge||!out.highlight||!out.recess)return null;
    if(value.grain){
        if(![value.grain.strength,value.grain.density,value.grain.mottle].every(n=>Number.isFinite(n)&&n>=0&&n<=1))return null;
        out.grain={strength:value.grain.strength,density:value.grain.density,mottle:value.grain.mottle};
    }
    return out;
}
function validFrame(record){
    if(!record)return false;
    const n=(v,hi=4096)=>Number.isFinite(v)&&v>=0&&v<=hi;
    const b=v=>typeof v==="boolean",c=v=>color(v)!==null;
    const f=record.fill,e=record.border,s=record.surface,h=record.halo,head=record.heading,o=record.optical;
    if(!f||!e||!s||!h||!c(f.color)||!n(f.opacity,1)||!b(f.visible)
        ||!c(e.color)||!n(e.width)||!n(e.opacity,1)||!b(e.visible)
        ||![s.radius,s.chamferCut,s.starInner].every(v=>n(v))||![s.polygonSides,s.starPoints].every(v=>Number.isInteger(v)&&n(v,64))
        ||!n(s.opacity,1)||![s.ellipse,s.starCurved,s.clipContent,s.interiorGlow].every(b)
        ||!b(h.visible)||!c(h.color)||![h.closeSpread,h.wideSpread].every(v=>n(v))||![h.closeOpacity,h.wideOpacity].every(v=>n(v,1)))return false;
    if(head&&(!c(head.color)||!c(head.dividerColor)||(head.kind==="managed-default"&&(!head.font
        ||!n(head.font.pixelSize,256)||head.font.family.length>128||head.font.resolvedFamily.length>128))))return false;
    if(o&&(!c(o.borderColor)||!n(o.borderWidth)||!n(o.innerStrength,32)||!n(o.outerStrength,32)||!b(o.innerClip)))return false;
    return true;
}
function frames(owner) {
    // Inspect bounded visual topology only, stopping at the shared frame
    // adapter. Never read widget titles, text or private model properties.
    const start=typeof owner?.captureLoadoutFrame==="function"?owner:owner?.contentItem??owner;
    if(!start)return {status:"not-mounted",frames:[]};
    let queue=[start],visited=0,result=[];
    while(queue.length && visited<4096){
        const item=queue.shift();visited++;
        if(typeof item.captureLoadoutFrame==="function"){
            let record;try{record=item.captureLoadoutFrame();}catch(_){return {status:"unsupported",frames:[]};}
            if(!validFrame(record)||result.length>=4)return {status:"unsupported",frames:[]};
            result.push(record);continue;
        }
        const children=item.children??[];
        if(queue.length+children.length>4096)return {status:"unsupported",frames:[]};
        for(let n=0;n<children.length;n++)queue.push(children[n]);
    }
    if(queue.length)return {status:"unsupported",frames:[]};
    return {status:result.length?"captured":"not-mounted",frames:result};
}
function snapshot(registry,modules,colors,visual) {
    if(!registry||!Array.isArray(registry.entries)||!registry.entries.length)return null;
    const palette={},tokens={};
    for(const key of paletteKeys)palette[key]=color(colors[key]);
    for(const key of visualKeys)tokens[key]=visual[key];
    const ids=Array.from(new Set(registry.entries.map(e=>e.widgetId))).sort();
    if(ids.length>48)return null;
    const widgets=ids.map(id=>{
        const matches=registry.entries.filter(e=>e.widgetId===id);
        if(matches.length!==1)return {id:id,status:"ambiguous",frames:[]};
        return Object.assign({id:id},frames(matches[0].owner));
    });
    const moduleRecords=(modules??[]).map(entry=>{
        let receipt=null;
        if(typeof entry.owner?.captureLoadoutModule==="function"){
            try{receipt=entry.owner.captureLoadoutModule();}catch(_){}
            if(!receipt||!receipt.paint.every(p=>p.fill&&p.ink&&p.border&&Number.isFinite(p.width)))
                return {id:entry.id,status:"unsupported",recipe:null};
        }
        return {id:entry.id,status:receipt?"captured":"not-mounted",recipe:receipt};
    }).sort((a,b)=>a.id.localeCompare(b.id));
    return {kind:"hologram-live-loadout",version:1,id:"loadout-draft",revision:0,
        scope:"resolved-shared-appearance-v1",palette:palette,shared:{tokens:tokens,modeHaloColor:color(visual.modeHaloColor),
            joystick:color(colors.joystickFaceGray),materials:{shelf:material(colors.shelfPlastic),
                forestBlack:material(colors.forestPlastic("black")),forestPurple:material(colors.forestPlastic("apollo-purple")),
                forestCrt:material(colors.forestPlastic("original-crt"))}},
        widgets:widgets,modules:moduleRecords,omissions:omissions.slice()};
}
