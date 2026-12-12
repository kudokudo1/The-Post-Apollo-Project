// Candidate presentation only. The owner supplies current exact-pair evidence.
const reserve = 56;
function validRect(r) {
    return !!r && ["x","y","width","height"].every(k=>Number.isInteger(r[k])) &&
        r.width>0 && r.height>0 &&
        [r.x,r.y,r.width,r.height,r.x+r.width,r.y+r.height].every(v=>v>=-2147483648 && v<=2147483647);
}
function exact(a,b) {
    return validRect(a)&&validRect(b)&&["x","y","width","height"].every(k=>a[k]===b[k]);
}
function id(v) { return Number.isSafeInteger(v)&&v>0; }
function project(host,rail,inset,top) {
    if(!validRect(host)||!Number.isInteger(rail)||rail<40||rail>500||
       !Number.isInteger(inset)||inset<0||inset>20||(top!==0&&top!==reserve)||
       host.width<rail+260||host.height<260) return null;
    const g={x:host.x+rail+inset,y:host.y+top+inset,
        width:host.width-rail-2*inset,height:host.height-top-2*inset};
    return validRect(g)&&g.width>=200&&g.height>=200?g:null;
}
function empty(state) {
    return {state,headerHeight:0,guest:null,rail:{x:0,y:0,width:0,height:0},
        band:{x:0,y:0,width:0,height:0}};
}
function layout(s) {
    if(!s||s.open!==true) return empty("CLOSED");
    if(s.external!==true||s.phone===true||s.settings===true||s.publisher===true)
        return empty("OUT_OF_SCOPE");
    if(!id(s.hostId)||!id(s.guestId)||s.hostId===s.guestId||
       s.hostVisible!==true||s.guestVisible!==true||
       s.hostShell!=="xdg_shell"||s.guestShell!=="xdg_shell"||
       (s.requested!==true&&s.requested!==false)) return empty("HOLD");
    const top=s.requested?reserve:0, guest=project(s.host,s.rail,s.inset,top);
    if(!guest||!exact(guest,s.guest)) return empty("HOLD");
    if(s.requested) {
        const a=s.ack;
        if(!a||a.protocol!=="header-v2"||a.active!==true||
           a.hostId!==s.hostId||a.guestId!==s.guestId||!id(s.epoch)||!id(s.requestId)||
           a.epoch!==s.epoch||a.requestId!==s.requestId||a.rail!==s.rail||
           a.inset!==s.inset||a.reserve!==reserve||!exact(a.host,s.host)||!exact(a.guest,s.guest))
            return empty("HOLD");
    }
    return {state:s.requested?"V2":"V1",headerHeight:top,guest,
        rail:{x:0,y:top,width:s.rail,height:s.host.height-top},
        band:{x:0,y:0,width:top?s.host.width:0,height:top}};
}
