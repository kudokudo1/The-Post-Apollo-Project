const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const widgets = path.join(__dirname,"../../widgets");
const ns = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(widgets,"MediaDeckOpticalDropGeometry.js"),"utf8"),ns);
const {carriedCenter,withinSpindle} = ns;
const pin = {x:550,y:820}, screen = {width:1800,height:1440};
for (const diameter of [130,195,195*152.4/120]) {
    const face={width:diameter,height:diameter};
    for (const [x,y] of [[-1,0],[1,0],[0,-1],[0,1],[-.707,-.707],[0,0]]) {
        const grab={x:diameter*(.5+.38*x),y:diameter*(.5+.38*y)};
        const mouse={x:pin.x+grab.x-diameter/2,y:pin.y+grab.y-diameter/2};
        const at = (px,py) => carriedCenter({x:px,y:py},grab,face,screen);
        assert.equal(withinSpindle(pin,at(mouse.x,mouse.y),14),true);
        assert.equal(withinSpindle(pin,at(mouse.x+16,mouse.y),14),false);
        assert.equal(withinSpindle(pin,at(mouse.x+16,mouse.y),18),true);
        assert.equal(withinSpindle(pin,at(mouse.x+20,mouse.y),18),false);
        if (x || y) assert.equal(withinSpindle(pin,at(pin.x,pin.y),18),false);
        assert.equal(at(-1,-1),null);
    }
}
const deck=fs.readFileSync(path.join(widgets,"MediaDeckW.qml"),"utf8");
const top=deck.slice(deck.indexOf("function sharedPortableDiscDrop("),deck.indexOf("id: px7TopSettle"));
assert.match(top,/carriedCenter\(pointer,o,source\.parkedRect,screen\)/);
assert.match(top,/withinSpindle\(pin,carriedCenter,gate\)/);
assert.match(top,/!released \|\| \(held && px7TopHover\.stack === px7SeatedDiscs\)/);
console.log("PX7_TOP_DISC_GRAB_CENTER_PASS");
