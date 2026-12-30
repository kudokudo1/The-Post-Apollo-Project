.pragma library

// Deterministic bounded, normalized preview grid. No real input event
// journal, timestamps, device identities, persistence or runtime hooks.
var columns=24;
var rows=16;
var materials=["plastic","fur"];
var bounds={strength:[0,100],rate:[1,100],recovery:[0,100],radius:[1,5]};
function validMaterial(id){return materials.includes(id);}
function recipe(id){
    if(!validMaterial(id))return null;
    return {version:1,material:id,strength:75,rate:25,recovery:20,radius:2,
        response:id==="plastic"?"lighten":"thin"};
}
function validRecipe(value){
    if(!value||Object.keys(value).sort().join(",")!=="material,radius,rate,recovery,response,strength,version"||value.version!==1
            ||!validMaterial(value.material))return false;
    if(!Object.keys(bounds).every(k=>Number.isInteger(value[k])&&value[k]>=bounds[k][0]&&value[k]<=bounds[k][1]))return false;
    return value.material==="plastic"?["lighten","darken"].includes(value.response):value.response==="thin";
}
function blank(){return Array(columns*rows).fill(0);}
function validGrid(grid){return Array.isArray(grid)&&grid.length===columns*rows&&grid.every(v=>Number.isFinite(v)&&v>=0&&v<=1);}
function sample(grid,x,y){
    if(!grid||!Number.isFinite(x)||!Number.isFinite(y))return 0;
    const cx=Math.min(columns-1,Math.max(0,Math.floor(x*columns)));
    const cy=Math.min(rows-1,Math.max(0,Math.floor(y*rows)));
    return grid[cy*columns+cx]??0;
}
function stroke(grid,config,x,y,pressure){
    if(!validRecipe(config)||!validGrid(grid)||![x,y,pressure].every(n=>Number.isFinite(n)&&n>=0&&n<=1))return null;
    const out=grid.slice(),cx=x*columns-.5,cy=y*rows-.5,r=config.radius;
    const increment=config.rate/100*.42*pressure;
    for(let yy=Math.max(0,Math.floor(cy-r));yy<=Math.min(rows-1,Math.ceil(cy+r));yy++){
        for(let xx=Math.max(0,Math.floor(cx-r));xx<=Math.min(columns-1,Math.ceil(cx+r));xx++){
            const d=Math.hypot(xx-cx,yy-cy)/r;
            if(d>=1)continue;
            const i=yy*columns+xx;
            out[i]=Math.min(1,out[i]+increment*(1-d*d));
        }
    }
    return out;
}
function rub(grid,config,x0,y0,x1,y1){
    if(!validRecipe(config)||!validGrid(grid)||![x0,y0,x1,y1].every(n=>Number.isFinite(n)&&n>=0&&n<=1))return null;
    const distance=Math.hypot((x1-x0)*columns,(y1-y0)*rows);
    if(distance<.33)return grid.slice();
    const count=Math.min(64,Math.max(1,Math.ceil(distance/.65)));
    let next=grid;
    for(let i=1;i<=count;i++)next=stroke(next,config,x0+(x1-x0)*i/count,y0+(y1-y0)*i/count,.55);
    return next;
}
function recover(grid,config){
    if(!validRecipe(config)||!validGrid(grid))return null;
    return grid.map(v=>Math.max(0,v-config.recovery/100));
}
function total(grid){return grid.reduce((n,v)=>n+v,0);}
function affected(grid){return grid.filter(v=>v>0).length;}
function peak(grid){return Math.max(...grid);}

// Counted simulated exposures followed by counted recovery intervals. No
// wall-clock reading, input history or changes to a manual exposure grid.
function simulated(config,steps,exposureSteps){
    if(!validRecipe(config)||!Number.isInteger(steps)||steps<0||steps>60
        ||!Number.isInteger(exposureSteps)||exposureSteps<0||exposureSteps>30)return null;
    let grid=blank();
    for(let i=0;i<steps;i++){
        if(i<exposureSteps){
            grid=stroke(grid,config,.5,.5,1);
            grid=rub(grid,config,.38,.45,.62,.55);
        }else grid=recover(grid,config);
    }
    return grid;
}
