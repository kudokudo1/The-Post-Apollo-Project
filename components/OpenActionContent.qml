import QtQuick
import QtQuick.Controls as Controls
import "OpenPresentationPolicy.js" as OpenPresentation

// Passive Open presentation for existing specialized chassis/keyboard owners.
// The caller retains its pointer route, accessibility and selected states.
// Ordinary buttons should use OpenButton directly.
Item {
    id: content
    property string caption: "OPEN"
    // A passive non-blocking hover hint keeps the original action meaning;
    // the existing owner still exclusively dispatches pointer/keyboard.
    HoverHandler { id: captionHover; blocking: false }
    Controls.ToolTip.visible: captionHover.hovered && content.visible && content.caption.length>0
    Controls.ToolTip.text: content.caption
    Controls.ToolTip.delay: 500
    property color captionColor: Colors.orange
    property int captionPixelSize: 10
    property bool illuminate: true
    property bool artworkHovered: false
    property bool artworkPressed: false
    property bool artworkSelected: false
    property bool compactIconOnly: false
    property bool rightFacing: false
    readonly property real innerWidth: Math.max(0,width-2)
    readonly property real desiredHeight: Math.max(0,Math.min(height-4,28))
    readonly property real captionNatural: Math.ceil(label.implicitWidth)
    readonly property bool showCaption: !compactIconOnly && horizontalArtwork && caption.length>0
        && OpenPresentation.captionFits(innerWidth,desiredHeight,captionNatural)
    readonly property real gap: showCaption ? 2 : 0
    readonly property real availableArt: Math.max(0,innerWidth-(showCaption?captionNatural+gap:0))
    readonly property real horizontalRatio: OpenPresentation.horizontalRatio
    readonly property bool horizontalArtwork: !rightFacing && OpenPresentation.horizontal(width,height)
    readonly property real artH: horizontalArtwork ? Math.min(desiredHeight,availableArt/horizontalRatio)
        : Math.min(desiredHeight,availableArt)
    readonly property real artW: artH*(horizontalArtwork?horizontalRatio:1)
    readonly property real combined: artW+gap+(showCaption?captionNatural:0)
    OpenControlArtwork {
        width:content.artW;height:content.artH
        x:(parent.width-content.combined)/2
        anchors.verticalCenter:parent.verticalCenter
        horizontal:content.horizontalArtwork
        rightFacing:content.rightFacing
        illuminate:content.illuminate
        artworkHovered:content.artworkHovered
        artworkPressed:content.artworkPressed
        artworkSelected:content.artworkSelected
    }
    GohuText {
        id:label
        objectName:"openActionRenderedCaption"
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
