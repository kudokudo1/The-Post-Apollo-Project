import QtQuick
import Quickshell
import qs.components

// Existing owner callbacks only. A route describes its canonical lifecycle
// and original invocation. This aggregates admission and terminal evidence;
// no read/protected grant/retry is invented, and unrelated generations cannot
// complete an earlier gesture.
Scope {
    id: root
    property string currentScope:""
    readonly property alias lifecycle: life
    readonly property bool busy: life.busy
    property var members:[]
    property int verified:0
    property int total:0
    property bool failed:false
    RepeatOperationLifecycle{id:life}

    function detach(member) {
        if (!member || !member.callback) return;
        try { member.life.phaseChanged.disconnect(member.callback); } catch(e){}
        try { member.life.generationChanged.disconnect(member.callback); } catch(e){}
        try { member.life.progressChanged.disconnect(member.callback); } catch(e){}
        member.callback=null;
    }
    function cancel() {
        if (!life.busy)return;
        for(const m of members)detach(m);
        members=[];
        life.invalidate(life.ticket);
    }
    onCurrentScopeChanged: {if (busy) cancel();else life.reset();}
    Component.onDestruction: {for (const m of members) detach(m);}

    function measure() {
        if(!life.busy||total<1)return;
        const sum=members.reduce((v,m)=>v+m.progress,0);
        life.advance(life.ticket,sum/total);
    }
    function settle(member) {
        if(!life.busy||member.done)return;
        if(member.life.generation!==member.generation){
            member.done=true;failed=true;
        } else {
            const measured=Number(member.life.progress);
            if(Number.isFinite(measured)&&measured>=0)
                member.progress=Math.max(member.progress,Math.min(1,measured));
            if(member.life.phase==="running"){measure();return;}
            member.done=true;
            if(member.life.phase==="success"){verified++;member.progress=1;}
            else failed=true;
        }
        detach(member);
        measure();
        if(members.every(m=>m.done))life.complete(life.ticket,failed?"failure":"success");
    }

    function invoke(routes) {
        if(busy || !currentScope || !Array.isArray(routes) || !routes.length)return false;
        const exact=life.begin(currentScope);
        total=routes.length;verified=0;failed=false;
        // All members exist before any can synchronously settle.
        members=routes.map(route=>({route:route,life:route.life,generation:-1,done:false,callback:null,progress:0}));
        life.advance(exact,0);
        let admitted=false;
        for(const member of members) {
            const owned=member.life;
            if(!owned || typeof owned.generation!=="number" || typeof member.route.invoke!=="function") {
                // Preserve an existing unqualified callback, but never
                // claim that its effect was measured.
                if(typeof member.route.invoke==="function") {
                    try{member.route.invoke();}catch(e){}
                }
                member.done=true;failed=true;continue;
            }
            const before=owned.generation;
            try{member.route.invoke();}catch(e){}
            if(!life.busy || life.ticket!==exact)return admitted;
            if(owned.generation!==before+1){
                member.done=true;failed=true;continue;
            }
            admitted=true;
            member.generation=owned.generation;
            member.callback=function(){root.settle(member);};
            owned.phaseChanged.connect(member.callback);
            owned.generationChanged.connect(member.callback);
            owned.progressChanged.connect(member.callback);
            settle(member);
        }
        if(life.busy && members.every(m=>m.done))
            life.complete(exact,failed?"failure":"success");
        return admitted;
    }
}
