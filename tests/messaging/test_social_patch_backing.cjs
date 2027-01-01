"use strict";
const assert=require("node:assert/strict"),fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const source=fs.readFileSync(path.join(__dirname,"../../widgets/messanger/MessagingW.qml"),"utf8");
const shell=fs.readFileSync(path.join(__dirname,"../../shell.qml"),"utf8");
function block(marker) {
    const start=source.indexOf(marker);assert.ok(start>=0,marker);
    const open=source.indexOf("{",start);let depth=0;
    for(let i=open;i<source.length;i++){
        if(source[i]==="{")depth++;
        if(source[i]==="}")depth--;
        if(!depth)return source.slice(open+1,i);
    }
    throw Error("unclosed "+marker);
}
const rect=(x,y,width,height)=>({x,y,width,height});
const state={socialPatchBacking:null,menuOpen:true,socialReady:true,sharedPositionReady:true,
    sharedPanelX:555,sharedPanelY:666,sharedPanelWidth:700,sharedPanelHeight:800,
    socialWindow:{width:700,height:800,contentItem:{Screen:{name:"HEADLESS-2",virtualX:1920,virtualY:-100}}},
    Quickshell:{screens:[{name:"HEADLESS-1",width:1920,height:1080},{name:"HEADLESS-2",width:1280,height:1024}]},
    Qt:{rect},headerBusy:true,discordWindowConId:77,headerOwner:{invalidate(){throw Error("unexpected invalidation")}},
    updateOpenProviderServiceIds(){},adoptSocialGeometry(){},
};
const ctx=vm.createContext(state);
const method=vm.runInContext("(function(node){"+block("function observeSocialPatchBacking(node)")+"})",ctx);
ctx.observeSocialPatchBacking=method;
const screen=vm.runInContext("(function(){"+block("readonly property var audioPatchScreen:")+"})",ctx);
ctx.audioPatchScreen=screen();
assert.equal(ctx.audioPatchScreen.name,"HEADLESS-2");
const face=vm.runInContext("(function(){"+block("readonly property rect audioPatchFace:")+"})",ctx);
const packet={social:{visible:true,conId:45,rect:rect(2030,-40,600,500)},
    discord:{visible:true,conId:77},fastLeader:"discord",shared:rect(2530,50,400,400),
    nativeStageDirector:true};
const reconcile=vm.runInContext("(function(payload){"+block("function reconcileGroupGeometry(payload)")+"})",ctx);
reconcile(packet); // Existing native owner early return must still observe backing.
assert.deepEqual(face(),rect(110,60,600,500));
const first=ctx.socialPatchBacking;reconcile(packet);assert.equal(first,ctx.socialPatchBacking,"equal samples must not republish");
ctx.sharedPanelX=2999;ctx.sharedPanelWidth=123;ctx.socialWindow.width=123;
assert.deepEqual(face(),rect(110,60,600,500),"guest prediction/desired sizes cannot drag the port");
reconcile({...packet,social:{...packet.social,rect:rect(2090,80,650,520)}});
assert.deepEqual(face(),rect(170,180,650,520),"actual move+resize");
ctx.menuOpen=false;assert.deepEqual(face(),rect(0,0,0,0));
method(null);ctx.menuOpen=true;assert.deepEqual(face(),rect(0,0,0,0),"reopen requires a fresh backing");
method({...packet.social,visible:false});assert.equal(ctx.socialPatchBacking,null);
method({...packet.social,conId:0});assert.equal(ctx.socialPatchBacking,null);
method({...packet.social,rect:rect(2030,-40,0,500)});assert.equal(ctx.socialPatchBacking,null);
method({...packet.social,conId:46});assert.deepEqual(face(),rect(110,60,600,500));
ctx.socialWindow.contentItem.Screen.name="HEADLESS-1";ctx.socialWindow.contentItem.Screen.virtualX=0;ctx.socialWindow.contentItem.Screen.virtualY=0;
ctx.audioPatchScreen=screen();
assert.deepEqual(face(),rect(0,0,0,0),"old receipt must not float on a different output");
method({visible:true,conId:46,rect:rect(100,120,600,500)});assert.deepEqual(face(),rect(100,120,600,500));
assert.match(shell,/id: socialAudioPatch[\s\S]*?sourceScreen: messagingWindow\.audioPatchScreen \?\? messagingWindow\.screen[\s\S]*?face: messagingWindow\.audioPatchFace/);
assert.match(source,/onExited: function\(exitCode,exitStatus\) \{\s*messagingWindow\.observeSocialPatchBacking\(null\)/);
assert.match(source,/onMenuOpenChanged:[\s\S]*?observeSocialPatchBacking\(null\)/);
console.log("SOCIAL_PATCH_BACKING_RECEIPT_PASS exact paired host, dedup, requested geometry isolation, outputs, close/reopen");
