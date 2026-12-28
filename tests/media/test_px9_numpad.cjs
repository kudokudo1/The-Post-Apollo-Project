const assert=require("node:assert/strict"), fs=require("node:fs"), vm=require("node:vm"), p=require("node:path");
const root=p.join(__dirname,"../.."), read=f=>fs.readFileSync(p.join(root,f),"utf8");
const m=vm.runInNewContext(read("components/Px9NumericEntry.js")+"\n({keys,press,value,envelope})");
assert.deepEqual(Array.from(m.keys),["7","8","9","4","5","6","1","2","3","","0","C"]);
assert.equal(m.press("01","2"),"012"); assert.equal(m.press("012","4"),"012");
assert.equal(m.press("123","C"),""); assert.equal(m.press("12","T"),"12");
assert.equal(m.value("012"),12); assert.equal(m.value("0"),null);
const q=read("components/MediaDeckOpticalNumpad.qml");
const actions=q.slice(q.indexOf("    function input("),q.indexOf("    component Cap"));
for (const available of [false,true]) {
    const c={Entry:m,digits:"",feedback:"",cueAvailable:available,results:[]};
    c.cueRequested=(index)=>c.results.push(index);
    vm.createContext(c); vm.runInContext(actions,c);
    c.input("4"); c.input("2"); assert.deepEqual(c.results,[]);
    c.submit(); assert.deepEqual(c.results,available?[42]:[]);
    if(!available) assert.equal(c.feedback,"NO NUMBERED CUE SOURCE");
    c.input("C"); c.submit(); assert.equal(c.feedback,"ENTER A NUMBER");
}
assert.doesNotMatch(actions,/\b(?:play|seek|load)\s*\(/);
console.log("PASS PX-9 key order, bounded numeric entry/clear, exact declared cue gate and no transport");

// Reserve the largest supported 152.4mm disc in every form. Measure
// the same horizontal layout formula used by the production spindle.
function fixedLane(chassisWidth, chassisHeight) {
    const d=Math.floor(Math.min(195,chassisWidth*.675,chassisHeight-30-34));
    const center=Math.max(chassisWidth*.64,Math.min(chassisWidth*.69,chassisWidth-Math.max(4,chassisWidth*.03)-d/2));
    return m.envelope(13,44,center,d*1.27,chassisHeight-36);
}
assert.equal(fixedLane(198,240).width,23);
assert.equal(fixedLane(289,260).width,42);
assert.equal(fixedLane(289,260).fits,false);
assert.equal(fixedLane(310,260).fits,true);
console.log("PASS fixed largest-media keepout: 23px compact, 42px standard, wider chassis fit");

const layout=vm.runInNewContext(read("components/Px9NumericEntry.js")+"\n(mountedLane)");
let mounted=0;
for(let w=148;w<=340;w+=4) for(let h=144;h<=440;h+=4) {
    const d=Math.floor(Math.min(195,w*.675,h-64));
    const cx=Math.max(w*.64,Math.min(w*.69,w-Math.max(4,w*.03)-d/2));
    const cy=30+Math.max(d/2,Math.min(h-64-d/2,h*.35-30));
    const box=layout(w,h-34,cy+d*.145,cx,cy,d,d*1.27);
    if(!box.fits) continue;
    mounted++;
    const closest=(b,r)=>Math.hypot(cx-Math.max(b[0],Math.min(cx,b[2])),
        cy-Math.max(b[1],Math.min(cy,b[3])))<r;
    const top=box.y+4, capW=(box.width-12)/3, capH=(box.gridHeight-24)/4;
    assert.ok(box.y>cy+d*.145);
    assert.ok(box.y+box.height<=h-34);
    assert.ok(!closest([box.x,box.y,box.x+box.width,box.y+box.height],d/2));
    for(let i=0;i<12;i++){
        const x=box.x+4+(i%3)*(capW+2),y=top+Math.floor(i/3)*(capH+2);
        const square=Math.min(capW,capH), scale=square/18;
        const sx=x+(capW-square)/2, sy=y+(capH-square)/2;
        const face=[sx+3*scale,sy+2*scale,sx+15*scale,sy+13*scale];
        if(i!==2) assert.ok(!closest(face,d*.635),`${w},${h},${i}`);
        else {
            // A partially occluded corner is intentional; the 9 stays readable and clickable.
            const cx=sx+9*scale, cy=sy+9*scale;
            assert.ok(!closest([cx,cy,cx,cy],d*.635),`${w},${h},9 center`);
        }
    }
}
assert.ok(mounted>1500);
const expanded=layout(289,383,174.275,199.41,127.5,195,247.65);
assert.ok(expanded.fits);
assert.equal(expanded.width%1,.5,"expand the overall right edge once by a half pixel over the former integral width");
console.log("PASS mounted circle clearance: full-size CD and other caps clear; 9 center clear after proportional enlargement");

const deck=read("widgets/MediaDeckW.qml");
const faceActions=deck.slice(deck.indexOf("                function faceIntent("),deck.indexOf("                HoverHandler {\n                    id: opticalFaceHover"));
const r={deck:{opticalBlankDisc:null},faceMediaBusy:false, opticalTakePort:{media:null,
    canRun:()=>true,invoke:(action)=>r.track.push("take:"+action)},
    tinyVideo:{selected:false,media:null,canRun:()=>true,scrubTicket:"exact",scrubPosition:1000,scrubDuration:12500,
      run:(action)=>r.track.push("video:"+action),seekOwnedDvd:(id,f)=>r.track.push([id,f])},
    opticalTransport:{seat:null,canRun:()=>true, run:(action)=>r.track.push("library:"+action)},track:[]};
vm.createContext(r);vm.runInContext(faceActions,r);
assert.equal(r.runFaceIntent("play",{}),false);
r.opticalTransport.seat={id:"owned"};
r.runFaceIntent("play",r.opticalTransport.seat);
r.tinyVideo.selected=true;
r.tinyVideo.media={id:"DVD"};
assert.equal(r.runFaceIntent("play",r.opticalTransport.seat),false);
r.runFaceIntent("pause",r.tinyVideo.media);
r.runFaceIntent("rewind5",r.tinyVideo.media);
r.runFaceIntent("forward5",r.tinyVideo.media);
r.faceMediaBusy=true;
assert.equal(r.runFaceIntent("stop",r.tinyVideo.media),false);
assert.deepEqual(JSON.parse(JSON.stringify(r.track)),["library:play","video:pause",["exact",0],["exact",.48]]);
console.log("PASS optical face transports use only the exact seized receipt and ignore busy/replaced media");

assert.match(q,/\bItem\s*\{\s*id: pad/,"the chassis shows through between individual buttons");
assert.match(q,/component Cap:\s*ActionButton/,"share the M badge's molded button");
assert.match(q,/height: width\s+scale: footprint \/ width/,"each painted and interactive key stays square");
assert.match(q,/legend: cell\.modelData === "" \? "T" : cell\.modelData === "0" \? "O"/);
assert.match(q,/available: true \/\/ T is a physical key/);
assert.match(q,/onTriggered: if \(cell\.modelData !== ""\) pad\.input\(cell\.modelData\)/,"the O-shaped key still sends numeric zero");
console.log("PASS no surrounding pad, shared separate square caps, T–O–C legends without new transport");

assert.match(q,/Colors\.forestPlastic\("post-apollo-black"\)/);
assert.match(q,/plasticMaterial: pad\.capMaterial/);
assert.match(q,/moldedStateRimOnly: true/,"hover and press keep the dark plastic face");
for (const [state,color] of [["idle","cyan"],["hover","yellow"],["pressed","magenta"]])
    assert.match(q,new RegExp(`${state}ForegroundColor: Colors\\.${color}`));
assert.doesNotMatch(q,/Colors\.orange|capAmber/);
assert.match(q,/contentGlowEnabled: true/,"illuminate the legend");
assert.match(q,/objectName: "opticalKeyUnderglow"[\s\S]*?keyCap\.plasticFaceTop \+ keyCap\.artworkFaceHeight[\s\S]*?visible: keyCap\.available[\s\S]*?keyCap\.contentGlowColor/,"the same state illuminates below the cap only, including the unassigned T");
assert.match(q,/Colors.hifiBrushedKeyMaterial\(originalMaterial,capAlloy\)/);
assert.match(q,/anchors.horizontalCenterOffset: -pad.columnSpread\*\(2-cell.index%3\)\/2/);
console.log("PASS shared Shift brushed caps with reactive legends and under-cap light; left/middle spread only");

// Enter is below T with its left edge, taller and wider than a digit.
// Use spare vertical cell room before compressing the four rows.
assert.match(q,/Math\.min\(capWidth, \(pad\.gridBaseHeight-16\)\/\(4\+enterRatio\)\)/);
assert.match(q,/enterHeight: mounted \? grid\.capHeight\*grid\.enterRatio : 20/);
assert.match(q,/height: pad\.enterHeight/);
assert.match(q,/x: \(grid\.capWidth-digitSize\)\/2 \+ \(enterWidth-width\)\/2/);
for (let w=41.5;w<=89.5;w++) for(let h=62;h<=126;h++) {
    const capW=(w-12)/3, ratio=1.2+.4*Math.max(0,Math.min(1,(h-62)/64));
    const key=Math.min(capW,(h-16)/(4+ratio));
    const enterW=Math.min((w-8)*.58,key*1.85+2);
    assert.ok(4+(4+ratio)*key+8<=h-4+1e-8);
    assert.ok(enterW>key && ratio>1);
}
console.log("PASS Enter follows T's left edge, is bigger, and T remains unassigned");
const spacing=vm.runInNewContext(read("components/Px9NumericEntry.js")+"\n({mountedLane,transportLift,cueLane,readoutLane,stereoLane})");
let roomy=0, compact=0, cueCount=0;
for(let w=148;w<=340;w+=4) for(let h=144;h<=440;h+=4){
    const d=Math.floor(Math.min(195,w*.675,h-64));
    const cx=Math.max(w*.64,Math.min(w*.69,w-Math.max(4,w*.03)-d/2));
    const cy=30+Math.max(d/2,Math.min(h-64-d/2,h*.35-30));
    const mediaBottom=cy+(cy-d*.635>=0&&cy+d*.635<=h-34?d*.635:d/2);
    for(const receipt of [0,22]){
        const lift=spacing.transportLift(h,30,mediaBottom,receipt);
        assert.ok(lift>=0&&lift<=30);
        if(lift>0) assert.ok(h-34-lift>=mediaBottom+receipt+2-1e-7);
        const bottom=h-34-receipt-(receipt?lift:0);
        const lane=spacing.mountedLane(w,bottom,cy+d*.145,cx,cy,d,d*1.27);
        let key=0;
        if(lane.fits){
            key=Math.min((lane.width-12)/3,(lane.gridHeight-16)/(4+1.2+.4*Math.max(0,Math.min(1,(lane.gridHeight-62)/64))));
            assert.ok(lane.enterDrop>=0&&lane.enterDrop<=2*key+1e-8);
            assert.ok(lane.y+lane.height<=bottom+1e-8);
            if(lane.enterDrop>=2*key-1e-8) roomy++;else compact++;
        }
        const right=lane.fits?lane.x+lane.width:4;
        const readout=spacing.readoutLane(w,right,h-34-lift,mediaBottom,receipt,key);
        const priorCue=spacing.cueLane(w,right,h-34-lift,mediaBottom,receipt,key);
        if(readout.fits) {
            assert.ok(readout.y>=mediaBottom+4);
            assert.ok(readout.x>=right+4 && readout.x+readout.width<=w-8);
            assert.ok(readout.y+readout.height+4<=h-34-lift-receipt);
            assert.ok(readout.mainWidth+readout.secondaryWidth+readout.gap===readout.width);
        }
        const cue=spacing.cueLane(w,right,h-34-lift,mediaBottom,receipt,key,readout.fits?readout.height+4:0);
        if(priorCue.fits) assert.ok(cue.fits,"a previously fitting cue bank must survive a compact screen");
        if(cue.fits){
            assert.ok(cue.x+5*cue.size+4*cue.gap<=w-8);
            assert.ok(cue.y+cue.size+4<=h-34-lift-receipt);
            cueCount++;
        }
    }
}
assert.ok(roomy>0&&compact>0&&cueCount>0);
console.log("PASS bounded Enter drop, raised transport and separate cue controls",roomy,compact,cueCount);

const standard=spacing.mountedLane(289,383,174.225,184.96,145.95,195,247.65);
assert.ok(standard.fits && Math.abs((standard.width-8)/289-.24)<.005);
const actualReadout=spacing.readoutLane(289,standard.x+standard.width,353,269.775,0,(standard.width-12)/3);
assert.ok(actualReadout.fits && actualReadout.secondaryWidth>0);
assert.ok(actualReadout.y/417>.65 && actualReadout.y/417<.68);
assert.ok(spacing.cueLane(289,standard.x+standard.width,353,269.775,0,(standard.width-12)/3,actualReadout.height+4).fits);
console.log("PASS standard keypad 24% span; recessed paired screens below full media envelope and separate cues");
const alignedCue=spacing.cueLane(289,standard.x+standard.width,353,269.775,0,(standard.width-12)/3,actualReadout.height+4,30);
assert.ok(alignedCue.aligned&&alignedCue.size===30);
assert.equal(alignedCue.x+5*30+4*4,281);
assert.equal(alignedCue.x+30+4,281-4*30-3*4);
const stereo=spacing.stereoLane(289,actualReadout.y,184.96,145.95,247.65);
assert.ok(stereo.fits && stereo.y+stereo.height<=actualReadout.y-3);
assert.ok(Math.hypot(stereo.x-184.96,stereo.y-145.95)>247.65/2);
console.log("PASS cue columns align to four transport caps; separate cold stereo meter clears larger disc tangent");


// Extract the actual new face-only projections. Current-source owner proof
// is required before showing a title/clock from any underlying player.
const trackSource=deck.slice(deck.indexOf("readonly property string opticalFaceTrack:")+("readonly property string opticalFaceTrack:").length,
    deck.indexOf("readonly property string opticalFaceTime:")).trim();
const clockSource=deck.slice(deck.indexOf("readonly property string opticalFaceTime:")+("readonly property string opticalFaceTime:").length,
    deck.indexOf('HiFiScreenText {\n                    objectName: "mediaDeckOpticalCompactReadout"')).trim();
const readoutState={
    deck:{opticalBlankDisc:null,opticalWrittenDisc:null,get opticalPassiveDisc(){return this.opticalBlankDisc??this.opticalWrittenDisc;},opticalUsbTime:ms=>String(Math.floor(ms/1000))},
    tinyVideo:{selected:false,media:null},opticalSpindle:{scrubTicket:""},
    opticalHousing:{dvdElapsed:"12:34"},opticalTakePort:{media:null,ticket:null},
    opticalTransport:{seat:null,activeSeat:false},opticalMpd:{opticalLoadedMatches:()=>false,snapshot:null},
    CassetteState:{seconds:vm.runInNewContext(read("components/MediaCassetteDeckState.js")+"\n(seconds)")}
};
vm.createContext(readoutState);
const track=vm.runInContext("(()=>("+trackSource+"))",readoutState);
const clock=vm.runInContext("(()=>"+clockSource+")",readoutState);
assert.equal(track(),"");assert.equal(clock(),"");
readoutState.opticalTransport.seat={title:"Exact local disc"};
readoutState.opticalMpd.snapshot={session:{observed:true,ownedByController:true,elapsed:25,duration:80}};
assert.equal(track(),"");assert.equal(clock(),"","unmatched old MPD cannot populate optical face");
readoutState.opticalMpd.opticalLoadedMatches=()=>true;readoutState.opticalTransport.activeSeat=true;
assert.equal(track(),"Exact local disc");assert.equal(clock(),"25");
readoutState.tinyVideo.selected=true;readoutState.tinyVideo.media={name:"Local video"};
assert.equal(track(),"Local video");assert.equal(clock(),"","DVD without scrub receipt must not show MPD time");
readoutState.opticalSpindle.scrubTicket="verified";
assert.equal(clock(),"12:34");
readoutState.deck.opticalBlankDisc={caption:"Blank"};
assert.equal(track(),"");assert.equal(clock(),"");
readoutState.deck.opticalBlankDisc=null;readoutState.deck.opticalWrittenDisc={caption:"Written"};
assert.equal(track(),"");assert.equal(clock(),"");
console.log("PASS exact optical owner projection; blank and unavailable data do not claim a track/time");
