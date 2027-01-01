const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const source=fs.readFileSync(require('node:path').join(__dirname,'../../widgets/SoulLayerKindFilter.js'),'utf8').replace(/^\.pragma library\n/,'');
const api=vm.runInNewContext(source+'\n;({categoryForType,toggle,project})');
const plain=v=>JSON.parse(JSON.stringify(v));
test('real documentary types, no invented smart object, shape or pixel class',()=>{
    for(const name of ['Raster','Tiled Raster','Image','8-bit','1-bit','Halftone','Fill','CMYK Print'])assert.equal(api.categoryForType(name),'pixel');
    assert.equal(api.categoryForType('Adjustment'),'adjustment');assert.equal(api.categoryForType('Text'),'text');assert.equal(api.categoryForType('Vector'),'vector');assert.equal(api.categoryForType('File Object R12'),'file');
    for(const name of ['File Object','Smart Object','Artwork','Empty','3D Stage','Ruler Guide','Frame Guide','Folder'])assert.equal(api.categoryForType(name),'');
});
test('OR filters, exact stable order, collapsed folder context and selected targets',()=>{
    const layers=[{id:'r',type:'Raster'},{id:'t',type:'Text',folderId:'child'},{id:'v',type:'Vector',folderId:'child'},{id:'a',type:'Adjustment'},{id:'f',type:'File Object R1'},{id:'e',type:'Empty'}];
    const folders=[{id:'parent',collapsed:false},{id:'child',parentId:'parent',collapsed:true},{id:'empty'}];
    const rows=[{id:'e'},{id:'f'},{id:'a'},{id:'parent'},{id:'child'},{id:'r'},{id:'empty'}];
    const before=JSON.stringify({layers,folders,rows});
    const r=api.project(rows,layers,folders,l=>l.type,['text','pixel'],['f','e']);
    assert.deepEqual(plain(r),{rows:rows.filter(x=>x.id!=='a'&&x.id!=='empty'),context:['f','e'],matchCount:2});
    assert.equal(JSON.stringify({layers,folders,rows}),before);
    assert.equal(api.project(rows,layers,folders,l=>l.type,[],[]).rows,rows);
    assert.deepEqual(plain(api.toggle(['text'],'pixel')),['text','pixel']);assert.deepEqual(plain(api.toggle(['text','pixel'],'text')),['pixel']);assert.deepEqual(plain(api.toggle(['pixel'],'all')),[]);
});
