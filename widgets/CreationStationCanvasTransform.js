.pragma library
// All calculations use physical logical pixels, before the preview camera.
// The initial rectangle and modifier state determine each update; no drift
// accumulates from pointer samples or a moving preview.
function clamp(v,lo,hi){return Math.max(lo,Math.min(hi,v));}
function axes(handle){return {x:handle.indexOf("w")>=0?-1:handle.indexOf("e")>=0?1:0,y:handle.indexOf("n")>=0?-1:handle.indexOf("s")>=0?1:0};}
function rotate(x,y,a){return {x:x*Math.cos(a)-y*Math.sin(a),y:x*Math.sin(a)+y*Math.cos(a)};}
function resize(start,handle,dx,dy,shift,alt,limits){
    const ax=axes(handle),a=start.rotation*Math.PI/180;
    if(handle==="move")return {cx:clamp(start.cx+dx,limits.minX,limits.maxX),cy:clamp(start.cy+dy,limits.minY,limits.maxY),w:start.w,h:start.h,rotation:start.rotation};
    const d=rotate(dx,dy,-a),factor=alt?2:1;
    let w=ax.x?start.w+ax.x*d.x*factor:start.w,h=ax.y?start.h+ax.y*d.y*factor:start.h;
    if(shift){
        const sw=w/start.w,sh=h/start.h;
        const proportional=ax.x&&ax.y?(Math.abs(sw-1)>=Math.abs(sh-1)?sw:sh):ax.x?sw:sh;
        const s=clamp(proportional,Math.max(limits.minW/start.w,limits.minH/start.h),Math.min(limits.maxW/start.w,limits.maxH/start.h));
        w=start.w*s;h=start.h*s;
    }else{
        w=clamp(w,limits.minW,limits.maxW);
        h=clamp(h,limits.minH,limits.maxH);
    }
    // A side holds the original opposite edge, a corner the opposite corner.
    // The unhandled axis remains centered under proportional side scaling.
    const off=alt?{x:0,y:0}:rotate(ax.x*(w-start.w)/2,ax.y*(h-start.h)/2,a);
    const cx=start.cx+off.x,cy=start.cy+off.y;
    if(cx<limits.minX||cx>limits.maxX||cy<limits.minY||cy>limits.maxY)return null;
    return {cx:cx,cy:cy,w:w,h:h,rotation:start.rotation};
}
function shapeRect(s){return {cx:s.centerX,cy:s.centerY,w:s.logicalWidth,h:s.logicalHeight,rotation:0};}
function childRect(s,l,kind){
    const positive=kind==="positive";
    return {cx:s.centerX+( (l.centerX??500)/1000-.5)*s.logicalWidth,
        cy:s.centerY+((l.centerY??500)/1000-.5)*s.logicalHeight,
        w:s.logicalWidth*(positive?1000-2*l.insetX:l.width)/1000,
        h:s.logicalHeight*(positive?1000-2*l.insetY:l.height)/1000,rotation:positive?0:l.rotation||0};
}
function limits(s,kind){
    if(kind==="shape")return {minW:80,maxW:640,minH:60,maxH:420,minX:-960,maxX:960,minY:-630,maxY:630};
    const positive=kind==="positive",min=positive ? .1 : .025;
    return {minW:s.logicalWidth*min,maxW:s.logicalWidth,minH:s.logicalHeight*min,maxH:s.logicalHeight,
        minX:s.centerX-s.logicalWidth/2,maxX:s.centerX+s.logicalWidth/2,
        minY:s.centerY-s.logicalHeight/2,maxY:s.centerY+s.logicalHeight/2};
}
function shapePatch(r,s,handle,alt) {
    // Integer center + extent cannot represent half-pixel remainders; preserve
    // anchor exactly by keeping original parity for anchored resize axes.
    const a=handle==="move"?{x:0,y:0}:axes(handle);
    function extent(value,old,axis,lo,hi){
        if(alt||!axis)return clamp(Math.round(value),lo,hi);
        const parity=old%2, mn=lo+(lo%2!==parity?1:0),mx=hi-(hi%2!==parity?1:0);
        return clamp(2*Math.round((value-parity)/2)+parity,mn,mx);
    }
    const w=extent(r.w,s.logicalWidth,a.x,80,640),h=extent(r.h,s.logicalHeight,a.y,60,420);
    const cx=!alt&&a.x?s.centerX+a.x*(w-s.logicalWidth)/2:Math.round(r.cx);
    const cy=!alt&&a.y?s.centerY+a.y*(h-s.logicalHeight)/2:Math.round(r.cy);
    const cap=Math.floor(Math.min(w,h)/2);
    return {logicalWidth:w,logicalHeight:h,centerX:clamp(cx,-960,960),centerY:clamp(cy,-630,630),
        cornerRadius:Math.min(s.cornerRadius,cap),chamferCut:Math.min(s.chamferCut,cap),
        lastRadius:Math.min(s.lastRadius,cap),lastChamfer:Math.min(s.lastChamfer,cap)};
}
function childPatch(r,s,kind){
    const c={centerX:clamp(Math.round(((r.cx-s.centerX)/s.logicalWidth+.5)*1000),0,1000),
        centerY:clamp(Math.round(((r.cy-s.centerY)/s.logicalHeight+.5)*1000),0,1000)};
    if(kind==="positive"){c.insetX=clamp(Math.round((1-r.w/s.logicalWidth)*500),0,450);c.insetY=clamp(Math.round((1-r.h/s.logicalHeight)*500),0,450);}
    else{c.width=clamp(Math.round(r.w/s.logicalWidth*1000),25,1000);c.height=clamp(Math.round(r.h/s.logicalHeight*1000),25,1000);}
    return c;
}

