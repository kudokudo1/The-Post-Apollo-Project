const test=require('node:test'), assert=require('node:assert/strict');
const p=require('../../services/hologram/EventEffectPolicy.js');
const glow={event:'hover',effect:'glow',recipe:{color:'#123abc',opacity:.4}};
const sound={event:'hover',effect:'sound',recipe:{kind:'semantic-interface-feedback'}};
const data=(effects=[glow,sound])=>({version:1,target:{scope:'action-button',id:'fixture-a'},effects});
test('exact target and independent glow/sound records survive roundtrip',()=>{
    const record=p.normalize(data()); assert.equal(record.effects.length,2);
    assert.deepEqual(p.normalize(JSON.parse(JSON.stringify(record))),record);
    assert.equal(p.recipe(record,'hover','glow').color,'#123ABC');
    assert.equal(p.recipe(record,'press','glow'),null);
    assert.equal(p.recipe(record,'hover','sound').kind,'semantic-interface-feedback');
});
test('refuse unsupported owners, events, duplicated slots, unknown fields, unsafe recipes',()=>{
    for (const x of [{...data(),target:{scope:'frame',id:'fixture-a'}},data([{...glow,event:'open'}]),
        data([glow,glow]),data([{...sound,recipe:{kind:'semantic-interface-feedback',path:'/tmp/a'}}]),
        data([{...glow,recipe:{color:'#123abc',opacity:2}}]),data([{...glow,effect:'animation'}]),
        {...data(),target:{scope:'action-button',id:'../unsafe'}}]) assert.equal(p.normalize(x),null);
});
