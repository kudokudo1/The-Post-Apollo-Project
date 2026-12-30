#!/usr/bin/env node
"use strict";
const fs=require("node:fs"), path=require("node:path"), vm=require("node:vm");
const assert=require("node:assert/strict"), child=require("node:child_process");
const root=path.resolve(__dirname,"../..");
const read=f=>fs.readFileSync(path.join(root,f),"utf8");
const broker={};
vm.runInNewContext(read("services/connections/ConnectionsBrokerPolicy.js").replace(/^\.pragma library\s*/m,""),broker);
const review={BrokerPolicy:broker};
const source=read("services/connections/ConnectionsNasSetupReview.js");
assert.match(source,/\.import "ConnectionsBrokerPolicy\.js" as BrokerPolicy/);
vm.runInNewContext(source.replace(/^\.pragma library\s*/m,"").replace(/^\.import[^\n]*\n/m,""),review);
const slots=JSON.parse(child.execFileSync("python3",["-B","-c",
    "import sys,json;sys.path.insert(0,sys.argv[1]);import backup_replica_plan_candidate as p;print(json.dumps(p.SLOTS))",
    path.join(root,"scripts/notes")],{encoding:"utf8"}));
assert.deepEqual(JSON.parse(JSON.stringify(review.DESTINATIONS)),slots);
const base={version:1,consumer:"notes",destinations:slots,hostOS:"unselected",hostNamed:false,
    shareNamed:false,protocol:"unselected",authentication:"unselected",shareRole:"unselected"};
function result(input) {
    const r=JSON.parse(JSON.stringify(review.review(input)));
    for(const k of ["canConnect","canEnroll","canReadReplica","canWriteReplica","credentialRelease","realOffsiteVerified"])
        assert.equal(r[k],false);
    assert.equal(r.localNotesCanonical,true);
    assert.equal(r.appendOnlyReplica,true);
    return r;
}
const missing=result(base);
assert.equal(missing.status,"SETUP_INFORMATION_REQUIRED");
assert.equal(missing.ownerStatus,"EXISTING_OWNER_HAS_NO_NAS_ADAPTER");
assert.deepEqual(missing.missing,["NAS_OPERATING_SYSTEM","OPERATOR_SELECTED_NAS_DEVICE","DEDICATED_SHARE_NAME",
    "STORAGE_PROTOCOL","AUTHENTICATED_TRANSPORT_PLAN","DEDICATED_BACKUP_REPLICA_SCOPE"]);
const smb={...base,hostOS:"linux",hostNamed:true,shareNamed:true,protocol:"smb3",
    authentication:"smb-authenticated-encrypted",shareRole:"dedicated-backup-replica"};
assert.equal(result(smb).status,"OWNER_ADAPTER_REQUIRED");
assert.equal(result({...smb,hostOS:"windows"}).status,"OWNER_ADAPTER_REQUIRED");
assert.equal(result({...smb,destinations:["apollo-nas"]}).status,"OWNER_ADAPTER_REQUIRED");
assert.equal(result({...smb,destinations:["pc-local"]}).status,"NAS_NOT_SELECTED");
const nfs={...smb,protocol:"nfsv4-kerberos",authentication:"kerberos-privacy"};
assert.equal(result(nfs).status,"OWNER_ADAPTER_REQUIRED");
assert.equal(result({...nfs,hostOS:"truenas"}).status,"OWNER_ADAPTER_REQUIRED");
assert.equal(result({...nfs,hostOS:"windows"}).status,"SETUP_PLAN_CONFLICT");
assert.equal(result({...nfs,authentication:"smb-authenticated-encrypted"}).status,"SETUP_PLAN_CONFLICT");
assert.equal(result({...smb,authentication:"kerberos-privacy"}).status,"SETUP_PLAN_CONFLICT");
for(const bad of [{...smb,provider:"apollo-nas"},{...smb,password:"synthetic-unused"},
    {...smb,host:"not-a-host"},{...smb,share:"fake"},{...smb,canConnect:true},
    {...smb,protocol:"smb1"},{...smb,destinations:["apollo-nas","pc-local"]},
    {...smb,destinations:["apollo-nas","apollo-nas"]},{...smb,consumer:"forest"},{...smb,hostNamed:"yes"}])
    assert.equal(result(bad).status,"INVALID_SETUP_PLAN");
assert.equal(broker.requirement("apollo-nas").known,false);
assert.deepEqual(JSON.parse(JSON.stringify(broker.decision({provider:"apollo-nas",consumer:"notes",
    operation:"backup.replica.readback"}))),{allowed:false,reason:"UNKNOWN_PROVIDER"});
// Even if a future owner recognizes a provider this review cannot promote
// its planning metadata into a live grant or invent an authenticated route.
review.BrokerPolicy={requirement:()=>({known:true,grantEnabled:true}),decision:()=>({allowed:true})};
assert.equal(result(smb).status,"OWNER_CONTRACT_REVIEW_REQUIRED");
console.log("NAS setup review // existing broker and hybrid destination contract, no grant PASS");
