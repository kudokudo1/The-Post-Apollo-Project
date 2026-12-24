const {test}=require('node:test');
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),vm=require('node:vm');
const root=path.resolve(__dirname,'../..');
const deck=fs.readFileSync(path.join(root,'widgets/MediaDeckW.qml'),'utf8');
const browser=fs.readFileSync(path.join(root,'widgets/MediaDeckBrowserControls.qml'),'utf8');
const transport=deck.slice(deck.indexOf('function runTransport(action)'),deck.indexOf('property real displayHeightShare')).trim();
const eject=deck.slice(deck.indexOf('function requestDeckEject(ticket)'),deck.indexOf('function requestHifiEject(ticket)')).trim();
const opticalNames=['opticalEjectStage','opticalAudioIntent','opticalOpen','opticalBlankDisc','opticalTakePort','tinyVideo','opticalTransportFocus','opticalTransport','opticalMpd','beginOpticalEject','opticalEjectFocus','opticalEjectTicket'];
function prohibitOptical(scope){for(const k of opticalNames)Object.defineProperty(scope,k,{get(){throw Error('PX-0 accessed PX-9 '+k);}});return scope;}
test('PX-0 transport never observes or invokes the Optical owner, even when a disc exists',()=>{
 for(const mode of ['mpd','mpris']){
  const calls=[],owned={transport:a=>(calls.push(['local',a]),true)};
  const scope=prohibitOptical({libraryUpdateRunning:false,playbackController:owned,ownedMpd:owned,tapeAPlaybackBlocked:false,tapeAOwnsLibraryPlay:false,deckQueueOpen:false,libraryFavoritesView:false,pendingLibraryFavoritePlay:null,pendingStationQueuePlay:null,weatherBrowserVisible:false,transportMode:mode,pendingLoadController:null,mediaAdapter:{run:a=>(calls.push(['mpris',a]),true)},console});
  vm.createContext(scope);vm.runInContext(transport,scope);
  for(const a of ['play','pause','stop','previous','next','rewind5','forward5'])scope.runTransport(a);
  assert.deepEqual(calls,['play','pause','stop','previous','next','rewind5','forward5'].map(a=>[mode==='mpd'?'local':'mpris',a]));
  scope.weatherBrowserVisible=true;scope.runTransport('play');assert.equal(calls.length,7,'Weather must not fall through');
 }
});
test('PX-0 eject only accepts its own pinned ticket',()=>{
 const calls=[],scope=prohibitOptical({deckEjectTicket:'exact-library-ticket',radioRecoveryMode:false,deferredLibraryEjectTicket:'',requestHifiEject:t=>(calls.push(t),true)});
 vm.createContext(scope);vm.runInContext(eject,scope);
 assert.equal(scope.requestDeckEject('optical-dvd:bogus'),false);assert.equal(scope.requestDeckEject('exact-library-ticket'),true);assert.deepEqual(calls,['exact-library-ticket']);
});
test('PX-0 buttons and seek/cue do not claim PX-9 state; Optical uses exact local controls and spindle lift',()=>{
 const grid=deck.slice(deck.indexOf('id: transportGrid'),deck.indexOf('ApolloMixerHifiFader {',deck.indexOf('id: transportGrid')));
 const cue=deck.slice(deck.indexOf('readonly property bool seatedPlayReadyCue'),deck.indexOf('function opticalAudioReady'));
 assert.doesNotMatch(grid,/opticalTakePort|tinyVideo|opticalTransport|opticalEject|opticalBlankDisc/);
 assert.doesNotMatch(cue,/opticalTakePort|tinyVideo|opticalTransport|opticalEject|opticalBlankDisc/);
 assert.doesNotMatch(browser,/opticalEjectFocus/);
 assert.match(deck,/function runFaceIntent\(action, exact\)[\s\S]*?exact!==faceIntent\(action\)[\s\S]*?return opticalTakePort\.invoke\(action\)[\s\S]*?return tinyVideo\.run\(action\)[\s\S]*?return opticalTransport\.run\(action\)/);
 assert.match(deck,/deck\.beginOpticalEject\(true,portable\)/);
 assert.match(deck,/model: \["rewind5","forward5","stop","toggle"\]/);
});
