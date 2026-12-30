import QtQuick
import "../components"
import "../modules" as Modules
// Actual Weather module receives a private synthetic data observation only.
Item {
    id:preview
    objectName:"creationStationAnimationWeatherPreview"
    function replay(){reading.tempF=reading.tempF==="48"?"82":"48";}
    function reset(){reading.tempF="48";}
    QtObject {
        id:reading
        property bool ready:true;property string errorText:""
        property date lastUpdated:new Date()
        property bool aqiReady:false;property int aqi:-1;property string aqiErrorText:""
        property string weatherCode:"0";property string condition:"Clear";property string windMph:"0";property int uvIndex:0
        property var dailyForecast:[];property string tempF:"48"
        property string localObservationDateTime:"";property real localObservationAnchorMs:0
    }
    Modules.Weather {
        objectName:"creationStationFxWeatherSpecimen"
        anchors.centerIn:parent;width:implicitWidth;height:implicitHeight
        scale:Math.max(0,Math.min(1,parent.width/Math.max(1,width),parent.height/Math.max(1,height)))
        weatherService:reading
    }
}
