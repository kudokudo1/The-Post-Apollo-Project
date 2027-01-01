const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const root = path.join(__dirname, '../..');
const read = name => fs.readFileSync(path.join(root,name), 'utf8');
const motion = vm.createContext({});
vm.runInContext(read('components/MediaCassetteMotion.js'),motion);
const {progress,radii,advance} = motion;
const close = (a,b) => assert.ok(Math.abs(a-b)<1e-8, `${a} != ${b}`);

test('finite progress clamps; unknown duration stays unknown', () => {
    assert.equal(progress(25,100),.25);
    assert.equal(progress(-2,100),-1);
    assert.equal(progress(101,100),1);
    for(const pair of [[0,0],[2,-1],[NaN,10],[10,Infinity]])
        assert.equal(progress(...pair),-1);
});
test('wind transfers tape area from supply to take-up, without creating or deleting it', () => {
    const [full,empty] = radii(0);
    const [endLeft,endRight] = radii(1);
    close(full,endRight); close(empty,endLeft);
    const [l,r] = radii(-1); close(l,r);
    let previousLeft=full, previousRight=empty;
    for(let i=0; i<=100; i++) {
        const [a,b]=radii(i/100);
        close(a*a+b*b,full*full+empty*empty);
        assert.ok(a<=previousLeft+1e-8 && b>=previousRight-1e-8);
        previousLeft=a;previousRight=b;
    }
});
test('equal linear speed, smaller reel faster, reverse and phase wrap', () => {
    const [large,small]=radii(0);
    const a=advance(0,large,1,1),b=advance(0,small,1,1);
    assert.ok(b>a);close(a*large,b*small);
    close(advance(advance(20,large,0.5,1),large,0.5,-1),20);
    assert.equal(advance(123,0,1,1),0);
    assert.ok(advance(359,small,1,1)>=0 && advance(359,small,1,1)<360);
});
test('approved palettes live in both miniature and detailed SVGs', () => {
    for(const [variant,colors] of [
      ['apollo',['#C74EC7','#ED981A','#F2BE4E','#55CFCA']],
      ['retro-apollo',['#D16041','#F2BE4E','#9ECE6A','#55CFCA']]]) {
        const mini=read(`assets/icons/mp3-${variant}-mini.svg`);
        const physical=read(`assets/media/mp3-${variant}-cassette.svg`);
        for(const svg of [mini,physical]) {
            let offset=-1;
            for(const color of colors) {
                const next=svg.indexOf(color,offset+1);assert.ok(next>offset && next>=0);offset=next;
            }
            assert.doesNotMatch(svg,/<(?:script|image|foreignObject)\b/i);
        }
        assert.ok(Buffer.byteLength(mini)<1200);
        assert.match(mini,/viewBox="0 0 32 32"/);
        assert.match(physical,/viewBox="0 0 280 165"/);
    }
});
test('presentation components expose owner input and are discoverable', () => {
    const qml=read('components/MediaCassetteArtwork.qml');
    for(const field of ['mediaIdentity','coverArt','positionSeconds','durationSeconds','playing','playbackRate'])
        assert.match(qml,new RegExp(String.raw`property \w+ ${field}\b`));
    assert.match(qml,/running: cassette.rotating/);
    assert.match(qml,/readonly property bool rotating: visible && playing/);
    assert.match(qml,/source: cassette.visible \? cassette.coverArt : ""/);
    assert.doesNotMatch(qml,/Process\s*\{|MouseArea\s*\{|Qt\.openUrlExternally/);
    for(const name of ['MediaCassetteArtwork','MediaCassetteIcon'])
      assert.ok(read('components/qmldir').includes(`${name} 1.0 ${name}.qml`));
});

const deckState = vm.createContext({});
vm.runInContext(read('components/MediaCassetteDeckState.js'),deckState);
const {project} = deckState;
const ref = {source:'local-mpd',kind:'track',id:'Music/Example.MP3'};
const loaded = {ref,queueId:'17',item:{title:'Queued',artist:'Artist',album:'Album'}};
const session = {observed:true,ownedByController:true,state:'play',duration:'200',elapsed:'60',
    current:{ref,queueId:'17',title:'Observed',artist:'Live artist',album:'Live album'}};

test('deck projects only loaded MP3, not radio, other formats or empty bay', () => {
    assert.equal(project(null,session,true,'shared'),null);
    for (const other of [
        {source:'radio-browser',id:'test.mp3'},
        {source:'direct-stream',id:'https://example.invalid/test.mp3'},
        {source:'local-mpd',id:'Music/Example.flac'},
    ]) assert.equal(project({...loaded,ref:other},session,true,'shared'),null);
    const view = project(loaded,session,true,'shared');
    assert.equal(view.title,'Observed');
    assert.equal(view.artist,'Live artist');
    assert.equal(view.album,'Live album');
    assert.equal(view.positionSeconds,60);
    assert.equal(view.durationSeconds,200);
    assert.equal(view.playing,true);
    assert.notEqual(view.identity,project(loaded,session,true,'owned:test').identity);
    assert.notEqual(view.identity,project({...loaded,queueId:'18'},session,true,'shared').identity);
});

test('paused keeps observed tape position; stop, wrong identity and unavailable never animate', () => {
    const paused = project(loaded,{...session,state:'pause'},true,'shared');
    assert.equal(paused.playing,false);
    assert.equal(paused.positionSeconds,60);
    assert.equal(paused.identity,project(loaded,session,true,'shared').identity);
    for (const [s,ready] of [
        [null,true],[session,false],
        [{...session,state:'stop'},true],
        [{...session,observed:false},true],
        [{...session,ownedByController:false},true],
        [{...session,current:{...session.current,queueId:'18'}},true],
        [{...session,current:{...session.current,ref:{...ref,id:'different.mp3'}}},true],
    ]) {
        const view=project(loaded,s,ready,'shared');
        assert.equal(view.playing,false);
        assert.equal(view.positionSeconds,-1);
        assert.equal(view.durationSeconds,-1);
        assert.equal(view.title,'Queued');
    }
});

test('missing times are not invented; observed playing can animate unknown-duration reels', () => {
    for (const value of [null,'',undefined,false,'NaN',-1]) {
        const view=project(loaded,{...session,elapsed:value},true,'shared');
        assert.equal(view.positionSeconds,-1);
        assert.equal(view.durationSeconds,-1);
        assert.equal(view.playing,true);
    }
    assert.equal(project(loaded,{...session,elapsed:'300'},true,'shared').positionSeconds,200);
});

test('deck keeps a mounted bay and separates physical cassette from observed track artwork', () => {
    const deck = read('widgets/MediaDeckW.qml');
    const bay = read('components/MediaCassetteBay.qml');
    assert.match(deck,/cassetteOwner: splitHifiPlayers \? ownedMpd/);
    assert.match(deck,/CassetteState\.project\(\s*cassetteOwner\.loaded, cassetteOwner\.snapshot\?\.session/);
    assert.match(deck,/transportMode === "mpd" && playbackController === cassetteOwner/);
    const cassetteStart = deck.indexOf('objectName: "mediaDeckCassetteScreenPocket"');
    const cassetteEnd = deck.indexOf('objectName: "mediaDeckReceiverBay"', cassetteStart);
    const railStart = deck.indexOf('id: empressAudioRail');
    assert.ok(railStart > 0 && cassetteStart > railStart && cassetteEnd > cassetteStart);
    const cassette = deck.slice(cassetteStart, cassetteEnd);
    const loaderStart = cassette.indexOf('id: loadedMp3Cassette');
    const tapeBStart = cassette.indexOf('objectName: "mediaDeckTapeB"');
    assert.ok(loaderStart >= 0 && tapeBStart > loaderStart);
    const loader = cassette.slice(loaderStart, tapeBStart);
    assert.match(loader,/active: deck\.menuOpen\s*\n\s*visible: active/);
    assert.match(loader,/sourceComponent: MediaCassetteBay[\s\S]*?physicalCassette: deck\.physicalTapeA/);
    assert.match(loader,/media: deck\.physicalTapeA \? deck\.physicalTapeAMedia : deck\.cassetteView/);
    assert.match(bay,/readonly property bool loaded: !!media/);
    assert.match(bay,/id: cassetteLoader\s*\n[\s\S]*?active: bay\.loaded && bay\.visible\s*\n\s*sourceComponent: MediaCassetteArtwork/);
    // The same rail may also show the exact eligible Weather RCA owner. Its
    // input remains disabled when neither Empress nor that scoped route exists.
    assert.match(deck,/id: empressAudioRail\s*objectName: "mediaDeckEmpressAudioRail"[^}]*?anchors\s*\{[^}]*\}[\s\S]*?visible: deck\.transportMode === "mpris" \|\| \(deck\.weatherBrowserVisible\s*&& px9RcaAudio\.eligible && px9RcaAudio\.sourceKind==="weather"\)\s*enabled: visible/);
    assert.doesNotMatch(cassette, /id:\s*empressAudioRail|objectName:\s*"mediaDeckEmpressAudio_/);
});

test('mechanical transport registers its pins to the approved cassette geometry', () => {
    const transport = read('components/MediaCassetteTransport.qml');
    const art = read('components/MediaCassetteArtwork.qml');
    assert.match(transport,/reelCenters: \[79, 181\]/);
    assert.match(transport,/reelY: 72/);
    assert.match(transport,/locatingCenters: \[73, 187\]/);
    assert.match(transport,/locatingY: 140/);
    assert.match(art,/model: \[79,181\]/);
    for (const name of ['MediaCassetteDoor','MediaCassetteTransport','MediaCassetteBay'])
        assert.ok(read('components/qmldir').includes(name + ' 1.0 ' + name + '.qml'));
});
test('lid pivots outward from the fixed upper edge and only animates reels for observed playback', () => {
    const door = read('components/MediaCassetteDoor.qml');
    const bay = read('components/MediaCassetteBay.qml');
    assert.match(door,/origin\.x: face\.width \/ 2; origin\.y: 0/);
    assert.match(door,/axis\.x: 1; axis\.y: 0; axis\.z: 0/);
    assert.match(door,/^\s*angle: door\.angle$/m);
    assert.match(door,/color: "transparent"; border\.color: Qt\.alpha\(door\.ink/);
    // The stationary hinge is projected into the actual door plane, not
    // necessarily the mechanism plane (square covers retain case geometry).
    assert.match(bay,/function rearOnPlane\(planeY, planeHeight, scale\)\s*\{\s*return rearEdgeY < 0 \|\| scale <= 0 \? 9\s*: \(rearEdgeY - planeY - planeHeight \* \(1 - scale\) \/ 2\) \/ scale;/);
    assert.match(bay,/hingeY: bay\.rearOnPlane\(doorPlane\.y,doorPlane\.height,doorPlane\.scale\)/);
    assert.match(bay,/pocketHinge: bay\.rearOnPlane\(plane\.y,plane\.height,plane\.scale\)/);
    assert.match(bay,/lidScale: flatPane && squarePane \? fitScale : mechanismScale/);
    assert.match(bay,/mechanismScale: physicalCassette\?\.scale \?\? fitScale/);
    assert.match(bay,/engaged: loaded && playbackActive && lidClosed/);
    assert.match(bay,/onPlaybackActiveChanged: if \(playbackActive && !physicalCassette\) lidOpen = false/);
    assert.match(bay,/playing: bay\.engaged/);
    assert.doesNotMatch(bay,/Process\s*\{|\.transport\(|Qt\.openUrlExternally/);
});

test('front reel apertures cut the entire paint stack at the physical spindle centers', () => {
    const mask = read('assets/media/mp3-cassette-reel-apertures.svg');
    const artwork = read('components/MediaCassetteArtwork.qml');
    assert.match(mask,/viewBox="0 0 280 165"/);
    assert.deepEqual(Array.from(mask.matchAll(/<circle cx="(\d+)" cy="(\d+)" r="([\d.]+)"/g),
        ([,x,y,r]) => [+x,+y,+r]), [[79,72,7.75],[181,72,7.75]]);
    assert.match(artwork,/source: cassette\.frontOn \? Qt\.resolvedUrl\("\.\.\/assets\/media\/mp3-cassette-reel-apertures\.svg"\)/);
    assert.match(artwork,/GraphicsInfo.api !== GraphicsInfo.Software/);
    assert.match(artwork,/layer\.effect: OpacityMask \{\s*maskSource: reelApertures\s*invert: true/);
    assert.doesNotMatch(artwork,/MouseArea\s*\{|TapHandler\s*\{|containmentMask:/);
});

test('filesystem cassette uses unprinted original shell and exact render-only snapshot',()=>{
    for(const palette of ["apollo","retro-apollo"]){
        const original=read("assets/media/mp3-"+palette+"-cassette-front.svg");
        const carrier=read("assets/media/folder-"+palette+"-cassette-front.svg");
        assert.equal(carrier,original.replace(/<text\b[^>]*>MP3<\/text>/,"").replace(/<text\b[^>]*>B<\/text>/,""));
    }
    const policy=vm.runInNewContext(read("components/MediaCassettePhysical.js").replace(/^\.pragma library/,"")
        +"\n({issue,valid,parentFolderName,allocatedSizeLabel,contentsLabel});");
    const snapshot={identity:"7:9:123",allocation:{state:"ready",bytes:4096},
        contents:{state:"ready",items:6,folders:2}};
    const token=policy.issue("/actual/Parent/Long Filename",1,"7:9","7:9:123",snapshot);
    assert.ok(policy.valid(token));
    assert.equal(token.label,"Long Filename");
    assert.equal(policy.parentFolderName(token.folder),"Parent");
    assert.equal(policy.parentFolderName("/only"),"/");
    assert.equal(policy.parentFolderName("/actual/../guess"),"");
    assert.equal(policy.allocatedSizeLabel(token),"4.00 KiB ON DISK");
    assert.equal(policy.contentsLabel(token),"6 ITEMS / 2 FOLDERS");
    assert.ok(Object.isFrozen(token.labelSnapshot)&&Object.isFrozen(token.labelSnapshot.allocation));
    const stale=policy.issue(token.folder,1,"7:9","7:9:124",snapshot);
    assert.equal(stale.labelSnapshot,undefined);
    assert.equal(policy.allocatedSizeLabel(stale),"SIZE NOT MEASURED");
    assert.equal(policy.contentsLabel(stale),"CONTENTS NOT COUNTED");
    const partial=policy.issue(token.folder,1,"7:9","7:9:123",{...snapshot,
        allocation:{state:"partial",bytes:4096},contents:{state:"partial",items:3,folders:1}});
    assert.equal(policy.allocatedSizeLabel(partial),"AT LEAST 4.00 KiB ON DISK");
    assert.equal(policy.contentsLabel(partial),"≥3 ITEMS / ≥1 FOLDER");
    const credenza=read("widgets/CredenzaW.qml"), deck=read("widgets/MediaDeckW.qml");
    assert.match(credenza,/cassetteLabelSnapshot\(ticket\.row,proof\.desktopIdentity\)/);
    assert.match(deck,/PhysicalCassette\.issue\(proof\.folder,scale,proof\.identity,proof\.desktopIdentity \?\? "",proof\.labelSnapshot \?\? null\)/);
});
