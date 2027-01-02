// Actual owner methods, synthetic process and exact shared lifecycle contract.
const assert=require('node:assert/strict');const fs=require('node:fs');const vm=require('node:vm');
function extract(s,a,b){const i=s.indexOf('    function '+a),j=s.indexOf('    function '+b,i);assert(i>=0&&j>i);return s.slice(i,j)}
function life(){return {phase:'idle',ticket:null,generation:0,begin(scope){if(this.phase==='running')return null;this.phase='running';return this.ticket={scope,generation:++this.generation}},complete(t,p){if(this.ticket!==t||this.phase!=='running')return false;this.ticket=null;this.phase=p;return true}}}
const source=fs.readFileSync('services/time/TimeSettings.qml','utf8');const calls=[];const old={timezone:'old'};
const host=vm.createContext({hostRead:life(),hostRefreshing:false,hostReadTicket:null,hostInfo:old,hostError:'',
 hostStatusProcess:{running:false,exec(a){calls.push(a)}},Quickshell:{shellPath(x){return x}}});
vm.runInContext(extract(source,'refreshHostStatus()','diagnoseResync()'),host);
const run=(s)=>vm.runInContext(s,host);
const valid=JSON.stringify({status:'ready',timezone:'Fixture/Good',utcOffset:'UTC+00:00',dstActive:false,ntpEnabled:'no',ntpSynchronized:'no',rtcLocal:'no'});
host.valid=valid;run('refreshHostStatus();refreshHostStatus()');assert.equal(calls.length,1);assert.equal(host.hostRead.phase,'running');
run('acceptHostReadOutput(valid)');assert.equal(host.hostInfo,old);assert.equal(host.hostRefreshing,true);assert.equal(host.hostRead.phase,'running');
run('acceptHostReadExit(0,0)');assert.equal(host.hostRead.phase,'success');assert.equal(host.hostInfo.timezone,'Fixture/Good');
const last=host.hostInfo;run('refreshHostStatus();acceptHostReadExit(0,0)');assert.equal(host.hostRefreshing,true);assert.equal(host.hostInfo,last);
run('acceptHostReadOutput(valid)');assert.equal(host.hostRead.phase,'success');
const confirmed=host.hostInfo;run('refreshHostStatus();acceptHostReadOutput(valid);acceptHostReadExit(3,0)');assert.equal(host.hostRead.phase,'failure');assert.equal(host.hostInfo,confirmed);assert.equal(host.hostError,'HOST STATUS READ FAILED');
run('refreshHostStatus();acceptHostReadOutput("{not json");acceptHostReadExit(0,0)');assert.equal(host.hostRead.phase,'failure');assert.equal(host.hostInfo,confirmed);assert.equal(host.hostError,'HOST STATUS UNAVAILABLE');
run('refreshHostStatus();acceptHostReadExit(0,1);acceptHostReadOutput(valid)');assert.equal(host.hostRead.phase,'failure');
run('acceptHostReadOutput(valid);acceptHostReadExit(0,0)');assert.equal(host.hostRead.phase,'failure');assert.equal(calls.length,5);
const angelSource=fs.readFileSync('services/time/AngelObservationsStore.qml','utf8');const writes=[];const draft={id:'a1',stagedAtMs:7,after:'synthetic'};
const angel=vm.createContext({noteRetry:life(),noteRetryTicket:null,noteRetryTarget:'',noteDraft:draft,noteDraftIdentity:'a1:7',
 writePhase:'',draftState:'ready',storageState:'ready',noteDraftDisposition:'recoverable',recoveryDiskChecked:false,document:{},
 Journal:{setNote(){return {ok:true,document:{}}}},beginJournalWrite(d,k,id){writes.push(id);return true}});
vm.runInContext(extract(angelSource,'retryNoteDraft()','clearVerifiedDraft()'),angel);
const a=(s)=>vm.runInContext(s,angel);assert.equal(a('retryNoteDraft()'),false);assert.equal(writes.length,0);
angel.recoveryDiskChecked=true;assert.equal(a('retryNoteDraft()'),true);assert.equal(angel.noteRetry.phase,'running');assert.equal(writes.length,1);
angel.writePhase='journal';angel.storageState='stalled';assert.equal(a('retryNoteDraft()'),false);a('completeNoteRetry("another", "success")');assert.equal(angel.noteRetry.phase,'running');
assert.ok(angelSource.includes('reducedMotion: storageState === "stalled"'));
const watchdog=angelSource.split('id: saveWatchdog').pop();assert.ok(!watchdog.includes('completeNoteRetry'));
a('completeNoteRetry("a1", "success")');assert.equal(angel.noteRetry.phase,'success');assert.equal(writes.length,1);
angel.writePhase='';angel.storageState='ready';assert.equal(a('retryNoteDraft()'),true);angel.noteDraftIdentity='a1:8';a('completeNoteRetry("a1", "failure")');assert.equal(angel.noteRetry.phase,'running');angel.noteDraftIdentity='a1:7';a('completeNoteRetry("a1","failure")');assert.equal(angel.noteRetry.phase,'failure');
// Fresh disk check is a distinct read receipt, never an automatic authorization.
const diskReads=[];angel.recoveryDiskRead=life();angel.recoveryDiskTicket=null;angel.recoveryCheckPending=false;
angel.recoveryDiskChecked=false;angel.noteDraftIdentity='a1:7';angel.storageState='ready';angel.writePhase='';angel.draftState='ready';
angel.journalFile={reload(){diskReads.push('read')}};angel.Journal.parse=raw=>raw==='valid'?{ok:true,document:{observations:[{id:'a1'}]}}:{ok:false,reason:'INVALID'};
vm.runInContext(extract(angelSource,'acceptLoaded(raw)','beginJournalWrite(nextDocument, kind, noteId)')+
 extract(angelSource,'checkRecoveryFromDisk()','retryNoteDraft()'),angel);
a('acceptLoaded("valid")');assert.equal(angel.recoveryDiskChecked,false);assert.equal(angel.recoveryDiskRead.phase,'idle');
assert.equal(a('checkRecoveryFromDisk()'),true);assert.equal(a('checkRecoveryFromDisk()'),false);assert.equal(diskReads.length,1);assert.equal(angel.recoveryDiskRead.phase,'running');assert.equal(angel.recoveryDiskChecked,false);
a('acceptLoaded("valid")');assert.equal(angel.recoveryDiskRead.phase,'success');assert.equal(angel.recoveryDiskChecked,true);
assert.equal(a('checkRecoveryFromDisk()'),true);angel.noteDraftIdentity='a1:8';a('acceptLoaded("valid")');assert.equal(angel.recoveryDiskRead.phase,'cancelled');assert.equal(angel.recoveryDiskChecked,false);
angel.noteDraftIdentity='a1:7';assert.equal(a('checkRecoveryFromDisk()'),true);a('acceptLoaded("bad")');assert.equal(angel.recoveryDiskRead.phase,'failure');assert.equal(angel.recoveryDiskChecked,false);
console.log('CLOCK_ANGEL_REPEAT_POLICY_PASS exact result + exit, shared refresh, guarded note receipt and stalled pending');
