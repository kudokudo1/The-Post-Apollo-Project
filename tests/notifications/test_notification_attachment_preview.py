#!/usr/bin/env python3
"""Bounded local PNG thumbnails, never body-count interpretation or remote fetch."""
from pathlib import Path
import base64,json,struct,subprocess,zlib
root=Path(__file__).resolve().parents[2]
def chunk(kind,body):
 return struct.pack('>I',len(body))+kind+body+struct.pack('>I',zlib.crc32(kind+body))
def png(w,h):
 return base64.b64encode(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+chunk(b'IDAT',zlib.compress((b'\0'+b'\xff\x00\x00'*w)*h))+chunk(b'IEND',b'')).decode()
js=r'''
const fs=require('fs'),vm=require('vm'),a=require('assert');const P={};vm.runInNewContext(fs.readFileSync(process.argv[1],'utf8').replace(/^\s*\.pragma library\s*$/m,''),P);
const data=JSON.parse(process.argv[2]),p=(items,count=4)=>JSON.stringify({version:1,count,items});
const items=[{index:2,png:data.small},{index:1,png:data.small}];
a.deepStrictEqual(JSON.parse(P.normalize(p(items),'im.received')).items.map(x=>x.index),[1,2]);
a.equal(P.normalize(p(items),'generic'),'');a.equal(P.normalize('3 photos','im.received'),'');
a.equal(P.normalize(p([{index:1,png:'https://remote.invalid/a.png'}]),'im.received'),'');
a.equal(P.normalize(p([{index:1,png:data.large}]),'im.received'),'');
a.equal(P.normalize(p([{index:1,png:data.small},{index:1,png:data.small}]),'im.received'),'');
a.deepStrictEqual(JSON.parse(P.countOnly(p(items),'im.received')),{version:1,count:4,items:[]});
a.equal(P.normalize(p([],1001),'im.received'),'');
a(P.imageOnly(p(items),''));a(!P.imageOnly(p(items),'4 photos'));
const explicit=JSON.stringify({version:1,count:4,items,attachmentOnly:true});
a(P.imageOnly(explicit,'4 photos'));a(!P.imageOnly(explicit,'Other text'));a(!P.imageOnly(explicit,'3 photos'));
a.equal(JSON.parse(P.countOnly(explicit,'im.received')).attachmentOnly,true);a.equal(P.normalize(p([{index:5,png:data.small}]),'im.received'),'');
console.log('Notification PNG bounded, exact, source-only attachment policy: PASS');
'''
subprocess.run(['node','-e',js,str(root/'services/notifications/NotificationAttachmentPreview.js'),json.dumps({'small':png(32,24),'large':png(161,24)})],check=True)

# Preserve canonical filled star path and verify hollow outline has the same
# exact quadratic contour, stroke-only with no fill operation.
star_js=r'''
const fs=require('fs'),vm=require('vm'),a=require('assert');const p={};vm.runInNewContext(fs.readFileSync(process.argv[1],'utf8').replace(/^\s*\.pragma library\s*$/m,''),p);
function recorder(){const calls=[];const ctx=Object.fromEntries(['save','restore','translate','rotate','beginPath','moveTo','quadraticCurveTo','closePath','fill','stroke'].map(k=>[k,(...args)=>calls.push([k,...args])]));return [ctx,calls];}
const [fill,f]=recorder(),[outline,o]=recorder();p.fill(fill,9,9,8,'#00ffff');p.outline(outline,9,9,8,'#00ffff',1.5);
const coords=x=>x.filter(y=>['moveTo','quadraticCurveTo','closePath'].includes(y[0]));a.deepStrictEqual(coords(f),coords(o));a(f.some(x=>x[0]==='fill'));a(!o.some(x=>x[0]==='fill'));a(o.some(x=>x[0]==='stroke'));a.equal(outline.strokeStyle,'#00ffff');a.equal(outline.lineWidth,1.5);
console.log('Hollow canonical star exact contour, stroke only: PASS');
'''
subprocess.run(['node','-e',star_js,str(root/'components/MediaDeckCelestialStar.js')],check=True)
