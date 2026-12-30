import QtQuick
import "../components"
import "thermal" as Thermal

// Source paint without AppControl, Weather, audio or filesystem operations.
Item {
    id:preview
    objectName:"creationStationIconVisualSpecimen"
    required property var row
    readonly property bool isWeather:row?.specimen==="weather"
    readonly property bool ready:isWeather?!!weatherArt.item?.available:!!art.item
    readonly property string candidate:isWeather?weatherArt.item?.candidate??"":""
    Loader {
        id:weatherArt
        anchors.centerIn:parent
        width:Math.min(parent.width,parent.height,165);height:width
        active:preview.isWeather
        sourceComponent:weather
    }
    Loader {
        id:art
        anchors.centerIn:parent
        active:!preview.isWeather
        sourceComponent:preview.row.specimen==="thermal"?thermal
            :preview.row.specimen==="bottles"?bottles
            :preview.row.specimen==="toolbox"?toolbox
            :preview.row.specimen==="combi"?combi:volume
    }
    Component {
        id:weather
        WeatherCandidateArtwork {
            objectName:"creationStationWeatherSpecimen"
            conditionState:{return {label:preview.row.conditionLabel};}
            reading:preview.row.reading
            cycle:({solar:"day",moonPhase:"full"})
            legacyMode:"weather"
        }
    }
    Component {
        id:thermal
        Thermal.ThermalIcon {
            objectName:"creationStationThermalSpecimen"
            iconScale:Math.min(2,Math.max(1,preview.width/80))
        }
    }
    Component {
        id:bottles
        Row {
            objectName:"creationStationBottlesSpecimen"
            spacing:-2
            scale:Math.min(3,Math.max(1,preview.height/35))
            Repeater {
                model:[11,18,11]
                GohuText {
                    required property int modelData
                    anchors.verticalCenter:parent.verticalCenter
                    text:"⚱";font.pixelSize:modelData;color:Colors.magenta
                }
            }
        }
    }
    Component {
        id:toolbox
        Rectangle {
            objectName:"creationStationToolboxSpecimen"
            width:23;height:23;scale:Math.min(3,Math.max(1,preview.height/40))
            color:Colors.black;border.width:1;border.color:Colors.omnitrix
            GohuText {anchors.centerIn:parent;text:"🛠";font.pixelSize:14;color:Colors.omnitrix}
        }
    }
    Component {
        id:combi
        Row {
            objectName:"creationStationCombiSpecimen"
            spacing:5
            GohuText {text:"🔎︎";font.pixelSize:17;color:Colors.magenta}
            GohuText {text:"°⋆ꙮ๋࣭⭑.";font.pixelSize:17;color:Colors.magenta}
        }
    }
    Component {
        id:volume
        Rectangle {
            objectName:"creationStationVolumeSpecimen"
            width:Math.min(preview.width*.8,200);height:25
            color:Colors.black;border.width:1;border.color:Colors.omnitrix
            readonly property real sampleFraction:.5
            Rectangle {x:3;y:3;width:(parent.width-6)*parent.sampleFraction;height:parent.height-6;color:Colors.omnitrix;opacity:.5}
            Rectangle {
                x:3+(parent.width-23)*parent.sampleFraction;y:2;width:19;height:parent.height-4
                color:Colors.white;border.width:1;border.color:Colors.omnitrix
                GohuText {anchors.centerIn:parent;text:"♪";font.pixelSize:14;color:Colors.black}
            }
            Row {
                anchors.right:parent.right;anchors.rightMargin:5;anchors.verticalCenter:parent.verticalCenter;spacing:4
                GohuText{text:"VOLUME";font.pixelSize:10;color:Colors.omnitrix}
                GohuText{text:"50";font.pixelSize:10;color:Colors.white}
                GohuText{text:"%";font.pixelSize:10;color:Colors.omnitrix}
            }
        }
    }
}
