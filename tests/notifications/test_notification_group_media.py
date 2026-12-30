#!/usr/bin/env python3
"""Exact typed group identity, photo and member collection; no inferred title."""
from pathlib import Path
import base64,struct,zlib,subprocess
r=Path(__file__).resolve().parents[2]
def chunk(k,d):return struct.pack('>I',len(d))+k+d+struct.pack('>I',zlib.crc32(k+d))
png=base64.b64encode(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',8,8,8,2,0,0,0))+chunk(b'IDAT',zlib.compress((b'\0'+b'\xee\x44\x22'*8)*8))+chunk(b'IEND',b'')).decode()
js=r'''
const a=require('assert'),fs=require('fs'),vm=require('vm'),P={},S={},G={Thumbnail:P,Scope:S};
function load(path,ctx){vm.runInNewContext(fs.readFileSync(path,'utf8').replace(/^\s*\.pragma library\s*$/m,'').replace(/^\s*\.import[^\n]*$/mg,''),ctx)}
load(process.argv[1],P);load(process.argv[2],S);load(process.argv[3],G);
const png=process.argv[4],scope={conversationType:'group',conversationId:'g1',conversationName:'Example group',senderId:'m1',senderName:'Member One'},payload={version:1,groupId:'g1',memberCount:6,members:[{id:'m1',name:'Member One',avatarPng:png},{id:'m2',name:'Member Two'}]},j=JSON.stringify;
a.equal(G.titleFor(G.describe(scope,j(payload)),'Original'),'Example group // Member One');a.equal(G.titleFor(G.describe({...scope,senderName:''},''),'Original'),'Original');
a.equal(G.titleFor(G.describe({},''),'Original // Text'),'Original // Text');a.equal(G.describe({...scope,conversationType:'direct'},j(payload)),null);a.equal(G.describe({...scope,groupId:'other'},j(payload)),null);
a(G.parse(j(payload),scope));a(G.parse(j({...payload,avatarPng:png}),scope));a(!G.parse(j({...payload,groupId:'other'}),scope));a(!G.parse(j({...payload,members:null}),scope));a(!G.parse(j({...payload,members:[payload.members[0],payload.members[0]]}),scope));a(!G.parse(j({...payload,members:[{id:'m1',avatarPng:'https://bad.invalid/x'}]}),scope));a(!G.parse(j({...payload,avatarPng:'/tmp/avatar'}),scope));
const stripped=JSON.parse(G.metadataOnly(j({...payload,avatarPng:png}),scope));a(!stripped.avatarPng&&!stripped.members[0].avatarPng);a.equal(stripped.memberCount,6);a.equal(stripped.members[0].name,'Member One');a(G.describe(scope,'')&&!G.describe(scope,'').media);
console.log('Typed group title, group/member media, invalid/mismatch, legacy fallback and history pruning: PASS');
'''
subprocess.run(['node','-e',js,str(r/'services/notifications/NotificationAttachmentPreview.js'),str(r/'services/notifications/NotificationScopePolicy.js'),str(r/'services/notifications/NotificationGroupMedia.js'),png],check=True)
for file in ['modules/Notifications.qml','widgets/notifications/NotificationsHubW.qml']:
 t=(r/file).read_text();assert 'NotificationGroupAvatar {' in t and 'GroupMedia.titleFor(' in t and 'youtube"?null:GroupMedia.describe' in t
