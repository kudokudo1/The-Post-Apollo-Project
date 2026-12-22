const fs=require('node:fs'),path=require('node:path'),vm=require('node:vm'),assert=require('node:assert/strict');
const read=f=>fs.readFileSync(path.join(__dirname,'../../widgets',f),'utf8');
const qml=read('MediaDeckRubberLead.qml');
const eraser=qml.slice(qml.indexOf('        function maskSolid('),qml.lastIndexOf('\n    }'));
function raster(aperture, solids=[], cut={x:90,y:55,width:230,height:110}) {
    let clip=null, current=[];
    const seen={clip:null,erased:false,solids:0}, ctx={
        save(){}, restore(){}, beginPath(){current=[];},
        rect(x,y,w,h){current.push({x,y,width:w,height:h});},
        clip(){clip=current.slice();seen.clip=clip;},
        moveTo(){},lineTo(){},closePath(){},
        fill(){seen.erased=this.globalCompositeOperation==='destination-out';seen.solids++;}
    };
    vm.runInNewContext(eraser,{ctx,hiddenByCase:cut,Qt:{rect:(x,y,width,height)=>({x,y,width,height})},extraPaintSolids:solids,
        hiddenCaseCorner:8,hiddenCaseAperture:aperture});
    return seen;
}
let state=raster({x:90,y:83,width:230,height:29});
assert.equal(state.erased,true);
assert.deepEqual(state.clip.map(({x,y,width,height})=>[x,y,width,height]),[[90,55,230,28],[90,112,230,53]]);
state=raster({x:110,y:83,width:200,height:29});
assert.deepEqual(state.clip.map(({x,y,width,height})=>[x,y,width,height]),
    [[90,55,230,28],[90,112,230,53],[90,83,20,29],[310,83,10,29]]);
state=raster({x:90,y:83,width:230,height:0});
assert.equal(state.clip,null);
assert.equal(raster({x:90,y:83,width:230,height:0},
    [{face:{x:10,y:30,width:20,height:15},corner:2}]).solids,2);
assert.equal(raster({x:90,y:83,width:230,height:0},
    [{face:{x:10,y:30,width:20,height:15},corner:2}],null).solids,1);
const chord=read('MediaDeckApolloSongCord.qml'), deck=read('MediaDeckW.qml');
assert.match(chord,/cover \? cover.owner\?\.externalCordAperture\s*\?\? Qt.rect\(0,0,0,0\) : lead.routeAperture/);
assert.match(deck,/outputSocketPoint\(housing,0,housing.apertureTop\)/);
assert.match(deck,/outputSocketPoint\(housing,housing.width,housing.apertureBottom\)/);
const projector=deck.match(/function detachedReceiverPaintSolid\([^]+?\n    \}/)[0];
const api=vm.runInNewContext(projector+';({detachedReceiverPaintSolid})',{
    Qt:{rect:(x,y,width,height)=>({x,y,width,height})},deck:{receiverFaceCornerCut:2}
});
const host={visible:true,leftBand:13,rightBand:25,faceTop:5,
    body:{x:580,y:137,width:240,height:70},
    hasExactOriginOn: output=>output?.name==='right'};
const output={name:'right',x:500,y:10};
const result=api.detachedReceiverPaintSolid(host,output);
assert.deepEqual(Object.values(result.face),[80,127,240,70]);
assert.equal(api.detachedReceiverPaintSolid(host,{...output,name:'left'}),null);
assert.equal(api.detachedReceiverPaintSolid({...host,visible:false},output),null);
assert.equal(api.detachedReceiverPaintSolid({...host,body:null},output),null);
host.body.x=470; // partially outside recommended viewport; retain real chamfer geometry
assert.equal(api.detachedReceiverPaintSolid(host,output).face.x,-30);
console.log('PASS actual Canvas eraser preserves full and partial openings without exposing opaque hull');
