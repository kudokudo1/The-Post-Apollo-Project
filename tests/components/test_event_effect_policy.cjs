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

const t=require('../../services/hologram/InteractionTransitionPolicy.js');
test('directed state targets and timing are independent, bounded, immutable and exact',()=>{
    const src={version:1,target:{scope:'action-button',id:'fixture-a'},
        states:Object.fromEntries(['idle','hover','press'].map(s=>[s,{color:'#abc123',opacity:.5}])),
        edges:Object.fromEntries(['hover-enter','hover-leave','press','release'].map(e=>[e,{durationMs:300,easing:'linear'}]))};
    const v=t.normalize(src);assert(v);assert.equal(v.states.idle.color,'#ABC123');
    assert(Object.isFrozen(v.edges.press));assert.equal(t.edge('press','hover'),'release');
    assert.equal(t.edge('press','idle'),'release');assert.equal(t.edge('hover','idle'),'hover-leave');
    assert.equal(t.edge('idle','press'),'press');assert.equal(t.edge('idle','hover'),'hover-enter');
    for(const bad of [{...src,target:{scope:'window',id:'fixture-a'}},{...src,states:{...src.states,idle:{color:'#abc123',opacity:2}}},
        {...src,edges:{...src.edges,release:{durationMs:-1,easing:'linear'}}},{...src,edges:{...src.edges,release:{durationMs:200,easing:'script'}}},
        {...src,edges:{...src.edges,toggle:{durationMs:10,easing:'linear'}}}])assert.equal(t.normalize(bad),null);
});
