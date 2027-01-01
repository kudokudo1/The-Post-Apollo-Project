import QtQuick
import "../services/weather/WeatherDockPolicy.js" as Dock
import "../services/weather/WeatherCyclePolicy.js" as Cycle
import "../widgets/weather" as Weather

// Archived internal notifications render the CURRENT shared artwork using
// their stored semantic observations. No runtime weather fetch, timer, or
// stale image path. A hidden card retires its visual component entirely.
Item {
    id:root
    property string role:""
    property var weatherSnapshot:null
    readonly property bool internalRole:role==="apollo-reload"||role==="weather-condition"
    readonly property bool artworkLoaded:renderer.item!==null
    property string documentSelectionRole:"exclude"
    Loader {
        id:renderer
        anchors.fill:parent
        active:root.visible&&root.internalRole
        sourceComponent:root.role==="apollo-reload"?reloadArt:weatherArt
    }
    Component {
        id:reloadArt
        ReloadButton {
            objectName:"notificationCurrentReloadGlyph"
            width:root.width;height:root.height
            interactive:false;keyboardNavTarget:false;suppressHover:true;acceptedButtons:Qt.NoButton
            labelPixelSize:Math.max(10,Math.round(Math.min(width,height)*.68))
            contentPadding:0;idleBorderWidth:0;idleFillColor:"transparent"
            softGlowEnabled:false;wideGlowEnabled:false
        }
    }
    Component {
        id:weatherArt
        Item {
            id:weather
            objectName:"notificationCurrentWeatherGlyph"
            readonly property var snapshot:root.weatherSnapshot
            readonly property var reading:({weatherCode:snapshot?.weatherCode,condition:snapshot?.condition==="UNKNOWN"?"":snapshot?.condition??"",cloudCover:snapshot?.cloudCover,uvIndex:snapshot?.uvIndex})
            readonly property var cycle:({solar:snapshot?.solar||"unknown",moonPhase:snapshot?.moonPhase||"unknown"})
            readonly property var conditionState:snapshot?.kind==="weather"?Dock.classify({ready:true,errorText:"",nowMs:1,weatherTimeMs:1,weatherCode:reading.weatherCode,condition:reading.condition,aqiReady:false}):({color:"white",icon:"?",label:"UNKNOWN CONDITION"})
            readonly property string conditionMode:Cycle.artworkFor(conditionState,cycle)
            readonly property color ink:({white:Colors.white,cyan:Colors.cyan,blue:Colors.blue,orange:Colors.orange,yellow:Colors.yellow,magenta:Colors.magenta,omnitrix:Colors.omnitrix,red:Colors.red})[conditionState.color]??Colors.white
            WeatherCandidateArtwork {
                id:artwork
                objectName:"notificationCurrentWeatherArtwork"
                anchors.fill:parent;conditionState:weather.conditionState;reading:weather.reading;cycle:weather.cycle;legacyMode:weather.conditionMode
                dockArtwork:true;dockOpen:false
            }
            WeatherCelestialGlyph {
                anchors.fill:parent;mode:weather.conditionMode;weatherKind:Cycle.nightKind(weather.conditionState)
                solar:weather.cycle.solar;moonPhase:weather.cycle.moonPhase;ink:weather.ink
                visible:!artwork.available&&weather.conditionMode!=="weather"
            }
            // Missing condition is not sunny: retain a real Weather Station
            // instrument, filled only by the exact archived temperature.
            Loader {
                objectName:"notificationUnknownWeatherInstrument"
                anchors.fill:parent
                active:!artwork.available&&weather.conditionMode==="weather"&&weather.conditionState.icon==="?"
                sourceComponent:Weather.WeatherThermalArtwork {
                    fahrenheit:weather.snapshot?.temperatureF??null
                    fresh:weather.snapshot?.kind==="weather"
                }
            }
            GohuText {
                anchors.centerIn:parent;text:weather.conditionState.icon;color:weather.ink
                font.pixelSize:Math.max(10,Math.round(Math.min(parent.width,parent.height)*.64))
                visible:!artwork.available&&weather.conditionMode==="weather"&&weather.conditionState.icon!=="?"
            }
        }
    }
}
