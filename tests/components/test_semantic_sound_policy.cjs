const {test}=require("node:test"), assert=require("node:assert/strict"), fs=require("node:fs"), vm=require("node:vm"), path=require("node:path");
const root=path.join(__dirname,"../..");
const read=p=>fs.readFileSync(path.join(root,p),"utf8");
const policy=vm.createContext({});
vm.runInContext(read("services/sounds/SemanticSoundPolicy.js").replace(/^\s*\.pragma library\s*/,""),policy);
const plain=x=>JSON.parse(JSON.stringify(x)), seed=()=>plain(policy.defaultProfile());
test("interface category starts disabled; explicit preview does not change profile",()=>{
    const p=seed();
    assert.equal(p.enabled,false);
    assert.equal(policy.admit(p,"press",false,false,false).reason,"DISABLED");
    const once=policy.admit(p,"press",true,false,false);
    assert.equal(once.ok,true); assert.equal(once.category,"interface-feedback");
    assert.equal(once.asset,"interface-press"); assert.equal(once.gain,.18);
    assert.deepEqual(p,seed());
});
test("feedback mute, category mute and gain apply even to preview",()=>{
    let p=seed(); p.enabled=true;
    p.muted=true; assert.equal(policy.admit(p,"press",true,false,false).reason,"MUTED");
    p.muted=false; p.categories["interface-feedback"].muted=true;
    assert.equal(policy.admit(p,"hover",false,false,false).reason,"MUTED");
    p.categories["interface-feedback"].muted=false;
    p.gain=0; assert.equal(policy.admit(p,"press",true,false,false).reason,"MUTED");
    p.gain=1; p.categories["interface-feedback"].gain=.2;
    assert.equal(policy.admit(p,"press",false,false,false).gain,.2);
    p.categories["interface-feedback"].gain=1;
    assert.equal(policy.admit(p,"press",false,false,false).gain,.35);
});
test("one bounded playback, global cooldown and separate hover limit",()=>{
    let p=seed();p.enabled=true;
    assert.equal(policy.admit(p,"press",false,true,false).reason,"BUSY");
    assert.equal(policy.admit(p,"hover",false,false,true).reason,"RATE_LIMIT");
    assert.ok(policy.admit(p,"hover",false,false,false).cooldown>policy.admit(p,"press",false,false,false).cooldown);
});
test("no untrusted paths, commands, or false operation-success sounds",()=>{
    for(const event of ["success","failure","warning","file:///tmp/test.wav","../../private","__proto__","constructor",null,{}])
        assert.equal(policy.admit(seed(),event,true,false,false).reason,"UNSUPPORTED_EVENT");
    for(const p of [null,{}, {...seed(),version:2},{...seed(),command:"exec"},{...seed(),enabled:1},
        {...seed(),gain:Infinity},{...seed(),gain:-1},{...seed(),muted:"false"},
        {...seed(),categories:{"interface-feedback":{muted:false,gain:2}}},
        {...seed(),categories:{"interface-feedback":{muted:false,gain:1,asset:"file:///tmp/x"}}}])
        assert.equal(policy.normalize(p),null);
    const p=seed(), normalized=policy.normalize(p);
    p.categories["interface-feedback"].gain=0;
    assert.equal(normalized.categories["interface-feedback"].gain,1);
});
test("shared service loads optional backend only for admitted requests and never changes system routes",()=>{
    const source=read("services/sounds/SemanticSoundService.qml");
    const backend=read("services/sounds/SemanticSoundBackend.qml");
    assert.match(source,/readonly property bool backendPresent: backendLoader.item !== null/);
    assert.match(source,/lastAdmission="ACCEPTED"/);
    assert.match(source,/lastOutcome="REQUESTED"/);
    assert.match(source,/active: false\s*asynchronous: true\s*source: "SemanticSoundBackend.qml"/);
    assert.match(source,/deadline.interval=1000/);
    assert.match(source,/deadline.interval=400/);
    assert.match(backend,/effect.playing && !backend.observedPlaying/);
    assert.match(backend,/else if \(!effect.playing && backend.observedPlaying\)/);
    assert.equal((backend.match(/SoundEffect\s*\{/g)||[]).length,2);
    assert.equal((backend.match(/loops: 1/g)||[]).length,2);
    assert.doesNotMatch(source+backend,/\b(?:Process|IpcHandler|FileView)\s*\{|wpctl|pactl|pw-link|defaultAudioOutput\s*=/);
});
