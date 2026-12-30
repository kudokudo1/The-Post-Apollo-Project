#!/usr/bin/env python3
"""Exact dual-holder native deadline and bounded focus lease, synthetic clock."""
from pathlib import Path
import subprocess
root=Path(__file__).resolve().parents[2]
js=r'''
const a=require('assert'),fs=require('fs'),vm=require('vm');const src=fs.readFileSync(process.argv[1],'utf8');
function method(name){const p=src.indexOf('function '+name+'('),o=src.indexOf('{',p);let d=0;for(let i=o;i<src.length;i++){if(src[i]==='{')d++;else if(src[i]==='}'&&!--d)return src.slice(p,i+1)}throw Error(name)}
let now=1000;const model=(rows)=>({rows,get count(){return this.rows.length;},get(i){return this.rows[i]},setProperty(i,k,v){this.rows[i][k]=v}});
const c={Date:{now:()=>now},Number,Math,Object,String,popupHeldDeadline:Number.MAX_SAFE_INTEGER,maxReplyFocusHoldMs:120000,popupExpirationHold:null,replyFocusHold:null,activeNotifications:model([{id:'A',expiresAt:5000}]),notifications:model([{id:'A'}]),liveExternalNotifications:{A:{replyEpoch:1,replyDisabled:false,expiresAt:5000,replyFocusBudgetMs:120000}},indexOfNotification:(m,id)=>m.rows.findIndex(r=>r.id===id)};
c.inlineReplyCapability=(id)=>{const e=c.liveExternalNotifications[id];return e&&!e.replyDisabled&&e.expiresAt>now&&c.indexOfNotification(c.notifications,id)>=0?{epoch:e.replyEpoch}:null};
vm.createContext(c);vm.runInContext(['topPopupId','pausePopupExpiration','resumePopupExpiration','beginReplyFocusHold','endReplyFocusHold','syncReplyFocusHold'].map(method).join('\n'),c);
a(c.pausePopupExpiration('A'));a(c.beginReplyFocusHold('A',1));a.equal(c.replyFocusHold.remaining,4000);now=2000;a(c.resumePopupExpiration('A'));a.equal(c.liveExternalNotifications.A.expiresAt,c.popupHeldDeadline);now=3000;a(c.endReplyFocusHold('A',1));a.equal(c.liveExternalNotifications.A.expiresAt,7000);a.equal(c.liveExternalNotifications.A.replyFocusBudgetMs,118000);
// Focus first, then pointer hover: one native budget transfers back on blur.
a(c.beginReplyFocusHold('A',1));a(c.pausePopupExpiration('A'));now=4000;a(c.endReplyFocusHold('A',1));a.equal(c.popupExpirationHold.nativeRemaining,4000);a.equal(c.liveExternalNotifications.A.expiresAt,c.popupHeldDeadline);now=5000;a(c.resumePopupExpiration('A'));a.equal(c.liveExternalNotifications.A.expiresAt,9000);a.equal(c.liveExternalNotifications.A.replyFocusBudgetMs,117000);
// Cumulative cap cannot be reset by blur/refocus.
a(c.beginReplyFocusHold('A',1));now+=117001;c.syncReplyFocusHold();a.equal(c.replyFocusHold,null);a.equal(c.liveExternalNotifications.A.replyFocusBudgetMs,0);a.equal(c.liveExternalNotifications.A.expiresAt,now+4000);a(!c.beginReplyFocusHold('A',1));now+=4001;a(!c.beginReplyFocusHold('A',1));
// Source closes or removes event while holding: no resurrection.
c.liveExternalNotifications.A={replyEpoch:2,expiresAt:now+3000,replyFocusBudgetMs:120000};a(!c.beginReplyFocusHold('A',1));a(c.beginReplyFocusHold('A',2));delete c.liveExternalNotifications.A;c.syncReplyFocusHold();a.equal(c.replyFocusHold,null);a(!c.liveExternalNotifications.A);
console.log('Native reply deadline transfer, cumulative bound, exact remaining, stale closure: PASS');
'''
subprocess.run(['node','-e',js,str(root/'services/notifications/NotificationsService.qml')],check=True)
