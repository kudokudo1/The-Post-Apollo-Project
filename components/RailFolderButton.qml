import QtQuick

// Shared Social/Network folder filter, not a selected application or action.
ActionButton {
    property string folderTitle:""
    property bool expanded:false
    label:(expanded?"▾ ":"▸ ")+folderTitle
    labelPixelSize:9
    labelMinimumPixelSize:8
    contentPadding:3
    accentColor:expanded?Colors.orange:Colors.blue
}
