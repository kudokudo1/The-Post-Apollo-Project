import QtQuick

// Passive Open presentation for existing specialized chassis/keyboard owners.
// The caller retains its pointer route, accessibility and selected states.
// Ordinary buttons should use OpenButton directly.
Item {
    id: content
    property string caption: "OPEN"
    property color captionColor: Colors.orange
    property int captionPixelSize: 10
    property bool illuminate: true
    property bool compactIconOnly: false
    readonly property real innerWidth: Math.max(0,width-2)
    readonly property real desiredHeight: Math.max(0,Math.min(height-4,28))
    readonly property real captionNatural: Math.ceil(label.implicitWidth)
    readonly property bool showCaption: !compactIconOnly && caption.length>0
        && innerWidth >= captionNatural + Math.min(10,desiredHeight) + 2
    readonly property real gap: showCaption ? 2 : 0
    readonly property real availableArt: Math.max(0,innerWidth-(showCaption?captionNatural+gap:0))
    readonly property real horizontalRatio: 134.1/54
    readonly property bool horizontalArtwork: availableArt >= horizontalRatio*Math.min(desiredHeight,16)
    readonly property real artH: horizontalArtwork ? Math.min(desiredHeight,availableArt/horizontalRatio)
        : Math.min(desiredHeight,availableArt)
    readonly property real artW: artH*(horizontalArtwork?horizontalRatio:1)
    readonly property real combined: artW+gap+(showCaption?captionNatural:0)
    OpenControlArtwork {
        width:content.artW;height:content.artH
        x:(parent.width-content.combined)/2
        anchors.verticalCenter:parent.verticalCenter
        horizontal:content.horizontalArtwork
        illuminate:content.illuminate
    }
    GohuText {
        id:label
        visible:content.showCaption
        text:content.caption
        color:content.captionColor
        font.pixelSize:content.captionPixelSize
        width:content.captionNatural
        x:(parent.width-content.combined)/2+content.artW+content.gap
        anchors.verticalCenter:parent.verticalCenter
        horizontalAlignment:Text.AlignHCenter
        documentSelectionRole:"control"
    }
}
