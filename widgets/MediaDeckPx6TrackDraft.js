.pragma library

// Controller-side parameter policy only; the exact native owner applies live requests.
// EQ editing remains with the eighteen physical band controls.
const pages = Object.freeze(["filter","eq","compressor","gain","pan"]);
const channels = Object.freeze(["recorder","library","radio","weather","empress","system"]);
const labels = Object.freeze(["REC","LIB","RAD","WX","EMP","SYS"]);
const romano = Object.freeze(["I","II","III","IV","V","VI"]);
const cutoffs = Object.freeze([20,31,50,63,80,100,125,160,250,400,630,1000,1600,2500,4000,6300,8000,10000,12500,16000,20000]);
const bounds = Object.freeze({filter:[-cutoffs.length,cutoffs.length],compressor:[0,100],gain:[-18,18],pan:[0,100]});
function valid(channel) { return channels.includes(channel); }
function nextPage(current) { return pages[(pages.indexOf(current)+1)%pages.length]; }
function read(settings,channel,page) {
    if (!valid(channel)||!bounds[page]) return 0;
    const [lo,hi]=bounds[page], value=settings?.[channel]?.[page];
    return Number.isFinite(value)?Math.max(lo,Math.min(hi,Math.round(value))):(page==="pan"?50:0);
}
function edit(settings,channel,page,delta) {
    if (!valid(channel)||!bounds[page]||!Number.isInteger(delta)||!delta) return settings;
    const [lo,hi]=bounds[page], previous=read(settings,channel,page);
    const value=Math.max(lo,Math.min(hi,previous+delta));
    if(value===previous) return settings;
    return Object.assign({},settings,{[channel]:Object.assign({},settings?.[channel]??{},{[page]:value})});
}
function describe(settings,channel,page) {
    const track=channels.indexOf(channel);
    if(track<0||!bounds[page])return null;
    const value=read(settings,channel,page);
    const cutoff=value>0?cutoffs[value-1]:value<0?cutoffs[cutoffs.length+value]:0;
    const filter=value<0?"LP":value>0?"HP":"OFF";
    const pretty=page==="filter"?(cutoff?cutoff+" Hz":"OFF"):page==="gain"?(value>0?"+":"")+value+" dB":String(value);
    return {track:romano[track],label:labels[track],page,value,cutoff,filter,pretty};
}
