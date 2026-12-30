.pragma library

// A title gesture carries output-local placement intent only. Neither this
// policy nor the shared pointer grip owns a layer surface or persistence.
function validRect(r){return !!r&&[r.x,r.y,r.width,r.height].every(Number.isFinite)&&r.width>0&&r.height>0;}
function freeze(output,rect,area,footprint,margins){
    if(typeof output!=="string"||!output||!validRect(rect)||!validRect(area)||!footprint||!margins||
       ![footprint.width,footprint.height,margins.left,margins.bottom].every(Number.isFinite)||
       footprint.width<=0||footprint.height<=0||footprint.width>area.width||footprint.height>area.height||
       area.x<rect.x||area.y<rect.y||area.x+area.width>rect.x+rect.width||area.y+area.height>rect.y+rect.height)return null;
    return {output:output,outputX:rect.x,outputY:rect.y,screenWidth:rect.width,screenHeight:rect.height,
        areaX:area.x,areaY:area.y,areaWidth:area.width,areaHeight:area.height,
        width:footprint.width,height:footprint.height,left:margins.left,bottom:margins.bottom};
}
function valid(s){
    return !!s&&typeof s.output==="string"&&!!s.output&&
        [s.outputX,s.outputY,s.screenWidth,s.screenHeight,s.areaX,s.areaY,s.areaWidth,s.areaHeight,s.width,s.height,s.left,s.bottom].every(Number.isFinite)&&
        s.screenWidth>0&&s.screenHeight>0&&s.areaWidth>0&&s.areaHeight>0&&s.width>0&&s.height>0&&s.width<=s.areaWidth&&s.height<=s.areaHeight&&
        s.areaX>=s.outputX&&s.areaY>=s.outputY&&s.areaX+s.areaWidth<=s.outputX+s.screenWidth&&s.areaY+s.areaHeight<=s.outputY+s.screenHeight;
}
function same(a,b){return valid(a)&&valid(b)&&Object.keys(a).length===Object.keys(b).length&&Object.keys(a).every(k=>a[k]===b[k]);}
function resolve(start,current,dx,dy,button){
    if(!same(start,current)||![dx,dy].every(Number.isFinite))return null;
    const moved=Math.abs(dx)>=6||Math.abs(dy)>=6;
    if(button==="right"&&!moved)return {operation:"reset",args:{}};
    if(button!=="left"||!moved)return null;
    return {operation:"move",args:{output:start.output,x:start.outputX+start.left+dx,
        y:start.outputY+start.screenHeight-start.bottom-start.height+dy}};
}
