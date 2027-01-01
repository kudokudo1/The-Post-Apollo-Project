"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const policy = {};
vm.runInNewContext(fs.readFileSync("services/weather/WeatherCandidatePolicy.js", "utf8").replace(/^\.pragma library\s*/m, ""), policy);
const day = {solar:"day"}, night = {solar:"night",moonPhase:"full"};
const select = (label, reading, cycle=day, mode="weather") => policy.select({label}, reading, cycle, mode);
test("cloud coverage selects all three compositions and absent coverage uses condition fallback", () => {
    for (const [cover, expected] of [[0,"cloud-1"],[34,"cloud-1"],[35,"cloud-2"],[69,"cloud-2"],[70,"cloud-3"],[100,"cloud-3"]])
        assert.equal(select("CLOUDS / FOG",{weatherCode:119,cloudCover:cover}),expected);
    assert.equal(select("CLOUDS / FOG",{weatherCode:122,cloudCover:-1}),"cloud-3");
    assert.equal(select("CLOUDS / FOG",{weatherCode:119,cloudCover:null}),"cloud-2");
});
test("sun UV bands, with unmeasured UV drawn as the low-band stand-in", () => {
    for (const [uv, suffix] of [[0,"low"],[2,"low"],[3,"moderate"],[5,"moderate"],[6,"high"],[7,"high"],[8,"very-high"],[10,"very-high"],[11,"extreme"],[20,"extreme"]])
        assert.equal(select("SUNNY / CLEAR",{uvIndex:uv},day,"sun"),"sun-uv-"+suffix);
    for (const uv of [null,undefined,"",-1,NaN,21])
        assert.equal(select("SUNNY / CLEAR",{uvIndex:uv},day,"sun"),"sun-uv-low");
});
test("eight clear-night phases, stars-only clear night and legacy composite fallback", () => {
    for (const moonPhase of ["new","waxing-crescent","first-quarter","waxing-gibbous","full","waning-gibbous","last-quarter","waning-crescent"])
        assert.equal(select("SUNNY / CLEAR",{}, {solar:"night",moonPhase},"night-weather"),"moon-"+moonPhase);
    assert.equal(select("SUNNY / CLEAR",{}, {solar:"night",moonPhase:"unknown"},"night-weather"),"night-stars");
    assert.equal(select("RAIN",{weatherCode:296},night,"night-weather"),"");
});
test("partly sunny moderate-UV artwork uses actual cloud coverage", () => {
    for (const [cover,n] of [[20,1],[50,2],[80,3]])
        assert.equal(select("PARTLY SUNNY",{uvIndex:4,cloudCover:cover},day,"sun-cloud"),"partly-sunny-"+n+"-uv-moderate-preview");
    for (const [uv,band] of [[1,"low"],[6,"high"],[8,"very-high"],[11,"extreme"]]) {
        for (const [cover,n] of [[20,1],[50,2],[80,3]]) {
            const id=select("PARTLY SUNNY",{uvIndex:uv,cloudCover:cover},day,"sun-cloud");
            assert.equal(id,"live/partly-sunny-"+n+"-uv-"+band);
            assert.ok(fs.existsSync("BUILD/assets/weather/w1-candidates/"+id+".svg"));
        }
    }
    assert.equal(select("PARTLY SUNNY",{uvIndex:4,cloudCover:-1},day,"sun-cloud"),"partly-sunny-2-uv-moderate-preview");
});
test("warnings and unknown conditions never become ordinary artwork; twilight uses day art", () => {
    for (const label of ["VERY HIGH UV 9","UNHEALTHY AIR // AQI 170","WEATHER UNAVAILABLE","UNKNOWN CONDITION","THUNDERSTORM","WAITING"])
        assert.equal(select(label,{weatherCode:119,cloudCover:50,uvIndex:9}),"");
    assert.equal(select("SUNNY / CLEAR",{uvIndex:4},{solar:"dawn"},"sun"),"sun-uv-moderate");
});
test("all nine slots retain their legacy icon until candidate availability", () => {
    for (const path of ["StationWeatherInstrumentTerminal.qml","StationWeatherOverviewCompactInstrument.qml","StationSky.qml"]) {
        const source = fs.readFileSync("widgets/weather/"+path,"utf8");
        assert.equal((source.match(/WeatherCandidateArtwork\s*\{/g)||[]).length,path === "StationSky.qml" ? 4 : 3,path);
        assert.ok((source.match(/visible:\s*!\w+\.available/g)||[]).length>=6,path);
    }
    const renderer = fs.readFileSync("components/WeatherCandidateArtwork.qml","utf8");
    assert.match(renderer,/image\.status === Image\.Ready/);
    assert.match(fs.readFileSync("components/qmldir","utf8"),/^WeatherCandidateArtwork 1\.0 WeatherCandidateArtwork\.qml$/m);
});

test("explicit atmospheric and precipitation codes select existing candidates", () => {
    for (const [label, code, condition, expected] of [
        ["SNOW / SLEET",230,"Blizzard","blizzard"],
        ["CLOUDS / FOG",260,"Freezing fog","fog"],
        ["RAIN",356,"Moderate or heavy rain shower","rain-moderate"]
    ]) {
        const reading = {weatherCode:code,condition};
        assert.equal(select(label,reading),expected);
        assert.ok(fs.existsSync("BUILD/assets/weather/w1-candidates/"+expected+".svg"));
        assert.equal(select("VERY HIGH UV 9",reading),"");
        assert.equal(select("WEATHER UNAVAILABLE",reading),"");
        assert.equal(select(label,reading,night,"night-weather"),"");
    }
});

test("explicit provider descriptions resolve overlapping normalized codes", () => {
    for (const [label, code, condition, expected] of [
        ["SNOW / SLEET",230,"Heavy snow","snow-heavy"],
        ["SNOW / SLEET",230,"Blizzard","blizzard"],
        ["CLOUDS / FOG",143,"Fog","fog"],
        ["CLOUDS / FOG",143,"Mist","mist"],
        ["CLOUDS / FOG",248,"Dense fog","fog-dense"],
        ["CLOUDS / FOG",null,"Light haze","haze-light"],
        ["CLOUDS / FOG",null,"Moderate haze","haze-moderate"],
        ["CLOUDS / FOG",null,"Dense haze","haze-dense"]
    ]) {
        const reading = {weatherCode:code,condition};
        assert.equal(select(label,reading),expected);
        assert.ok(fs.existsSync("BUILD/assets/weather/w1-candidates/"+expected+".svg"));
        assert.equal(select("UNHEALTHY AIR // AQI 170",reading),"");
        assert.equal(select(label,reading,night,"night-weather"),"");
    }
    assert.equal(select("CLOUDS / FOG",{condition:"Haze"}),"haze-moderate");
});

test("explicit airborne observations pass through classifier to existing artwork", () => {
    const dock = {};
    vm.runInNewContext(fs.readFileSync("services/weather/WeatherDockPolicy.js","utf8").replace(/^\.pragma library\s*/m,""),dock);
    const fresh = {ready:true,weatherTimeMs:1000000,nowMs:1000000,uvIndex:0,windMph:0};
    for (const [condition,id] of [["Smoke","smoke"],["Dense smoke","smoke-dense"],["Blowing dust","dust"],["Blowing sand","sand"],["Soot","soot"],["Volcanic ash","volcanic-ash"]]) {
        const reading = {...fresh,condition};
        const state = dock.classify(reading);
        assert.equal(state.label,"AIRBORNE PARTICULATES");
        assert.equal(policy.select(state,reading,day,"weather"),id);
        assert.ok(fs.existsSync("BUILD/assets/weather/w1-candidates/"+id+".svg"));
        for (const override of [{uvIndex:9},{aqiReady:true,aqiTimeMs:1000000,aqi:170},{ready:false}]) {
            const input = {...reading,...override};
            assert.equal(policy.select(dock.classify(input),input,day,"weather"),"");
        }
    }
    assert.equal(dock.classify({...fresh,condition:"Unknown",aqiReady:true,aqiTimeMs:1000000,aqi:100}).label,"UNKNOWN CONDITION");
});

test("shared white halo matches all selectable condition artwork star coordinates", () => {
    const dir = "BUILD/assets/weather/w1-candidates/";
    const attenuated = ["mist","fog","fog-dense","haze-light","haze-moderate","haze-dense","smoke","smoke-dense","blizzard"];
    const halo = fs.readFileSync(dir+"glow/white-stars.svg","utf8");
    const centers = [...halo.matchAll(/<circle cx="([^"]+)" cy="([^"]+)" r="[^"]+" opacity="([^"]+)"/g)].map(m=>m.slice(1,4).join(","));
    assert.equal(centers.length,19);
    for (const id of ["rain-light","rain-moderate","rain-heavy","cloud-1","cloud-2","cloud-3","sun-uv-low","sun-uv-moderate","sun-uv-high","sun-uv-very-high","sun-uv-extreme","moon-new","moon-waxing-crescent","moon-first-quarter","moon-waxing-gibbous","moon-full","moon-waning-gibbous","moon-last-quarter","moon-waning-crescent","snow-light","snow-moderate","snow-heavy","freezing-rain","sleet","hail","wind","mist","fog","fog-dense","haze-light","haze-moderate","haze-dense","sand","soot","dust","volcanic-ash","smoke","smoke-dense","blizzard","partly-sunny-1-uv-moderate-preview","live/partly-sunny-1-uv-low","live/partly-sunny-1-uv-high","live/partly-sunny-1-uv-very-high","live/partly-sunny-1-uv-extreme","partly-sunny-2-uv-moderate-preview","live/partly-sunny-2-uv-low","live/partly-sunny-2-uv-high","live/partly-sunny-2-uv-very-high","live/partly-sunny-2-uv-extreme","partly-sunny-3-uv-moderate-preview","live/partly-sunny-3-uv-low","live/partly-sunny-3-uv-high","live/partly-sunny-3-uv-very-high","live/partly-sunny-3-uv-extreme"]) {
        const svg = fs.readFileSync(dir+id+".svg","utf8");
        const stars = [...svg.matchAll(/<g transform="translate\(([-\d.]+) ([-\d.]+)\)" fill="#ffffff" opacity="([\d.]+)">/g)].map(m=>m.slice(1,4).join(","));
        const layer = attenuated.includes(id) ? fs.readFileSync(dir+"glow/"+id+"-stars.svg","utf8") : halo;
        const actual = [...layer.matchAll(/<circle cx="([^"]+)" cy="([^"]+)" r="[^"]+" opacity="([^"]+)"/g)].map(m=>m.slice(1,4).join(","));
        assert.deepEqual(stars,actual,id);
    }
    const renderer = fs.readFileSync("components/WeatherCandidateArtwork.qml","utf8");
    assert.ok(renderer.indexOf("id: starGlow") < renderer.indexOf("id: image"));
    assert.match(renderer,/white-stars\.svg/);
    assert.match(renderer,/visible: artwork\.available && status === Image\.Ready/);
});

test("semantic halo derivatives match all selectable condition assets", () => {
    const {semanticHalo} = require("./semantic_halo_generator.js");
    const dir = "BUILD/assets/weather/w1-candidates/";
    for (const id of ["rain-light","rain-moderate","rain-heavy","cloud-1","cloud-2","cloud-3","sun-uv-low","sun-uv-moderate","sun-uv-high","sun-uv-very-high","sun-uv-extreme","moon-new","moon-waxing-crescent","moon-first-quarter","moon-waxing-gibbous","moon-full","moon-waning-gibbous","moon-last-quarter","moon-waning-crescent","snow-light","snow-moderate","snow-heavy","freezing-rain","sleet","hail","wind","mist","fog","fog-dense","haze-light","haze-moderate","haze-dense","sand","soot","dust","volcanic-ash","smoke","smoke-dense","blizzard","partly-sunny-1-uv-moderate-preview","live/partly-sunny-1-uv-low","live/partly-sunny-1-uv-high","live/partly-sunny-1-uv-very-high","live/partly-sunny-1-uv-extreme","partly-sunny-2-uv-moderate-preview","live/partly-sunny-2-uv-low","live/partly-sunny-2-uv-high","live/partly-sunny-2-uv-very-high","live/partly-sunny-2-uv-extreme","partly-sunny-3-uv-moderate-preview","live/partly-sunny-3-uv-low","live/partly-sunny-3-uv-high","live/partly-sunny-3-uv-very-high","live/partly-sunny-3-uv-extreme"]) {
        const source = fs.readFileSync(dir+id+".svg","utf8");
        const halo = fs.readFileSync(dir+"glow/semantic/"+id+".svg","utf8");
        assert.equal(halo,semanticHalo(source),id);
        assert.equal((halo.match(/<use xlink:href="#semantic-ink"/g)||[]).length,16,id);
        assert.doesNotMatch(halo,/fill="#100b19"/,id);
        assert.doesNotMatch(halo,/<g transform="translate\([^"]+\)" fill="#ffffff" opacity="/,id);
    }
    const renderer = fs.readFileSync("components/WeatherCandidateArtwork.qml","utf8");
    assert.ok(renderer.indexOf("id: starGlow") < renderer.indexOf("id: semanticGlow"));
    assert.ok(renderer.indexOf("id: semanticGlow") < renderer.indexOf("id: image"));
    assert.match(renderer,/glow\/semantic\//);
});

test("night cloud and rain foregrounds retain phase and measured intensity", () => {
    for (const [label, reading, id] of [
        ["PARTLY SUNNY",{cloudCover:20},"cloud-1"],
        ["CLOUDS / FOG",{weatherCode:119,cloudCover:50},"cloud-2"],
        ["CLOUDS / FOG",{weatherCode:122,cloudCover:90},"cloud-3"],
        ["RAIN",{weatherCode:296},"rain-light"],
        ["RAIN",{weatherCode:302},"rain-moderate"],
        ["RAIN",{weatherCode:308},"rain-heavy"]]) {
        assert.equal(policy.nightForeground({label},reading,night,"night-weather"),id);
        assert.equal(policy.nightForeground({label},reading,{solar:"night",moonPhase:"unknown"},"night-weather"),"");
        assert.equal(policy.nightForeground({label:"VERY HIGH UV 9"},reading,night,"night-weather"),"");
        assert.equal(policy.nightForeground({label},reading,day,"night-weather"),"");
        assert.ok(fs.existsSync("BUILD/assets/weather/w1-candidates/night/"+id+".svg"));
    }
    assert.equal(policy.nightForeground({label:"PARTLY SUNNY"},{cloudCover:null},night,"night-weather"),"cloud-2");
});

test("night derivatives retain exact source geometry and only one star field", () => {
    const dir = "BUILD/assets/weather/w1-candidates/";
    const star = /<g transform="translate\(([-\d.]+) ([-\d.]+)\)" fill="#ffffff" opacity="([\d.]+)">(?:<g transform="scale\([^)]+\)">[\s\S]*?<\/g><\/g>|(?:<circle[^>]*\/>|<path[^>]*\/>)<\/g>)/g;
    const ids = ["cloud-1","cloud-2","cloud-3","rain-light","rain-moderate","rain-heavy","moon-new","moon-waxing-crescent","moon-first-quarter","moon-waxing-gibbous","moon-full","moon-waning-gibbous","moon-last-quarter","moon-waning-crescent"];
    for (const id of ids) {
        const source = fs.readFileSync(dir+id+".svg","utf8");
        assert.equal((source.match(star)||[]).length,19,id);
        assert.equal(fs.readFileSync(dir+"night/"+id+".svg","utf8"),source.replace(star,""),id);
    }
    assert.equal((fs.readFileSync(dir+"night/stars.svg","utf8").match(star)||[]).length,19);
    const renderer = fs.readFileSync("components/WeatherCandidateArtwork.qml","utf8");
    assert.ok(renderer.indexOf("id: nightStars") < renderer.indexOf("id: nightMoon"));
    assert.ok(renderer.indexOf("id: nightMoon") < renderer.indexOf("id: semanticGlow"));
    assert.match(renderer,/nightStars\.status === Image\.Ready/);
});

test("remaining night foregrounds preserve source geometry and attenuation", () => {
    const dir = "BUILD/assets/weather/w1-candidates/";
    const star = /<g transform="translate\(([-\d.]+) ([-\d.]+)\)" fill="#ffffff" opacity="([\d.]+)">(?:<g transform="scale\([^)]+\)">[\s\S]*?<\/g><\/g>|(?:<circle[^>]*\/>|<path[^>]*\/>)<\/g>)/g;
    const attenuated = ["mist","fog","fog-dense","haze-light","haze-moderate","haze-dense","smoke","smoke-dense","blizzard"];
    for (const id of ["snow-light","snow-moderate","snow-heavy","freezing-rain","sleet","hail","wind","mist","fog","fog-dense","haze-light","haze-moderate","haze-dense","smoke","smoke-dense","blizzard","sand","soot","dust","volcanic-ash"]) {
        const source = fs.readFileSync(dir+id+".svg","utf8");
        assert.equal(fs.readFileSync(dir+"night/"+id+".svg","utf8"),source.replace(star,""),id);
        if (attenuated.includes(id))
            assert.deepEqual(fs.readFileSync(dir+"night/"+id+"-stars.svg","utf8").match(star),source.match(star),id);
    }
    for (const [label,reading,id] of [
        ["SNOW / SLEET",{weatherCode:323},"snow-light"],
        ["SNOW / SLEET",{weatherCode:329},"snow-moderate"],
        ["SNOW / SLEET",{weatherCode:335},"snow-heavy"],
        ["SNOW / SLEET",{weatherCode:230,condition:"Blizzard"},"blizzard"],
        ["SNOW / SLEET",{weatherCode:317},"sleet"],
        ["RAIN",{weatherCode:311},"freezing-rain"],
        ["HAIL / ICE PELLETS",{},"hail"],
        ["HIGH WIND // 30",{},"wind"],
        ["CLOUDS / FOG",{condition:"Mist"},"mist"],
        ["CLOUDS / FOG",{condition:"Fog"},"fog"],
        ["CLOUDS / FOG",{condition:"Dense fog"},"fog-dense"],
        ...["light","moderate","dense"].map(n=>["CLOUDS / FOG",{condition:n+" haze"},"haze-"+n]),
        ...["smoke","dense smoke","sand","soot","dust","volcanic ash"].map((n,i)=>["AIRBORNE PARTICULATES",{condition:n},["smoke","smoke-dense","sand","soot","dust","volcanic-ash"][i]])]) {
        assert.equal(policy.nightForeground({label},reading,night,label==="AIRBORNE PARTICULATES"?"weather":"night-weather"),id);
        assert.equal(policy.nightForeground({label},reading,{solar:"night",moonPhase:"unknown"},"night-weather"),"");
        assert.equal(policy.nightForeground({label:"WEATHER UNAVAILABLE"},reading,night,"night-weather"),"");
    }
    assert.equal(policy.nightForeground({label:"THUNDERSTORM"},{},night,"night-weather"),"");
});

test("dock and daily lunar phase slots use shared recovered artwork", () => {
    const dock = fs.readFileSync("modules/Weather.qml","utf8");
    const slot = dock.slice(dock.indexOf("id: weatherConditionSlot"),dock.indexOf("id: weatherReadout"));
    assert.match(slot,/WeatherCandidateArtwork\s*\{\s*id: dockCandidateArtwork/);
    assert.match(slot,/conditionState: weatherDock\.artworkState/);
    assert.match(slot,/reading: weatherDock\.weatherService/);
    assert.match(slot,/cycle: weatherDock\.skyCycle/);
    assert.match(slot,/legacyMode: weatherDock\.artworkMode/);
    assert.match(slot,/stale: weatherDock\.artworkStale/);
    assert.equal((slot.match(/visible: !dockCandidateArtwork\.available/g)||[]).length,2);
    const sky = fs.readFileSync("widgets/weather/StationSky.qml","utf8");
    assert.match(sky,/WeatherCandidateArtwork\s*\{\s*id: dailyMoonArtwork[\s\S]*?legacyMode: "moon"/);
    assert.match(sky,/visible: !dailyMoonArtwork\.available/);
    for (const phase of ["new","waxing-crescent","first-quarter","waxing-gibbous","full","waning-gibbous","last-quarter","waning-crescent"])
        assert.equal(policy.select(null,null,{moonPhase:phase},"moon"),"moon-"+phase);
    assert.equal(policy.select(null,null,{moonPhase:"unknown"},"moon"),"");
});

test("known non-solar conditions remain recovered when astronomical data is missing", () => {
    for (const [label,reading,id] of [
        ["CLOUDS / FOG",{weatherCode:119,cloudCover:50},"cloud-2"],
        ["RAIN",{weatherCode:296},"rain-light"],
        ["SNOW / SLEET",{weatherCode:335},"snow-heavy"],
        ["HIGH WIND // 30",{},"wind"]]) {
        for (const solar of ["unknown","dawn","dusk","night"])
            assert.equal(select(label,reading,{solar,moonPhase:"unknown"},"weather"),id);
        assert.equal(select(label,reading,{solar:"night",moonPhase:"unknown"},"night-weather"),id);
        assert.equal(policy.nightForeground({label},reading,{solar:"night",moonPhase:"unknown"},"night-weather"),"");
        assert.equal(select("WEATHER UNAVAILABLE",reading,{solar:"unknown"},"weather"),"");
    }
    assert.equal(select("PARTLY SUNNY",{cloudCover:40},{solar:"night",moonPhase:"unknown"},"night-weather"),"cloud-2");
    assert.equal(select("SUNNY / CLEAR",{},{solar:"night",moonPhase:"unknown"},"night-weather"),"night-stars");
    assert.equal(select("VERY HIGH UV 9",{weatherCode:119},{solar:"unknown"},"weather"),"");
});
test("daily representative cloud coverage reaches the artwork selector", () => {
    const data = {};
    vm.runInNewContext(fs.readFileSync("services/weather/WeatherDataPolicy.js","utf8").replace(/^\.pragma library\s*/m,""),data);
    const daily = data.parseDailyForecast({weather:[{uvIndex:4,hourly:[{weatherCode:"116",cloudcover:"12",weatherDesc:[{value:"Partly cloudy"}]},{weatherCode:"116",cloudcover:"80",weatherDesc:[{value:"Partly cloudy"}]}]}]})[0];
    assert.equal(daily.cloudCover,80);
    assert.equal(select("PARTLY SUNNY",daily,day,"sun-cloud"),"partly-sunny-3-uv-moderate-preview");
    assert.equal(data.parseDailyForecast({weather:[{}]})[0].cloudCover,-1);
});

test("every rain code recognized by the dock has a recovered daytime and nighttime foreground", () => {
    const dock = {};
    vm.runInNewContext(fs.readFileSync("services/weather/WeatherDockPolicy.js","utf8").replace(/^\.pragma library\s*/m,""),dock);
    const fresh = {ready:true,weatherTimeMs:1000000,nowMs:1000000,uvIndex:0,windMph:0};
    for (const code of [176,185,263,266,281,284,293,296,299,302,305,308,311,314,353,356,359]) {
        const reading = {...fresh,weatherCode:String(code),condition:code===176?"Patchy rain nearby":""};
        const state = dock.classify(reading);
        assert.equal(state.label,"RAIN",String(code));
        const id = policy.select(state,reading,day,"weather");
        assert.ok(id,String(code));
        assert.equal(policy.nightForeground(state,reading,night,"night-weather"),id);
        assert.ok(fs.existsSync("BUILD/assets/weather/w1-candidates/night/"+id+".svg"));
    }
});


test("dock-only cloud artwork transmits real face color and open ink follows magenta", () => {
    const dir = "BUILD/assets/weather/w1-candidates/";
    const renderer = fs.readFileSync("components/WeatherCandidateArtwork.qml","utf8");
    const dock = fs.readFileSync("modules/Weather.qml","utf8");
    assert.match(dock,/dockArtwork: true/);
    assert.match(dock,/dockOpen: weatherDock\.open/);
    assert.match(dock,/safeSource: dockCandidateArtwork\.available && dockCandidateArtwork\.dockCloud \? weatherReadout : weatherGlowArtwork/);
    const tint = s => s.replace(/(fill|stroke|stop-color)="#([0-9a-fA-F]{6})"/g,(m,a,c)=>["100b19","1b0623","000000"].includes(c.toLowerCase())?m:`${a}="#C74EC7"`);
    const glass = s => s.replace(/fill="#100b19" opacity="\.75"/g,'fill="#1B0623" opacity=".25"');
    const openGlass = s => tint(s).replace(/fill="#1B0623" opacity="\.25"/g,'fill="#C74EC7" opacity=".25"');
    const ids = ["cloud-1","cloud-2","cloud-3","rain-light","rain-moderate","rain-heavy"];
    const solar = [1,2,3].flatMap(n=>["partly-sunny-"+n+"-uv-moderate-preview",...["low","high","very-high","extreme"].map(b=>"live/partly-sunny-"+n+"-uv-"+b)]);
    const read = p => fs.readFileSync(dir+p+".svg","utf8");
    for (const id of [...ids,...solar]) {
        assert.equal(read("dock/"+id),glass(read(id)),id);
        assert.equal(read("dock/open/"+id),openGlass(read("dock/"+id)),id);
        assert.equal(read("dock/open/glow/"+id),tint(read("glow/semantic/"+id)),id);
    }
    for (const id of ids) {
        assert.equal(read("dock/night/"+id),glass(read("night/"+id)),id);
        assert.equal(read("dock/open/night/"+id),openGlass(read("dock/night/"+id)),id);
    }
    for (const phase of ["new","waxing-crescent","first-quarter","waxing-gibbous","full","waning-gibbous","last-quarter","waning-crescent"]) {
        const id = "moon-"+phase;
        assert.equal(read("dock/open/night/"+id),tint(read("night/"+id)),id);
        assert.equal(read("dock/open/glow/"+id),tint(read("glow/semantic/"+id)),id);
    }
    assert.equal(read("dock/open/night/stars"),tint(read("night/stars")));
    assert.equal(read("dock/open/glow/white-stars"),tint(read("glow/white-stars")));
    assert.match(renderer,/readonly property bool dockMagenta: dockCloud && dockOpen/);
    assert.doesNotMatch(renderer,/interiorBackgroundColor/);
});

test("menu weather artwork follows measured bays without changing dock geometry", () => {
    const full = fs.readFileSync("widgets/weather/StationWeatherInstrumentTerminal.qml","utf8");
    const compact = fs.readFileSync("widgets/weather/StationWeatherOverviewCompactInstrument.qml","utf8");
    const sky = fs.readFileSync("widgets/weather/StationSky.qml","utf8");
    assert.match(full,/hourInstrumentRegion.height-32-\(terminal.hasHourlyHumidity\?8:0\)-3\*hourInstrumentStack.spacing/);
    assert.match(full,/Math.min\(day.height,day.width\*0.34\)/);
    assert.match(compact,/hour.height-\(hour.height<45 \? 7 : 8\)/);
    assert.match(compact,/anchors.left: dayIcon.right/);
    assert.match(sky,/forecastArtworkScale: Math.max\(1, Math.min\(1.8,/);
    assert.match(sky,/height: 156 \* sky.forecastArtworkScale/);
    const dock = fs.readFileSync("modules/Weather.qml","utf8");
    assert.match(dock,/id: dockCandidateArtwork\s+anchors.centerIn: parent\s+width: 42\s+height: 42/);
});

test("weather resize never changes the requested SVG raster dimensions", () => {
    const renderer = fs.readFileSync("components/WeatherCandidateArtwork.qml","utf8");
    assert.match(renderer,/artworkRasterSize: dockArtwork \? Qt.size\(144,128\) : Qt.size\(288,256\)/);
    assert.equal((renderer.match(/sourceSize: artwork.artworkRasterSize/g)||[]).length,6);
    assert.doesNotMatch(renderer,/sourceSize\.(width|height):/);
    const native = fs.readFileSync("tests/weather/fixtures/W1ConditionRendererNative.qml","utf8");
    assert.match(native,/LEGACY_FALLBACK_DURING_RESIZE/);
    assert.match(native,/W1_RESIZE_PASS/);
});

test("menu native glow preserves RGB and never samples dark cloud interiors", () => {
    const renderer=fs.readFileSync("components/WeatherCandidateArtwork.qml","utf8");
    assert.match(renderer,/component InkHalo: MultiEffect/);
    assert.match(renderer,/source: sourceAttached \? safeSource : null/);
    assert.match(renderer,/safeSource.Window.window !== null/);
    assert.match(renderer,/nativeGlowEnabled: !dockArtwork && available/);
    assert.match(renderer,/GraphicsInfo.api !== GraphicsInfo.Software/);
    for (const layer of ["starGlow","semanticGlow","nightMoonGlow"])
        assert.ok(renderer.includes("sourceComponent: InkHalo { safeSource: "+layer+" }"));
    assert.doesNotMatch(renderer,/safeSource: image\b/);
    const full=fs.readFileSync("widgets/weather/StationWeatherInstrumentTerminal.qml","utf8");
    assert.match(full,/requestedVisible: terminal.currentReady && !w1Artwork0.available/);
});

// Gaps 2-4: the W1 set displays for unmeasured UV, unknown lunar phase and
// stale readings; only never-valid, unknown and warning states keep glyphs.
const w1dir = "BUILD/assets/weather/w1-candidates/";
test("unmeasured UV keeps W1 sun and partly-sunny art without inventing a UV value", () => {
    for (const uv of [null,undefined,"",-1])
        assert.equal(select("SUNNY / CLEAR",{uvIndex:uv},day,"sun"),"sun-uv-low");
    for (const [cover,n] of [[20,1],[50,2],[80,3]])
        assert.equal(select("PARTLY SUNNY",{uvIndex:-1,cloudCover:cover},day,"sun-cloud"),"live/partly-sunny-"+n+"-uv-low");
    for (const cover of [-1,null,undefined,""])
        assert.equal(select("PARTLY SUNNY",{uvIndex:-1,cloudCover:cover},day,"sun-cloud"),"live/partly-sunny-2-uv-low");
    // Missing cover uses the middle composition whether or not UV is measured.
    assert.equal(select("PARTLY SUNNY",{uvIndex:4,cloudCover:-1},day,"sun-cloud"),"partly-sunny-2-uv-moderate-preview");
    // The sun / sun-cloud modes never draw at night or with an unknown sun time.
    for (const solar of ["night","unknown"]) {
        assert.equal(select("SUNNY / CLEAR",{uvIndex:-1},{solar,moonPhase:"unknown"},"sun"),"");
        assert.equal(select("PARTLY SUNNY",{uvIndex:-1,cloudCover:50},{solar,moonPhase:"unknown"},"sun-cloud"),"");
    }
    for (const label of ["SUNNY / CLEAR","PARTLY SUNNY"]) {
        const fg = policy.nightForeground({label},{uvIndex:-1,cloudCover:50},night,"night-weather");
        assert.ok(!/sun/.test(fg),label+" "+fg);
    }
    for (const id of ["sun-uv-low","live/partly-sunny-1-uv-low","live/partly-sunny-2-uv-low","live/partly-sunny-3-uv-low"])
        assert.ok(fs.existsSync(w1dir+id+".svg"),id);
    // Dock variants still exist for the live partly-sunny low band.
    for (const n of [1,2,3])
        for (const prefix of ["dock/","dock/open/"])
            assert.ok(fs.existsSync(w1dir+prefix+"live/partly-sunny-"+n+"-uv-low.svg"),prefix+n);
    // Readouts still report unmeasured UV: the dock never classifies it as low.
    const dock = {};
    vm.runInNewContext(fs.readFileSync("services/weather/WeatherDockPolicy.js","utf8").replace(/^\.pragma library\s*/m,""),dock);
    const now = 1_800_000_000_000;
    const state = dock.classify({ready:true,errorText:"",weatherTimeMs:now,nowMs:now,weatherCode:113,condition:"Sunny",uvIndex:-1});
    assert.equal(state.label,"SUNNY / CLEAR");
    assert.ok(!/UV/.test(JSON.stringify(state)));
});
test("clear night with unknown lunar phase draws stars only, never a moon", () => {
    for (const moonPhase of ["unknown","",undefined,null,"blue"]) {
        const cycle = {solar:"night",moonPhase};
        assert.equal(select("SUNNY / CLEAR",{},cycle,"night-weather"),"night-stars");
        assert.equal(policy.nightForeground({label:"SUNNY / CLEAR"},{},cycle,"night-weather"),"");
    }
    assert.equal(policy.CLEAR_NIGHT_STARS,"night-stars");
    for (const moonPhase of ["new","full","waning-crescent"])
        assert.equal(select("SUNNY / CLEAR",{},{solar:"night",moonPhase},"night-weather"),"moon-"+moonPhase);
    assert.ok(fs.existsSync(w1dir+"night/stars.svg"));
    assert.ok(!/moon/.test(fs.readFileSync(w1dir+"night/stars.svg","utf8")));
    const renderer = fs.readFileSync("components/WeatherCandidateArtwork.qml","utf8");
    assert.match(renderer,/readonly property bool clearNightStars: candidate === CandidatePolicy\.CLEAR_NIGHT_STARS/);
    assert.match(renderer,/foregroundAsset: clearNightStars \? "night\/stars\.svg"/);
    assert.match(renderer,/semanticAsset: clearNightStars \? ""/);
    // The stars candidate never takes the dock-cloud path, and compositeNight
    // stays off because nightForeground returns "" without a lunar phase.
    const dockCloud = /^(cloud-[123]|rain-(light|moderate|heavy))$|^(live\/)?partly-sunny-/;
    assert.ok(!dockCloud.test("night-stars"));
    assert.match(renderer,/dockCloud: dockArtwork && \(\/\^\(cloud-\[123\]\|rain-\(light\|moderate\|heavy\)\)\$\/\.test\(candidate\) \|\| \/\^\(live\\\/\)\?partly-sunny-\/\.test\(candidate\)\)/);
});
test("stale readings keep dimmed last-known W1 art; never-valid readings do not", () => {
    const dock = {};
    vm.runInNewContext(fs.readFileSync("services/weather/WeatherDockPolicy.js","utf8").replace(/^\.pragma library\s*/m,""),dock);
    const t = 1_800_000_000_000, later = t + 3 * 3600000;
    const stale = {ready:true,errorText:"",weatherTimeMs:t,nowMs:later,weatherCode:116,condition:"Partly cloudy",uvIndex:-1,windMph:5};
    assert.equal(dock.classify(stale).label,"WEATHER UNAVAILABLE");
    const known = dock.lastKnown(stale);
    assert.equal(known.label,"PARTLY SUNNY");
    assert.equal(policy.select(known,{uvIndex:-1,cloudCover:80},day,"sun-cloud"),"live/partly-sunny-3-uv-low");
    const rain = dock.lastKnown({ready:true,weatherTimeMs:t,weatherCode:296,condition:"Light rain"});
    assert.equal(policy.select(rain,{weatherCode:296},day,"weather"),"rain-light");
    // Never valid: cold start, cleared location or hard error.
    assert.equal(dock.lastKnown({ready:false,weatherTimeMs:t,weatherCode:116}),null);
    assert.equal(dock.lastKnown({ready:true,weatherTimeMs:0,weatherCode:116}),null);
    assert.equal(dock.lastKnown({ready:false,weatherTimeMs:0,errorText:"weather providers unavailable"}),null);
    assert.equal(policy.select(null,{},day,"weather"),"");
    assert.equal(dock.lastKnown({ready:true,weatherTimeMs:t,weatherCode:"",condition:"UNKNOWN"}),null);
    // Stale dimming uses the dock freshness window.
    assert.equal(dock.staleArtwork(true,"",t,t+60000),false);
    assert.equal(dock.staleArtwork(true,"",t,later),true);
    assert.equal(dock.staleArtwork(true,"parse failed",t,t),true);
    assert.equal(dock.staleArtwork(false,"",t,later),false);

    const renderer = fs.readFileSync("components/WeatherCandidateArtwork.qml","utf8");
    assert.match(renderer,/property bool stale: false/);
    assert.match(renderer,/opacity: stale \? staleOpacity : 1/);
    const module = fs.readFileSync("modules/Weather.qml","utf8");
    assert.match(module,/readonly property bool artworkStale: !weatherFresh && lastKnownState !== null/);
    assert.match(module,/artworkState:\s*weatherFresh \? weatherState : lastKnownState/);
    // The legacy glyph and readouts still follow the live classification.
    assert.match(module,/text: weatherDock\.weatherState\.icon/);
    assert.match(module,/visible: !dockCandidateArtwork\.available && weatherDock\.celestialMode === "weather"/);
    assert.match(fs.readFileSync("widgets/weather/StationSky.qml","utf8"),/stale: sky\.currentArtworkStale/);
    assert.match(fs.readFileSync("widgets/weather/StationWeatherInstrumentTerminal.qml","utf8"),/stale: Boolean\(terminal\.sky && terminal\.sky\.currentArtworkStale\)/);
    assert.match(fs.readFileSync("widgets/weather/StationWeatherOverviewCompactInstrument.qml","utf8"),/stale: panel\.currentArtworkStale/);
});

// Gaps 1, 2, 5: twilight, unknown sun time, missing cover and plain haze.
const dockP = {}, cycleP = {};
vm.runInNewContext(fs.readFileSync("services/weather/WeatherDockPolicy.js","utf8").replace(/^\.pragma library\s*/m,""),dockP);
vm.runInNewContext(fs.readFileSync("services/weather/WeatherCyclePolicy.js","utf8").replace(/^\.pragma library\s*/m,""),cycleP);
// Mirrors WeatherCandidateArtwork: night foreground first, then select().
function chain(reading, cycle) {
    const t = 1_800_000_000_000;
    const state = dockP.classify(Object.assign({ready:true,errorText:"",weatherTimeMs:t,nowMs:t,windMph:5,aqiReady:false},reading));
    const mode = cycleP.artworkFor(state, cycle);
    const fg = policy.nightForeground(state, reading, cycle, mode);
    return {state, mode, fg, candidate: fg || policy.select(state, reading, cycle, mode)};
}
const bandOf = uv => uv < 3 ? "low" : uv < 6 ? "moderate" : uv < 8 ? "high" : uv < 11 ? "very-high" : "extreme";
const partly = (n, uv) => uv >= 0 && bandOf(uv) === "moderate"
    ? "partly-sunny-"+n+"-uv-moderate-preview" : "live/partly-sunny-"+n+"-uv-"+(uv >= 0 ? bandOf(uv) : "low");
test("113 at dawn, dusk and unknown sun time draws sun art; night keeps moon or stars", () => {
    for (const solar of ["dawn","dusk","unknown"])
        for (const [uv,id] of [[1,"sun-uv-low"],[4,"sun-uv-moderate"],[7,"sun-uv-high"],[-1,"sun-uv-low"]]) {
            const r = chain({weatherCode:113,uvIndex:uv,cloudCover:10},{solar,moonPhase:"unknown"});
            assert.equal(r.candidate,id,solar+" "+uv);
            assert.equal(r.state.label,"SUNNY / CLEAR");
        }
    for (const phase of ["full","new"]) {
        const r = chain({weatherCode:113,uvIndex:4},{solar:"night",moonPhase:phase});
        assert.equal(r.fg,"");
        assert.equal(r.candidate,"moon-"+phase);
    }
    assert.equal(chain({weatherCode:113,uvIndex:4},{solar:"night",moonPhase:"unknown"}).candidate,"night-stars");
    // Weather mode at night never draws sun art for the solar labels.
    assert.equal(select("SUNNY / CLEAR",{uvIndex:4},{solar:"night",moonPhase:"unknown"},"weather"),"");
    assert.equal(select("PARTLY SUNNY",{uvIndex:4,cloudCover:50},{solar:"night",moonPhase:"unknown"},"weather"),"");
});
test("116 at dawn, dusk and unknown sun time draws partly-sunny art; missing cover is N=2", () => {
    for (const solar of ["dawn","dusk","unknown"])
        for (const uv of [1,4,9,-1])
            for (const [cover,n] of [[20,1],[50,2],[80,3],[-1,2],[null,2]]) {
                const r = chain({weatherCode:116,condition:"Partly cloudy",uvIndex:uv,cloudCover:cover},{solar,moonPhase:"unknown"});
                if (uv === 9) { assert.equal(r.state.label,"VERY HIGH UV 9"); assert.equal(r.candidate,""); continue; }
                assert.equal(r.candidate,partly(n,uv),solar+" uv"+uv+" cover"+cover);
            }
    for (const condition of ["Partly cloudy","Partly sunny"])
        assert.equal(chain({weatherCode:"",condition,uvIndex:2,cloudCover:-1},{solar:"dusk"}).candidate,"live/partly-sunny-2-uv-low");
    // Day, UV known, cover missing: middle composition.
    for (const [uv,id] of [[1,"live/partly-sunny-2-uv-low"],[4,"partly-sunny-2-uv-moderate-preview"],[6,"live/partly-sunny-2-uv-high"]])
        assert.equal(chain({weatherCode:116,uvIndex:uv,cloudCover:-1},{solar:"day"}).candidate,id);
});
test("116 at night with missing cover composes cloud-2 behind the moon or alone", () => {
    for (const cover of [-1,null,undefined,""]) {
        const r = chain({weatherCode:116,uvIndex:-1,cloudCover:cover},{solar:"night",moonPhase:"waxing-gibbous"});
        assert.equal(r.fg,"cloud-2");
        assert.equal(chain({weatherCode:116,cloudCover:cover},{solar:"night",moonPhase:"unknown"}).candidate,"cloud-2");
    }
    assert.equal(chain({weatherCode:116,cloudCover:80},{solar:"night",moonPhase:"full"}).fg,"cloud-3");
    assert.ok(fs.existsSync(w1dir+"night/cloud-2.svg"));
});
test("plain haze selects haze-moderate by day and as a night composite", () => {
    for (const condition of ["Haze","haze"," HAZE "]) {
        assert.equal(chain({weatherCode:"",condition},{solar:"day"}).candidate,"haze-moderate");
        assert.equal(chain({weatherCode:"",condition},{solar:"night",moonPhase:"full"}).fg,"haze-moderate");
        assert.equal(chain({weatherCode:"",condition},{solar:"night",moonPhase:"unknown"}).candidate,"haze-moderate");
    }
    for (const id of ["haze-moderate","night/haze-moderate","night/haze-moderate-stars","glow/haze-moderate-stars"])
        assert.ok(fs.existsSync(w1dir+id+".svg"),id);
});
test("exhaustive guard: every WWO code finds W1 art in every sun, moon, UV and cover state", () => {
    const codes = [113,116,119,122,143,176,179,182,185,200,227,230,248,260,263,266,281,284,293,296,299,302,305,308,311,314,317,320,323,326,329,332,335,338,350,353,356,359,362,365,368,371,374,377,386,389,392,395];
    const cycles = [{solar:"day"},{solar:"dawn"},{solar:"dusk"},{solar:"night",moonPhase:"full"},{solar:"night",moonPhase:"unknown"},{solar:"unknown",moonPhase:"unknown"}];
    // Known gaps, out of scope: thunderstorm art and the 179/227 snow mapping.
    const exempt = r => r.state.label === "THUNDERSTORM" || [179,227].includes(r.code)
        || /^(VERY HIGH UV|UNHEALTHY AIR|WEATHER UNAVAILABLE|UNKNOWN)/.test(r.state.label);
    const reached = new Set(), misses = [];
    let checked = 0;
    for (const code of codes) for (const cycle of cycles) for (const uv of [4,-1]) for (const cover of [50,-1]) {
        const r = Object.assign(chain({weatherCode:code,condition:"",uvIndex:uv,cloudCover:cover},cycle),{code});
        if (exempt(r)) continue;
        checked++;
        if (!r.candidate) { misses.push(code+" "+r.state.label+" "+JSON.stringify(cycle)+" uv"+uv+" cover"+cover); continue; }
        // Sun art never appears at night, alone or in a composite.
        if (cycle.solar === "night") assert.ok(!/sun/.test(r.candidate),code+" "+r.candidate);
        reached.add(r.candidate);
    }
    assert.deepEqual(misses,[]);
    assert.equal(checked, 984);
    // Every reachable path, including dock and dock/open variants, exists.
    for (const id of reached) {
        if (id === "night-stars") { assert.ok(fs.existsSync(w1dir+"night/stars.svg")); continue; }
        assert.ok(fs.existsSync(w1dir+id+".svg"),id);
        if (/^(cloud-[123]|rain-(light|moderate|heavy))$/.test(id) || /^(live\/)?partly-sunny-/.test(id))
            for (const prefix of ["dock/","dock/open/"])
                assert.ok(fs.existsSync(w1dir+prefix+id+".svg"),prefix+id);
    }
    for (const id of ["partly-sunny-2-uv-moderate-preview","live/partly-sunny-2-uv-low","sun-uv-moderate","sun-uv-low","cloud-2"])
        assert.ok(reached.has(id),id);
});
