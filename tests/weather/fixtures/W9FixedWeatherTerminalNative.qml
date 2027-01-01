import QtQuick
import QtQuick.Window
import Quickshell
import "widgets/weather" as Weather
import "ForecastDividerWitness.js" as DividerWitness

// W14 // Native Quickshell test of the visual hierarchy, real forecast
// record counts, contextual timestamps, padded rail and preserved TWILIGHT.
ShellRoot {
    id: root
    property int ticks: 0
    property int phase: 0
    property bool finished: false
    property bool tallHeroCaptured: false
    readonly property var pages: ["weather","twilight"]
    function gridAligned(view){
        if(view.hourRepeater.count!==6||view.dayCardsRepeater.count!==3)return false;
        for(const k of [1,2]){
            const d=view.dayCardsRepeater.itemAt(k),h=view.hourRepeater.itemAt(k*2);
            if(!d||!h||Math.abs(d.mapToItem(view,0,0).x-h.mapToItem(view,0,0).x)>.1)return false;
        }
        for(let k=0;k<6;k++){
            const h=view.hourRepeater.itemAt(k),rain=h.rainMeter,humidity=h.humidityMeter;
            const expected=k!==3;
            if(!humidity||humidity.visible!==expected||String(rain.fillColor)!=="#5b5fd4"||String(humidity.fillColor)!=="#ed981a")return false;
            if(expected&&(Math.abs(humidity.normalizedFraction-[0,.66,1,0,.45,.75][k])>.001
                ||humidity.mapToItem(h,0,0).y<rain.mapToItem(h,0,rain.height).y-.1
                ||h.height-humidity.mapToItem(h,0,humidity.height).y<5)){console.info("FORECAST_PAIR_GEOMETRY",k,humidity.normalizedFraction,humidity.mapToItem(h,0,0).y,rain.mapToItem(h,0,rain.height).y,h.height-humidity.mapToItem(h,0,humidity.height).y);return false;}
            if(h.height-h.chanceItem.mapToItem(h,0,h.chanceItem.height).y<2){console.info("FORECAST_BOTTOM_GAP",k,h.height-h.chanceItem.mapToItem(h,0,h.chanceItem.height).y);return false;}
        }
        const meters=view.currentItem.weatherMeters,inks=["#9ece6a","#ed981a","#9ece6a"];
        for(let k=0;k<3;k++){
            const m=meters.itemAt(k).meter;
            if(String(m.fillColor)!==inks[k]||String(m.glowColor)!==(k===2?"#00f782":"#00000000"))return false;
        }
        const d=view.dayCardsRepeater.itemAt(0),h0=view.hourRepeater.itemAt(0),h1=view.hourRepeater.itemAt(1);
        return Math.abs(d.width-(h1.mapToItem(view,h1.width,0).x-h0.mapToItem(view,0,0).x))<.1;
    }
    function fail(reason) {
        if(finished)return;
        finished=true;
        console.error("W14_NATIVE_FAIL // "+reason);
        Qt.quit();
    }
    QtObject {
        id: sampleWeather
        property bool ready: true
        property bool loading: false
        property bool forecastReady: true
        property bool aqiReady: true
        property bool aqiLoading: false
        property double tempF: 57
        property double feelsLikeF: 55
        property double humidity: 56
        property double windMph: 7
        property string windDirection: "W"
        property string condition: "Clear"
        property int weatherCode: 0
        property double aqi: 60
        property string aqiLabel: "MODERATE"
        property double pressureHpa: 1015
        property double visibilityMiles: 6.8
        property double cloudCover: 20
        property double precipMm: 0
        property double uvIndex: 0
        property double latitude: 38.9
        property double longitude: -77.0
        property string observationTime: "2026-11-10 21:30"
        property string localObservationDateTime: "2026-11-10 21:30"
        property double localObservationAnchorMs: 1794364200000
        property int airQualityUtcOffsetMinutes: -300
        property var hourlyForecast: [
            {timeLabel:"10 PM",date:"2026-11-10",time:"22:00",
             tempF:55,condition:"Clear",weatherCode:0,chanceRain:5,humidity:0},
            {timeLabel:"01 AM",date:"2026-11-11",time:"01:00",
             tempF:54,condition:"Clear",weatherCode:0,chanceRain:5,humidity:66},
            {timeLabel:"04 AM",date:"2026-11-11",time:"04:00",
             tempF:52,condition:"Cloudy",weatherCode:2,chanceRain:8,humidity:100},
            {timeLabel:"07 AM",date:"2026-11-11",time:"07:00",
             tempF:51,condition:"Cloudy",weatherCode:3,chanceRain:12,humidity:-1},
            {timeLabel:"10 AM",date:"2026-11-11",time:"10:00",
             tempF:49,condition:"Rain",weatherCode:61,chanceRain:50,humidity:45},
            {timeLabel:"01 PM",date:"2026-11-11",time:"13:00",
             tempF:48,condition:"Rain",weatherCode:61,chanceRain:60,humidity:75}
        ]
        property var dailyForecast: [
            {date:"2026-11-10",maxTempF:64,minTempF:45,
             weatherCode:0,condition:"Clear",chanceRain:5,
             sunrise:"6:44 AM",sunset:"5:04 PM"},
            {date:"2026-11-11",maxTempF:61,minTempF:46,
             weatherCode:3,condition:"Cloudy",chanceRain:30,
             sunrise:"6:45 AM",sunset:"5:03 PM"},
            {date:"2026-11-12",maxTempF:62,minTempF:49,
             weatherCode:61,condition:"Rain",chanceRain:70,
             sunrise:"6:46 AM",sunset:"5:02 PM"}
        ]
    }
    Window {
        id: window
        visible: true
        width: 520
        height: 300
        color: "black"
        Weather.StationWeatherSubjectPane {
            id: weather
            anchors.fill: parent
            subjectRoute: "weather/conditions/current"
            weatherService: sampleWeather
            runtimeNowMs: 1794364200000
        }
    }
    // W14 // Capture the actual offscreen Quickshell arrangement for
    // operator visual review. The capture is diagnostic, never production.
    property bool previewRequested: false
    property bool narrowPreviewRequested: false
    Timer {
        interval: 250
        repeat: true
        running: !root.finished
        onTriggered: {
            root.ticks++;
            if(root.ticks>40)return root.fail("TIMEOUT");
            const host=weather.activePanelLoader.item;
            if(!host || !host.renderer || !host.viewport
                || !host.pageRail || !host.combinedPanel || !host.solarVisual) {
                if(root.ticks>12)return root.fail("COMBINED_HOST_MISSING");
                return;
            }
            const sky=host.renderer;
            const combined=host.combinedPanel;
            const solar=host.solarVisual;
            if(!host.pageRail.visible || host.pageRail.height!==24
               || !host.modeHeader || host.modeHeader.height!==18
               || host.pageRail.y <= host.modeHeader.height
               || sky.visualScroll.interactive)
                return root.fail("HEADER_SPACING_OR_SCROLL");
            if(sky.visualScroll.contentY!==0)
                return root.fail("SCROLL_OFFSET_LEAK");
            if(root.phase===0) {
                if(host.activeInstrument!=="weather")
                    return root.fail("COMBINED_NOT_DEFAULT");
                if(!combined.visible || sky.visible)
                    return root.fail("WEATHER_NOT_VISIBLE");
                if(combined.hourRepeater.count!==6
                   || combined.dayCardsRepeater.count!==3
                   || sky.hourlyForecast.length!==6
                   || sky.dailyForecast.length!==3)
                    return root.fail("ORIGINAL_FORECAST_ROWS_LOST");
                if(!root.gridAligned(combined))return root.fail("EXACT_DAY_HOUR_BOUNDARIES");

                const bottom=combined.footerItem.mapToItem(
                    combined,0,combined.footerItem.height).y;
                if(bottom>combined.height+1 ||
                   bottom<combined.height-16)
                    return root.fail("INSTRUMENT_DECK_OVERFLOW // "+bottom);

                if(combined.currentItem.height<65 ||
                   combined.hourlyItem.height<77 ||
                   combined.dailyItem.height<30)
                    return root.fail("INSUFFICIENT_INSTRUMENT_HEIGHT // "
                      +combined.currentItem.height+" / "
                      +combined.hourlyItem.height+" / "
                      +combined.dailyItem.height);
                if(combined.currentItem.mainGlyph.width<54 ||
                   combined.currentItem.mainTemperature.font.pixelSize<36 ||
                   combined.currentItem.weatherMeters.count!==4)
                    return root.fail("HERO_WEATHER_INSTRUMENT_TOO_SMALL");
                for(const idx of [0,1,2]) {
                    const m=combined.currentItem.weatherMeters.itemAt(idx);
                    if(!m || !m.meter.visible || m.meter.height<5 || m.meter.inset<2 || m.meter.fillItem.x!==m.meter.inset || Math.abs(m.meter.fillItem.width-m.meter.interiorWidth*m.meter.normalizedFraction)>.01)
                        return root.fail("CURRENT_METER_MISSING_"+idx);
                }
                const hour=combined.hourRepeater.itemAt(0);
                if(!hour || !hour.glyph || !hour.rainMeter ||
                   !hour.timeItem.text.includes("11/10") ||
                   hour.glyph.width<28 || hour.rainMeter.height<6)
                    return root.fail("FORECAST_HOUR_CONTEXT_OR_SYMBOL");
                // W19 // Both periods use a real meter between
                // their temperature and probability labels.
                function meterBetween(item, label) {
                    if(!item || !item.rainMeter || !item.temperatureItem
                       || !item.chanceItem)
                        return label+"_ITEM_MISSING";
                    const tempBottom=item.temperatureItem.mapToItem(
                        item,0,item.temperatureItem.height).y;
                    const meterTop=item.rainMeter.mapToItem(item,0,0).y;
                    const meterBottom=item.rainMeter.mapToItem(
                        item,0,item.rainMeter.height).y;
                    const percentTop=item.chanceItem.mapToItem(item,0,0).y;
                    if(tempBottom>meterTop+1 || meterBottom>percentTop+1)
                        return label+"_BAR_NOT_BETWEEN "+tempBottom+"/"
                            +meterTop+"/"+meterBottom+"/"+percentTop;
                    return "";
                }
                let order=meterBetween(hour,"HOURLY");
                if(order!=="")return root.fail(order);
                const day=combined.dayCardsRepeater.itemAt(0);
                if(!day || day.rainMeter.height<6)
                    return root.fail("DAILY_RAIN_BAR_MISSING");
                order=meterBetween(day,"DAILY");
                if(order!=="")return root.fail(order);
                const dailyBottom=combined.dailyItem.mapToItem(
                    combined,0,combined.dailyItem.height).y;
                if(dailyBottom>combined.height)
                    return root.fail("DAILY_STRIP_OVERFLOW");

                if(!root.previewRequested) {
                    root.previewRequested=true;
                    if(!DividerWitness.emitReceipt("weather-w14-visual-preview.png",window.contentItem,
                        combined.hourRepeater,combined.dayCardsRepeater,1040,600))
                        return root.fail("W14_DIVIDER_GEOMETRY_UNAVAILABLE");
                    window.contentItem.grabToImage(function(image) {
                        if(image && image.saveToFile(
                                "/tmp/weather-w14-visual-preview.png"))
                            console.log("W14_PREVIEW_CAPTURED");
                    },Qt.size(1040,600));
                    return;
                }

                host.activeInstrument="twilight";
                root.phase=1;
                return;
            }
            if(root.phase===1) {
                if(host.activeInstrument!=="twilight" || sky.visible)
                    return;
                if(sky.weatherFocus!=="twilight")
                    return root.fail("TWILIGHT_ROUTE");
                const grid=host.twilightGrid;
                const graph=host.solarGraphViewport;
                if(!grid || !graph || !grid.visible || !graph.visible
                   || grid.x!==0 || grid.y!==0)
                    return root.fail("TWILIGHT_FULL_GRID_MISSING");
                if(Math.abs(grid.width-host.viewport.width)>1
                   || Math.abs(graph.width-host.viewport.width)>1
                   || Math.abs(solar.width-graph.width)>1
                   || Math.abs(solar.height-graph.height)>1)
                    return root.fail("TWILIGHT_INSET_GRAPH");
                const graphBottom=graph.mapToItem(
                    host.viewport,0,graph.height).y;
                if(Math.abs(graphBottom-host.viewport.height)>2
                   || Math.abs(graph.y-grid.height)>2)
                    return root.fail("TWILIGHT_BANDS_NOT_FILLING // "
                        +graphBottom+" / "+host.viewport.height);
                if(!solar.showSun || solar.showMoon
                   || !solar.fullBleedSolar || solar.scale!==1
                   || solar.solarCanvasItem.width<graph.width*0.80
                   || solar.solarCanvasItem.height<40)
                    return root.fail("SOLAR_CURVE_NOT_FULL_BLEED // "
                        +solar.solarCanvasItem.width+"x"
                        +solar.solarCanvasItem.height);
                host.activeInstrument="weather";
                sampleWeather.forecastReady=false;
                root.phase=2;
                return;
            }
            if(root.phase===2) {
                if(combined.hourlyRows.length!==0
                   || combined.dailyRows.length!==0)
                    return root.fail("STALE_FORECAST_PRESENT");
                sampleWeather.forecastReady=true;
                window.width=440;
                window.height=275;
                root.phase=3;
                return;
            }
            if(root.phase===3) {
                if(combined.hourRepeater.count!==6 ||
                   combined.dayCardsRepeater.count!==3)
                    return;
                if(!root.gridAligned(combined))return root.fail("EXACT_NARROW_DAY_HOUR_BOUNDARIES");
                if(combined.width<439 || combined.width>441)
                    return root.fail("NARROW_WIDTH_NOT_APPLIED");
                const first=combined.hourRepeater.itemAt(0);
                const rainEnd=first.rainMeter.mapToItem(
                    first,0,first.rainMeter.height).y;
                const lastDailyEdge=combined.dailyItem.mapToItem(
                    combined,0,combined.dailyItem.height).y;
                const narrowDay=combined.dayCardsRepeater.itemAt(0);
                const dailyChanceEnd=narrowDay.chanceItem.mapToItem(
                    narrowDay,0,narrowDay.chanceItem.height).y;
                if(dailyChanceEnd>narrowDay.height+1)
                    return root.fail("NARROW_DAILY_RAIN_LABEL_CLIPPED // "
                                     +dailyChanceEnd+"/"+narrowDay.height);
                const footerEdge=combined.footerItem.mapToItem(
                    combined,0,combined.footerItem.height).y;
                if(rainEnd>first.height+2 ||
                   lastDailyEdge>combined.height+1 ||
                   footerEdge>combined.height+1 ||
                   combined.currentItem.mainGlyph.width<54 ||
                   first.glyph.width<28)
                    return root.fail("NARROW_CONTENT_OVERFLOW // "
                        +rainEnd+" / "+first.height+" // "
                        +lastDailyEdge+" / "+combined.height);
                for(const idx of [0,1,2]) {
                    const metric=combined.currentItem.weatherMeters.itemAt(idx);
                    const valueBottom=metric.readoutRow.mapToItem(
                        metric,0,metric.readoutRow.height).y;
                    const barTop=metric.meter.mapToItem(metric,0,0).y;
                    if(valueBottom>barTop+1)
                        return root.fail("NARROW_METRIC_OVERLAP_"+idx+" // "
                            +valueBottom+" > "+barTop);
                }
                const region=first.instrumentRegion;
                const centered=first.readingStack;
                const stackY=centered.mapToItem(region,0,0).y;
                const centerError=Math.abs(stackY
                    +centered.height/2-region.height/2);
                if(centerError>1.5 ||
                   region.y < first.timeItem.height-1 ||
                   first.rainMeter.height!==6)
                    return root.fail("W15_HOURLY_STACK_NOT_CENTERED // "
                        +centerError+" / "+region.y);
                if(!root.narrowPreviewRequested) {
                    root.narrowPreviewRequested=true;
                    if(!DividerWitness.emitReceipt("weather-w14-compact-preview.png",window.contentItem,
                        combined.hourRepeater,combined.dayCardsRepeater,880,550))
                        return root.fail("W14_COMPACT_DIVIDER_GEOMETRY_UNAVAILABLE");
                    window.contentItem.grabToImage(function(image){
                        if(image && image.saveToFile(
                                "/tmp/weather-w14-compact-preview.png"))
                            console.log("W14_NARROW_PREVIEW_CAPTURED");
                    },Qt.size(880,550));
                    return;
                }
                window.width=520;
                window.height=380;
                root.phase=4;
                return;
            }
            if(root.phase===4) {
                if(combined.width<519 || combined.width>521)
                    return root.fail("W20_TALL_WIDTH_NOT_APPLIED");
                if(combined.currentItem.mainGlyph.width<130 ||
                   combined.currentItem.mainArtwork.font.pixelSize<130 ||
                   combined.currentItem.mainTemperature.font.pixelSize<43)
                    return root.fail("W20_HERO_ICON_NOT_DRAMATIC // "
                        +combined.currentItem.mainGlyph.width);
                if(combined.hourlyItem.height<100 ||
                   combined.currentItem.height>=combined.hourlyItem.height*1.5)
                    return root.fail("W21_HOURLY_BLOCK_NOT_TALLER // "
                      +combined.currentItem.height+"/"
                      +combined.hourlyItem.height);
                if(combined.currentItem.mainArtwork.font.pixelSize
                      > combined.currentItem.height*1.34)
                    return root.fail("W21_HERO_PAINTED_GLYPH_ESCAPES_BAND");
                const mainIcon=combined.currentItem.mainGlyph;
                const gapFromRight=mainIcon.parent.width-
                    (mainIcon.x+mainIcon.width);
                if(mainIcon.width>159 || gapFromRight<15 ||
                   combined.currentItem.mainArtwork.font.pixelSize>173)
                    return root.fail("W22_NOW_ICON_NOT_REDUCED_AND_LEFT_SHIFTED // "
                         + mainIcon.width+"/"+gapFromRight);
                const temp=combined.currentItem.mainTemperature;
                const iconLeft=mainIcon.mapToItem(combined.currentItem,0,0).x;
                const tempRight=temp.mapToItem(
                    combined.currentItem,temp.width,0).x;
                if(tempRight>iconLeft+1)
                    return root.fail("W20_HERO_OVERLAPS_TEMPERATURE // "
                        +tempRight+"/"+iconLeft);
                if(!root.tallHeroCaptured) {
                    root.tallHeroCaptured=true;
                    window.contentItem.grabToImage(function(image) {
                        if(image && image.saveToFile(
                                "/tmp/weather-w20-current-hero-tall.png"))
                            console.log("W20_HERO_TALL_PREVIEW_CAPTURED");
                    },Qt.size(1040,760));
                    return;
                }
                root.finished=true;
                console.info("W20_NATIVE_PASS // GIANT_CURRENT_ARTWORK_520_380");
                console.info("W14_NATIVE_PASS // TWO_SIZE_LINE_GLYPH_INSTRUMENT_520_440");
                Qt.quit();
            }
        }
    }
}
