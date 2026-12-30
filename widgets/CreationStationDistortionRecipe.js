.pragma library

// All coordinates are normalized to the authored specimen, not the desktop.
// Inverse map: each output location asks where its source ink came from.
var kinds=["glitch","ripple","twist","burst","manifest"]
var limits={strength:[0,1000],frequency:[1,12],centerX:[0,1000],centerY:[0,1000],durationMs:[100,5000]}
function defaults(){return {kind:"ripple",strength:500,frequency:4,centerX:500,centerY:500,durationMs:1000,easing:"smooth"}}
function normalize(raw){
    if(!raw||!kinds.includes(raw.kind)||!["linear","smooth","out"].includes(raw.easing))return null
    const v={kind:raw.kind,easing:raw.easing}
    for(const k of Object.keys(limits)){
        if(!Number.isInteger(raw[k])||raw[k]<limits[k][0]||raw[k]>limits[k][1])return null
        v[k]=raw[k]
    }
    return v
}
function clamp(v){return Math.max(0,Math.min(1,v))}
function phase(recipe,elapsed){return clamp(elapsed/recipe.durationMs)}
function ease(t,kind){t=clamp(t);return kind==="linear"?t:kind==="out"?1-Math.pow(1-t,3):t*t*(3-2*t)}
function hash(n){const a=Math.sin(n*127.1+311.7)*43758.5453123;return a-Math.floor(a)}
function frame(recipe,p){
    let e=ease(p,recipe.easing),s=recipe.strength/1000
    return {p:e,s:s,cx:recipe.centerX/1000,cy:recipe.centerY/1000,f:recipe.frequency,
        opacity:recipe.kind==="manifest"?1-s*(1-e):1}
}
function sourceAt(kind,x,y,a,aspect){
    if(a.s===0||a.p>=1)return [x,y]
    let dx=(x-a.cx)*aspect,dy=y-a.cy,r=Math.hypot(dx,dy),decay=1-a.p
    if(kind==="glitch"){
        const row=Math.floor(y*a.f*10), tick=Math.floor(a.p*28)
        const band=hash(row+tick*83)
        return [x+(band<.58?(hash(row*3+tick*43)-.5)*.29*a.s*decay:0),y]
    }
    if(kind==="manifest"){
        const scale=1-.50*a.s*decay
        return [a.cx+(x-a.cx)/scale+Math.sin(y*6.283*a.f+a.p*9)*.065*a.s*decay,
            a.cy+(y-a.cy)/scale]
    }
    if(kind==="twist"){
        const angle=(.8+.6*a.f)*a.s*decay*Math.exp(-r*r*9)
        return [a.cx+(dx*Math.cos(angle)-dy*Math.sin(angle))/aspect,
            a.cy+dx*Math.sin(angle)+dy*Math.cos(angle)]
    }
    if(r<.00001)return [x,y]
    let delta=0
    if(kind==="ripple"){
        const front=a.p*1.05, d=r-front
        delta=Math.sin(d*6.283*a.f)*.085*a.s*Math.exp(-d*d*35)*decay
    }else if(kind==="burst"){
        const front=a.p*1.12,d=r-front
        delta=-.19*a.s*Math.exp(-d*d*45)*Math.sin(Math.PI*a.p)*Math.cos(d*6.283*a.f*.75)
    }
    const nr=Math.max(0,r+delta)
    return [a.cx+dx*nr/r/aspect,a.cy+dy*nr/r]
}
