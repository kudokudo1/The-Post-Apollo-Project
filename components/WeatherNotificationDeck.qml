import QtQuick
import "WeatherForecastRailLayout.js" as ForecastRail
import "NotificationTimeInk.js" as TimeInk
import "../widgets/weather" as Weather
import "../services/weather/WeatherDockPolicy.js" as Dock
import "../services/weather/WeatherCyclePolicy.js" as Cycle
import "../services/weather/WeatherDataPolicy.js" as WeatherData
import "../services/hub/ApolloHubTimePolicy.js" as LocalTime

// Shared historical observation presentation. No service instance or clock
// here: the card's immutable typed values are the only display inputs.
Item {
    id:root
    objectName:"weatherNotificationDeck"
    required property var snapshot
    property bool compact:false
    property bool use24Hour:false
    readonly property bool weather:snapshot?.kind==="weather"
    readonly property var forecasts:weather?(snapshot.forecasts??[]):[]
    readonly property bool hasForecastAqi:forecasts.some(r=>r.aqi!==null&&r.aqi!==undefined)
    readonly property bool hasForecastRainChance:forecasts.some(r=>validHumidity(r.rainChance))
    // There is no observed-current probability in the Weather receipt. Use
    // the first captured forecast period exactly, never a later nonmissing row.
    readonly property var nextForecast:forecasts.length?forecasts[0]:null
    readonly property bool nextChanceObserved:validHumidity(nextForecast?.rainChance)
    readonly property string nextChanceLabel:snapshot?.forecastChanceLabel??"RAIN / PRECIP CHANCE"
    readonly property string nextChancePeriod:nextForecast?WeatherData.forecastDateLabel(nextForecast.date)+" "+WeatherData.hourLabel(nextForecast.time,use24Hour):""
    readonly property bool hasForecastHumidity:forecasts.some(r=>validHumidity(r.humidity))
    function validHumidity(value){return typeof value==="number"&&Number.isFinite(value)&&value>=0&&value<=100;}
    readonly property bool valid:weather||snapshot?.kind==="aqi"
    readonly property real iconSize:Math.max(38,Math.min(compact?54:66,width*.18))
    readonly property real groupHeight:Math.max(iconSize+4,weather?(compact?132:145):(compact?74:82),aqiReadouts.implicitHeight+6,gasColumn.visible?gasColumn.implicitHeight+6:0)
    readonly property real temperaturePairHeight:Math.max(iconSize,compact?64:72)
    readonly property int detailSize:compact?15:17
    // The AQI status alone reflects Station EARTH / AIR's real category.
    // Wind and particulate labels use green; gas identities use red while
    // their independent measured values use green with Omnitrix hash glow.
    readonly property color aqiInk:aqiStatusInk(snapshot?.aqi)
    function aqiStatusInk(value){return ({white:Colors.white,cyan:Colors.cyan,yellow:Colors.yellow,orange:Colors.orange,red:Colors.red})[Dock.aqiStatusColor(value)];}
    readonly property var gases:weather?[
        {name:"O₃",value:snapshot.ozone},{name:"NO₂",value:snapshot.nitrogenDioxide},
        {name:"CO",value:snapshot.carbonMonoxide},{name:"DUST",value:snapshot.dust}
    ]:[]
    readonly property bool hasGasReadings:gases.some(r=>typeof r.value==="number"&&Number.isFinite(r.value))
    readonly property var windBearing:weather?WeatherData.windBearing(snapshot.direction):null
    readonly property var reading:weather?({weatherCode:snapshot.weatherCode,condition:snapshot.condition==="UNKNOWN"?"":snapshot.condition,cloudCover:snapshot.cloudCover,uvIndex:snapshot.uvIndex}):null
    readonly property var cycle:weather?({solar:snapshot.solar,moonPhase:snapshot.moonPhase}):null
    readonly property var conditionState:weather?Dock.classify({
        ready:true,errorText:"",nowMs:1,weatherTimeMs:1,weatherCode:snapshot.weatherCode,condition:root.reading?.condition??"",aqiReady:false
    }):({color:"white",icon:"?",label:"UNKNOWN CONDITION"})
    readonly property string conditionMode:weather?Cycle.artworkFor(conditionState,cycle):"weather"
    readonly property color conditionInk:({white:Colors.white,cyan:Colors.cyan,blue:Colors.blue,orange:Colors.orange,yellow:Colors.yellow,magenta:Colors.magenta,omnitrix:Colors.omnitrix,red:Colors.red})[conditionState.color]??Colors.white
    implicitHeight:root.valid?groups.implicitHeight:0
    height:implicitHeight
    function readingText(v,digits,suffix){return v===null||v===undefined?"--":Number(v).toFixed(digits)+suffix;}
    // Keep one shaped run and the exact plain copy value. Only structural
    // punctuation and units are neutral; the owning text color is semantic.
    function telemetryText(value, suffix, notationSlash){
        const safe=String(value).replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;");
        const neutral=part=>"<font color='"+Colors.white+"'>"+part+"</font>";
        return safe.replace(notationSlash?/(?:\/\/|[\/.:•%])/g:/(?:\/\/|[.:•%])/g,neutral)+(suffix?neutral(suffix):"");
    }
    function readingMarkup(v,digits,suffix){return telemetryText(readingText(v,digits,""),v===null||v===undefined?"":suffix);}
    // Keep pollutant identity separate from its measured concentration.
    // One fixed text column aligns both values; exact plain copy remains.
    function pollutantReading(type,value) {
        return (type==="PM10"?"PM10 ":"PM2.5")+"  //  "+readingText(value,1," µg/m³");
    }
    function concentrationUnitMarkup(){
        // A single shaped run: no spaces between these unit glyphs.
        return "<font color='"+Colors.green+"'>µg</font><font color='"+Colors.white+"'>/</font><font color='"+Colors.green+"'>m</font><font color='"+Colors.white+"'>³</font>";
    }
    function pollutantLabelMarkup(type) {
        const label=type==="PM10"?"<font color='"+Colors.green+"'>10</font>":"<font color='"+Colors.green+"'>2</font><font color='"+Colors.white+"'>.</font><font color='"+Colors.green+"'>5</font>";
        // The underline joins the actual particulate-class label; the gap
        // and structural separator start only after that complete label.
        return "<font color='"+Colors.green+"'>PM</font>"+label;
    }
    function pollutantMarkup(type,value){
        return pollutantLabelMarkup(type)
            +(type==="PM10"?"&nbsp;":"")+"<font color='"+Colors.white+"'>&nbsp;&nbsp;//&nbsp;&nbsp;</font>"
            +telemetryText(readingText(value,1,""))+(value===null||value===undefined?"":" "+concentrationUnitMarkup());
    }
    function pollutantHalo(label,value,markup,caption) {
        const prefix=pollutantLabelMarkup(label), body=markup.slice(prefix.length).replace(concentrationUnitMarkup(),"");
        return "<u>"+caption.haloMarkup(prefix,Colors.omnitrix)+"</u>"+caption.haloMarkup(body)
             +(value===null||value===undefined?"":caption.haloMarkup(concentrationUnitMarkup(),Colors.omnitrix));
    }
    function forecastTimeMarkup(value,mask=false){
        return TimeInk.periodMarkup(value,root.use24Hour,Colors.white,Colors.cyan,Colors.orange,mask)??telemetryText(value);
    }
    function gasIdentity(name){
        if(name==="O₃"||name==="NO₂")return "<font color='"+Colors.red+"'>"+name.slice(0,-1)+"</font><font color='"+Colors.white+"'>"+name.slice(-1)+"</font>";
        return "<font color='"+Colors.red+"'>"+name+"</font>";
    }
    Column{
        id:groups;width:root.width;spacing:4
        Item{
            id:temperatureBand;objectName:"weatherNotificationTemperatureBand"
            visible:root.weather;width:parent.width
            height:currentHeading.implicitHeight+2+root.temperaturePairHeight
            // One shared height and temperature centerline for both readings.
            // The observed condition is above the actual temperature, not
            // an extra row separating this band from the wind/humidity.
            Item{
                id:currentGroup;objectName:"weatherNotificationCurrentGroup"
                anchors.left:parent.left;anchors.top:parent.top;anchors.bottom:parent.bottom
                width:(parent.width-12)/2
                WeatherReportText{id:currentHeading;objectName:"weatherNotificationCurrentHeading";width:parent.width;horizontalAlignment:Text.AlignHCenter;text:"CURRENT CONDITIONS";font.pixelSize:root.compact?13:14;color:Colors.cyan;elide:Text.ElideRight}
                Item{
                    id:currentPair;objectName:"weatherNotificationTemperaturePair"
                    anchors.top:currentHeading.bottom;anchors.topMargin:2;width:parent.width;height:root.temperaturePairHeight
                    Item{
                        id:conditionIcon;objectName:"weatherNotificationCondition"
                        width:root.iconSize;height:width;anchors.verticalCenter:parent.verticalCenter
                        x:Math.max(0,(parent.width-width-3-currentTemp.width)/2)
                        WeatherCandidateArtwork{
                            id:art;objectName:"weatherNotificationConditionArtwork";anchors.fill:parent;conditionState:root.conditionState
                            reading:root.reading;cycle:root.cycle;legacyMode:root.conditionMode
                        }
                        WeatherCelestialGlyph{
                            anchors.fill:parent;visible:!art.available&&root.conditionMode!=="weather"
                            mode:root.conditionMode;weatherKind:Cycle.nightKind(root.conditionState)
                            solar:root.cycle?.solar??"unknown";moonPhase:root.cycle?.moonPhase??"unknown";ink:root.conditionInk
                        }
                        Loader {
                            objectName:"weatherNotificationUnknownCondition"
                            anchors.fill:parent
                            active:!art.available&&root.conditionMode==="weather"&&root.conditionState.icon==="?"
                            sourceComponent:Weather.WeatherThermalArtwork {
                                fahrenheit:root.snapshot?.temperatureF??null;fresh:root.weather
                            }
                        }
                        WeatherReportText{
                            anchors.centerIn:parent;visible:!art.available&&root.conditionMode==="weather"&&root.conditionState.icon!=="?";text:root.conditionState.icon
                            font.pixelSize:Math.max(28,conditionIcon.width*.8);color:root.conditionInk
                        }
                    }
                    WeatherReportText{
                        id:currentTemp;objectName:"weatherNotificationTemperature"
                        anchors.left:conditionIcon.right;anchors.leftMargin:3
                        anchors.verticalCenter:parent.verticalCenter;anchors.verticalCenterOffset:8
                        documentSelectionValue:root.weather?root.readingText(root.snapshot.temperatureF,0,"°F"):""
                        textFormat:Text.StyledText;text:root.weather?root.readingMarkup(root.snapshot.temperatureF,0,"°F"):""
                        font.pixelSize:root.compact?32:36;color:Colors.orange
                    }
                    WeatherReportText{
                        objectName:"weatherNotificationConditionText"
                        anchors.left:currentTemp.left;anchors.right:parent.right
                        anchors.bottom:currentTemp.top;anchors.bottomMargin:1
                        text:root.weather?root.snapshot.condition.toUpperCase():""
                        font.pixelSize:root.detailSize;color:Colors.white;fontSizeMode:Text.Fit;minimumPixelSize:11;elide:Text.ElideRight
                    }
                }
            }
            Item{
                id:feelsGroup;objectName:"weatherNotificationFeelsLikeGroup"
                anchors.right:parent.right;anchors.top:parent.top;anchors.bottom:parent.bottom
                width:currentGroup.width
                WeatherReportText{objectName:"weatherNotificationFeelsHeading";width:parent.width;horizontalAlignment:Text.AlignHCenter;text:"FEELS LIKE";font.pixelSize:root.compact?13:14;color:Colors.cyan}
                Item{
                    objectName:"weatherNotificationFeelsLikePair"
                    anchors.top:parent.top;anchors.topMargin:currentHeading.implicitHeight+2
                    width:parent.width;height:root.temperaturePairHeight
                    WeatherReportText{
                        id:feelsTemp;objectName:"weatherNotificationFeelsLike"
                        x:Math.max(0,(parent.width-width-thermometer.width)/2)
                        anchors.verticalCenter:parent.verticalCenter;anchors.verticalCenterOffset:8
                        documentSelectionValue:root.weather?root.readingText(root.snapshot.feelsLikeF,0,"°F"):""
                        textFormat:Text.StyledText;text:root.weather?root.readingMarkup(root.snapshot.feelsLikeF,0,"°F"):""
                        font.pixelSize:root.compact?32:36;color:thermometer.liquidColor
                    }
                    Weather.WeatherThermalArtwork{
                        id:thermometer;objectName:"weatherNotificationThermometer";anchors.left:feelsTemp.right;anchors.verticalCenter:parent.verticalCenter
                        width:root.iconSize*1.28;height:width;fahrenheit:root.snapshot?.feelsLikeF??null;fresh:root.weather;reportGlow:true
                    }
                }
            }
        }
        Column{
            objectName:"weatherNotificationDetailGroup"
            visible:root.weather;width:parent.width;spacing:3
            WeatherReportText{
                id:nextChanceCaption;objectName:"weatherNotificationNextChance";visible:root.nextForecast!==null;width:parent.width
                documentSelectionValue:visible?"NEXT "+root.nextChanceLabel+" "+root.readingText(root.nextForecast.rainChance,0,"%")+" // "+root.nextChancePeriod:""
                readonly property string periodLead:visible?"<font color='"+Colors.blue+"'>NEXT "+root.nextChanceLabel+"</font> "+root.readingMarkup(root.nextForecast.rainChance,0,"%")+root.telemetryText(" // "+WeatherData.forecastDateLabel(root.nextForecast.date)+" ","",true):""
                textFormat:Text.StyledText;text:visible?periodLead+root.forecastTimeMarkup(WeatherData.hourLabel(root.nextForecast.time,root.use24Hour)):""
                glowText:visible?haloMarkup(periodLead)+root.forecastTimeMarkup(WeatherData.hourLabel(root.nextForecast.time,root.use24Hour),true):""
                color:nextChanceTrack.fillColor;font.pixelSize:root.detailSize;fontSizeMode:Text.Fit;minimumPixelSize:11;elide:Text.ElideRight
            }
            WeatherDataMeter{
                fillHashGlow:true
                id:nextChanceTrack;objectName:"weatherNotificationNextChanceTrack"
                visible:root.nextChanceObserved;width:parent.width;height:11
                fraction:visible?root.nextForecast.rainChance/100:0
                fillColor:Colors.blue;fillObjectName:"weatherNotificationNextChanceFill"
            }
            WeatherReportText{
                objectName:"weatherNotificationHumidity";x:directionArrow.visible?directionArrow.width+4:0;width:parent.width-x
                documentSelectionValue:root.weather?"HUMIDITY "+root.readingText(root.snapshot.humidity,0,"%"):""
                textFormat:Text.StyledText;text:root.weather?"<font color='"+Colors.orange+"'>HUMIDITY</font> "+root.readingMarkup(root.snapshot.humidity,0,"%"):""
                font.pixelSize:root.detailSize;color:humidityTrack.fillColor
            }
            WeatherDataMeter{
                fillHashGlow:true
                id:humidityTrack;objectName:"weatherNotificationHumidityTrack"
                readonly property bool observed:root.weather&&root.validHumidity(root.snapshot.humidity)
                visible:observed;width:parent.width;height:11
                fraction:observed?root.snapshot.humidity/100:0
                fillObjectName:"weatherNotificationHumidityFill"
            }
            Row{
                width:parent.width;spacing:4
                WeatherReportText{
                    id:directionArrow;objectName:"weatherNotificationWindArrow";visible:root.windBearing!==null
                    text:"↑";font.pixelSize:root.detailSize+2;color:Colors.white;glowColor:Colors.omnitrix
                    rotation:visible?root.windBearing:0;anchors.verticalCenter:parent.verticalCenter
                    Accessible.name:root.weather?"Wind from "+root.snapshot.direction:""
                }
                Row{
                    objectName:"weatherNotificationWindReadout";spacing:3
                    Accessible.name:root.weather?"WIND "+root.snapshot.direction+" "+root.readingText(root.snapshot.wind,0," mph"):""
                    WeatherReportText{
                        id:windWord;objectName:"weatherNotificationWindWord"
                        text:"WIND";font.pixelSize:root.detailSize;color:Colors.green
                        glowColor:Colors.omnitrix;glowEnabled:root.weather
                    }
                    WeatherReportText{
                        id:windReading;objectName:"weatherNotificationWind"
                        documentSelectionValue:root.weather?root.snapshot.direction+" "+root.readingText(root.snapshot.wind,0," mph"):""
                        textFormat:Text.StyledText;text:root.weather?root.telemetryText(root.snapshot.direction+" ")+root.readingMarkup(root.snapshot.wind,0," mph"):""
                        // Preserve cyan numeric ink and white unit; the entire
                        // wind readout emits the established Wind halo.
                        glowColor:Colors.omnitrix
                        glowText:haloMarkup(text,Colors.omnitrix)
                        font.pixelSize:root.detailSize;color:Colors.cyan
                    }
                }
            }
        }
        Rectangle{visible:root.weather;width:parent.width;height:1;color:Colors.cyan;opacity:.38}
        Item{
            width:parent.width;height:root.groupHeight;visible:root.valid
            Column{
                id:aqiReadouts
                anchors.left:parent.left;anchors.right:root.hasGasReadings?gasColumn.left:parent.right;anchors.rightMargin:root.hasGasReadings?5:0;anchors.verticalCenter:parent.verticalCenter;spacing:1
                Item{
                    id:aqiBadge;objectName:"weatherNotificationAqiBadge"
                    width:root.hasGasReadings?Math.min(parent.width,currentGroup.width):parent.width
                    height:aqiHeading.implicitHeight+2+root.iconSize
                    WeatherReportText{
                        id:aqiHeading;objectName:"weatherNotificationAqiHeading"
                        width:parent.width;text:"US AQI";horizontalAlignment:Text.AlignHCenter
                        font.pixelSize:root.compact?13:14;color:Colors.cyan
                    }
                    Item{
                        anchors.top:aqiHeading.bottom;anchors.topMargin:2
                        width:parent.width;height:root.iconSize
                        Loader {
                            objectName:"weatherNotificationAirIconHash"
                            anchors.fill:wind;z:-1
                            active:wind.status===Image.Ready&&wind.visible&&GraphicsInfo.api!==GraphicsInfo.Software
                            sourceComponent:TextHashGlow {
                                safeSource:wind;foregroundColor:Colors.green;preferredGlowColor:Colors.omnitrix
                            }
                        }
                        Image{
                            id:wind;objectName:"weatherNotificationAirIcon"
                            width:root.iconSize;height:width;anchors.verticalCenter:parent.verticalCenter
                            x:Math.max(0,(parent.width-width-3-aqiNumber.width)/2)
                            source:Qt.resolvedUrl("../BUILD/assets/weather/w1-candidates/wind.svg");sourceSize:Qt.size(144,128);fillMode:Image.PreserveAspectFit;asynchronous:true
                        }
                        WeatherReportText{
                            id:aqiNumber;objectName:"weatherNotificationAqi"
                            anchors.left:wind.right;anchors.leftMargin:3;anchors.verticalCenter:parent.verticalCenter
                            text:root.valid?root.readingText(root.snapshot.aqi,0,""):"";font.pixelSize:root.compact?32:36
                            color:root.snapshot?.aqi===null?Colors.white:Colors.green
                        }
                    }
                }
                WeatherReportText{objectName:"weatherNotificationAqiStatus";width:aqiBadge.width;text:root.valid?(root.snapshot.aqi===null?"AIR QUALITY UNAVAILABLE":root.snapshot.aqiLabel||"AIR QUALITY OBSERVED"):"";font.pixelSize:root.detailSize;color:root.aqiInk;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight}
                WeatherReportText{
                    id:pm25Caption;objectName:"weatherNotificationPM25";underlinePrefix:"PM2.5";z:1;width:parent.width;visible:root.weather
                    documentSelectionValue:root.weather?root.pollutantReading("PM2.5",root.snapshot.pm25):""
                    textFormat:Text.StyledText;text:root.weather?root.pollutantMarkup("PM2.5",root.snapshot.pm25):""
                    glowText:root.weather?root.pollutantHalo("PM2.5",root.snapshot.pm25,text,pm25Caption):""
                    font.pixelSize:root.detailSize;fontSizeMode:root.hasGasReadings?Text.Fit:Text.FixedSize;minimumPixelSize:12;color:Colors.cyan;elide:Text.ElideRight
                }
                WeatherReportText{
                    id:pm10Caption;objectName:"weatherNotificationPM10";underlinePrefix:"PM10";z:1;width:parent.width;visible:root.weather
                    documentSelectionValue:root.weather?root.pollutantReading("PM10",root.snapshot.pm10):""
                    textFormat:Text.StyledText;text:root.weather?root.pollutantMarkup("PM10",root.snapshot.pm10):""
                    glowText:root.weather?root.pollutantHalo("PM10",root.snapshot.pm10,text,pm10Caption):""
                    font.pixelSize:root.detailSize;fontSizeMode:root.hasGasReadings?Text.Fit:Text.FixedSize;minimumPixelSize:12;color:Colors.cyan;elide:Text.ElideRight
                }
                WeatherReportText{width:parent.width;visible:root.valid&&!root.weather;text:"REVIEW WEATHER STATION FOR DETAILS";font.pixelSize:root.detailSize;color:Colors.cyan;elide:Text.ElideRight}
            }
            // Existing current gas concentrations, not another condition icon.
            // A shared unit applies to all four measured rows; unknowns are --.
            Column{
                id:gasColumn;objectName:"weatherNotificationGasColumn"
                visible:root.hasGasReadings
                x:feelsGroup.x+(feelsGroup.width-width)/2;anchors.verticalCenter:parent.verticalCenter
                width:Math.max(90,Math.min(root.compact?118:140,parent.width*.34));spacing:2
                WeatherReportText{
                    width:parent.width;documentSelectionValue:"µg/m³";textFormat:Text.StyledText;text:root.concentrationUnitMarkup()
                    glowText:haloMarkup(text,Colors.omnitrix)
                    font.pixelSize:root.compact?12:13;color:Colors.cyan
                }
                Repeater{
                    model:root.gases
                    WeatherReportText{
                        required property var modelData;required property int index
                        id:gasCaption;objectName:"weatherNotificationGas_"+index;width:gasColumn.width
                        documentSelectionValue:modelData.name+" "+root.readingText(modelData.value,1,"")
                        textFormat:Text.StyledText;text:root.gasIdentity(modelData.name)+" "+root.telemetryText(root.readingText(modelData.value,1,""))
                        glowText:haloMarkup(root.gasIdentity(modelData.name),Colors.red)+" "+haloMarkup(root.telemetryText(root.readingText(modelData.value,1,"")))
                        font.pixelSize:root.detailSize;fontSizeMode:Text.Fit;minimumPixelSize:12;color:Colors.green;elide:Text.ElideRight
                    }
                }
            }
        }
        // AQI is a distinct observation, not synchronized with the weather
        // timestamp. Give provenance the full deck width instead of wrapping
        // the final word inside the narrow particulate-only column.
        WeatherReportText {
            objectName:"weatherNotificationAqiProvenance"
            width:parent.width;visible:root.weather
            documentSelectionValue:"AQI LAST AVAILABLE // SEPARATE OBSERVATION"
            textFormat:Text.StyledText;text:root.telemetryText(documentSelectionValue)
            font.pixelSize:root.compact?10:11;fontSizeMode:Text.HorizontalFit;minimumPixelSize:8
            color:Colors.cyan;wrapMode:Text.NoWrap
        }
        Column{
            objectName:"weatherNotificationForecastStrip"
            visible:root.forecasts.length>0;width:parent.width;spacing:2
            Rectangle{width:parent.width;height:1;color:Colors.cyan;opacity:.38}
            WeatherReportText{width:parent.width;documentSelectionValue:"STATION FORECAST // LOCAL TIME";textFormat:Text.StyledText;text:root.telemetryText(documentSelectionValue);font.pixelSize:root.compact?12:14;color:Colors.cyan}
            Row{
                width:parent.width;spacing:3
                Repeater{
                    model:root.forecasts
                    Item{
                        id:forecastCard
                        required property var modelData
                        required property int index
                        objectName:"weatherNotificationForecast_"+index
                        width:ForecastRail.cellWidth(root.width,3,Math.max(1,root.forecasts.length))
                        height:(root.hasForecastAqi?108:98)+(root.hasForecastHumidity?16:0)+(root.hasForecastRainChance?11:0)
                        Rectangle{
                            objectName:"weatherForecastDivider_"+index;visible:index>0
                            x:-2;y:2;width:1;height:Math.max(0,parent.height-4);color:Colors.cyan;opacity:.45
                        }
                        readonly property var forecastState:Dock.classify({ready:true,errorText:"",nowMs:1,weatherTimeMs:1,weatherCode:modelData.weatherCode,condition:modelData.condition,aqiReady:false})
                        readonly property var cycle:({solar:modelData.solar,moonPhase:modelData.moonPhase})
                        readonly property string artworkMode:Cycle.artworkFor(forecastState,cycle)
                        Column{
                            anchors.fill:parent;anchors.margins:3;spacing:root.hasForecastAqi?0:1
                            WeatherReportText{objectName:"weatherForecastDate_"+index;width:parent.width;horizontalAlignment:Text.AlignHCenter;documentSelectionValue:WeatherData.forecastDateLabel(modelData.date);textFormat:Text.StyledText;text:root.telemetryText(documentSelectionValue,"",true);font.pixelSize:11;color:Colors.cyan;elide:Text.ElideRight}
                            WeatherReportText{objectName:"weatherForecastTime_"+index;width:parent.width;horizontalAlignment:Text.AlignHCenter;documentSelectionValue:WeatherData.hourLabel(modelData.time,root.use24Hour);textFormat:Text.StyledText;text:root.forecastTimeMarkup(documentSelectionValue);glowText:root.forecastTimeMarkup(documentSelectionValue,true);font.pixelSize:11;fontSizeMode:Text.Fit;minimumPixelSize:8;color:root.use24Hour?Colors.orange:Colors.cyan;elide:Text.ElideRight}
                            Item{
                                anchors.horizontalCenter:parent.horizontalCenter;width:Math.min(36,parent.width-2);height:width
                                WeatherCandidateArtwork{id:forecastArt;objectName:"weatherForecastCondition_"+index;anchors.fill:parent;conditionState:forecastCard.forecastState;reading:modelData;cycle:forecastCard.cycle;legacyMode:forecastCard.artworkMode}
                                WeatherCelestialGlyph{anchors.fill:parent;visible:!forecastArt.available&&forecastCard.artworkMode!=="weather";mode:forecastCard.artworkMode;weatherKind:Cycle.nightKind(forecastCard.forecastState);solar:modelData.solar;moonPhase:modelData.moonPhase;ink:Colors.white}
                                Loader {
                                    objectName:"weatherForecastUnknownCondition_"+index
                                    anchors.fill:parent
                                    active:!forecastArt.available&&forecastCard.artworkMode==="weather"&&forecastCard.forecastState.icon==="?"
                                    sourceComponent:Weather.WeatherThermalArtwork {
                                        fahrenheit:forecastCard.modelData.temperatureF
                                        fresh:typeof fahrenheit==="number"&&Number.isFinite(fahrenheit)
                                    }
                                }
                                WeatherReportText{anchors.centerIn:parent;visible:!forecastArt.available&&forecastCard.artworkMode==="weather"&&forecastCard.forecastState.icon!=="?";text:forecastCard.forecastState.icon;color:Colors.white;font.pixelSize:20}
                            }
                            WeatherReportText{objectName:"weatherForecastTemperature_"+index;width:parent.width;horizontalAlignment:Text.AlignHCenter;documentSelectionValue:root.readingText(modelData.temperatureF,0,"°F");textFormat:Text.StyledText;text:root.readingMarkup(modelData.temperatureF,0,"°F");font.pixelSize:16;color:Colors.orange}
                            Item{
                                width:parent.width;height:root.hasForecastRainChance?11:0
                                visible:root.hasForecastRainChance
                                WeatherDataMeter{
                                    fillHashGlow:true
                                    objectName:"weatherForecastRainTrack_"+index
                                    visible:root.validHumidity(modelData.rainChance)
                                    anchors.left:parent.left;anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter
                                    height:9;fraction:visible?modelData.rainChance/100:0;fillColor:Colors.blue
                                    fillObjectName:"weatherForecastRainFill_"+index
                                    Accessible.name:visible?"Rain chance "+root.readingText(modelData.rainChance,0,"%"):""
                                }
                            }
                            Item{
                                width:parent.width;height:root.hasForecastHumidity?11:0
                                visible:root.hasForecastHumidity
                                WeatherDataMeter{
                                    fillHashGlow:true
                                    id:forecastHumidityTrack;objectName:"weatherForecastHumidityTrack_"+index
                                    visible:root.validHumidity(modelData.humidity)
                                    anchors.left:parent.left;anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter
                                    height:9;fraction:visible?modelData.humidity/100:0
                                    fillObjectName:"weatherForecastHumidityFill_"+index
                                    Accessible.name:visible?"Humidity "+root.readingText(modelData.humidity,0,"%"):""
                                }
                            }
                            WeatherReportText{
                                objectName:"weatherForecastAqi_"+index;width:parent.width;visible:modelData.aqi!==null&&modelData.aqi!==undefined
                                horizontalAlignment:Text.AlignHCenter;text:visible?"AQI "+root.readingText(modelData.aqi,0,""):""
                                font.pixelSize:10;color:root.aqiStatusInk(modelData.aqi);elide:Text.ElideRight
                            }
                        }

                    }
                }
            }
        }
        WeatherReportText{
            objectName:"weatherNotificationForecastUnavailable";width:parent.width;visible:root.weather&&!root.forecasts.length
            text:"STATION FORECAST NOT CAPTURED";font.pixelSize:root.compact?10:11;color:Colors.cyan
        }
        WeatherReportText{
            objectName:"weatherNotificationObservationMetadata";width:parent.width;visible:root.weather
            documentSelectionValue:root.weather?"OBSERVED "+LocalTime.observedUtcLabel(root.snapshot.observedAt,root.use24Hour)+" // WEATHER OBSERVATION":""
            textFormat:Text.StyledText;text:TimeInk.timestampMarkup(documentSelectionValue,root.use24Hour,Colors.white,Colors.cyan,Colors.orange,false)
            glowText:TimeInk.timestampMarkup(documentSelectionValue,root.use24Hour,Colors.white,Colors.cyan,Colors.orange,true)
            font.pixelSize:root.compact?10:11;color:Colors.cyan;wrapMode:Text.WordWrap
        }
    }
}
