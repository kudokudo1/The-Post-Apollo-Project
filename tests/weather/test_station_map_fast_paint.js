const assert=require("node:assert/strict");
const fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const root=path.resolve(__dirname,"../..");
function load(file){
 const env={};vm.createContext(env);
 vm.runInContext(fs.readFileSync(path.join(root,file),"utf8").replace(/^\.pragma library\s*/m,""),env);
 return env;
}
const map=load("widgets/weather/StationMapProjectionPolicy.js");
const fast=load("widgets/weather/StationBasemapPaintPolicy.js");
const land=load("widgets/weather/StationNaturalEarthLand110.js");
const context=load("widgets/weather/StationNaturalEarthContext110.js");
const smoke=load("services/weather/HmsSmokePolicy.js");
const paths=[];
for(const polygon of land.polygons)for(const ring of polygon)paths.push({points:smoke.unwrapRing(ring),closed:true});
for(const row of [...context.admin0Lines,...context.admin1Lines])paths.push({points:row.line,closed:false});
let checked=0,visible=0,culled=0;
for(const [width,height,zoom,lon,lat] of [[1240,270,1,0,0],[550,430,2.5,70,30],[980,420,8,-130,-60],[510,270,4,150,50],[512,333,4,-150,-50]]){
 const view=fast.viewport(width,height,map.clampView(zoom,lon,lat));
 for(const pathRow of paths){
   const prepared=fast.prepare(pathRow.points,pathRow.closed?4:2);
   assert.ok(prepared);
   for(const offset of [-360,0,360]){
     const expected=pathRow.points.map(p=>map.projectUnwrapped(Number(p[0])+offset,Number(p[1]),width,height,zoom,lon,lat));
     const intersects=!(Math.max(...expected.map(p=>p.x))<0||Math.min(...expected.map(p=>p.x))>width||Math.max(...expected.map(p=>p.y))<0||Math.min(...expected.map(p=>p.y))>height);
     let vertices=[],calls=0,closed=false;
     const ctx={beginPath(){calls++},moveTo(x,y){vertices.push([x,y])},lineTo(x,y){vertices.push([x,y])},closePath(){closed=true}};
     assert.equal(fast.trace(ctx,prepared,offset,view,pathRow.closed),intersects);
     if(intersects){
       assert.equal(calls,1);assert.equal(vertices.length,expected.length);assert.equal(closed,pathRow.closed);
       for(let i=0;i<vertices.length;i++){assert.equal(vertices[i][0],expected[i].x);assert.equal(vertices[i][1],expected[i].y)}
       visible++;
     }else{assert.equal(calls,0);assert.equal(vertices.length,0);culled++;}
     checked++;
   }
 }
}
assert.equal(fast.prepare([[0,0],[1,91]],2),null);
assert.equal(fast.viewport(0,200,{zoom:1,centerLon:0,centerLat:0}),null);
assert.ok(visible>0&&culled>visible);
console.log("EARTH_FAST_PAINT_PASS",checked,visible,culled);
