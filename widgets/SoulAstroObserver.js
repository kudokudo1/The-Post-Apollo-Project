// Existing CPU++ Places owner is the sole source. No lookup, writes,
// location inference or durable copy of coordinates for linked Live guides.
function admittedPlace(state,place){
    if(!["ready","saving"].includes(state)||!place||place.source!=="MANUAL"||
        !Number.isFinite(place.latitude)||!Number.isFinite(place.longitude)||
        Math.abs(place.latitude)>90||Math.abs(place.longitude)>180)return null;
    return {lat:place.latitude,lon:place.longitude};
}
function draftGuide(mode,place,utc){
    if(!place||!["fixed","live"].includes(mode))return null;
    return mode==="fixed"?{mode:"fixed",observer:"cpu",lat:place.lat,lon:place.lon,utc:utc}:{mode:"live",observer:"cpu"};
}
function resolve(guide,place){
    if(guide?.mode==="live"&&guide.observer==="cpu")
        return place?{mode:"live",observer:"cpu",lat:place.lat,lon:place.lon}:null;
    return guide??null;
}
if(typeof module!=="undefined")module.exports={admittedPlace,draftGuide,resolve};
