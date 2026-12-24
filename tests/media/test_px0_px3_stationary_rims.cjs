const assert=require('node:assert/strict'), fs=require('node:fs'), vm=require('node:vm'), path=require('node:path');
const read=n=>fs.readFileSync(path.join(__dirname,'../..','widgets',n),'utf8');
const method=(source,name)=>source.match(new RegExp('function '+name+'\\([^]+?\\n    \\}'))[0];
const lib=read('MediaDeckW.qml');
const registry=read('MediaDeckVisualPatchRegistry.qml');
const jack=vm.createContext({}); vm.runInContext(read("MediaDeckJackDimensions.js").replace(/^\.pragma library\n/,""),jack);
const Qt={point:(x,y)=>({x,y})};
const base={Qt,JackDimensions:jack, registry:null, seatedArtInset:.55, scaleFactor:.8};
vm.runInNewContext(method(registry,'normal')+'\n'+method(registry,'fittedSeat'),base);
base.registry=base;
vm.runInNewContext(method(read('MediaDeckApolloSongAnalog.qml'),'descriptor'),base);
for (const scale of [.5,.69,.8,1]) for (const facing of [0,90,-90,180]) {
    base.scaleFactor=scale;
    const lip={x:184,y:76}, axis=base.normal(facing);
    const paintDistance=(contact, shoulder=jack.barrelPaintedShoulder)=>((contact.seat.x-lip.x)*axis.x+(contact.seat.y-lip.y)*axis.y)
        + (shoulder-base.seatedArtInset-contact.extraSeatedOverlap)*scale;
    const parked={id:'hifi:deck-out',angle:facing,point:lip,jointPoint:lip,flushPaintedShoulder:true};
    const before={...parked,flushPaintedShoulder:false,seatedBodyDepth:1};
    assert.ok(Math.abs(paintDistance(base.descriptor(parked), facing===0 ? jack.barrelClipShoulder : (jack.barrelClipShoulder+jack.barrelPaintedShoulder)/2)-(facing===0 ? .15 : 0)*scale)<1e-6);
    assert.ok(paintDistance(base.descriptor(before))<0);
    assert.deepEqual(base.descriptor(before).seat,base.descriptor(parked).seat);
}
assert.match(lib,/jointPoint:deck.paintedJackLip\(hifiDeckOutCollar\),\s*flushPaintedShoulder:true/);
assert.match(lib,/flushPaintedShoulder: grip.housing === jackHousing/);
assert.match(lib,/nativeHeadSeat: !contextNativeOwner && exposed\s*\? digitalMountedPaintSeat\(socket,socket.contactCenter,point\)/);
const rca={Qt,fittingKind:'rca:video',scaleFactor:.8};
vm.runInNewContext(method(read('MediaDeckRcaLead.qml'),'contact'),rca);
for (const scale of [.5,.69,.8,1]) for (const facing of [0,90,-90,180]) {
    rca.scaleFactor=scale;
    const paintedLip={x:100,y:200};
    const row={kind:'rca:video',angle:facing,seat:{x:107,y:225},
        nativeHeadSeat:{point:paintedLip,host:'dock',paintZ:3}};
    const contact=rca.contact(row), axis=base.normal(facing);
    assert.equal(contact.nativeHeadSeat.host,'dock');
    assert.equal(contact.nativeHeadSeat.paintZ,3);
    assert.equal(contact.insertionLip,row.seat);
    assert.deepEqual(contact.nativeHeadSeat.point,Qt.point(paintedLip.x-axis.x*10*scale,paintedLip.y-axis.y*10*scale));
    assert.equal(rca.contact({...row,nativeHeadSeat:null}).nativeHeadSeat,null);
}
console.log('PASS actual PX-0 shoulder at outside rim without moving fit point; PX-3 RCA global and mounted datums matched');
