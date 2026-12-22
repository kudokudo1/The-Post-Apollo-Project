const fs=require('node:fs'),path=require('node:path'),vm=require('node:vm'),assert=require('node:assert/strict');
const read=p=>fs.readFileSync(path.join(__dirname,'../..',p),'utf8');
const policy=vm.runInNewContext(read('widgets/weather/StationChassisSizePolicy.js').replace(/^\.pragma library/,'')+'\n({frame,leftRcaRails});');
const bank=read('widgets/MediaDeckExternalRcaBank.qml'), station=read('widgets/weather/WeatherStationW.qml');
for(const [w,h] of [[1024,480],[1366,768],[1920,1080],[2560,1440]]) for(const level of ['compact','medium','large','fullscreen']) {
    const frame=policy.frame(level,w,h,9,8,9), rails=policy.leftRcaRails(frame.height,62,62,84);
    assert.ok(rails && rails.input>=70 && rails.output-rails.input===96);
    assert.ok(rails.output+84<=Math.min(frame.height-62-8,456-8));
    const paintWidth=Math.min(frame.width,w-9-48-41), wall=w-9-41-paintWidth;
    assert.ok(wall+1-5.12>=43);
    const hdmi={seat:wall-7.78+.65,top:32-30.36/2,bottom:32+30.36/2};
    assert.ok(hdmi.seat>=40 && hdmi.top>=0 && hdmi.bottom<rails.input);
}
assert.equal(policy.leftRcaRails(310,62,62,84),null);
assert.match(bank,/mountedSocketFrame\(socket,socket\?\.contactCenter/);
assert.match(bank,/rotation: bank.leftMounted \? 90 : -90/);
const {mountedSocketFrame}=vm.runInNewContext(read('widgets/MediaDeckCordGeometry.js')
    .replace(/^\.pragma library/,'')+'\n({mountedSocketFrame})');
for (const scale of [.66,.8,1,1.35]) for (const left of [true,false]) for (let i=0;i<3;i++) {
    const width=22*scale, height=6*scale, wall=145, top=72, pitch=28;
    const lip=height*6.4/6, rotation=left ? 90 : -90;
    const x=wall+(left ? 1-height/2 : height/2-1)-width/2;
    const y=top+(i+.5)*pitch-height/2;
    const mouth=mountedSocketFrame({}, {x:width/2,y:lip}, (_item,px,py)=>({
        x:x+width/2+(left ? -(py-height/2) : py-height/2),
        y:y+height/2+(left ? px-width/2 : -(px-width/2)),
    }));
    assert.equal(mouth.angle,rotation);
    assert.ok(Math.abs(mouth.point.x-(wall+(left ? 1-lip : lip-1)))<1e-9);
    assert.ok(Math.abs(mouth.point.y-(top+(i+.5)*pitch))<1e-9);
}
assert.match(station,/id: weatherRcaOut[\s\S]*?hostId: "weather:out"[\s\S]*?leftMounted: true/);
assert.match(station,/audioSourceSerial:serial,audioSourcePeer:peer/);
assert.match(station,/id:"weather:hdmi-out",connector:"hdmi"/);
assert.match(station,/socketLeftGutter: rcaLeftRails \|\| hdmiLeftFits \? 48 : 8/);
assert.match(station,/mountedSocketFrame\(weatherHdmiOut,weatherHdmiOut.contactCenter/);
assert.match(station,/stationBackground\.x - width \/ 2 - height \/ 2 \+ \.65/);
assert.match(station,/visible:fitted,angle:mouth\?\.angle \?\? 0,seatedMouthDepth/);
assert.match(station,/rotation: 90\s+visible: weatherStation\.menuOpen && stationBackground\.visible\s+&& weatherStation\.hdmiLeftFits/);
console.log('PASS 16 Weather sizes, matching left-facing RCA and HDMI seats, retained Weather audio proof');
