import QtQuick
import "../components"

Item {
    id: root
    property var reader: null
    property var reading: null
    property string statusText: "No reading yet"
    readonly property bool wideLayout: width >= 760
    function refresh() {
        try {
            const x=typeof reader==="function"?reader():null;
            const keys=["attempts","exits","zeroExits","nonzeroExits","streamCallbacks","acceptedStreams","discardedStreams","handlerTimed","handlerMs","clockRejects"];
            if(!x||!x.paths||!["hourlyRows","dailyRows","aqiRows"].every(k=>Number.isSafeInteger(x[k])&&x[k]>=0)
                ||typeof x.weatherLoading!=="boolean"||typeof x.aqiLoading!=="boolean")throw new Error("Invalid reading");
            const paths={};
            for(const id of ["primary","fallback","airQuality"]){
                const a=x.paths[id];
                if(!a||!keys.every(k=>Number.isSafeInteger(a[k])&&a[k]>=0)
                    ||a.zeroExits+a.nonzeroExits!==a.exits||a.acceptedStreams+a.discardedStreams!==a.streamCallbacks
                    ||a.handlerTimed+a.clockRejects!==a.acceptedStreams)throw new Error("Invalid path");
                paths[id]={};
                for(const k of keys)paths[id][k]=a[k];
            }
            reading={paths,hourlyRows:x.hourlyRows,dailyRows:x.dailyRows,aqiRows:x.aqiRows,weatherLoading:x.weatherLoading,aqiLoading:x.aqiLoading};
            statusText="Captured "+new Date().toLocaleTimeString();
        } catch(error){reading=null;statusText="Reading unavailable";}
    }
    NeonScrollPaneV2 {
        anchors.fill: parent
        contentExtent: body.implicitHeight
        Column {
            id: body
            width: Math.max(0,parent.width-24)
            spacing: 10
            GohuText { width: parent.width; text: "WEATHER SERVICE // PROVIDER WORK"; color: Colors.orange; font.pixelSize: root.wideLayout?18:13; wrapMode: Text.Wrap }
            ActionButton { width: Math.min(parent.width,190); height: 32; label: "READ ACCOUNTING"; accentColor: Colors.orange; onLeftClicked: root.refresh() }
            GohuText { width: parent.width; text: root.statusText; color: Colors.white; font.pixelSize: 12 }
            GohuText { width: parent.width; text: "Lifetime counters. Exit code zero is not proof of valid data. Accepted streams pass the existing context gate, not necessarily parsing. Handler duration includes synchronous parsing, publication and store requests, not deferred work or CPU time."; color: Colors.white; font.pixelSize: root.wideLayout?16:12; wrapMode: Text.Wrap }
            Repeater {
                model: [{id:"primary",label:"PRIMARY / WTTR"},{id:"fallback",label:"FALLBACK / OPEN-METEO"},{id:"airQuality",label:"AIR QUALITY / OPEN-METEO"}]
                delegate: SectionFrame {
                    id: section
                    required property var modelData
                    width: body.width
                    height: metrics.implicitHeight+16
                    inset: 8
                    borderColor: Colors.orange
                    fillColor: Colors.black
                    readonly property var values: root.reading?root.reading.paths[modelData.id]:null
                    Column {
                        id: metrics
                        width: parent.width
                        spacing: 8
                        GohuText { width: parent.width; text: section.modelData.label; color: Colors.orange; font.pixelSize: root.wideLayout?18:13; wrapMode: Text.Wrap }
                        Grid {
                            id: grid
                            width: parent.width
                            columns: root.wideLayout?3:2
                            spacing: 8
                            Repeater {
                                model: [["Attempts","attempts"],["Exit callbacks","exits"],["Zero exit code","zeroExits"],["Nonzero exit code","nonzeroExits"],["Stream callbacks","streamCallbacks"],["Context accepted","acceptedStreams"],["Context discarded","discardedStreams"],["Timed handlers","handlerTimed"],["Handler elapsed","handlerMs"],["Clock rejects","clockRejects"]]
                                delegate: Column {
                                    required property var modelData
                                    width: Math.max(0,(grid.width-grid.spacing*(grid.columns-1))/grid.columns)
                                    spacing: 4
                                    GohuText { width: parent.width; text: modelData[0]; color: Colors.orange; font.pixelSize: root.wideLayout?14:11; wrapMode: Text.Wrap }
                                    GohuText { width: parent.width; text: !section.values||(modelData[1]==="handlerMs"&&!section.values.handlerTimed)?"Not measured":String(section.values[modelData[1]])+(modelData[1]==="handlerMs"?" ms":""); color: Colors.white; font.pixelSize: root.wideLayout?23:16; wrapMode: Text.WrapAnywhere }
                                }
                            }
                        }
                    }
                }
            }
            SectionFrame {
                width: body.width
                height: retained.implicitHeight+16
                inset: 8
                borderColor: Colors.magenta
                fillColor: Colors.black
                Column {
                    id: retained
                    width: parent.width
                    spacing: 6
                    GohuText { width: parent.width; text: "RETAINED FORECAST RECORDS"; color: Colors.magenta; font.pixelSize: 14; wrapMode: Text.Wrap }
                    Repeater {
                        model: [["Hourly forecast","hourlyRows"],["Daily forecast","dailyRows"],["Air quality forecast","aqiRows"]]
                        delegate: GohuText {
                            required property var modelData
                            width: parent.width
                            text: modelData[0]+": "+(root.reading?root.reading[modelData[1]]:"Not measured")
                            color: Colors.white
                            font.pixelSize: root.wideLayout?16:12
                            wrapMode: Text.Wrap
                        }
                    }
                    GohuText { width: parent.width; text: "Logical records only. Shared cache/history stores excluded. Heap RAM and CPU time not measured."; color: Colors.white; font.pixelSize: 12; wrapMode: Text.Wrap }
                }
            }
        }
    }
}
