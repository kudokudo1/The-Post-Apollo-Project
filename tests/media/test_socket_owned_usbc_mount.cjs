const {readFileSync}=require('node:fs');
const {join}=require('node:path');
const vm=require('node:vm');
const assert=require('node:assert/strict');
const read=name=>readFileSync(join(__dirname,'../..',name),'utf8');
const geo=vm.runInNewContext(read('widgets/MediaDeckCordGeometry.js').replace(/^\.pragma library/,'')
    +'\n({mountedSocketFrame,mountedPoint})');
const deck=read('widgets/MediaDeckW.qml');
const socket=read('widgets/MediaDeckUsbCSocket.qml');
assert.match(deck,/component MediaDeckUsbCReceptacle: MediaDeckUsbCSocket/);
assert.match(socket,/contactCenter: Qt.point\(width\/2,mouthEntry\)/);
assert.match(socket,/mouthArtworkEntry: 3/);
assert.match(socket,/mouthArtworkHeight: 8/);
assert.match(socket,/\(height-mouthPaintHeight\)\/2/);
const svg=read("assets/icons/hifi-usbc-receptacle.svg");
assert.match(svg,/viewBox="0 0 34 8"/);
assert.match(svg,/<rect x="2\.6" y="3" width="28\.8" height="2\.15"/);
const poseIn=socket.match(/function poseIn\([^]+?\n    \}/)[0];
for (const scale of [.66,1,1.35]) for (const [turn,outward] of [
    [0,[0,-1]],[90,[1,0]],[180,[0,1]],[270,[-1,0]],
]) for (const height of [5.5,6.48,8,10]) {
    const angle=turn*Math.PI/180;
    const parent={}, project=(x,y)=>({x:114+(x*Math.cos(angle)-y*Math.sin(angle))*scale,
        y:213+(x*Math.sin(angle)+y*Math.cos(angle))*scale});
    const local={x:16.5,y:height*3/8};
    const terminal={parent,x:0,y:0,width:33,height,rotation:turn,scale,transformOrigin:4,
        contactOutward:{x:0,y:-1},mapToItem:(dst,x,y)=>{assert.equal(dst,parent);return project(x,y);}};
    const pose=vm.runInNewContext(poseIn+';poseIn(parent,{x:27,y:72});',
        {parent,socket:terminal,contactCenter:local,Cord:geo,Qt:{point:(x,y)=>({x,y})}});
    const expected=project(local.x,local.y);
    assert.equal(pose.point.x,expected.x+27);
    assert.equal(pose.point.y,expected.y+72);
    assert.deepEqual([pose.outward.x,pose.outward.y],outward);
}
for (const host of ['widgets/CameraW.qml','widgets/AppControlW.qml','widgets/CredenzaW.qml',
    'widgets/TasksW.qml','widgets/TimeW.qml','widgets/weather/WeatherStationW.qml',
    'widgets/MediaDeckWidgetPatchBay.qml','modules/Trash.qml']) {
    const qml=read(host);
    assert.match(qml,/MediaDeckUsbCSocket \{/);
    assert.match(qml,/\.poseIn\(/);
    assert.doesNotMatch(qml,/contactInset:/);
    assert.match(qml,/outward: (?:pose|usbCPose)\?\.outward/);
}
console.log('PASS USB-C window adapters and shared painted contact in four directions at three scales');
