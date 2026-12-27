.pragma library

// UI preset slots only: a future exact insert processor must negotiate its
// own safe DSP bounds and custody. No graph or signal is created here.
const effects = Object.freeze(["filter","crusher","distortion","tremolo","freeze"]);
const crusher = Object.freeze(["SHAPE","BEND","CHIP","BIT"]);
const distortion = Object.freeze(["PUSH","DRIVE","BLOW","DESTROY"]);
const defaults = Object.freeze({cutoff:50,resonance:0,crusher:0,distortion:0,tremolo:50,freeze:0});
function read(settings,key) {
    if (!Object.prototype.hasOwnProperty.call(defaults,key))return 0;
    const value=settings?.[key];
    const high=key==="crusher"||key==="distortion"?3:key==="freeze"?50:99,low=key==="freeze"?-50:0;
    return Number.isFinite(value)?Math.max(low,Math.min(high,Math.round(value))):defaults[key];
}
function edit(settings,mode,filterParameter,turns) {
    if (!effects.includes(mode)||!Number.isInteger(turns)||!turns)return settings;
    const key=mode==="filter"?(filterParameter==="resonance"?"resonance":"cutoff"):mode;
    const prior=read(settings,key);
    const value=key==="crusher"||key==="distortion"?((prior+turns)%4+4)%4:key==="freeze"?Math.max(-50,Math.min(50,prior+turns)):Math.max(0,Math.min(99,prior+turns));
    if (value===prior)return settings;
    return Object.assign({},settings,{[key]:value});
}
function resetFreeze(settings) {return Object.assign({},settings,{freeze:0});}
function next(mode) { return effects[(effects.indexOf(mode)+1)%effects.length]; }
function describe(settings,mode,filterParameter) {
    return {mode,parameter:filterParameter,
        cutoff:read(settings,"cutoff"),resonance:read(settings,"resonance"),
        tremolo:read(settings,"tremolo"),freeze:read(settings,"freeze"),
        preset:mode==="crusher"?crusher[read(settings,mode)]
            :mode==="distortion"?distortion[read(settings,mode)]:"",
        presetIndex:read(settings,mode)};
}
