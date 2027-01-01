/* Execute the exact production discovery functions and generated process script.
 * No real account access; the fixture gh blocks and emits a private fake row. */
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const vm = require('node:vm');
const cp = require('node:child_process');
const readline = require('node:readline');
const source = fs.readFileSync(path.join(__dirname,'../../services/git/GitService.qml'),'utf8');
function method(name) {
  const start = source.indexOf('    function '+name+'(');
  const end = source.indexOf('\n    }',start);
  assert(start >= 0 && end > start,name);
  return source.slice(start,end+6);
}
function context(progressive, repoPath='', preferredRepoQuery='') {
  const rows=[], calls=[];
  const ctx=vm.createContext({
    progressiveLocalDiscovery:progressive, repoEarlyPublished:false,
    repoDiscoveryStartSelectionEpoch:0,repoSelectionEpoch:0,discoveringRepos:false,
    syntagmaStartupTraceEnabled:false,repoPath,preferredRepoQuery, calls,
    repoRows:{get count(){return rows.length},get:i=>rows[i],clear:()=>rows.splice(0),
      append:r=>rows.push(r),setProperty:(i,k,v)=>rows[i][k]=v},
    repoIndexOfPath:s=>rows.findIndex(r=>r.path===s),
    repoIndexOfSlug:s=>s?rows.findIndex(r=>r.remoteSlug.toLowerCase()===s.toLowerCase()):-1,
    githubSlugFromUrl:s=>s.replace(/^https:\/\/github.com\//,'').replace(/\.git$/,''),
    repoScanProcess:{exec:a=>ctx.argv=a},repositoriesChanged:()=>{},
    refresh:()=>calls.push({time:Date.now(),path:ctx.repoPath}),
  });
  ctx.applyRepoRow=r=>{if(ctx.repoPath!==r.path)ctx.repoSelectionEpoch++;ctx.repoPath=r.path;ctx.repoRemoteSlug=r.remoteSlug;ctx.repoIsLocal=r.isLocal};
  vm.runInContext(['discoverRepos','consumeRepoLine','discoveredRepoIndex'].map(method).join('\n'),ctx);
  return ctx;
}
const local='REPO\tshared\t/private/local\thttps://github.com/local/shared.git';
const duplicate='REMOTE\tshared\tother/shared\thttps://github.com/other/shared';
let c=context(true);c.discoverRepos();c.consumeRepoLine(local);c.consumeRepoLine('LOCAL_DONE');
assert.equal(c.calls.length,1);c.consumeRepoLine(duplicate);c.consumeRepoLine('DONE');
assert.equal(c.calls.length,1);assert.equal(c.repoRemoteSlug,'local/shared');assert.equal(c.repoRows.count,2);
c=context(true,'remote://other/shared');c.discoverRepos();c.consumeRepoLine(local);c.consumeRepoLine('LOCAL_DONE');
assert.equal(c.calls.length,0);c.consumeRepoLine(duplicate);c.consumeRepoLine('DONE');assert.equal(c.repoPath,'remote://other/shared');
c=context(true);c.discoverRepos();c.consumeRepoLine(local);
c.consumeRepoLine('REPO\tsecond\t/private/second\thttps://github.com/local/second');
c.applyRepoRow(c.repoRows.get(1));c.refresh();c.consumeRepoLine('LOCAL_DONE');c.consumeRepoLine('DONE');
assert.equal(c.calls.length,1);assert.equal(c.repoPath,'/private/second');
const tmp=fs.mkdtempSync(path.join(os.tmpdir(),'pa-git-discovery-'));
async function measure(progressive) {
  const c=context(progressive);c.discoverRepos();
  // Run generated source with explicit fixture HOME/PATH. Login-shell profiles
  // aren't part of the source under measurement and may overwrite HOME.
  const t=Date.now();let remoteAt=0;const p=cp.spawn('bash',['-c',c.argv[2]],{
    env:{...process.env,HOME:tmp,PATH:tmp+'/bin:'+process.env.PATH}});
  const closed=new Promise((resolve,reject)=>{p.once('error',reject);p.once('close',resolve)});
  for await(const line of readline.createInterface({input:p.stdout})) {
    if(line.startsWith('REMOTE'))remoteAt=Date.now()-t;
    c.consumeRepoLine(line);
  }
  assert.equal(await closed,0); assert.equal(c.calls.length,1);
  return {localRefreshMs:c.calls[0].time-t,remoteAt};
}
(async()=>{
 try {
  fs.mkdirSync(tmp+'/bin');fs.mkdirSync(tmp+'/.config/quickshell',{recursive:true});
  cp.execFileSync('git',['init','-q',tmp+'/.config/quickshell']);
  cp.execFileSync('git',['-C',tmp+'/.config/quickshell','remote','add','origin','https://github.com/local/shared.git']);
  fs.writeFileSync(tmp+'/bin/gh','#!/bin/sh\nsleep 1.5\nprintf "shared\\tother/shared\\thttps://github.com/other/shared\\n"\n',{mode:0o700});
  const baseline=await measure(false), candidate=await measure(true);
  assert(baseline.localRefreshMs>=baseline.remoteAt && candidate.localRefreshMs+900<candidate.remoteAt);
  console.log('GIT_LOCAL_FIRST PASS',JSON.stringify({baseline,candidate}));
 } finally {fs.rmSync(tmp,{recursive:true,force:true})}
})().catch(e=>{console.error(e);process.exitCode=1});
