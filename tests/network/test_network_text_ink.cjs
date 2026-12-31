const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const c=vm.createContext({});vm.runInContext(fs.readFileSync('components/NetworkTextInk.js','utf8').replace(/^\.pragma library\s*/,''),c);
const base='#9ece6a',percent='#c74ec7',white='#dcf3fa',cyan='#55cfca';
const run=(raw,display=raw,literals=[],literal=false,telemetry=true,mask=false,hyphen=false)=>c.runs(raw,display,literals,literal,telemetry,base,percent,white,cyan,mask,hyphen);
assert.equal(run('SIGNAL 75% // 14.4...').markup,`<font color="${base}">SIGNAL </font><font color="${percent}">75</font><font color="${white}">%</font><font color="${base}"> </font><font color="${white}">//</font><font color="${base}"> 14</font><font color="${white}">.</font><font color="${base}">4</font><font color="${white}">...</font>`);
assert(run('SIGNAL 75% // 14.4...','SIGNAL 75% // 14…',[],false,true,true).markup.endsWith(`<font color="${cyan}">…</font>`));
assert.equal(run('SSID // abc.def/ghi','SSID // abc.def/ghi',['abc.def/ghi']).markup,`<font color="${base}">SSID </font><font color="${white}">//</font><font color="${base}"> abc.def/ghi</font>`);
assert.equal(run('Fixture.name//literal','Fixture.name…',[],true).markup,`<font color="${base}">Fixture.name</font><font color="${white}">…</font>`);
assert.equal(run('PORTAL // https://example.invalid/a.b').markup,`<font color="${base}">PORTAL </font><font color="${white}">//</font><font color="${base}"> https://example.invalid/a.b</font>`);
assert.equal(run('literal <SSID> &',undefined,[],true).mixed,false);
assert.equal(run('WI-FI').markup,`<font color="${base}">WI-FI</font>`);
assert.equal(run('WI-FI',undefined,[],false,false,false,true).markup,`<font color="${base}">WI</font><font color="${white}">-</font><font color="${base}">FI</font>`);
assert.equal(run('SSID // literal-wifi',undefined,['literal-wifi'],false,false,false,true).markup,`<font color="${base}">SSID </font><font color="${white}">//</font><font color="${base}"> literal-wifi</font>`);
console.log('NETWORK_TEXT_INK_PASS UI dots/slashes/percent, raw identities/URLs and generated white ellipsis cyan halo');

// Visible link estimate remains canonical raw Mb/s; only face ink changes.
const speed=c.runs("RX LINK 144 Mb/s","RX LINK 144 Mb/s",[],false,false,"#55cfca","#55cfca","#ffffff","#55cfca",false,false,true);
assert.equal(speed.markup,'<font color="#55cfca">RX LINK </font><font color="#ffffff">144</font><font color="#55cfca"> Mb</font><font color="#ffffff">/</font><font color="#55cfca">s</font>');
