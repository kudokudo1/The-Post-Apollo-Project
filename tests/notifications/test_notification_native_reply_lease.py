#!/usr/bin/env python3
"""Actual notification owner methods with synthetic native QObject boundary/clock."""
from pathlib import Path
import subprocess
root=Path(__file__).resolve().parents[2]
js=r'''
const fs=require('fs'),a=require('assert'),vm=require('vm');const src=fs.readFileSync(process.argv[1],'utf8');
function method(name){const p=src.indexOf('function '+name+'('),o=src.indexOf('{',p);let d=0;for(let i=o;i<src.length;i++){if(src[i]==='{')d++;else if(src[i]==='}'&&!--d)return src.slice(p,i+1)}throw Error(name)}
const P={};vm.runInNewContext(fs.readFileSync(process.argv[2],'utf8').replace(/^\.pragma library\s*/,''),P);
let now=1000,expired=0,sends=0;const model=rows=>({rows,get count(){return this.rows.length},get(i){return this.rows[i]},remove(i){this.rows.splice(i,1)},setProperty(i,k,v){this.rows[i][k]=v}});
const c={Date:{now:()=>now},Number,Object,String,Math,RollingPolicy:P,historyEnabled:true,policyReady:true,policyStatus:'ready',nativeReplyEpoch:0,nativeReplyHistoryLeaseMs:900000,maxRetainedNativeReplies:32,maxReplyFocusHoldMs:120000,replyFocusHold:null,liveExternalNotifications:{},externalActionsRevision:0,notifications:model([]),activeNotifications:model([]),pendingPolicyIntakeEntries:[],pendingPolicyDeliveryIds:[],normalize:v=>v,timeoutFor:()=>5000,shouldBlockNotification:()=>false,shouldSuppress:()=>false,shouldSuppressScoped:()=>false,markNotificationsChanged:()=>{},scheduleHistorySave:()=>{},pruneHistoryAttachmentPreviews:()=>{},syncReplyFocusHold:()=>{},endReplyFocusHold:()=>{},replaceModelEntry:(m,i,v)=>m.rows[i]=v,NotificationsBackend:{NotificationsConverter:{convert:n=>n.payload}},Qt:{callLater:()=>{}}};
c.root=c;vm.createContext(c);vm.runInContext(['indexOfNotification','inlineReplyProvider','trackExternalNotification','inlineReplyCapability','inlineReplyUnavailable','expireExternalNotifications','releaseExternalNotification','queueNativeRevision','applyNativeRevision','dispatchInlineReply'].map(method).join('\n'),c);
function record(id,offered=true,source='Discord',scope='A'){return {id,notificationId:id,source,sourceId:source,websiteHost:'',context:{notificationScope:{conversationId:scope}},title:'Synthetic',message:'Synthetic',createdAt:now,expiresAt:now+5000,eventRevision:1,inlineReplyOffered:offered,inlineReplyReceipt:''}}
function native(r){return {payload:r,hasInlineReply:r.inlineReplyOffered,inlineReplyPlaceholder:'Synthetic',closed:{connect(){}},expire(){expired++},sendInlineReply(text){a.equal(text,'explicit');sends++}}}
function admit(r){const n=native(r);c.notifications.rows.push(r);c.activeNotifications.rows.push(r);c.trackExternalNotification(r.id,n,r);return n}
const m=admit(record('live')),unsupported=admit(record('unsupported',false)),phone=admit(record('phone',true,'BlueFerry'));
const first=c.inlineReplyCapability('live').epoch;a(!c.inlineReplyCapability('unsupported'));a(!c.inlineReplyCapability('phone'));
a(c.inlineReplyUnavailable('unsupported').includes('DOES NOT OFFER'));
now+=6000;c.activeNotifications.rows=[];c.expireExternalNotifications();a.equal(expired,2);a(c.inlineReplyCapability('live'));a.equal(c.inlineReplyUnavailable('unsupported'),'');a(c.inlineReplyUnavailable('phone').includes('NOT GRANTED'));
// Same exact native sender revises; the old token is rejected and a fresh
// capability is admitted only after current scope/policy/receipt checks.
m.payload={...m.payload,message:'Revised'};c.queueNativeRevision('live');a(!c.inlineReplyCapability('live'));a(c.applyNativeRevision('live'));const second=c.inlineReplyCapability('live').epoch;a(second>first);a(!c.dispatchInlineReply('live',first,'explicit'));a.equal(sends,0);a(c.dispatchInlineReply('live',second,'explicit'));a.equal(sends,1);a(!c.dispatchInlineReply('live',second,'explicit'));
m.payload={...m.payload,message:'Again'};c.queueNativeRevision('live');a(c.applyNativeRevision('live'));a(!c.inlineReplyCapability('live'));
const changed=admit(record('changed'));changed.payload=record('changed',true,'Discord','B');c.queueNativeRevision('changed');a(!c.applyNativeRevision('changed'));a(!c.inlineReplyCapability('changed'));
const remove=admit(record('removed'));c.notifications.rows=c.notifications.rows.filter(r=>r.id!=='removed');c.activeNotifications.rows=c.activeNotifications.rows.filter(r=>r.id!=='removed');c.expireExternalNotifications();a(!c.liveExternalNotifications.removed);
const fresh=admit(record('fresh'));c.releaseExternalNotification('fresh');a(!c.inlineReplyCapability('fresh'));a(c.inlineReplyUnavailable('fresh').includes('NO LONGER AVAILABLE'));
const retained=admit(record('retained'));now+=900001;c.expireExternalNotifications();a(!c.inlineReplyCapability('retained'));
for(let i=0;i<35;i++)admit(record('bounded'+i));a.equal(Object.values(c.liveExternalNotifications).filter(v=>v.retainedReply).length,32);
console.log('Actual native owner: popup-independent offered reply lease, stale/changed scope and spent rejection, expiry/removal/closure, 32 cap: PASS');
'''
subprocess.run(['node','-e',js,str(root/'services/notifications/NotificationsService.qml'),str(root/'services/notifications/NotificationRollingPolicy.js')],check=True)
