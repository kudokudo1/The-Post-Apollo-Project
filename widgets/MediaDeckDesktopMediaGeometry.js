.pragma library
.import "../components/PhysicalPhotoPrintPolicy.js" as Photo

var parkedScale = .62;
var maxItems = 32;

function ready(row, output, width, height) {
    const pose = row?.pose;
    const receipt = row?.receipt;
    if (!row || row.state !== "ready" || typeof row.id !== "string" || !row.id
            || !output || !pose || pose.output !== output || pose.screenWidth !== width
            || pose.screenHeight !== height || !receipt
            || typeof receipt.identity !== "string" || !receipt.identity
            || ![width,height,pose.x,pose.y,row.size].every(Number.isFinite)
            || width <= 0 || height <= 0 || row.size <= 0)
        return null;
    const tape = receipt.kind === "cassette",photo=receipt.kind==="photo";
    if (tape ? typeof receipt.folder !== "string" || !receipt.folder.startsWith("/") :
            !["take","optical-written","photo"].includes(receipt.kind) || typeof receipt.uri !== "string" || !receipt.uri.startsWith("file:///")) return null;
    const w = tape ? 225.5*row.size : row.size;
    const h = tape ? 132.5*row.size : row.size;
    if(photo&&(!row.photo||!Photo.valid(row.photo.photo,receipt.name)||!Number.isFinite(receipt.angle)))return null;
    const x = pose.x, y = pose.y;
    if (w < 24 || h < 16 || w > width || h > height || x < 0 || y < 0
            || x+w*parkedScale > width || y+h*parkedScale > height) return null;
    return {row,tape,photo,w,h,x,y};
}

function items(rows,output,width,height) {
    if (!Array.isArray(rows)) return [];
    const unique = Object.create(null);
    const result = [];
    for (const row of rows.slice(0,maxItems)) {
        const item=ready(row,output,width,height);
        if (!item || unique[row.id]) continue;
        unique[row.id] = true;
        result.push(item);
    }
    return result;
}

function bodyRects(item) {
    const scale=Number.isFinite(item.viewScale) ? item.viewScale : parkedScale;
    const w=item.w*scale, h=item.h*scale;
    if(item.photo){
        const face=Photo.geometry(w,h,Photo.kind(item.row.receipt.name),item.row.photo.photo);
        return Photo.rotatedBands(face,w,h,item.row.receipt.angle);
    }
    if (item.tape) {
        const rect=(x,y,a,b,subtract=false)=>({x:x*w,y:y*h,width:a*w,height:b*h,subtract});
        return [
            rect(.024,0,.952,.04), rect(.005,.04,.99,.92), rect(.024,.96,.952,.04),
            rect(.163,.794,.018,.031,true),rect(.665,.794,.018,.031,true),
            rect(.265,.771,.027,.046,true),rect(.555,.771,.027,.046,true)
        ];
    }
    const out=[];
    // Conservative bands approximate the solid printed circle without grabbing
    // the square corners, transparent spindle hole, or painted underside shadow.
    const count=24;
    for (let i=0;i<count;i++) {
        const a=i/count, b=(i+1)/count;
        const side=Math.max(Math.abs(a-.5),Math.abs(b-.5));
        const half=Math.sqrt(.25-side*side);
        if (half>0) out.push({x:w*(.5-half),y:h*a,width:2*w*half,height:h/count});
    }
    out.push({x:w*.438,y:h*.438,width:w*.124,height:h*.124,subtract:true});
    return out;
}

function contains(rects,x,y) {
    let hit=false;
    for (const r of rects) if (x>=r.x && x<r.x+r.width && y>=r.y && y<r.y+r.height)
        hit = !r.subtract;
    return hit;
}

function maskRects(item) {
    const all = bodyRects(item);
    const output=[];
    // Subtract holes per token before combining across items: an overlapping
    // lower saved record can still own input through an upper record’s hole.
    for (const r of all.filter(a=>!a.subtract)) {
        let pieces=[r];
        for (const gap of all.filter(a=>a.subtract)) {
            const next=[];
            for (const p of pieces) {
                const l=Math.max(p.x,gap.x), t=Math.max(p.y,gap.y);
                const b=Math.min(p.y+p.height,gap.y+gap.height), e=Math.min(p.x+p.width,gap.x+gap.width);
                if (l>=e || t>=b) {next.push(p); continue;}
                next.push(...[
                    {x:p.x,y:p.y,width:p.width,height:t-p.y},
                    {x:p.x,y:b,width:p.width,height:p.y+p.height-b},
                    {x:p.x,y:t,width:l-p.x,height:b-t},
                    {x:e,y:t,width:p.x+p.width-e,height:b-t}
                ].filter(q=>q.width>0 && q.height>0));
            }
            pieces=next;
        }
        output.push(...pieces);
    }
    return output.map(p=>{
        const x=Math.ceil(item.x+p.x),y=Math.round(item.y+p.y);
        return {x,y,width:Math.floor(item.x+p.x+p.width)-x,height:Math.round(item.y+p.y+p.height)-y};
    }).filter(p=>p.width>0 && p.height>0);
}

function masks(items) {
    const result=[];
    for (const item of items) result.push(...maskRects(item));
    return result;
}

function dragRect(item,pointer,pick,scale) {
    const w=item.w*scale, h=item.h*scale;
    return { x:pointer.x-pick.x*w, y:pointer.y-pick.y*h, width:w, height:h };
}


function photoBounds(item){
    const scale=Number.isFinite(item.viewScale)?item.viewScale:parkedScale,w=item.w*scale,h=item.h*scale;
    const face=Photo.geometry(w,h,Photo.kind(item.row.receipt.name),item.row.photo.photo);
    return Photo.rotatedBounds(face,w,h,item.row.receipt.angle);
}
function clampPhoto(row,pose,width,height){
    if(!row?.photo||!Photo.valid(row.photo.photo,row.receipt.name))return null;
    const b=photoBounds({row:row,w:row.size,h:row.size,viewScale:1});
    const l=Math.max(0,-b.x),t=Math.max(0,-b.y),r=Math.min(width-row.size,width-b.x-b.width),bottom=Math.min(height-row.size,height-b.y-b.height);
    return l<=r&&t<=bottom?{x:Math.max(l,Math.min(r,pose.x)),y:Math.max(t,Math.min(bottom,pose.y))}:null;
}
