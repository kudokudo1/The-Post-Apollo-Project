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
