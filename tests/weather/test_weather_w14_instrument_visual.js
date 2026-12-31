"use strict";
const test=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs");
const read=path=>fs.readFileSync("widgets/weather/"+path,"utf8");
const terminal=read("StationWeatherInstrumentTerminal.qml");
const glyph=read("StationWeatherLineGlyph.qml");
const overview=read("StationWeatherTerminalSummary.qml");
const host=read("StationWeatherSubjectPane.qml");
const sky=read("StationSky.qml");
const dataParser=fs.readFileSync("services/weather/WeatherDataPolicy.js","utf8");

test("W14 WEATHER uses three differentiated instruments rather than the W13 tile grid",()=>{
 assert.match(host,/StationWeatherInstrumentTerminal\s*\{/);
 assert.match(terminal,/objectName: "weather-w14-current-focus"/);
 assert.match(terminal,/objectName: "weather-w14-connected-six-hour-timeline"/);
 assert.match(terminal,/objectName: "weather-w14-three-day-outlook"/);
 assert.match(terminal,/color: Colors.orange/);
 assert.match(terminal,/color: Colors.magenta/);
 assert.match(terminal,/color: Colors.yellow/);
 assert.match(terminal,/color: Colors.cyan/);
 assert.match(terminal,/font.pixelSize: 43/);
 assert.match(terminal,/font.pixelSize: 16/);
 assert.match(terminal,/font.pixelSize: 11/);
 assert.match(terminal,/id: dailyRepeater/);
 assert.match(terminal,/id: hourlyRepeater/);
 assert.match(terminal,/Math.min\(6,terminal.hourlyRows.length\)/);
 assert.match(terminal,/Math.min\(3,terminal.dailyRows.length\)/);
 assert.equal((terminal.match(/delegate: Rectangle\s*\{/g)||[]).length,0,
   "no generic boxed cards for every forecast record");
});

test("W14 communicates real date, hourly probability and observed versus forecast",()=>{
 assert.match(terminal,/dateLabel\(hour.entry.date\)/);
 assert.match(terminal,/hour.entry.timeLabel/);
 assert.match(terminal,/RAIN CHANCE \/\/ EACH LISTED PERIOD/);
 assert.match(terminal,/terminal.rainChance\(hour.entry.chanceRain\)/);
 assert.match(terminal,/THREE-DAY OUTLOOK \/\/ PEAK RAIN CHANCE/);
 assert.match(terminal,/RAIN CHANCE/);
 assert.match(terminal,/CURRENT OBSERVATION \/\/ LISTED TIMES & DAYS ARE FORECASTS/);
 assert.match(terminal,/inspectedHourIndex=index/);
 assert.match(terminal,/inspectedHourMetrics/);
 assert.match(terminal,/WeatherDataPolicy\.stationHourlyRows\(sky\?\.hourlyForecast, !!sky\?\.weatherService\?\.forecastReady\)/);
 assert.match(terminal,/forecastReady && sky.dailyForecast/);
 assert.match(overview,/RAIN CHANCE FOR EACH LISTED PERIOD/);
 assert.match(overview,/RAIN CHANCE/);
});

test("W15 restores the pre-W14 SKY/celestial and OVERVIEW glyph families",()=>{
 assert.match(glyph,/Canvas\s*\{/); // Historical W14 file retained for recovery.
 assert.match(terminal,/objectName: "weather-w15-original-current-icon"/);
 assert.match(terminal,/terminal.sky.conditionState.icon/);
 assert.match(terminal,/hour.forecastState.icon/);
 assert.match(terminal,/day.dayState.icon/);
 assert.match(terminal,/WeatherCelestialGlyph\s*\{/);
 assert.match(terminal,/WeatherCyclePolicy.artworkFor\(/);
 assert.match(overview,/function glyph\(weatherCode, condition\)/);
 assert.match(overview,/terminal.glyph\(sample.weatherCode,sample.condition\)/);
 assert.doesNotMatch(terminal,/StationWeatherLineGlyph\s*\{/);
 assert.doesNotMatch(overview,/StationWeatherLineGlyph\s*\{/);
});

test("W14 restores padded menu header without disturbing WEATHER/TWILIGHT selections",()=>{
 assert.match(host,/id: weatherModeHeader/);
 assert.match(host,/objectName: "weather-w14-padded-mode-header"/);
 assert.match(host,/anchors.top: weatherModeHeader.bottom/);
 assert.match(host,/anchors.topMargin: skyHost.combined \? 3 : 0/);
 assert.match(host,/anchors.leftMargin: skyHost.combined \? 8 : 0/);
 assert.match(host,/StationWeatherTwilightGrid\s*\{/);
 assert.match(host,/StationCosmosVisualInstruments\s*\{/);
 assert.match(host,/readonly property var runtimeRows: originalSky.runtimeRows/);
 assert.equal((host.match(/StationSky\s*\{/g)||[]).length,1);
});

test("W14 decorative view introduces no live fetcher or persistence",()=>{
 for(const file of [terminal,glyph,overview]) {
    assert.doesNotMatch(file,/Process\s*\{|FileView\s*\{|XMLHttpRequest|fetch\s*\(|Timer\s*\{|Qt\.openUrlExternally/);
 }
 assert.match(terminal,/WeatherCyclePolicy.forecast\(/);
 assert.match(terminal,/WeatherCyclePolicy.atLocal\(/);
 assert.match(terminal,/sky.iconState\(/);
 assert.match(terminal,/sky.iconColor\(/);
 assert.match(terminal,/sky.windAngle\(/);
 assert.match(sky,/readonly property bool weatherReady/);
});

test("W14 precipitation labels reflect wttr sample time and daily peak, not arbitrary one-hour or whole-day odds",()=>{
 assert.match(dataParser,/timeLabel: hourLabel\(entry.time\)/);
 assert.match(dataParser,/chanceRain: maxChance\(hourly, "chanceofrain"\)/);
 assert.match(terminal,/NEXT 6 FORECAST TIMES/);
 assert.match(terminal,/RAIN CHANCE \/\/ EACH LISTED PERIOD/);
 assert.match(terminal,/PEAK RAIN CHANCE/);
 assert.match(overview,/RAIN CHANCE FOR EACH LISTED PERIOD/);
 assert.doesNotMatch(terminal,/NEXT 6 HOURS|EACH FORECAST HOUR/);
 assert.doesNotMatch(overview,/PRECIPITATION CHANCE DURING EACH HOUR/);
});

test("one six-hour grid defines both daily boundaries and one inset meter",()=>{
 const vm=require("node:vm"),layout={};
 vm.runInNewContext(fs.readFileSync("components/WeatherForecastRailLayout.js","utf8").replace(/^\.pragma library\s*/m,""),layout);
 for(const width of [333,440,520,601.5])for(const gap of [1,2,3]){
    const hour=layout.cellWidth(width,gap,6),day=layout.dayWidth(width,gap);
    assert.ok(Math.abs((day+gap)-2*(hour+gap))<1e-9);
    assert.ok(Math.abs(2*(day+gap)-4*(hour+gap))<1e-9);
 }
 for(const name of ["StationWeatherInstrumentTerminal.qml","StationWeatherOverviewCompactInstrument.qml","StationWeatherCombinedPane.qml"]){
    const source=read(name);assert.match(source,/ForecastRail\.dayWidth\(/);assert.match(source,/ForecastRail\.cellWidth\(/);assert.match(source,/WeatherDataMeter\s*\{/);
 }
 const meter=fs.readFileSync("components/WeatherDataMeter.qml","utf8");
 assert.match(meter,/color: "transparent"/);assert.match(meter,/readonly property int inset: height>=9 \? 3 : 2/);assert.match(meter,/interiorWidth\*meter.normalizedFraction/);
});
