import QtQuick

// Shared visual footer; callers supply status and optional local controls.
Rectangle {
    id: footer
    property string leftText: ""
    property string rightText: ""
    property color leftTextColor: Colors.cyan
    property color rightTextColor: Colors.orange
    property string dividerObjectName: ""
    property string noticeObjectName: ""
    property Component trailingComponent: null
    property bool trailingActive: false
    property bool narrowActionRow: false
    height: VisualLanguage.forestFooterHeight + (narrowActionRow ? 6 : 0)
    color: Colors.black

    Rectangle {
        objectName: footer.dividerObjectName
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: VisualLanguage.forestFooterDividerHeight
        color: Colors.green
    }
    Loader {
        id: trailing
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        active: footer.trailingActive && !!footer.trailingComponent
        visible: active
        sourceComponent: footer.trailingComponent
        width: item ? item.implicitWidth : 0
        height: parent.height-2
    }
    GohuText {
        id: rightStatus
        anchors.right: parent.right
        anchors.rightMargin: VisualLanguage.forestFooterTextInset
        anchors.verticalCenter: parent.verticalCenter
        text: footer.rightText
        visible: text.length > 0 && !trailing.active
        color: footer.rightTextColor
        font.pixelSize: VisualLanguage.forestFooterFontSize
    }
    GohuText {
        objectName: footer.noticeObjectName
        anchors.left: parent.left
        anchors.leftMargin: VisualLanguage.forestFooterTextInset
        anchors.right: trailing.active ? trailing.left : rightStatus.visible ? rightStatus.left : parent.right
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        text: footer.leftText
        color: footer.leftTextColor
        font.pixelSize: VisualLanguage.forestFooterFontSize
        elide: Text.ElideRight
    }
}
