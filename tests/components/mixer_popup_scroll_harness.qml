import QtQuick
import QtQuick.Window
import "../../widgets"

Window {
    id: root
    width: 700; height: 620; visible: true
    property int outputRequests: 0
    property int sourceRequests: 0
    ApolloMixerOutputPicker {
        x: 70; y: 90; width: 60; height: 30
        maximumPopupHeight: 180
        options: Array.from({length: 20}, (_, i) => ({nickname: "Dummy "+i, ready:true, audio:true}))
        onOutputRequested: root.outputRequests++
    }
    ApolloMixerSourcePicker {
        x: 500; y: 430; width: 90; height: 30
        maximumPopupHeight: 180
        maximumPopupWidth: 205
        sourceRows: Array.from({length: 20}, (_, i) => ({label:"Dummy "+i,key:"x"+i,mode:"auto",liveCount:1}))
        onSourceModeRequested: root.sourceRequests++
    }
}
