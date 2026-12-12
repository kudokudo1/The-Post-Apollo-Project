import QtQuick
import "../components"
import "../services/tomograph/WeatherAccounting.js" as WeatherAccounting
import "../services/tomograph/SpaceAccounting.js" as SpaceAccounting

Item {
    id: root
    property var reader: null
    property bool spaceView: false
    readonly property var providerRows: spaceView ? [{id:"kp",label:"GEOMAGNETIC KP"},{id:"solarWind",label:"SOLAR WIND"},{id:"magneticField",label:"MAGNETIC FIELD"},{id:"solarFlux",label:"SOLAR RADIO FLUX"}] : [{id:"primary",label:"PRIMARY / WTTR"},{id:"fallback",label:"FALLBACK / OPEN-METEO"},{id:"airQuality",label:"AIR QUALITY / OPEN-METEO"}]
    property var latestReading: null
    property var savedReference: null
    property bool compareView: false
    readonly property var reading: latestReading ? latestReading.reading : null
    readonly property var interval: spaceView ? SpaceAccounting.compare(savedReference,latestReading) : WeatherAccounting.compare(savedReference,latestReading)
    signal captured(var snapshot)
    signal baselineRequested()
    signal clearRequested()
    property string statusText: "No reading yet"
    readonly property bool wideLayout: width >= 760
    function refresh() {
        try {
            const raw=typeof reader==="function"?reader():null;
            const x=spaceView?SpaceAccounting.normalize(raw):WeatherAccounting.normalize(raw);
            if(!x) throw new Error("Invalid accounting");
            captured({atMs:Date.now(),reading:x});
            statusText="Captured "+new Date().toLocaleTimeString();
        } catch(error){captured(null);statusText="Reading unavailable";}
    }
    NeonScrollPaneV2 {
        anchors.fill: parent
        contentExtent: body.implicitHeight
        Column {
            id: body
            width: Math.max(0,parent.width-24)
            spacing: 10
            GohuText { width: parent.width; text: root.spaceView?"SPACE WEATHER // PROVIDER WORK":"WEATHER SERVICE // PROVIDER WORK"; color: Colors.orange; font.pixelSize: root.wideLayout?18:13; wrapMode: Text.Wrap }
            ActionButton { width: Math.min(parent.width,190); height: 32; label: "READ ACCOUNTING"; accentColor: Colors.orange; onLeftClicked: root.refresh() }
            Row {
                width: Math.min(parent.width,420)
                spacing: 4
                ActionButton { width: (parent.width-4)/2; height: 32; label: "EXECUTION"; selected: !root.compareView; accentColor: Colors.orange; onLeftClicked: root.compareView=false }
                ActionButton { width: (parent.width-4)/2; height: 32; label: "COMPARE"; selected: root.compareView; accentColor: Colors.cyan; onLeftClicked: root.compareView=true }
            }
            GohuText { width: parent.width; text: root.statusText; color: Colors.white; font.pixelSize: 12 }
            GohuText { width: parent.width; text: "Lifetime counters. Exit code zero is not proof of valid data. "+(root.spaceView?"Stream callbacks do not establish successful parsing. ":"Accepted streams pass the existing context gate, not necessarily parsing. ")+"Handler duration includes synchronous parsing, publication and store requests, not deferred work or CPU time."; color: Colors.white; font.pixelSize: root.wideLayout?16:12; wrapMode: Text.Wrap }
            Repeater {
                model: root.providerRows
                delegate: SectionFrame {
                    id: section
                    required property var modelData
                    visible: !root.compareView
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
                                model: [["Attempts","attempts"],["Exit callbacks","exits"],["Zero exit code","zeroExits"],["Nonzero exit code","nonzeroExits"],["Stream callbacks","streamCallbacks"]].concat(root.spaceView?[]:[["Context accepted","acceptedStreams"],["Context discarded","discardedStreams"]],[["Timed handlers","handlerTimed"],["Handler elapsed","handlerMs"],["Clock rejects","clockRejects"]])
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
                visible: !root.compareView
                width: body.width
                height: retained.implicitHeight+16
                inset: 8
                borderColor: Colors.magenta
                fillColor: Colors.black
                Column {
                    id: retained
                    width: parent.width
                    spacing: 6
                    GohuText { width: parent.width; text: root.spaceView?"RETAINED KP RECORDS":"RETAINED FORECAST RECORDS"; color: Colors.magenta; font.pixelSize: 14; wrapMode: Text.Wrap }
                    Repeater {
                        model: root.spaceView?[["Kp history rows","kpRows"]]:[["Hourly forecast","hourlyRows"],["Daily forecast","dailyRows"],["Air quality forecast","aqiRows"]]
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
            Column {
                visible: root.compareView
                width: parent.width
                spacing: 8
                Row {
                    width: Math.min(parent.width,420)
                    spacing: 4
                    ActionButton { width: (parent.width-4)/2; height: 32; label: "SET BASELINE"; available: !!root.latestReading; onLeftClicked: root.baselineRequested() }
                    ActionButton { width: (parent.width-4)/2; height: 32; label: "CLEAR"; available: !!root.savedReference; onLeftClicked: root.clearRequested() }
                }
                GohuText { width: parent.width; color: Colors.white; font.pixelSize: 12; wrapMode: Text.Wrap; text: root.interval.status==="observed"?"Observation window: "+(root.interval.elapsedMs/1000).toFixed(3)+" s. Requests and callbacks may straddle this window.":"Read accounting, set baseline, then capture a later reading." }
                TomographComparisonReadings {
                    width: parent.width
                    height: implicitHeight
                    comparisonRows: root.interval.rows
                    referenceTime: root.savedReference?new Date(root.savedReference.atMs).toLocaleTimeString():""
                    latestTime: root.latestReading?new Date(root.latestReading.atMs).toLocaleTimeString():""
                }
            }
        }
    }
}
