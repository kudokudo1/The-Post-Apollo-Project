const assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const dir=path.resolve(__dirname,"../../widgets");
const get=name=>fs.readFileSync(path.join(dir,name),"utf8");
const g=vm.createContext({});
vm.runInContext(get("MediaDeckTrayHdmiRail.js").replace(/^\.pragma library\n/,""),g);
for(const width of [191,195,206,229,289,325,492]) {
    for(const scale of [.24,.44,.6,.72,.8]) {
        const usb=Math.max(15,33*scale),hdmi=Math.max(18,usb*1.15);
        const rail=g.place(width,9,usb,hdmi,46);
        assert.ok(rail.fits,"fits at "+width+"/"+scale);
        assert.equal(rail.micX,width-10-usb,"right USB stays put");
        assert.ok(rail.usbX>=63,"clears top physical selector");
        assert.ok(rail.usbX<=Math.round(width*.72-usb/2));
        assert.ok(rail.hdmiX>=rail.usbX+usb+3-.00001);
        assert.ok(rail.micX>=rail.hdmiX+hdmi+3-.00001);
        assert.ok(rail.hdmiX+hdmi/2-33*scale/2>=rail.usbX+usb);
    }
}
assert.equal(g.place(155,9,26.4,30.36,46).fits,false,"reject genuinely blocked rail");
const deck=get("MediaDeckW.qml");
assert.match(deck,/hdmiPort\(contextTrayHdmiBottom, "tray:hdmi", "in", 0, deck\)/);
assert.match(deck,/hdmiPort\(contextTrayHdmiTop, "tray:hdmi-top", "", 180, deck\)/);
assert.match(deck,/id: contextTrayHdmiTop[\s\S]*rotation: 180[\s\S]*visible: contextTrayUsbCMicIn\.visible && deck\.trayTopDigitalRail\.fits/);
assert.doesNotMatch(get("MediaDeckTypedCordRegistry.qml"),/tray:hdmi-top/,"no route authority");
console.log("PASS 35 top-rail size/scale combinations, independent physical HDMI and unchanged bottom HDMI");
