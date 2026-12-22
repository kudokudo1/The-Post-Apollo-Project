const fs=require('node:fs'),path=require('node:path'),vm=require('node:vm'),assert=require('node:assert/strict');
const read=f=>fs.readFileSync(path.join(__dirname,'../../widgets',f),'utf8');
const qml=read('MediaDeckRubberLead.qml');
const eraser=qml.slice(qml.indexOf('        const cut = hiddenByCase;'),qml.lastIndexOf('\n    }'));
function raster(aperture) {
    let clip=null, current=[];
    const seen={clip:null,erased:false}, ctx={
        save(){}, restore(){}, beginPath(){current=[];},
        rect(x,y,w,h){current.push({x,y,width:w,height:h});},
        clip(){clip=current.slice();seen.clip=clip;},
        moveTo(){},lineTo(){},closePath(){},
        fill(){seen.erased=this.globalCompositeOperation==='destination-out';}
    };
    vm.runInNewContext(eraser,{ctx,hiddenByCase:{x:90,y:55,width:230,height:110},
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
const chord=read('MediaDeckApolloSongCord.qml'), deck=read('MediaDeckW.qml');
assert.match(chord,/cover \? cover.owner\?\.externalCordAperture\s*\?\? Qt.rect\(0,0,0,0\) : lead.routeAperture/);
assert.match(deck,/outputSocketPoint\(housing,0,housing.apertureTop\)/);
assert.match(deck,/outputSocketPoint\(housing,housing.width,housing.apertureBottom\)/);
console.log('PASS actual Canvas eraser preserves full and partial openings without exposing opaque hull');
