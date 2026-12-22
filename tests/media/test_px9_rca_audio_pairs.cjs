const assert=require("node:assert/strict"),fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const file=fs.readFileSync(path.resolve(__dirname,"../../widgets/MediaDeckTypedCordRegistry.qml"),"utf8");
const work=file.slice(file.indexOf("    function opticalRcaChannels("),
                      file.indexOf("    readonly property var empressOpticalRcaChannels"));
const choice=file.slice(file.indexOf("    readonly property var opticalRcaAudioProgram: {"),
                       file.indexOf("    property var dataCables")).replace(/^[^{]+/,"");
const txs={empress:"app-control:empress-out:rca:",weather:"weather:out:rca:"};
const pair=(ch,forward,kind="empress")=> {
    const a={socket:txs[kind]+ch,head:"tx-"+ch};
    const b={socket:"optical:rca:"+ch,head:"rx-"+ch};
    return forward?{first:a,last:b}:{first:b,last:a};
};
const scope={compositeCables:{},activeHead:"",seats:{},rows:[],
    seated:(socket,kind,head)=>scope.seats[socket]?.head===head
        && scope.seats[socket]?.kind===kind ? scope.seats[socket] : null};
const ctx=vm.createContext(scope);
vm.runInContext(work,ctx);
function install(cables) {
    scope.compositeCables=cables;
    scope.seats={};
    scope.rows=[];
    for(const ends of Object.values(cables))
        for(const end of Object.values(ends)) {
            const role=end.socket.startsWith("optical:")?"in":"out";
            const kind=end.socket.slice(end.socket.lastIndexOf("rca:"));
            const row={key:end.socket,role,kind,head:end.head};
            if(end.socket.startsWith("weather:out:")) {
                row.audioSourceSerial="300";
                row.audioSourcePeer="15:42";
            }
            scope.seats[end.socket]=row;
            scope.rows.push(row);
        }
}
const run=(kind="empress")=>ctx.opticalRcaChannels(txs[kind].slice(0,-4));
function program() {
    ctx.empressOpticalRcaChannels=run();
    ctx.weatherOpticalRcaChannels=run("weather");
    return vm.runInContext("(function()"+choice+")()",ctx);
}
install({red:pair("right",false),white:pair("left",true)});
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
install({red:pair("right",false,"weather"),white:pair("left",true,"weather")});
assert.equal(program().kind,"weather");
assert.equal(program().serial,"300");
assert.equal(program().peer,"15:42");
assert.deepEqual(Object.keys(program().pairs),["left","right"]);
scope.activeHead="rx-right";
assert.deepEqual(Object.keys(program().pairs),["left"]);
scope.activeHead="";
scope.seats["weather:out:rca:right"].audioSourcePeer="15:43";
assert.equal(program(),null,"both leads must prove the same Weather owner");
delete scope.seats["weather:out:rca:right"].audioSourceSerial;
assert.equal(program(),null,"stale or missing proof must close the route");
install({red:pair("right",false,"weather"),white:pair("left",true)});
assert.equal(program(),null,"never mix unpinned programs");
console.log("PX-9 RCA audio: same-source exact committed channels, independent unplug, refusal of stale/mixed programs");
