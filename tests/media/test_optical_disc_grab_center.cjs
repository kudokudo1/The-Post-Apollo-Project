const {readFileSync} = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const ns = {};
vm.createContext(ns);
vm.runInContext(readFileSync(require('node:path').join(__dirname,'../../widgets/MediaDeckOpticalDropGeometry.js'),'utf8'),ns);
const {carriedCenter,withinSpindle}=ns;
for (const width of [360,520]) {
    const d=width===360 ? 130 : 195;
    const radius=d*.17;
    const face={width:d,height:d}, well={x:850,y:490}, output={width:1800,height:1000};
    const orientations=[[1,0],[-1,0],[0,1],[0,-1]];
    for (const [x,y] of orientations) {
        const offset={x:d*(.5+.39*x),y:d*(.5+.39*y)};
        const pointer={x:well.x+offset.x-d/2,y:well.y+offset.y-d/2};
        assert.equal(withinSpindle(well,pointer,radius),false,'the old pointer test rejects a seated rim-grab');
        assert.equal(withinSpindle(well,carriedCenter(pointer,offset,face,output),radius),true);
        for (const [dx,dy] of orientations) {
            assert.equal(withinSpindle(well,carriedCenter({x:pointer.x+dx*(radius+5),y:pointer.y+dy*(radius+5)},offset,face,output),radius+4),false);
        }
        assert.equal(withinSpindle(well,carriedCenter(well,offset,face,output),radius),false,'pointer over hub but displaced disc must not seat');
    }
    assert.equal(carriedCenter({x:-10000,y:-10000},{x:0,y:0},face,output),null);
    assert.equal(withinSpindle(well,carriedCenter({x:well.x,y:well.y+d},{x:d/2,y:d/2},face,output),radius),false,'lower mouth must not seat');
}
console.log("OPTICAL_GRAB_CENTER_PASS");
