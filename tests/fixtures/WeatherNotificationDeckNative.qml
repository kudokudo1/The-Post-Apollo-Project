import QtQuick
import Quickshell
import qs.services.notifications
import qs.components as Components
import "services/hub/ApolloHubTimePolicy.js" as LocalTime
import "services/weather/WeatherDataPolicy.js" as WeatherData
import "services/weather/OpenMeteoFallbackPolicy.js" as Fallback
import "widgets/weather" as Weather
import "modules" as Modules
import "widgets/notifications"
ShellRoot {
    id:h
    // URI import must resolve exactly as in live shell and Hub; local
    // directory discovery in a fixture is not enough.
    Components.WeatherNotificationDeck{visible:false;snapshot:null}
    property int step:0
    property int ticks:0
    property bool waiting:false
    FloatingWindow {
        implicitWidth:160;implicitHeight:90;visible:h.step>=22&&h.step<=24
        Column {
            anchors.centerIn:parent;spacing:10
            Components.WeatherDataMeter{id:meterEmpty;width:100;height:5;fraction:0;trackColor:Components.Colors.black;fillColor:Components.Colors.green;fillObjectName:"fixtureEmpty"}
            Components.WeatherDataMeter{id:meterHalf;width:100;height:8;fraction:.5;trackColor:Components.Colors.black;fillColor:Components.Colors.orange;fillObjectName:"fixtureHalf"}
            Components.WeatherDataMeter{id:meterFull;width:100;height:11;fraction:1;trackColor:Components.Colors.black;fillColor:Components.Colors.magenta;fillObjectName:"fixtureFull"}
        }
    }
    property var observedWeather:null
    property string initialReportId:""
    property int initialReportRevision:0
    property int initialForecastRevision:0
    Weather.StationWeatherOverviewCompactInstrument {
        id:station;visible:false;width:600;height:164;weatherService:weather
    }
    property int edgeHumidity:0
    property int edgeTemperature:25
    property bool edgeChanceMissing:false
    property var edgeAqi:50
    FloatingWindow {
        implicitWidth:360
        implicitHeight:460
        visible:(h.step>=9&&h.step<=12)||(h.step>=32&&h.step<=40)
        Components.WeatherNotificationDeck {
            id:edgeDeck;width:parent.width
            snapshot:h.observedWeather?Object.assign({},h.observedWeather,{humidity:h.edgeHumidity,feelsLikeF:h.edgeTemperature,aqi:h.edgeAqi, forecasts:h.observedWeather.forecasts.map((row,k)=>k===0?Object.assign({},row,{rainChance:h.edgeChanceMissing?null:h.edgeHumidity,humidity:h.edgeHumidity}):row)}):null
        }
    }
    QtObject{
        id:weather
        property bool ready:false
        property date lastUpdated:new Date()
        property string tempF:"71"
        property string feelsLikeF:"69"
        property string condition:"Light rain"
        property string weatherCode:"296"
        property real cloudCover:70
        property real uvIndex:2
        property string humidity:"66"
        property string windMph:"12"
        property string windDirection:"NW"
        property bool aqiReady:true
        property real aqi:87
        property string aqiLabel:"MODERATE"
        property real pm25:14.3
        property real pm10:28.4
        property real ozone:-1
        property real nitrogenDioxide:-1
        property real carbonMonoxide:-1
        property real dust:-1
        property date aqiLastUpdated
        property string airQualityTimezone:"Fixture/Zone"
        property var airQualityForecast:[]
        property var airQualityHourlyForecast:[]
        property string localObservationDateTime:""
        property real localObservationAnchorMs:0
        property date forecastLastUpdated
        property bool forecastReady:hourlyForecast.length>0
        property string activeWeatherProvider:"WTTR"
        property var hourlyForecast:[]
        property var dailyForecast:[]
    }
    WeatherReportNotificationProducer{weatherService:weather}
    WeatherAqiNotificationProducer{weatherService:weather}
    Modules.Clock{id:clock;visible:false}
    Modules.Notifications{id:popup;screen:Quickshell.screens[0];weatherUse24Hour:clock.is24Hour}
    NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:true;weatherUse24Hour:clock.is24Hour}
    function find(i,n){if(!i)return [];let out=i.objectName===n?[i]:[];for(const c of i.children||[])out=out.concat(find(c,n));return out;}
    function deck(root,name,kind){return find(root.contentItem,name).find(i=>i.visible&&i.item?.snapshot?.kind===kind)?.item??null;}
    function e(i,n){return find(i,n)[0]??null;}
    function candidate(i){if(!i)return null;if(typeof i.candidate==="string"&&typeof i.foregroundAsset==="string")return i;for(const c of i.children||[]){const a=candidate(c);if(a)return a;}return null;}
    function compareForecastArt(i,k,name){
        const report=e(i,"weatherForecastCondition_"+k),source=candidate(station.hourRepeater.itemAt(k));
        return !!report&&!!source&&report.candidate===name&&source.candidate===name&&report.foregroundAsset===source.foregroundAsset
            &&(!name||(report.available&&source.available));
    }
    function fail(s){console.error("WEATHER_DECK_FAIL",step,s);waiting=true;Qt.callLater(()=>Qt.exit(1));}
    function check(i,kind){
        const wind=e(i,"weatherNotificationAirIcon"),aqi=e(i,"weatherNotificationAqi");
        if(!i||!wind||wind.status!==Image.Ready||!aqi)return false;
        if(kind==="aqi")return aqi.text==="170"&&wind.width>=38&&aqi.color===Components.Colors.green&&e(i,"weatherNotificationAqiStatus").color===Components.Colors.red;
        const art=e(i,"weatherNotificationConditionArtwork"),therm=e(i,"weatherNotificationThermometer"),condition=e(i,"weatherNotificationCondition"),temp=e(i,"weatherNotificationTemperature");
        const humid=e(i,"weatherNotificationHumidity"),track=e(i,"weatherNotificationHumidityTrack"),fill=e(i,"weatherNotificationHumidityFill");
        if(!art?.available||!therm?.available||!temp||!humid||!track||!fill)return false;
        const windReading=e(i,"weatherNotificationWind"),windWord=e(i,"weatherNotificationWindWord"),arrow=e(i,"weatherNotificationWindArrow");
        if(!arrow?.visible||arrow.rotation!==315||arrow.text!=="↑"||arrow.color!==Components.Colors.white||arrow.glowColor!==Components.Colors.omnitrix)return false;
        if(!therm.reportGlow||therm.reportHaloColor!==therm.liquidColor||!track.fillHashGlow||!windReading.glowText.includes("color='"+Components.Colors.omnitrix+"'> mph")||!windWord.glowEnabled||windWord.glowColor!==Components.Colors.omnitrix)return false;
        if(aqi.color!==Components.Colors.green||e(i,"weatherNotificationAqiStatus").color!==Components.Colors.yellow||windWord.text!=="WIND"||windWord.color!==Components.Colors.green||windReading.documentSelectionValue!=="NW 12 mph"||e(i,"weatherNotificationWindReadout").Accessible.name!=="WIND NW 12 mph"||windReading.color!==Components.Colors.cyan)return false;
        const pm25=e(i,"weatherNotificationPM25"),pm10=e(i,"weatherNotificationPM10");
        if(!pm25||!pm10||pm25.truncated||pm10.truncated
           ||pm25.documentSelectionValue!=="PM2.5  //  14.3 µg/m³"||pm10.documentSelectionValue!=="PM10   //  28.4 µg/m³"
           ||!pm25.text.startsWith("<font color='"+Components.Colors.green+"'>PM</font><font color='"+Components.Colors.green+"'>2</font><font color='"+Components.Colors.white+"'>.</font><font color='"+Components.Colors.green+"'>5</font>")
           ||!pm10.text.startsWith("<font color='"+Components.Colors.green+"'>PM</font><font color='"+Components.Colors.green+"'>10</font>")
           ||pm25.underlinePrefix!=="PM2.5"||pm10.underlinePrefix!=="PM10"
           ||e(pm25,"weatherReportNotationUnderline").color!==Components.Colors.white||e(pm10,"weatherReportNotationUnderline").color!==Components.Colors.white
           ||e(pm25,"weatherReportNotationUnderline").width<20||e(pm10,"weatherReportNotationUnderline").width<20
           ||!pm25.glowText.startsWith("<u>")||!pm10.glowText.startsWith("<u>")
           ||!pm25.text.endsWith("3 "+i.concentrationUnitMarkup())||!pm10.text.endsWith("4 "+i.concentrationUnitMarkup())
           ||i.concentrationUnitMarkup()!=="<font color='"+Components.Colors.green+"'>µg</font><font color='"+Components.Colors.white+"'>/</font><font color='"+Components.Colors.green+"'>m</font><font color='"+Components.Colors.white+"'>³</font>"||pm25.color!==Components.Colors.cyan||pm10.color!==Components.Colors.cyan)return false;
        const heading=e(i,"weatherNotificationAqiHeading"),badge=e(i,"weatherNotificationAqiBadge");
        const provenance=e(i,"weatherNotificationAqiProvenance");
        if(!provenance||!provenance.visible||provenance.lineCount!==1||provenance.truncated||provenance.contentWidth>provenance.width||provenance.documentSelectionValue!=="AQI LAST AVAILABLE // SEPARATE OBSERVATION")return false;
        const gas=e(i,"weatherNotificationGasColumn"),feelsGroup=e(i,"weatherNotificationFeelsLikeGroup");
        if(!heading||heading.text!=="US AQI"||heading.width!==badge.width||heading.font.pixelSize>=aqi.font.pixelSize
            ||Math.abs(humid.mapToItem(i,0,0).x-windWord.mapToItem(i,0,0).x)>.1
            ||!humid.text.startsWith("<font color='"+Components.Colors.orange+"'>HUMIDITY</font>")
            ||humid.mapToItem(i,0,humid.height).y>track.mapToItem(i,0,0).y+.1
            ||track.mapToItem(i,0,track.height).y>windReading.mapToItem(i,0,0).y+.1
            ||(gas.visible&&(Math.abs(gas.mapToItem(i,gas.width/2,0).x-feelsGroup.mapToItem(i,feelsGroup.width/2,0).x)>.1
              ||e(i,"weatherNotificationGas_0").font.pixelSize<15)))return false;
        const feels=e(i,"weatherNotificationFeelsLike"), left=condition.mapToItem(i,0,0),middle=temp.mapToItem(i,0,0),right=therm.mapToItem(i,0,0),air=wind.mapToItem(i,0,0);
        const feelsPos=feels.mapToItem(i,0,0), conditionText=e(i,"weatherNotificationConditionText");
        const labelPos=conditionText.mapToItem(i,0,0),band=e(i,"weatherNotificationTemperatureBand"),detail=e(i,"weatherNotificationDetailGroup");
        const gap=detail.mapToItem(i,0,0).y-band.mapToItem(i,0,band.height).y;
        const metadata=e(i,"weatherNotificationObservationMetadata");
        if(!metadata.documentSelectionValue.includes(LocalTime.observedUtcLabel(i.snapshot.observedAt,i.use24Hour))||!metadata.visible||metadata.truncated||metadata.contentWidth>metadata.width+1||metadata.font.pixelSize>11||!metadata.documentSelectionValue.includes(" // WEATHER OBSERVATION")||!metadata.text.includes("<font color="))return false;
        if(Math.abs(feelsPos.y-middle.y)>1||Math.abs(left.y+condition.height/2-right.y-therm.height/2)>1
           ||labelPos.x!==middle.x||Math.abs(labelPos.y+conditionText.height+1-middle.y)>1||gap<0||gap>5
           ||band.height>94)return false;
        const currentHead=e(i,"weatherNotificationCurrentHeading"),feelsHead=e(i,"weatherNotificationFeelsHeading");
        const currentCenter=currentHead.mapToItem(i,currentHead.width/2,0).x,feelsCenter=feelsHead.mapToItem(i,feelsHead.width/2,0).x;
        if(Math.abs(currentCenter-(left.x+middle.x+temp.width)/2)>1
           ||Math.abs(feelsCenter-(feelsPos.x+right.x+therm.width)/2)>1)return false;
        return art.candidate==="rain-light"&&temp.documentSelectionValue==="71°F"&&temp.text.includes("<font color=")&&aqi.text==="87"&&temp.font.pixelSize>=32&&condition.width>=44&&therm.width>condition.width&&left.x<middle.x&&Math.abs(feelsPos.y-middle.y)<=18&&feelsPos.x>middle.x+temp.width&&Math.abs(right.x-(feelsPos.x+feels.width))<=1&&therm.fahrenheit===69&&feels.documentSelectionValue==="69°F"&&feels.text.includes("<font color=")&&feels.color===therm.liquidColor&&right.x+therm.width<=i.width+.1&&humid.documentSelectionValue==="HUMIDITY 66%"&&humid.text.includes("<font color=")&&humid.font.pixelSize>=15&&e(i,"weatherNotificationFeelsLike").font.pixelSize>=15&&e(i,"weatherNotificationWind").font.pixelSize>=15&&track.color.a===0&&fill.color===Components.Colors.orange&&track.border.color===Components.Colors.cyan&&fill.x===3&&fill.y===3&&track.height===11&&track.visible&&track.width>=48&&Math.abs(fill.width/(track.width-6)-.66)<.001&&air.y>left.y+condition.height&&e(i,"weatherNotificationDetailGroup").y<air.y&&air.x>=0;
    }
    function checkForecast(i){
        const next=e(i,"weatherNotificationNextChance"),track=e(i,"weatherNotificationNextChanceTrack"),fill=e(i,"weatherNotificationNextChanceFill"),firstRow=i.snapshot.forecasts[0];
        if(!next.visible||next.truncated||!firstRow||!next.documentSelectionValue.includes(" // "+WeatherData.forecastDateLabel(firstRow.date)+" "+WeatherData.hourLabel(firstRow.time,i.use24Hour))||
            !next.text.endsWith(i.forecastTimeMarkup(WeatherData.hourLabel(firstRow.time,i.use24Hour)))||!next.glowText.endsWith(i.forecastTimeMarkup(WeatherData.hourLabel(firstRow.time,i.use24Hour),true))||!track.fillHashGlow||track.visible!==i.validHumidity(firstRow.rainChance)||next.documentSelectionValue.indexOf(i.readingText(firstRow.rainChance,0,"%"))<0||
            (track.visible&&(fill.color!==Components.Colors.blue||Math.abs(fill.width-(track.width-6)*firstRow.rainChance/100)>.001||
            track.mapToItem(i,0,track.height).y>e(i,"weatherNotificationHumidity").mapToItem(i,0,0).y)))return false;
        const strip=h.e(i,"weatherNotificationForecastStrip"),first=h.e(i,"weatherNotificationForecast_0"),last=h.e(i,"weatherNotificationForecast_5"),art=h.e(i,"weatherForecastCondition_0");
        const times=[0,1,2,3,4,5].map(k=>e(i,"weatherForecastTime_"+k));
        const dates=[0,1,2,3,4,5].map(k=>e(i,"weatherForecastDate_"+k));
        if(times.some((t,k)=>!t||t.truncated||t.documentSelectionValue!==WeatherData.hourLabel(i.snapshot.forecasts[k].time,i.use24Hour)||t.text!==i.forecastTimeMarkup(t.documentSelectionValue)||t.glowText!==i.forecastTimeMarkup(t.documentSelectionValue,true)||t.color!==(i.use24Hour?Components.Colors.orange:Components.Colors.cyan))
           ||dates.some((d,k)=>!d||d.truncated||d.documentSelectionValue!==WeatherData.forecastDateLabel(i.snapshot.forecasts[k].date)))return false;
        for(let k=0;k<6;k++){
            const card=e(i,"weatherNotificationForecast_"+k),track=e(i,"weatherForecastHumidityTrack_"+k),fill=e(i,"weatherForecastHumidityFill_"+k),icon=e(i,"weatherForecastCondition_"+k),divider=e(i,"weatherForecastDivider_"+k);
            if(!card||!track||!fill||!icon||icon.width<34||!divider||divider.visible!==(k>0)||divider.width!==1){console.info("FORECAST_ICON_DIVIDER",k,icon?.width,divider?.visible,divider?.width);return false;}
            const observed=station.hourlySamples[k].humidity,expected=typeof observed==="number"&&observed>=0&&observed<=100;
            if(!track.fillHashGlow||track.visible!==expected||i.snapshot.forecasts[k].humidity!==(expected?observed:null))return false;
            if(expected&&(Math.abs(fill.width-(track.width-6)*observed/100)>.001||track.color.a!==0||track.border.color!==Components.Colors.cyan||fill.color!==Components.Colors.orange||fill.x!==3||fill.y!==3||track.mapToItem(card,0,track.height).y>card.height-1))return false;
            const a=e(i,"weatherForecastAqi_"+k);
            const temp=e(i,"weatherForecastTemperature_"+k),rain=e(i,"weatherForecastRainTrack_"+k),rainFill=e(i,"weatherForecastRainFill_"+k);
            const rainSample=station.hourlySamples[k].chanceRain,expectedRain=typeof rainSample==="number"&&rainSample>=0&&rainSample<=100;
            if(!rain||!rainFill||!rain.fillHashGlow||rain.visible!==expectedRain||i.snapshot.forecasts[k].rainChance!==(expectedRain?rainSample:null))return false;
            if(expectedRain&&(Math.abs(rainFill.width-rain.interiorWidth*rainSample/100)>.001||rainFill.color!==Components.Colors.blue||rainFill.x!==3||rainFill.y!==3
                ||rain.mapToItem(card,0,0).y-temp.mapToItem(card,0,temp.height).y>4||card.height-rain.mapToItem(card,0,rain.height).y<5))return false;
            if(expected){
                const top=track.mapToItem(card,0,0).y,bottom=track.mapToItem(card,0,track.height).y;
                const tempBottom=temp.mapToItem(card,0,temp.height).y;
                if(top<tempBottom-.1||top-tempBottom>(i.hasForecastRainChance?16:4)||card.height-bottom<5||expectedRain&&top<rain.mapToItem(card,0,rain.height).y-.1)return false;
                if(a.visible&&(a.mapToItem(card,0,0).y<bottom-.1||card.height-a.mapToItem(card,0,a.height).y<5)){console.info("FORECAST_AQI_OVERLAP",k,a.mapToItem(card,0,0).y,bottom,card.height);return false;}
            }
        }
        return strip&&strip.visible&&first&&last&&art?.available&&first.modelData.time==="12:00"&&last.modelData.time==="03:00"&&i.snapshot.forecasts.length===station.hourlySamples.length&&i.snapshot.forecasts.every((r,k)=>r.date===station.hourlySamples[k].date&&r.temperatureF===station.hourlySamples[k].tempF)&&h.e(i,"weatherForecastTemperature_0").documentSelectionValue==="74°F"&&last.mapToItem(i,last.width,0).x<=i.width+.1;
    }
    function textGlows(item){
        let out=typeof item.glowText==="string"&&typeof item.documentSelectionValue==="string"?[item]:[];
        for(const child of item.children||[])out=out.concat(textGlows(child));
        return out;
    }
    function capture(item,name,next){waiting=true;if(!item.grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png");waiting=false;step=next;}))fail("actual capture denied "+name);}
    Timer{interval:300;repeat:true;running:true;onTriggered:{
        if(h.waiting)return;if(++h.ticks>160){h.fail("timeout");return;}
        const s=NotificationsService;if(!s.historyReady||!s.policyReady)return;
        if(h.step===0){if(h.ticks<10)return;
            const zone=Quickshell.env("TZ");
            if(zone==="America/New_York"&&(LocalTime.observedUtcLabel("2026-01-01T02:00:00Z")!=="12/31/2025 21:00 PM UTC-05:00"||LocalTime.observedUtcLabel("2026-07-01T02:00:00Z")!=="06/30/2026 22:00 PM UTC-04:00")){h.fail("actual runtime local DST formatter");return;}
            if(zone==="Asia/Kathmandu"&&LocalTime.observedUtcLabel("2026-01-01T02:00:00Z")!=="01/01/2026 07:45 AM UTC+05:45"){h.fail("actual runtime local timezone formatter");return;}
             // let the legacy module startup test card settle before our observation
            s.normalTimeoutMs=30000;
            // Reproduce the observed live shape: no provider-local observation
            // timestamp and a forecast that arrives after the daily report.
            weather.localObservationDateTime="";weather.localObservationAnchorMs=0;weather.lastUpdated=new Date();
            const air=WeatherData.parseAirQuality({ozone:41.2,nitrogen_dioxide:8.1,carbon_monoxide:120.3,dust:3.5});
            weather.ozone=air.ozone;weather.nitrogenDioxide=air.nitrogenDioxide;weather.carbonMonoxide=air.carbonMonoxide;weather.dust=air.dust;weather.aqiLastUpdated=new Date();
            weather.ready=true;h.step=13;return;}
        if(h.step===13){
            const report=h.deck(popup,"popupWeatherDeck","weather");
            if(!report||report.snapshot.forecasts.length!==0)return;
            const saved=[];for(let k=0;k<s.notifications.count;k++)if(s.notifications.get(k).sourceId==="weather-brief")saved.push(s.notifications.get(k));
            if(saved.length!==1)return;
            h.initialReportId=saved[0].id;h.initialReportRevision=saved[0].eventRevision;
            const today=Qt.formatDateTime(new Date(),"yyyy-MM-dd"), tomorrow=Qt.formatDateTime(new Date(Date.now()+86400000),"yyyy-MM-dd");
            const astronomy=[{sunrise:"6:30 AM",sunset:"6:00 PM",moon_phase:"Full Moon"}];
            const hour=(time,tempF,weatherCode,condition="Forecast",humidity,chanceofrain)=>({time:String(time),tempF:String(tempF),weatherCode:String(weatherCode),weatherDesc:[{value:condition}],humidity,chanceofrain});
            // Real raw wttr.in schema -> same production WeatherData parser
            // that fills the actual Station owner. No report-only hand rows.
            const payload={weather:[{date:today,astronomy,hourly:[hour(900,60,113),hour(1200,74,113,"Forecast",0,0),hour(1530,76,116,"Forecast",66,40),hour(1800,70,338,"Heavy snow",100,100),hour(2100,63,227,"Blowing snow")]},{date:tomorrow,astronomy,hourly:[hour(0,61,182,"Patchy sleet nearby",45,101),hour(300,59,113,"Forecast",75,30),hour(600,58,116)]}]};
            const parsed=WeatherData.parseForecast(payload,{observation_time:"10:15 AM"},6);
            weather.hourlyForecast=parsed.hourly;weather.dailyForecast=parsed.daily;weather.forecastLastUpdated=new Date();
            h.step=1;return;}
        if(h.step===1){
            const report=h.deck(popup,"popupWeatherDeck","weather"),history=h.deck(hub,"hubWeatherDeck","weather");
            if(!report||!history||!h.check(report,"weather")||!h.check(history,"weather")||!h.checkForecast(report)||!h.checkForecast(history)||!h.compareForecastArt(report,2,"snow-heavy")||!h.compareForecastArt(report,3,"")||!h.compareForecastArt(report,4,"sleet")){if(h.ticks%10===0)console.info("WEATHER_DECK_WAIT",!!report,!!history,report?.width,history?.width,report&&h.check(report,"weather"),history&&h.check(history,"weather"),s.notifications.count);return;}
            if(report.mapToItem(report.parent.parent.parent,0,report.height).y>report.parent.parent.parent.height-12){h.fail("popup deck overflow bottom="+report.mapToItem(report.parent.parent.parent,0,report.height).y+" parent="+report.parent.parent.parent.height+" group="+report.groupHeight);return;}
            const rows=[];for(let i=0;i<s.notifications.count;i++)if(s.notifications.get(i).sourceId==="weather-brief")rows.push(s.notifications.get(i));
            if(rows.length!==1||rows[0].metrics.weatherCode!==296||rows[0].metrics.temperatureF!==71||rows[0].id!==h.initialReportId||rows[0].eventRevision<=h.initialReportRevision||JSON.parse(rows[0].metrics.forecastJson).length!==6||!rows[0].context.forecastObservedAtUtc){h.fail("typed actual producer receipt");return;}
            h.observedWeather=report.snapshot;h.capture(report.parent.parent.parent,"weather-popup-normal",2);return;}
        if(h.step===2){
            const i=h.deck(hub,"hubWeatherDeck","weather");if(!h.check(i,"weather")||!h.checkForecast(i)||h.e(i,"weatherForecastAqi_0").visible){h.fail("initial report before AQI outlook");return;}
            for(let k=0;k<s.notifications.count;k++)if(s.notifications.get(k).id===h.initialReportId)h.initialForecastRevision=s.notifications.get(k).eventRevision;
            const date=weather.hourlyForecast[0].date;
            const raw={time:Array.from({length:12},(_,k)=>date+"T"+String(k+12).padStart(2,"0")+":00"),us_aqi:[45,58,60,62,65,70,120,130,150,171,180,190]};
            weather.airQualityForecast=WeatherData.parseAirQualityForecast(raw,12);weather.airQualityHourlyForecast=WeatherData.parseAirQualityHourlyForecast(raw,12);weather.aqiLastUpdated=new Date();
            h.step=18;return;
        }
        if(h.step===18){
            const i=h.deck(hub,"hubWeatherDeck","weather"),p=h.deck(popup,"popupWeatherDeck","weather");
            if(!i||!p||i.snapshot.forecasts[3]?.aqi!==171||p.snapshot.forecasts[3]?.aqi!==171)return;
            if(!h.e(i,"weatherNotificationNextChance").documentSelectionValue.startsWith("NEXT RAIN CHANCE 0%")||!h.e(p,"weatherNotificationNextChance").documentSelectionValue.startsWith("NEXT RAIN CHANCE 0%")){h.fail("actual next period zero rain and source label");return;}
            for(const d of [i,p]){
                for(const [k,value,tone] of [[0,45,Components.Colors.cyan],[2,120,Components.Colors.orange],[3,171,Components.Colors.red]]){
                    const a=h.e(d,"weatherForecastAqi_"+k),card=h.e(d,"weatherNotificationForecast_"+k);
                    if(!a.visible||a.text!=="AQI "+value||a.color!==tone||a.truncated||a.mapToItem(card,0,a.height).y>card.height-1){h.fail("exact compact AQI card fit/color "+k+" visible="+a.visible+" value="+a.text+" expected="+value+" color="+a.color+" expected color="+tone+" truncated="+a.truncated+" bottom="+a.mapToItem(card,0,a.height).y+" height="+card.height);return;}
                }
                for(const k of [1,4,5])if(h.e(d,"weatherForecastAqi_"+k).visible){h.fail("unmatched AQI must not be inferred");return;}
                const gasColumn=h.e(d,"weatherNotificationGasColumn");
                const expected=["O₃ 41.2","NO₂ 8.1","CO 120.3","DUST 3.5"];
                if(!gasColumn.visible||!expected.every((value,k)=>{const g=h.e(d,"weatherNotificationGas_"+k);return g.visible&&!g.truncated&&g.documentSelectionValue===value&&g.text.startsWith(d.gasIdentity(value.split(" ")[0]))&&g.color===Components.Colors.green&&g.glowColor===Components.Colors.omnitrix;})){h.fail("actual current gas concentration column");return;}
                const pm=h.e(d,"weatherNotificationPM25");
                if(pm.mapToItem(d,pm.width,0).x>gasColumn.mapToItem(d,0,0).x||pm.truncated){h.fail("PM/gas gutter");return;}
            }
            const r=[];for(let k=0;k<s.notifications.count;k++)if(s.notifications.get(k).id===h.initialReportId)r.push(s.notifications.get(k));
            if(r.length!==1||r[0].eventRevision<=h.initialForecastRevision||!r[0].context.forecastAqiObservedAtUtc){h.fail("same rolling report AQI late availability");return;}
            if(p.mapToItem(p.parent.parent.parent,0,p.height).y>p.parent.parent.parent.height-12){h.fail("expanded real forecast/gas popup overflow bottom="+p.mapToItem(p.parent.parent.parent,0,p.height).y+" parent="+p.parent.parent.parent.height+" group="+p.groupHeight);return;}
            h.capture(p.parent.parent.parent,"weather-popup-normal",19);return;
        }
        if(h.step===19){const i=h.deck(hub,"hubWeatherDeck","weather");h.capture(h.e(i,"weatherNotificationNextChanceTrack"),"weather-next-chance-0",31);return;}
        if(h.step===31){const i=h.deck(hub,"hubWeatherDeck","weather");h.capture(i,"weather-hub-normal",28);return;}
        if(h.step===28){
            const i=h.deck(hub,"hubWeatherDeck","weather"),glows=h.textGlows(i);
            const temp=h.e(i,"weatherNotificationTemperature"),pm=h.e(i,"weatherNotificationPM25"),gas=h.e(i,"weatherNotificationGas_0");
            for(const deck of [i,h.deck(popup,"popupWeatherDeck","weather")]){
                const wind=h.e(deck,"weatherNotificationWind"),humidity=h.e(deck,"weatherNotificationHumidity"),rain=h.e(deck,"weatherNotificationNextChance"),iconHash=h.e(deck,"weatherNotificationAirIconHash");
                if(wind.glowColor!==Components.Colors.omnitrix||!wind.glowText.includes("color='"+Components.Colors.omnitrix+"'> mph")
                   ||humidity.color!==Components.Colors.orange||humidity.glowColor!==Components.Colors.orange
                   ||rain.color!==Components.Colors.blue||rain.glowColor!==Components.Colors.blue
                   ||!iconHash||(GraphicsInfo.api!==GraphicsInfo.Software&&(!iconHash.active||iconHash.item?.resolvedGlowColor!==Components.Colors.omnitrix))){h.fail("semantic weather readout and artwork hash");return;}
            }
            if(glows.length<35||!glows.every(g=>g.glowEnabled)||temp.glowText.indexOf("color='"+Components.Colors.orange+"'>°F")<0||
                pm.glowText.indexOf("color='"+Components.Colors.omnitrix+"'>/")<0||pm.glowText.indexOf("color='"+Components.Colors.omnitrix+"'>³")<0||
                gas.glowText.indexOf("color='"+Components.Colors.red+"'>O</font><font color='"+Components.Colors.red+"'>₃")<0) {h.fail("shared contextual red/green/orange halo wiring");return;}
            glows.forEach(g=>g.glowEnabled=false);h.step=29;return;
        }
        if(h.step===29){const i=h.deck(hub,"hubWeatherDeck","weather");h.capture(i,"weather-hub-no-glow",30);return;}
        if(h.step===30){const i=h.deck(hub,"hubWeatherDeck","weather");h.textGlows(i).forEach(g=>g.glowEnabled=true);h.step=20;return;}
        if(h.step===20){const i=h.deck(hub,"hubWeatherDeck","weather");h.capture(h.e(i,"weatherForecastHumidityTrack_0"),"weather-forecast-humidity-0",21);return;}
        if(h.step===21){const i=h.deck(hub,"hubWeatherDeck","weather");h.capture(h.e(i,"weatherForecastHumidityTrack_2"),"weather-forecast-humidity-100",26);return;}
        if(h.step===26){const i=h.deck(hub,"hubWeatherDeck","weather");h.capture(h.e(i,"weatherForecastRainTrack_0"),"weather-forecast-rain-0",27);return;}
        if(h.step===27){const i=h.deck(hub,"hubWeatherDeck","weather");h.capture(h.e(i,"weatherForecastRainTrack_2"),"weather-forecast-rain-100",3);return;}
        if(h.step===3){hub.requestWindowWidth("compact");h.step++;return;}
        if(h.step===4){const i=h.deck(hub,"hubWeatherDeck","weather");if(!h.check(i,"weather")||!h.checkForecast(i)||hub.width>520){h.fail("compact actual deck check "+h.check(i,"weather")+" forecast "+h.checkForecast(i)+" width "+hub.width);return;}h.capture(i,"weather-hub-compact",14);return;}
        if(h.step===14){clock.is24Hour=true;h.step=15;return;}
        if(h.step===15){const i=h.deck(hub,"hubWeatherDeck","weather"),p=h.deck(popup,"popupWeatherDeck","weather");
            if(!i?.use24Hour||!p?.use24Hour||!h.check(i,"weather")||!h.check(p,"weather")||!h.checkForecast(i)||!h.checkForecast(p)||h.e(i,"weatherForecastTime_1").documentSelectionValue!=="15:30 PM"||h.e(p,"weatherForecastTime_4").documentSelectionValue!=="00 AM") {h.fail("shared Clock toggle forecast/readout");return;}
            h.capture(i,"weather-hub-compact-24h",16);return;}
        if(h.step===16){
            // Actual fallback provider code normalization collides with WWO:
            // WMO 75 -> 230 Heavy snow; WMO 45 -> 143 Fog, not Blizzard/Mist.
            const today=weather.hourlyForecast[0].date,tomorrow=weather.hourlyForecast[5].date;
            const raw={current:{time:today+"T10:15",temperature_2m:71,weather_code:61},
                hourly:{time:[today+"T12:00",today+"T15:30",today+"T18:00",today+"T21:00",tomorrow+"T00:00",tomorrow+"T03:00"],temperature_2m:[74,76,70,63,61,59],relative_humidity_2m:[0,25,100,null,55,75],precipitation_probability:[0,35,100,null,101,30],weather_code:[0,75,45,71,85,0]},
                daily:{time:[today,tomorrow],sunrise:[today+"T06:30",tomorrow+"T06:30"],sunset:[today+"T18:00",tomorrow+"T18:00"]}};
            const parsed=Fallback.parse(JSON.stringify(raw));if(!parsed.ok){h.fail("actual fallback parser");return;}
            weather.activeWeatherProvider="OPEN_METEO";weather.hourlyForecast=parsed.hourly;weather.dailyForecast=parsed.daily;weather.forecastLastUpdated=new Date();
            h.step=17;return;}
        if(h.step===17){
            const p=h.deck(popup,"popupWeatherDeck","weather"),i=h.deck(hub,"hubWeatherDeck","weather");
            if(!p||!i||p.snapshot.forecasts[1]?.condition!=="Heavy snow")return;
            if(!h.checkForecast(p)||!h.checkForecast(i)||!h.compareForecastArt(p,1,"snow-heavy")||!h.compareForecastArt(p,2,"fog")||!h.compareForecastArt(p,3,"")||!h.compareForecastArt(i,1,"snow-heavy")||!h.compareForecastArt(i,2,"fog")){h.fail("provider condition artwork differs from Station");return;}
            if(!h.e(i,"weatherNotificationNextChance").documentSelectionValue.startsWith("NEXT PRECIP CHANCE ")||!h.e(p,"weatherNotificationNextChance").documentSelectionValue.startsWith("NEXT PRECIP CHANCE ")){h.fail("fallback source precipitation wording");return;}
            h.capture(i,"weather-provider-condition-compact",5);return;}
        if(h.step===5){weather.aqi=170;h.step++;return;}
        if(h.step===6){const p=h.deck(popup,"popupWeatherDeck","aqi"),i=h.deck(hub,"hubWeatherDeck","aqi");if(!p||!i||!h.check(p,"aqi")||!h.check(i,"aqi")){
                // The actual history projection preserves the previous
                // scrolled card when new events arrive. Navigate to the top
                // of its native virtual ListView to inspect the new AQI card.
                const viewport=h.e(hub.contentItem,"notificationHistoryViewport");
                if(p&&!i&&viewport?.model){
                    // The actual MORE HISTORY control owns explicit page
                    // admission. New results can be below the loaded page.
                    if(viewport.model.count<hub.filteredRows.length)hub.appendNextFilteredPage();
                    for(let k=0;k<viewport.model.count;k++){
                        const row=viewport.model.get(k);
                        if(row.sourceId==="weather-station"&&row.eventType==="aqi-unhealthy-transition"){
                            viewport.positionViewAtIndex(k,ListView.Beginning);break;
                        }
                    }
                }
                return;
            }
            h.capture(p.parent.parent.parent,"weather-aqi-popup",7);return;}
        if(h.step===7){
            s.pushRich({id:"synthetic-legacy-weather",source:"WEATHER REPORT",sourceId:"weather-brief",category:"internal",severity:"normal",title:"LEGACY WEATHER",message:"No typed condition code",metrics:{temperatureF:65,condition:"Sunny",aqi:null},context:{eventType:"weather-daily-report"}});
            h.step++;return;}
        if(h.step===8){
            const i=h.deck(popup,"popupWeatherDeck","weather");if(!i||i.snapshot.temperatureF!==65)return;
            const art=h.e(i,"weatherNotificationConditionArtwork"),therm=h.e(i,"weatherNotificationThermometer"),aqi=h.e(i,"weatherNotificationAqi");
            if(!therm?.available)return;
            if(h.e(i,"weatherNotificationNextChance").visible||h.e(i,"weatherNotificationNextChanceTrack").visible||h.e(i,"weatherNotificationForecastStrip").visible||i.conditionState.label!=="UNKNOWN CONDITION"||art.available||h.e(i,"weatherNotificationWindArrow").visible||h.e(i,"weatherNotificationGasColumn").visible||aqi.text!=="--"||aqi.color!==Components.Colors.white||h.e(i,"weatherNotificationHumidityTrack").visible||h.e(i,"weatherNotificationHumidity").documentSelectionValue!=="HUMIDITY --"){h.fail("legacy missing observation code must not infer weather or AQI");return;}
            h.step++;return;}
        if(h.step===9||h.step===10){
            const track=h.e(edgeDeck,"weatherNotificationHumidityTrack"),fill=h.e(edgeDeck,"weatherNotificationHumidityFill");
            if(edgeDeck.aqiInk!==(h.edgeAqi===50?Components.Colors.cyan:Components.Colors.orange)||!track.visible||fill.color!==Components.Colors.orange||track.border.color!==Components.Colors.cyan
               ||Math.abs(fill.width-(track.width-6)*h.edgeHumidity/100)>.001){h.fail("humidity edge geometry/color");return;}
            const next=h.e(edgeDeck,"weatherNotificationNextChanceTrack"),nextFill=h.e(edgeDeck,"weatherNotificationNextChanceFill");
            if(!next.visible||nextFill.color!==Components.Colors.blue||Math.abs(nextFill.width-next.interiorWidth*h.edgeHumidity/100)>.001){h.fail("next forecast endpoint");return;}
            h.capture(track,"weather-humidity-"+h.edgeHumidity,h.step===9?32:33);return;
        }
        if(h.step===32||h.step===33){h.capture(h.e(edgeDeck,"weatherNotificationNextChanceTrack"),"weather-next-chance-"+h.edgeHumidity,h.step===32?11:12);return;}
        if(h.step===11){h.edgeHumidity=100;h.edgeAqi=150;h.step=10;return;}
        if(h.step===12){h.edgeChanceMissing=true;h.step=34;return;}
        if(h.step===34){
            const next=h.e(edgeDeck,"weatherNotificationNextChance"),track=h.e(edgeDeck,"weatherNotificationNextChanceTrack");
            if(!next.documentSelectionValue.includes(" -- // ")||track.visible||edgeDeck.nextChanceObserved||edgeDeck.snapshot.forecasts[1].rainChance!==40){h.fail("missing first period must not become zero or later available period");return;}
            h.edgeChanceMissing=false;h.edgeHumidity=50;h.edgeTemperature=25;h.step=35;return;
        }
        if(h.step===35){const t=h.e(edgeDeck,"weatherNotificationThermometer");if(t.reportHaloColor!==t.liquidColor||String(t.liquidColor)!=="#55cfca"){h.fail("cold dynamic thermometer halo");return;}h.capture(t,"weather-thermal-cold",36);return;}
        if(h.step===36){h.edgeTemperature=95;h.step=37;return;}
        if(h.step===37){const t=h.e(edgeDeck,"weatherNotificationThermometer");if(t.reportHaloColor!==t.liquidColor||String(t.liquidColor)!=="#ff5058"){h.fail("hot dynamic thermometer halo");return;}h.capture(t,"weather-thermal-hot",38);return;}
        if(h.step===38){h.capture(h.e(edgeDeck,"weatherNotificationHumidityTrack"),"weather-humidity-50",39);return;}
        if(h.step===39){h.capture(h.e(edgeDeck,"weatherForecastHumidityTrack_0"),"weather-forecast-humidity-50",40);return;}
        if(h.step===40){h.capture(h.e(edgeDeck,"weatherForecastRainTrack_0"),"weather-forecast-rain-50",41);return;}
        if(h.step===41){h.step=22;return;}
        if(h.step>=22&&h.step<=24){
            const meter=[meterEmpty,meterHalf,meterFull][h.step-22];
            if(Math.abs(meter.fillItem.width-meter.interiorWidth*meter.normalizedFraction)>.001||meter.fillItem.x!==meter.inset||meter.color.a!==0){h.fail("shared meter geometry");return;}
            h.capture(meter,"weather-shared-meter-"+(h.step-22),h.step+1);return;
        }
        if(h.step===25){console.info("WEATHER_DECK_PASS actual typed producer, popup/history, large shared condition/thermal/wind, compact, AQI transition, honest legacy fallback and shared meter endpoints");Qt.quit();}
    }}
}
