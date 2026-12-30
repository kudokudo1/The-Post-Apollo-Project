import QtQuick
import "../widgets/weather" as Weather
import "../services/weather/WeatherDockPolicy.js" as Dock
import "../services/weather/WeatherCyclePolicy.js" as Cycle

// Shared historical observation presentation. No service instance or clock
// here: the card's immutable typed values are the only display inputs.
Item {
    id:root
    objectName:"weatherNotificationDeck"
    required property var snapshot
    property bool compact:false
    readonly property bool weather:snapshot?.kind==="weather"
    readonly property var forecasts:weather?(snapshot.forecasts??[]):[]
    readonly property bool valid:weather||snapshot?.kind==="aqi"
    readonly property real iconSize:Math.max(38,Math.min(compact?54:66,width*.18))
    readonly property real groupHeight:Math.max(iconSize+4,compact?64:74)
    readonly property real temperatureGroupHeight:Math.max(groupHeight,iconSize*1.28+2)
    readonly property var reading:weather?({weatherCode:snapshot.weatherCode,cloudCover:snapshot.cloudCover,uvIndex:snapshot.uvIndex}):null
    readonly property var cycle:weather?({solar:snapshot.solar,moonPhase:snapshot.moonPhase}):null
    readonly property var conditionState:weather&&snapshot.weatherCode!==null?Dock.classify({
        ready:true,errorText:"",nowMs:1,weatherTimeMs:1,weatherCode:snapshot.weatherCode,condition:"",aqiReady:false
    }):({color:"white",icon:"?",label:"UNKNOWN CONDITION"})
    readonly property string conditionMode:weather?Cycle.artworkFor(conditionState,cycle):"weather"
    readonly property color conditionInk:({white:Colors.white,cyan:Colors.cyan,blue:Colors.blue,orange:Colors.orange,yellow:Colors.yellow,magenta:Colors.magenta,omnitrix:Colors.omnitrix,red:Colors.red})[conditionState.color]??Colors.white
    implicitHeight:root.valid?groups.implicitHeight:0
    height:implicitHeight
    function readingText(v,digits,suffix){return v===null||v===undefined?"--":Number(v).toFixed(digits)+suffix;}
    Column{
        id:groups;width:root.width;spacing:4
        Item{
            visible:root.weather;width:parent.width;height:root.temperatureGroupHeight
            Item{
                id:conditionIcon;objectName:"weatherNotificationCondition";anchors.left:parent.left;anchors.verticalCenter:parent.verticalCenter
                width:root.iconSize;height:width
                WeatherCandidateArtwork{
                    id:art;objectName:"weatherNotificationConditionArtwork";anchors.fill:parent;conditionState:root.conditionState
                    reading:root.reading;cycle:root.cycle;legacyMode:root.conditionMode
                }
                WeatherCelestialGlyph{
                    anchors.fill:parent;visible:!art.available&&root.conditionMode!=="weather"
                    mode:root.conditionMode;weatherKind:Cycle.nightKind(root.conditionState)
                    solar:root.cycle?.solar??"unknown";moonPhase:root.cycle?.moonPhase??"unknown";ink:root.conditionInk
                }
                Text{
                    anchors.centerIn:parent;visible:!art.available&&root.conditionMode==="weather";text:root.conditionState.icon
                    font.pixelSize:Math.max(28,conditionIcon.width*.8);color:root.conditionInk
                }
            }
            Row{
                id:temperaturePair;objectName:"weatherNotificationTemperaturePair"
                anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;spacing:0
                GohuText{
                    objectName:"weatherNotificationTemperature";anchors.verticalCenter:parent.verticalCenter
                    text:root.weather?root.readingText(root.snapshot.temperatureF,0,"°F"):""
                    font.pixelSize:root.compact?24:29;color:Colors.orange
                }
                Weather.WeatherThermalArtwork{
                    id:thermometer;objectName:"weatherNotificationThermometer";anchors.verticalCenter:parent.verticalCenter
                    width:root.iconSize*1.28;height:width;fahrenheit:root.snapshot?.temperatureF??null;fresh:root.weather
                }
            }
            Column{
                anchors.left:conditionIcon.right;anchors.leftMargin:5;anchors.right:temperaturePair.left;anchors.rightMargin:5
                anchors.verticalCenter:parent.verticalCenter;spacing:2
                GohuText{objectName:"weatherNotificationConditionText";width:parent.width;text:root.weather?root.snapshot.condition.toUpperCase():"";font.pixelSize:11;color:Colors.white;elide:Text.ElideRight}
                GohuText{width:parent.width;text:root.weather?"FEELS "+root.readingText(root.snapshot.feelsLikeF,0,"°F"):"";font.pixelSize:9;color:Colors.cyan;elide:Text.ElideRight}
                GohuText{width:parent.width;text:root.weather?"WIND "+root.snapshot.direction+" "+root.readingText(root.snapshot.wind,0," mph"):"";font.pixelSize:9;color:Colors.cyan;elide:Text.ElideRight}
                GohuText{
                    objectName:"weatherNotificationHumidity";width:parent.width
                    text:root.weather?"HUMID "+root.readingText(root.snapshot.humidity,0,"%"):""
                    font.pixelSize:9;color:Colors.cyan;elide:Text.ElideRight
                }
                Rectangle{
                    id:humidityTrack;objectName:"weatherNotificationHumidityTrack"
                    readonly property bool observed:root.weather&&typeof root.snapshot.humidity==="number"&&Number.isFinite(root.snapshot.humidity)&&root.snapshot.humidity>=0&&root.snapshot.humidity<=100
                    visible:observed;width:parent.width;height:5;color:Colors.dark;border.width:1;border.color:Colors.cyan
                    Rectangle{
                        objectName:"weatherNotificationHumidityFill";x:1;y:1;height:Math.max(0,parent.height-2)
                        width:humidityTrack.observed?Math.max(0,parent.width-2)*root.snapshot.humidity/100:0
                        color:Colors.cyan
                    }
                }
            }
        }
        Rectangle{visible:root.weather;width:parent.width;height:1;color:Colors.cyan;opacity:.38}
        Item{
            width:parent.width;height:root.groupHeight;visible:root.valid
            Image{
                id:wind;objectName:"weatherNotificationAirIcon";anchors.left:parent.left;anchors.verticalCenter:parent.verticalCenter;width:root.iconSize;height:width
                source:Qt.resolvedUrl("../BUILD/assets/weather/w1-candidates/wind.svg");sourceSize:Qt.size(144,128);fillMode:Image.PreserveAspectFit;asynchronous:true
            }
            Column{
                anchors.left:wind.right;anchors.leftMargin:5;anchors.right:parent.right;anchors.rightMargin:4;anchors.verticalCenter:parent.verticalCenter;spacing:1
                GohuText{objectName:"weatherNotificationAqi";width:parent.width;text:root.valid?"US AQI "+root.readingText(root.snapshot.aqi,0,""):"";font.pixelSize:root.compact?20:25;color:Colors.orange;elide:Text.ElideRight}
                GohuText{width:parent.width;text:root.valid?(root.snapshot.aqi===null?"AIR QUALITY UNAVAILABLE":root.snapshot.aqiLabel||"AIR QUALITY OBSERVED"):"";font.pixelSize:11;color:Colors.white;elide:Text.ElideRight}
                GohuText{width:parent.width;visible:root.weather;text:root.weather?"PM2.5 "+root.readingText(root.snapshot.pm25,1,"")+"  /  PM10 "+root.readingText(root.snapshot.pm10,1," µg/m³"):"";font.pixelSize:9;color:Colors.cyan;elide:Text.ElideRight}
                GohuText{width:parent.width;visible:root.weather;text:"AQI LAST AVAILABLE • SEPARATE OBSERVATION";font.pixelSize:8;color:Colors.cyan;elide:Text.ElideRight}
                GohuText{width:parent.width;visible:root.valid&&!root.weather;text:"REVIEW WEATHER STATION FOR DETAILS";font.pixelSize:9;color:Colors.cyan;elide:Text.ElideRight}
            }
        }
        Column{
            objectName:"weatherNotificationForecastStrip"
            visible:root.forecasts.length>0;width:parent.width;spacing:2
            Rectangle{width:parent.width;height:1;color:Colors.cyan;opacity:.38}
            GohuText{width:parent.width;text:"UPCOMING FORECAST • LOCAL TIME";font.pixelSize:9;color:Colors.cyan}
            Row{
                width:parent.width;spacing:3
                Repeater{
                    model:root.forecasts
                    Rectangle{
                        id:forecastCard
                        required property var modelData
                        required property int index
                        objectName:"weatherNotificationForecast_"+index
                        width:(root.width-Math.max(0,root.forecasts.length-1)*3)/Math.max(1,root.forecasts.length);height:59
                        color:Colors.dark;border.width:1;border.color:Colors.rose
                        readonly property var forecastState:modelData.weatherCode===null?({icon:"?",label:"UNKNOWN",color:"white"}):Dock.classify({ready:true,errorText:"",nowMs:1,weatherTimeMs:1,weatherCode:modelData.weatherCode,condition:"",aqiReady:false})
                        readonly property var cycle:({solar:modelData.solar,moonPhase:modelData.moonPhase})
                        readonly property string artworkMode:Cycle.artworkFor(forecastState,cycle)
                        Column{
                            anchors.fill:parent;anchors.margins:3;spacing:1
                            GohuText{width:parent.width;horizontalAlignment:Text.AlignHCenter;text:modelData.date.slice(5)+" "+modelData.time;font.pixelSize:8;color:Colors.cyan;elide:Text.ElideRight}
                            Item{
                                anchors.horizontalCenter:parent.horizontalCenter;width:27;height:27
                                WeatherCandidateArtwork{id:forecastArt;objectName:"weatherForecastCondition_"+index;anchors.fill:parent;conditionState:forecastCard.forecastState;reading:modelData;cycle:forecastCard.cycle;legacyMode:forecastCard.artworkMode}
                                WeatherCelestialGlyph{anchors.fill:parent;visible:!forecastArt.available&&forecastCard.artworkMode!=="weather";mode:forecastCard.artworkMode;weatherKind:Cycle.nightKind(forecastCard.forecastState);solar:modelData.solar;moonPhase:modelData.moonPhase;ink:Colors.white}
                                GohuText{anchors.centerIn:parent;visible:!forecastArt.available&&forecastCard.artworkMode==="weather";text:forecastCard.forecastState.icon;color:Colors.white;font.pixelSize:20}
                            }
                            GohuText{objectName:"weatherForecastTemperature_"+index;width:parent.width;horizontalAlignment:Text.AlignHCenter;text:root.readingText(modelData.temperatureF,0,"°F");font.pixelSize:12;color:Colors.orange}
                        }
                    }
                }
            }
        }
        GohuText{
            width:parent.width;visible:root.weather&&!root.compact
            text:root.weather?"OBSERVED "+(root.snapshot.observedAt?root.snapshot.observedAt.slice(0,16).replace("T"," ")+" UTC":"TIME UNAVAILABLE")+"  •  WEATHER OBSERVATION":""
            font.pixelSize:9;color:Colors.cyan;elide:Text.ElideRight
        }
    }
}
