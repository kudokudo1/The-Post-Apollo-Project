const fs=require("node:fs"), path=require("node:path"), vm=require("node:vm");
const assert=require("node:assert/strict"), test=require("node:test");
const p=(x,y)=>({x,y});

test("PX-6 bottom passive plug shoulders meet the painted lip in both hosts", () => {
    const widget=name=>fs.readFileSync(path.join(__dirname,"../../widgets",name),"utf8");
    const analog=widget("MediaDeckApolloSongAnalog.qml");
    const descriptor=analog.slice(analog.indexOf("function descriptor("),
        analog.indexOf("    paintOccluders:"));
    const deck=widget("MediaDeckW.qml");
    const rows=deck.slice(deck.indexOf("for (const socket of [mixerAuxOut"),
        deck.indexOf("// Internal sockets carry a paint-only provider"));
    assert.match(rows,/mixerAuxOut, mixerCueOut, mixerMixOut, mixerCueMonitorIn/);
    assert.equal((rows.match(/flushPaintedShoulder: true/g)||[]).length,2);
    assert.match(rows,/mixerPatchIn\.patchId/);
    const dims=widget("MediaDeckJackDimensions.js").replace(/^\.pragma library\n/,"");
    const dimensions=vm.createContext({});vm.runInContext(dims,dimensions);
    const registrySource=widget("MediaDeckVisualPatchRegistry.qml");
    const seatSource=registrySource.slice(registrySource.indexOf("function fittedSeat("),
        registrySource.indexOf("    // Once the shoulder"));
    const fittedSeat=vm.runInNewContext("("+seatSource.trim()+")",{
        Qt:{point:p},normal:()=>p(0,1)
    });
    for(const scaleFactor of [.24,.45,.70,.80,1]) for(const native of [false,true])
      for(const kind of ["flushPaintedShoulder","paintedCollar","paintedJointItem"])
      for(const id of ["px6:cue-out","hifi:deck-out","px7:bottom-analog"]) {
        const jointPoint=p(200,300), point=p(200,290);
        const row={id,angle:0,point,jointPoint,[kind]:true,
            nativeHeadSeat:native?{point:p(36,82),host:{}}:null};
        const desc=vm.runInNewContext("("+descriptor.trim()+")",{scaleFactor,Qt:{point:p},
            seatedArtInset:.55,JackDimensions:dimensions,registry:{fittedSeat}})(row);
        assert.ok(Math.abs(desc.seat.y-(jointPoint.y-6*scaleFactor))<1e-7);
        const nominal=dimensions.barrelClipShoulder;
        const shift=(nominal-.55-desc.extraSeatedOverlap)*scaleFactor;
        assert.ok(Math.abs(desc.seat.y+shift-jointPoint.y-.15*scaleFactor)<1e-7);
        assert.ok(desc.previewOutset>15,"full metal remains outside during held preview");
        if(native) assert.ok(Math.abs(desc.nativeHeadSeat.point.y+shift-82-.15*scaleFactor)<1e-7);
    }
});
