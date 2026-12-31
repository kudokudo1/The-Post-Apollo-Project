const vm=require('node:vm'),fs=require('node:fs'),assert=require('node:assert/strict');
function load(path,extensions={}){const c=vm.createContext(extensions);vm.runInContext(fs.readFileSync(path,'utf8').replace(/^\.(?:pragma|import).*$/gm,''),c);return c}
const resource=load('services/favorites/FavoritesResourcePolicy.js');const c=load('widgets/NetworkFavoritePolicy.js',{Resource:resource});const face=load('components/FavoritesFacePolicy.js');
const uid='01000000-0000-4000-8000-000000000001',saved=c.profileKey(uid),wifi=c.wifiKey('Exact SSID','enterprise');
assert.equal(c.profileKey('not-id'),'');assert.equal(c.wifiKey('bad\u202e','open'),'');assert.equal(c.wifiKey('x'.repeat(33),'open'),'');assert.equal(c.wifiKey('Exact SSID','unknown'),'');
assert.equal(c.decode(wifi).ssid,'Exact SSID');assert.equal(c.decode(saved).id,uid);assert.notEqual(c.wifiKey('Exact SSID','open'),wifi);
const rows=c.rows([saved,wifi],{savedProfiles:[{id:uid,name:'Never used',favoriteEligible:true,editable:true,timestamp:null}]},[{key:wifi}]);assert.equal(rows.length,2);assert.equal(rows[0].name,'Never used');assert.equal(rows[1].observed,true);assert.equal(rows[1].editable,false);
assert.equal(c.rows([saved],{savedProfiles:[{id:uid,favoriteEligible:false}]},[])[0].unavailable,true);
assert.equal(face.face(false,false,false,false),'(˵✧ᴗ✧˵)');assert.equal(face.face(true,false,false,true),'(˶ˆᗜˆ˵)');assert.equal(face.face(false,false,false,true),'(˵-ᴗ-˵)');assert.deepEqual([face.BLINK_MIN,face.BLINK_RANGE,face.DOUBLE_CHANCE,face.BLINK_MS,face.GAP_MS,face.PULSE_MS],[6500,6000,.38,170,125,420]);
console.info('NETWORK_FAVORITE_POLICY_PASS');
