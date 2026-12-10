import QtQuick
import "../../components"

Rectangle {
    id: card

    property string title: ""
    property string valueText: "--"
    property string detailText: ""
    property string footerText: ""
    // W3 // All existing readings; compact presentation is HISTORY-only.
    property bool compact: false
    // W16 // Weather OVERVIEW alone can show both existing card groups in
    // one compact viewport. Does not alter HISTORY or regular HOME cards.
    property bool overviewDense: false
    property bool weatherResponsive: false
    readonly property real weatherScale: Math.max(1, Math.min(1.12, height / 46, width / 105))
    readonly property real overviewExtra: Math.max(0, height - 55)
    readonly property Item contentItem: weatherResponsive ? responsiveContents : standardCardContents
    // Only canonical HOME SERVICES uses this fit-safe two-row instrument.
    property bool servicesCompact: false
    readonly property alias compactFooterItem: servicesFooter
    readonly property alias compactBodyItem: servicesCompactText

    property color accentColor: Colors.cyan
    property color valueColor: Colors.white
    property color meterFillColor: accentColor

    property bool meterVisible: false
    property real meterValue: 0

    // W2b optional per-card inspector and explicit pin control. Disabled
    // by default for all existing HOME snapshots/health/quick cards.
    property string provenanceText: ""
    property bool pinEnabled: false
    property bool pinned: false
    property bool pinAvailable: false
    signal pinRequested()

    color: Colors.black
    clip: true
    border.width: 1
    border.color: Colors.cyan

    Column {
        id: standardCardContents
        visible: !card.servicesCompact && !card.weatherResponsive
        anchors.fill: parent
        anchors.margins: card.overviewDense ? 1 + Math.min(3,Math.floor(card.overviewExtra / 11)) : (card.compact ? 4 : 10)
        spacing: card.overviewDense ? 0 + Math.min(3,Math.floor(card.overviewExtra / 11)) : (card.compact ? 1 : 5)

        GohuText {
            text: card.title
            font.pixelSize: card.overviewDense ? (card.height<50 ? 7 : 8 + Math.min(2,Math.floor(card.overviewExtra / 16))) : (card.compact ? 9 : 10)
            color: card.accentColor
            width: parent.width - (card.pinEnabled ? 32 : 0)
            elide: Text.ElideRight
        }

        GohuText {
            text: card.valueText
            font.pixelSize: card.overviewDense ? (card.height<50 ? 9 : 13 + Math.min(5,Math.floor(card.overviewExtra / 6))) : (card.compact ? 15 : 20)
            color: card.valueColor
            elide: Text.ElideRight
            width: parent.width
        }

        QuietText {
            text: card.detailText
            font.pixelSize: card.overviewDense ? (card.height<50 ? 6 : 7 + Math.min(2,Math.floor(card.overviewExtra / 12))) : (card.compact ? 8 : 10)
            elide: Text.ElideRight
            width: parent.width
            visible: text.length > 0
        }

        Rectangle {
            width: parent.width
            height: 7
            visible: card.meterVisible

            color: Colors.black
            border.width: 1
            border.color: Colors.cyan

            Rectangle {
                x: 2
                anchors.verticalCenter: parent.verticalCenter
                width: (parent.width - 4)
                       * Math.max(0, Math.min(1, card.meterValue))
                height: parent.height - 4
                color: card.meterFillColor
            }
        }

        QuietText {
            text: card.footerText
            font.pixelSize: card.overviewDense ? (card.height<50 ? 6 : 7 + Math.min(2,Math.floor(card.overviewExtra / 12))) : (card.compact ? 8 : 9)
            elide: Text.ElideRight
            width: parent.width
            visible: text.length > 0
        }

        QuietText {
            text: card.provenanceText
            font.pixelSize: 8
            elide: Text.ElideRight
            width: parent.width
            visible: text.length > 0
        }
    }

    // Weather-only: use two columns above a full-width meter/footer.
    // The right reading spans the title/detail rows, not additional height.
    Item {
        id: responsiveContents
        visible: card.weatherResponsive && !card.servicesCompact
        anchors.fill: parent
        anchors.margins: 2
        readonly property real textBudget: Math.max(1, height
            - (card.meterVisible ? 7 : 0) - (card.footerText.length ? 11 : 0))
        readonly property real lineHeight: Math.floor(textBudget / 2)
        readonly property real pinReserve: card.pinEnabled ? 31 : 0
        readonly property real headerRight: Math.max(0,width-pinReserve)
        readonly property alias valueItem: responsiveValue
        readonly property alias titleItem: responsiveTitle
        readonly property alias detailItem: responsiveDetail
        readonly property alias footerItem: responsiveFooter
        readonly property alias meterItem: responsiveMeter

        GohuText {
            id: responsiveValue
            x: responsiveContents.headerRight - width
            y: 0
            width: Math.min(responsiveContents.headerRight*0.60, implicitWidth)
            height: responsiveContents.textBudget
            text: card.valueText
            color: card.valueColor
            font.pixelSize: Math.min(20, Math.max(1,height-2))
            fontSizeMode: Text.Fit
            minimumPixelSize: 8
            horizontalAlignment: Text.AlignRight
            verticalAlignment: Text.AlignTop
            elide: Text.ElideRight
        }
        GohuText {
            id: responsiveTitle
            x: 0
            y: 0
            width: Math.max(0,responsiveValue.x-3)
            height: responsiveContents.lineHeight
            text: card.title
            color: card.accentColor
            font.pixelSize: Math.min(Math.floor(8*card.weatherScale), Math.max(1,height-2))
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        GohuText {
            id: responsiveDetail
            x: 0
            y: responsiveTitle.height
            width: responsiveTitle.width
            height: responsiveContents.textBudget-y
            visible: text.length > 0
            text: card.detailText
            color: Colors.white
            opacity: 1
            font.pixelSize: Math.min(9,Math.max(1,height-2))
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        Rectangle {
            id: responsiveMeter
            x: 0
            y: responsiveContents.textBudget
            width: parent.width
            height: 7
            visible: card.meterVisible
            color: Colors.black
            border.width: 1
            border.color: Colors.cyan
            Rectangle {
                x: 2
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0,parent.width-4) * Math.max(0,Math.min(1,card.meterValue))
                height: parent.height-4
                color: card.meterFillColor
            }
        }
        GohuText {
            id: responsiveFooter
            x: 0
            y: responsiveContents.textBudget + (card.meterVisible ? 7 : 0)
            width: parent.width
            height: 11
            visible: text.length > 0
            text: card.footerText
            color: Colors.white
            opacity: 1
            font.pixelSize: 9
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }

    // At 48px, four vertically stacked Gohu/Quiet text items can extend
    // outside the painted card. Keep the service label and status side by
    // side, with the detail and LAST SUCCESS on dedicated bounded rows.
    Column {
        id: servicesCompactText
        objectName: "home-services-compact-text"
        visible: card.servicesCompact
        anchors.fill: parent
        anchors.margins: 3
        spacing: 1
        Row {
            width: parent.width
            height: 15
            spacing: 3
            GohuText {
                width: Math.max(1,parent.width * 0.54)
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: card.title
                font.pixelSize: 9
                color: card.accentColor
                elide: Text.ElideRight
            }
            GohuText {
                width: Math.max(1,parent.width * 0.44)
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignRight
                text: card.valueText
                font.pixelSize: 10
                color: card.valueColor
                elide: Text.ElideRight
            }
        }
        QuietText {
            width: parent.width
            height: 11
            verticalAlignment: Text.AlignVCenter
            text: card.detailText
            font.pixelSize: 8
            elide: Text.ElideRight
        }
        QuietText {
            id: servicesFooter
            objectName: "home-services-last-success-footer"
            width: parent.width
            height: 11
            verticalAlignment: Text.AlignVCenter
            text: card.footerText
            font.pixelSize: 8
            color: Colors.cyan
            elide: Text.ElideRight
        }
    }

    ActionButton {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 5
        width: 26
        height: 23
        objectName: "home-metric-favorite"
        visible: card.pinEnabled
        available: card.pinAvailable
        selected: card.pinned
        accentColor: Colors.yellow
        label: card.pinned ? "★" : "☆"
        labelPixelSize: 13
        onClicked: card.pinRequested()
    }
}
