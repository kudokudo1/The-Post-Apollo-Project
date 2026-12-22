const assert=require("node:assert/strict"), fs=require("node:fs"), p=require("node:path"), vm=require("node:vm");
const read=f=>fs.readFileSync(p.join(__dirname,"../../widgets",f),"utf8");
const model={}; vm.runInNewContext(read("MediaDeckWifiSurveyPolicy.js").replace(/^\.pragma library\r?\n/,""),model);
const encode=s=>Buffer.from(s).toString("hex");
const text=[
    "*:"+encode("Home:foo\\bar")+":36:5180 MHz:62:wlp4s0",
    ":"+encode("Cafe\n\u202etext")+":1:2412 MHz:95:wlp4s0",
    ":"+encode("Office 6")+":5:5975 MHz:75:wifi\\:two",
    ":--:69:6295 MHz:95:wifi\\:two",
    ":"+encode("Outside band")+":0:58320 MHz:51:wlp4s0",
    ":FFFF:0:--:--:wlp4s0",
    "malformed:unknown"
].join("\n");
const survey=model.accessPoints(text);
assert.equal(survey.valid,true);
assert.equal(survey.ignored,1);
assert.equal(survey.rows[0].ssid,"Home:foo\\bar");
assert.equal(survey.rows[1].ssid,"Cafe\ufffd\ufffdtext");
assert.equal(survey.rows[2].adapter,"wifi:two");
assert.equal(survey.rows[3].hidden,true);
assert.equal(survey.rows[4].band,"unknown");
assert.equal(survey.rows[5].ssid,"Unreadable network name");
assert.equal(survey.rows[5].frequency,null);
assert.equal(survey.rows[0].eligibility,"active");
assert.equal(survey.rows[2].eligibility,"unknown");
assert.equal(model.accessPoints("").valid,true);
assert.equal(model.accessPoints("junk").valid,false);
assert.equal(model.accessPoints("x".repeat(262145)).valid,false);
assert.equal(model.prefer(survey.rows,"auto").candidate.adapter,"wlp4s0");
const candidates=survey.rows.filter(row=>row.band!=="6");
assert.equal(model.prefer(candidates,"6").fallback,true);
assert.equal(model.prefer(survey.rows,"6").candidate.ssid,"Office 6");
assert.equal(model.prefer(survey.rows,"2.4").candidate.frequency,2412);
assert.equal(model.prefer([],"5").candidate,null);
assert.equal(model.prefer(survey.rows,"7").candidate,null);
const adapters=model.adaptersSeen("enp4s0:ethernet:connected\nwlp4s0:wifi:connected\nwlan2:wifi:disconnected",survey.rows);
assert.equal(adapters.length,3);
assert.equal(adapters.find(row=>row.name==="wlan2").state,"disconnected");
assert.equal(adapters.find(row=>row.name==="wlp4s0").active,true);
assert.equal(adapters.find(row=>row.name==="wifi:two").state,"unknown");
const qml=read("MediaDeckWifiSurvey.qml");
assert.match(qml,/lastRequestWasScan=forceScan === true/);
assert.match(qml,/"device","wifi","list","--rescan",survey.lastRequestWasScan \? "yes" : "no"/);
assert.match(qml,/"device","status"/);
assert.doesNotMatch(qml,/Component.onCompleted|repeat:\s*true|--show-secrets|"connect"|"disconnect"|"modify"/);
console.log("PASS Wi-Fi snapshot parsing, escaped/invalid names, real frequency bands, active/fallback preference, no automatic scan or connection authority");
