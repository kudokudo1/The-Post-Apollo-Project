// Presentation and bounded exact listing identity, never decoder/transfer authority.
function kind(name) {
    const m=String(name||"").toLowerCase().match(/\.(png|jpe?g)$/);
    return m ? (m[1]==="png"?"png":"jpeg") : "";
}
function receipt(row,folder) {
    if(row?._fileRecord!==true||row.kind!=="f"||row.isDir||row.isParent||!kind(row.name)
            ||typeof folder!=="string"||!folder.startsWith("/")||typeof row.name!=="string"||row.name.includes("/")
            ||row.path!==(folder==="/"?"/":folder+"/")+row.name
            ||!Array.isArray(row.identity)||row.identity.length!==2
            ||!row.identity.every(v=>/^[0-9]+$/.test(v))
            ||!Number.isSafeInteger(row.sizeBytes)||row.sizeBytes<0||!/^-?\d+(?:\.\d+)?$/.test(String(row.modifiedExact))
            ||!/^-?\d+(?:\.\d+)?$/.test(String(row.changeExact))
            ||String(row.permissions||"").length<10||/[xst]/.test(String(row.permissions||"")[3]+String(row.permissions||"")[6]+String(row.permissions||"")[9]))return null;
    function ns(raw){
        const p=String(raw).split("."),frac=(p[1]||"").replace(/0+$/,"");
        if(frac.length>9)return "";
        const digits=(p[0].replace(/^-/,"")+frac.padEnd(9,"0")).replace(/^0+(?=\d)/,"");
        return p[0].startsWith("-")&&digits!=="0"?"-"+digits:digits;
    }
    const m=ns(row.modifiedExact),c=ns(row.changeExact);if(!m||!c)return null;
    return {exact:[String(row.identity[0]),String(row.identity[1]),String(row.sizeBytes),m,c].join(":"),key:JSON.stringify([row.path,row.identity,row.sizeBytes,row.modifiedExact,row.changeExact]),
        path:row.path,folder,name:row.name,args:[row.path,folder,String(row.identity[0]),String(row.identity[1]),String(row.sizeBytes),String(row.modifiedExact),String(row.changeExact)]};
}
function valid(photo,name) {
    return !!photo&&photo.format===kind(name)&&Number.isInteger(photo.width)&&photo.width>0&&photo.width<=192
        &&Number.isInteger(photo.height)&&photo.height>0&&photo.height<=192
        &&typeof photo.png==="string"&&photo.png.length>=32&&photo.png.length<=262144
        &&photo.png.length%4===0&&/^iVBORw0KGgo[A-Za-z0-9+/]*={0,2}$/.test(photo.png);
}
function geometry(w,h,format,photo) {
    // The substrate follows the photo's aspect, not the square carrier hull.
    // Extremely wide/tall images are letterboxed inside the bounded aperture.
    const aspect=photo?.width>0&&photo?.height>0?Math.max(.5,Math.min(2,photo.width/photo.height)):1;
    // Polaroid SX-70/600/i-Type: 88.47×107.52mm paper, 76.81×78.94mm
    // image window (official Polaroid dimensions). Top margin is inferred
    // equal to the side margin; the remaining bottom is therefore 22.75mm.
    const instant=format==="png",wide=landscape(photo);
    // Official portrait print; landscape is an explicit physical adaptation.
    // Keep the extended strip on the bottom, not rotated to a side. A
    // near-square landscape photo still gets a genuinely landscape print;
    // its complete image is fitted in the aperture without cropping.
    const aw=instant&&!wide?76.81:instant?Math.max(1.5,aspect):aspect;
    const ah=instant&&!wide?78.94:1;
    // JPEG carries the same 5.83mm / 88.47mm side-border proportion
    // around all four edges, but keeps its own actual image aspect.
    const m=instant&&!wide?(88.47-76.81)/2:aw*5.83/76.81;
    const bottom=instant?m*(22.75/5.83):m;
    const pad=Math.max(2,Math.min(6,Math.min(w,h)*.04));
    const depth=Math.max(.6,Math.min(2.8,Math.min(w,h)*.019));
    const k=Math.max(0,Math.min((w-2*pad)/(aw+2*m),(h-2*pad-depth)/(ah+m+bottom)));
    const fw=(aw+2*m)*k,fh=(ah+m+bottom)*k;
    return {x:(w-fw)/2,y:(h-fh-depth)/2,width:fw,height:fh,depth,
        apertureX:m*k,apertureY:m*k,apertureWidth:aw*k,apertureHeight:ah*k,bottomMargin:bottom*k,margin:m*k};
}

function landscape(photo){return !!photo&&photo.width>photo.height;}
function rotatedBounds(face,w,h,angle) {
    const a=angle*Math.PI/180,c=Math.cos(a),s=Math.sin(a);
    const points=[];
    for(const x of [face.x,face.x+face.width])
        for(const y of [face.y,face.y+face.height+face.depth])
            points.push({x:w/2+(x-w/2)*c-(y-h/2)*s,y:h/2+(x-w/2)*s+(y-h/2)*c});
    const left=Math.min(...points.map(p=>p.x)),top=Math.min(...points.map(p=>p.y));
    return {x:left,y:top,width:Math.max(...points.map(p=>p.x))-left,
        height:Math.max(...points.map(p=>p.y))-top};
}
