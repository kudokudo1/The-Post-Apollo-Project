import QtQuick

// Shared Social/Network folder filter, not a selected application or action.
ActionButton {
    property string folderTitle:""
    property bool expanded:false
    property bool networkHash:false
    label:(expanded?"▾ ":"▸ ")+folderTitle
    labelPixelSize:9
    labelMinimumPixelSize:8
    contentPadding:3
    accentColor:expanded?Colors.orange:Colors.blue
    contentGlowBehindInk:networkHash
    contentGlowIdleOpacity:networkHash?VisualLanguage.textHashOpacity:VisualLanguage.actionContentIdleOpacity
}
