const assert=require("node:assert/strict"),fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const q=fs.readFileSync(path.join(__dirname,"../../widgets/MediaDeckW.qml"),"utf8");
const names=["matchingHiFiCassetteTarget","showHiFiCassetteTarget","projectHiFiLooseTape","beginHiFiCassetteSeat"];
const source=names.map(n=>q.match(new RegExp("    function "+n+"\\([^]*?\\n    \\}"))?.[0]);
assert.ok(source.every(Boolean));
const object=Object.freeze({id:"cassette:1",folder:"/fixture",folderIdentity:"1:2",width:90,height:53});
const targets={OPTICAL:null,A:{which:"A",rect:{x:10}},B:{which:"B",rect:{x:200}}};
const commands=[];
const scope={bayCassetteAdmission:null,bayCassettePreview:null,
    cassetteFolderProof:{running:false,exec:args=>commands.push(args)},
    px7LooseTape:{pose:{x:10},acceptsSeat:false,mountedProjection:false,receiving:false},
    px7Cassette:{projectionActive:true,projectionAtMouth:true},
    cassetteBayTarget:(which,receipt)=>receipt===object ? targets[which] : null,
    pointFitsCassetteBay:(target,pose)=>target.rect.x===pose.x,
    Quickshell:{shellPath:x=>x}};
vm.createContext(scope);vm.runInContext(source.join("\n"),scope);
assert.ok(scope.beginHiFiCassetteSeat(object),"fast release on Tape A with no painted hover works");
assert.equal(scope.bayCassetteAdmission.target.which,"A");
assert.equal(scope.bayCassetteAdmission.object,object);
assert.equal(scope.bayCassettePreview.which,"A");
assert.ok(scope.px7LooseTape.mountedProjection);
assert.deepEqual(Array.from(commands[0]),["/usr/bin/python3","-B","scripts/media/credenza_media_source.py","tape-exact","/fixture","1:2"]);
assert.equal(scope.beginHiFiCassetteSeat(object),false,"a second pending release must not supersede proof");
scope.bayCassetteAdmission=null;
scope.px7LooseTape.pose.x=200;
assert.ok(scope.beginHiFiCassetteSeat(object),"stale A hover cannot misroute physical B release");
assert.equal(scope.bayCassetteAdmission.target.which,"B");
assert.equal(scope.bayCassettePreview.which,"B");
scope.bayCassetteAdmission=null;
scope.px7LooseTape.pose.x=900;
assert.equal(scope.beginHiFiCassetteSeat(object),false,"outside remains loose");
targets.OPTICAL={which:"OPTICAL",rect:{x:400}};
targets.A=targets.B=null;
scope.px7LooseTape.pose.x=400;
assert.ok(scope.beginHiFiCassetteSeat(object),"independent valid Optical receipt unchanged");
assert.equal(scope.bayCassetteAdmission.target.which,"OPTICAL");
assert.equal(scope.px7LooseTape.mountedProjection,false);
assert.doesNotMatch(source.join("\n"),/\b(?:play|startPlayback|changeLibraryFolder|loadMedia)\s*\(/);
console.log("PX5_SHELF_INTAKE_PASS final exact A/B or Optical geometry; no hover dependence, duplicate proof or autoplay");
