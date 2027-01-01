import QtQuick
import QtCore as QtCore

// Presentation only: independent view mode, no paths, selections or file data.
QtCore.Settings {
    category:"PostApolloCredenzaBrowse"
    property int mediaMode:1
    property int fileMode:0
    function choose(kind,mode) {
        if(![0,1,2].includes(mode)||!["files","media"].includes(kind))return false
        if(kind==="files"){fileMode=mode;setValue("fileMode",mode)}
        else {mediaMode=mode;setValue("mediaMode",mode)}
        // An intentional button press owns the write receipt immediately,
        // not the asynchronous default property-change timer.
        sync();return true
    }
}
