#!/usr/bin/env python3
"""Strict source metadata, canonical YouTube URL, exact title fallbacks."""
from pathlib import Path
import base64,struct,zlib,json,subprocess
root=Path(__file__).resolve().parents[2]
def chunk(k,d):return struct.pack('>I',len(d))+k+d+struct.pack('>I',zlib.crc32(k+d))
png=base64.b64encode(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',8,8,8,2,0,0,0))+chunk(b'IDAT',zlib.compress((b'\0'+b'\x33\xaa\xff'*8)*8))+chunk(b'IEND',b'')).decode()
js=r'''
const a=require('assert'),fs=require('fs'),vm=require('vm'),P={},Y={Preview:P};vm.runInNewContext(fs.readFileSync(process.argv[1],'utf8').replace(/^\s*\.pragma library\s*$/m,''),P);vm.runInNewContext(fs.readFileSync(process.argv[2],'utf8').replace(/^\s*\.pragma library\s*$/m,'').replace(/^\s*\.import[^\n]*$/m,''),Y);
const id='abcDEFGh_12',host='www.youtube.com',channel='UC'+'A'.repeat(22),base={version:1,videoUrl:'https://youtu.be/'+id,channelId:channel,creator:'Synthetic Creator',videoTitle:'Synthetic Video',eventType:'upload',creatorAvatarPng:process.argv[3],videoThumbnailPng:process.argv[3]},j=v=>JSON.stringify(v);
a.equal(Y.videoUrl(base.videoUrl),'https://www.youtube.com/watch?v='+id);a.equal(Y.videoUrl('https://youtube.com/shorts/'+id),'https://www.youtube.com/shorts/'+id);
for(const url of ['https://youtube.com.attacker.invalid/watch?v='+id,'https://youtube.com@evil.invalid/watch?v='+id,'http://youtu.be/'+id,'https://www.youtube.com/watch?v=bad','https://www.youtube.com/watch?v='+id+'&v=other','https://www.youtube.com/redirect?q='+id,'https://www.youtube.com:443/watch?v='+id,'https://www.youtube.com/watch?v='+id+'#x'])a.equal(Y.videoUrl(url),'');
a(Y.parse(j(base),host));a(!Y.parse(j(base),'evil.youtube.com'));a(!Y.parse(j({...base,channelId:'invented'}),host));a(!Y.parse(j({...base,creatorAvatarPng:'https://external.invalid/avatar.png'}),host));
a.equal(Y.titleFor(j(base),host,'Native title'),'Synthetic Creator // Synthetic Video');for(const [eventType,want] of [['upload','Uploaded'],['live','Is Live'],['went-live','Went Live']])a.equal(Y.titleFor(j({...base,eventType,videoTitle:''}),host,'Native title'),'Synthetic Creator // '+want);
a.equal(Y.titleFor('',host,'Native title'),'Native title');a.equal(Y.titleFor(j({version:1,videoUrl:base.videoUrl,videoTitle:'No creator'}),host,'Native title'),'Native title');a.equal(Y.titleFor(j({version:1,channelId:channel,creator:'Synthetic Creator'}),host,'Native title'),'Native title');
let stripped=JSON.parse(Y.metadataOnly(j(base),host));a(!stripped.creatorAvatarPng&&!stripped.videoThumbnailPng);a(stripped.videoUrl&&stripped.creator);
console.log('YouTube explicit media roles, canonical URL, no inferred title/creator: PASS');
'''
subprocess.run(['node','-e',js,str(root/'services/notifications/NotificationAttachmentPreview.js'),str(root/'services/notifications/YouTubeNotificationMedia.js'),png],check=True)
