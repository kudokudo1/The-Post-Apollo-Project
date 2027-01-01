import QtQuick
import QtCore as QtCore

// Presentation only: independent view mode, no paths, selections or file data.
QtCore.Settings {
    category:"PostApolloCredenzaBrowse"
    property int mediaMode:1
    property int fileMode:0
    // Legacy Files preference seeds the unified view; explicit unified choices
    // have their own durable setting and leave old stored values intact.
    property int unifiedMode:-1
    readonly property int activeUnifiedMode:[0,1,2].includes(unifiedMode)?unifiedMode:([0,1,2].includes(fileMode)?fileMode:0)
    function choose(kind,mode) {
        if(![0,1,2].includes(mode)||!["files","media","unified"].includes(kind))return false
        if(kind==="unified"){unifiedMode=mode;setValue("unifiedMode",mode)}
        else if(kind==="files"){fileMode=mode;setValue("fileMode",mode)}
        else {mediaMode=mode;setValue("mediaMode",mode)}
        // An intentional button press owns the write receipt immediately,
        // not the asynchronous default property-change timer.
        sync();return true
    }
}
