.pragma library

// Non-activating, versioned composed look candidate. This is an immutable
// built-in Hologram seed, not a second store or an admitted appearance v1.
var colorReference={domain:"colors",id:"original-post-apollo",version:2,revision:0,
    sha256:"7f8151ae9550d02aa524ca43527f4ac6f3e9c9cacb1359afa624a9210a18e102"};
// Exact read-only palette seed mirror; CI compares it to the owner's seed
// and digest. A locally altered Colors singleton cannot mislabel this root.
var canonicalPalette={"red":"#D16041","orange":"#ED981A","yellow":"#F2BE4E","green":"#9ECE6A","omnitrix":"#00F782","cyan":"#55CFCA","blue":"#5B5FD4","magenta":"#C74EC7","rose":"#C94375","purple":"#A879ED","white":"#DCF3FA","black":"#1B0623","dark":"#16051F"};
var coverage={
    palette:{semantic:"EDITABLE"},
    canvas:{shape:"EDITABLE",positive:"NOT YET SUPPORTED",negative:"NOT YET SUPPORTED",format:"NOT YET SUPPORTED"},
    machine:{universal:"NOT YET SUPPORTED",action:"NOT YET SUPPORTED",special:"NOT YET SUPPORTED",actuators:"NOT YET SUPPORTED"},
    magick:{textures:"CAPTURED NONE; EDITABLE PREVIEW RECIPE",fonts:"EDITABLE TYPOGRAPHY; HASH FX READ-ONLY",icons:"NOT YET SUPPORTED",
        fx:{open:{animation:"NOT YET SUPPORTED",sound:"NOT YET SUPPORTED",glow:"NOT YET SUPPORTED",glitter:"NOT YET SUPPORTED"},
            close:{animation:"NOT YET SUPPORTED",sound:"NOT YET SUPPORTED",glow:"NOT YET SUPPORTED",glitter:"NOT YET SUPPORTED"},
            move:{animation:"NOT YET SUPPORTED",sound:"NOT YET SUPPORTED",glow:"NOT YET SUPPORTED",glitter:"NOT YET SUPPORTED"},
            resize:{animation:"NOT YET SUPPORTED",sound:"NOT YET SUPPORTED",glow:"NOT YET SUPPORTED",glitter:"NOT YET SUPPORTED"},
            steadyGlow:"CAPTURED READ-ONLY"}}};
function copy(value) {return JSON.parse(JSON.stringify(value));}
function original() {
    return {kind:"hologram-widget-look-candidate",version:1,id:"original-post-apollo-shared-widget-look",revision:0,
        scope:{reference:"WindowPanelFrame defaults + WidgetChrome managed heading",
            exclusions:["widget-specific paint and material overrides","window size and placement",
                        "positive and negative geometry","action identity recipes","event FX","icons","font availability"]},
        sections:{
            color:copy(colorReference),
            canvas:{radius:0,chamferCut:0,fillRole:"black",fillOpacity:1,fillVisible:true,
                    borderRole:"cyan",borderWidth:1,borderOpacity:1,borderVisible:true,
                    surfaceOpacity:1,clipContent:false,interiorGlowEnabled:false},
            fonts:{family:"GohuFont 11 Nerd Font Mono",pixelSize:16,bold:false,italic:false,colorRole:"cyan"},
            textures:{applied:false,recipe:null},
            fx:{chassisHalo:{visible:true,colorRole:"cyan",closeSpread:6,closeOpacity:0.38,wideSpread:12,wideOpacity:0.12},
                headingHash:{radius:10,samples:9,opacity:0.84}}
        },coverage:copy(coverage)};
}
function samePalette(doc) {
    const canonical=canonicalPalette;
    const roles=Object.keys(canonical).sort();
    if(!doc || !doc.palette || roles.length!==13 ||
       Object.keys(doc.palette).sort().join(",")!==roles.join(",")) return false;
    return roles.every(role=>String(doc.palette[role]).toUpperCase()===String(canonical[role]).toUpperCase());
}
// Runtime/native fixture reads actual instantiated shared components, not
// VisualLanguage's preferred-but-different halo values or guessed pixels.
function captureShared(frame,heading,visual,palette) {
    if(!frame || !frame.surfaceItem || !heading || !heading.font || !visual || !samePalette({palette:palette})) return null;
    const role=color=>{
        const hex=String(color).toUpperCase();
        const matches=Object.keys(palette).filter(key=>String(palette[key]).toUpperCase()===hex);
        return matches.length===1?matches[0]:null;
    };
    const c=original();
    c.sections.canvas={radius:frame.radius,chamferCut:frame.surfaceItem.chamferCut,
        fillRole:role(frame.fillColor),fillOpacity:frame.fillOpacity,fillVisible:frame.fillVisible,
        borderRole:role(frame.borderColor),borderWidth:frame.borderWidth,borderOpacity:frame.borderOpacity,
        borderVisible:frame.borderVisible,surfaceOpacity:frame.surfaceOpacity,clipContent:frame.clipContent,
        interiorGlowEnabled:frame.managedInteriorGlowEnabled};
    c.sections.fonts={family:heading.font.family,pixelSize:heading.font.pixelSize,bold:heading.font.bold,
        italic:heading.font.italic,colorRole:role(heading.color)};
    c.sections.fx={chassisHalo:{visible:frame.glowVisible,colorRole:role(frame.glowColor),
        closeSpread:frame.closeGlowSpread,closeOpacity:frame.closeGlowOpacity,
        wideSpread:frame.wideGlowSpread,wideOpacity:frame.wideGlowOpacity},
        headingHash:{radius:visual.textHashRadius,samples:visual.textHashSamples,opacity:visual.textHashOpacity}};
    return c;
}
function exactOriginal(candidate) { return !!candidate && JSON.stringify(candidate)===JSON.stringify(original()); }
// This is a separate unsaved authoring snapshot. The existing Hologram
// owner must admit a composed appearance revision before Archive can save
// it. Never use the original palette digest for changed colors.
function derive(baseline,palette,canvas,font,family) {
    if(!exactOriginal(baseline)||!palette||!palette.palette||!canvas||!font)return null;
    const value=copy(baseline);
    value.id="creation-station-look-draft";
    value.parent={id:baseline.id,version:baseline.version,revision:baseline.revision,
        color:copy(colorReference)};
    value.sections.color={kind:"unsaved-color-draft",document:copy(palette)};
    const base=canvas.baseShape || canvas;
    value.sections.canvas.radius=base.cornerRadius;
    value.sections.canvas.chamferCut=base.chamferCut;
    value.sections.fonts.family=family;
    value.sections.fonts.pixelSize=font.size;
    value.sections.fonts.bold=font.bold;
    value.sections.fonts.italic=font.italic;
    value.sections.fonts.colorRole=font.colorRole==="default"?"white":font.colorRole;
    value.sections.textures=canvas.textureEnabled===false || canvas.appliedTexture===null?{applied:false,recipe:null}:
        {applied:true,recipe:copy(canvas.appliedTexture)};
    return value;
}
