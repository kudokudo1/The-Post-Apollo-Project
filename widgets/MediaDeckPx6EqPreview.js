.pragma library

// Three knob settings, not measured EQ or a DSP transfer function.
const bands = Object.freeze(["low","mid","high"]);
const labels = Object.freeze({recorder:"REC",library:"LIB",radio:"RAD",
    weather:"WX",empress:"EMP",system:"SYS"});
function setting(presets, channel, band) {
    const value = presets?.[channel + "/" + band];
    return Number.isFinite(value) ? Math.max(-18,Math.min(18,Math.round(value))) : 0;
}
function dialAngle(value, maximum=18) { return value / maximum * 132; }
function describe(channels, presets, key) {
    if (typeof key !== "string") return null;
    const parts=key.split("/");
    if (parts.length!==2 || !channels.includes(parts[0]) || !bands.includes(parts[1])) return null;
    const channel=parts[0],band=parts[1];
    if (!labels[channel]) return null;
    const gains=bands.map(name=>setting(presets,channel,name));
    const index=bands.indexOf(band), value=gains[index];
    return {channel,track:channels.indexOf(channel)+1,label:labels[channel],band,
        index,gains,value,angle:dialAngle(value),valueText:(value>0?"+":"")+value+" dB"};
}
function heightAt(value) {
    return .5-.40*Math.max(-18,Math.min(18,value))/18;
}
