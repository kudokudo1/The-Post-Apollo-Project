const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const ctx=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname,"../../widgets/messanger/SocialExternalHeaderPolicy.js"),"utf8"),ctx);
const plain=x=>JSON.parse(JSON.stringify(x));
function fixture(x=120,y=110,w=1000,h=700,rail=110,inset=1,requested=true) {
    const host={x,y,width:w,height:h},top=requested?56:0;
    const guest={x:x+rail+inset,y:y+top+inset,width:w-rail-2*inset,height:h-top-2*inset};
    return {open:true,external:true,requested,hostVisible:true,guestVisible:true,
        hostShell:"xdg_shell",guestShell:"xdg_shell",hostId:81,guestId:92,epoch:1,requestId:2,
        host,guest,rail,inset,ack:{protocol:"header-v2",active:true,hostId:81,guestId:92,
        epoch:1,requestId:2,rail,inset,reserve:56,host:{...host},guest:{...guest}}};
}
function overlap(a,b) {
    return a.width>0&&a.height>0&&b.width>0&&b.height>0&&a.x<b.x+b.width&&
        b.x<a.x+a.width&&a.y<b.y+b.height&&b.y<a.y+a.height;
}
let n=0;
for(const rail of [40,110,500])for(const inset of [0,1,20])
for(const [x,y] of [[0,0],[-1920,120],[240,-1080]])
for(const [w,h] of [[rail+260,Math.max(260,256+2*inset)],[1400,900]])
for(const requested of [false,true]) {
    const s=fixture(x,y,w,h,rail,inset,requested),l=plain(ctx.layout(s));
    assert.equal(l.state,requested?"V2":"V1");assert.deepEqual(l.guest,s.guest);
    assert.equal(l.headerHeight,requested?56:0);assert.equal(l.rail.y,l.headerHeight);
    assert.equal(l.rail.height,h-l.headerHeight);
    const local={...s.guest,x:s.guest.x-x,y:s.guest.y-y};
    assert(!overlap(l.rail,local));assert(!overlap(l.band,local));assert(!overlap(l.rail,l.band));n++;
}
const bad=[s=>s.ack=null,s=>s.ack.active=false,s=>s.ack.epoch++,s=>s.ack.requestId++,
    s=>s.ack.hostId++,s=>s.ack.guestId++,s=>s.ack.rail++,s=>s.ack.inset++,s=>s.ack.reserve=0,
    s=>s.ack.protocol="v1",s=>s.guestId++,s=>s.guest.y++,s=>s.ack.guest.height--,
    s=>s.host.width--,s=>s.guestVisible=false,s=>s.hostVisible=false,s=>s.guestShell="xwayland",
    s=>s.hostId=s.guestId,s=>s.host.x=0.5,s=>s.host.height=250,s=>s.requested=false,
    s=>s.requested="true",s=>s.rail=39,s=>s.inset=21];
for(const change of bad){const s=fixture();change(s);const l=ctx.layout(s);
    assert.equal(l.state,"HOLD");assert.equal(l.headerHeight,0);assert.equal(l.rail.width+l.band.width,0);assert.equal(l.guest,null);}
for(const key of ["phone","settings","publisher"]){const s=fixture();s[key]=true;assert.equal(ctx.layout(s).state,"OUT_OF_SCOPE");}
const s=fixture();s.open=false;assert.equal(ctx.layout(s).state,"CLOSED");
console.log("SOCIAL_EXTERNAL_HEADER_POLICY_PASS projections="+n+" rejected="+bad.length);
