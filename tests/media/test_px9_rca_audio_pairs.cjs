const assert=require("node:assert/strict"),fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const file=fs.readFileSync(path.resolve(__dirname,"../../widgets/MediaDeckTypedCordRegistry.qml"),"utf8");
const bindings=file.slice(file.indexOf("const result={};",file.indexOf("empressOpticalRcaChannels:")),
                          file.indexOf("    property var dataCables"));
const body=bindings.slice(0,bindings.lastIndexOf("    }"));
const pair=(ch,forward)=> {
    const a={socket:"app-control:empress-out:rca:"+ch,head:"tx-"+ch};
    const b={socket:"optical:rca:"+ch,head:"rx-"+ch};
    return forward?{first:a,last:b}:{first:b,last:a};
};
const scope={compositeCables:{red:pair("right",false),white:pair("left",true)},activeHead:"",
    seats:{},seated:(socket,kind,head)=>scope.seats[socket]?.head===head
        && scope.seats[socket]?.kind===kind ? scope.seats[socket] : null};
for(const [id,ends] of Object.entries(scope.compositeCables))
    for(const end of Object.values(ends))
        scope.seats[end.socket]={role:end.socket.startsWith("app-control")?"out":"in",
            kind:end.socket.slice(end.socket.lastIndexOf("rca:")),head:end.head};
const run=vm.runInNewContext("(function(){"+body+"})",scope);
assert.deepEqual(Object.keys(run()),["left","right"]);
assert.equal(run().right.cable,"red");
assert.equal(run().left.cable,"white");
scope.activeHead="rx-right";
assert.deepEqual(Object.keys(run()),["left"]);
scope.activeHead="";
delete scope.seats["optical:rca:left"];
assert.deepEqual(Object.keys(run()),["right"]);
scope.seats["optical:rca:right"].role="out";
assert.deepEqual(Object.keys(run()),[]);
console.log("PX-9 RCA audio: committed matching seats only, individual removal, no reversed-role route");
