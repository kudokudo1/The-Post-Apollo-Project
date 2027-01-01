import QtQuick
import QtQuick.Window
import QtQuick.Controls as Controls

// Passive shared SD-card presentation. Callers retain their existing
// button chassis, signal, accessible command and durable-state authority.
// Compact icon-only is explicit, never decided by text width or hover.
Item {
    id: root
    property string caption: "Save"
    property bool compactIconOnly: false
    property color captionColor: Colors.white
    property bool lightFace: false
    property int captionPixelSize: 10
    property int cardRotation: 0
    property real horizontalPadding: 6
    property real verticalPadding: 6
    property real maximumCardWidth: 36
    property real maximumCardHeight: 36
    property string artworkObjectName: "saveButtonCardArtwork"
    property string captionObjectName: "saveActionCaption"
    property bool showToolTip:false
    property bool captionGlowEnabled:false
    property color captionGlowColor:captionColor
    property real captionGlowOpacity:VisualLanguage.textHashOpacity
    property real captionGlowRadius:VisualLanguage.textHashRadius
    property int captionGlowSamples:VisualLanguage.textHashSamples
    Controls.ToolTip.visible:root.showToolTip
    Controls.ToolTip.delay:600
    Controls.ToolTip.text:root.caption
    readonly property bool showsCaption: !compactIconOnly && caption.length > 0
    readonly property real safeWidth: Math.max(0,width-horizontalPadding)
    readonly property real safeHeight: Math.max(0,height-verticalPadding)
    readonly property real gap: showsCaption ? 4 : 0
    readonly property real preferredArtWidth: Math.min(maximumCardWidth,Math.min(safeHeight,maximumCardHeight)*56/72)
    readonly property real captionWidth: showsCaption?Math.min(Math.ceil(label.implicitWidth),Math.max(0,safeWidth-preferredArtWidth-gap)):0
    readonly property real combinedWidth: art.width+gap+captionWidth

    Image {
        id:art
        objectName:root.artworkObjectName
        x:(parent.width-root.combinedWidth)/2
        anchors.verticalCenter: parent.verticalCenter
        rotation:root.cardRotation
        readonly property bool artworkReady:status===Image.Ready
        readonly property real fitWidth: Math.max(0,Math.min(root.safeWidth-root.captionWidth-root.gap,root.maximumCardWidth))
        readonly property real fitHeight: Math.max(0,Math.min(root.safeHeight,root.maximumCardHeight))
        readonly property real cardAspect:56/72
        readonly property real scaleFactor:Math.max(1,Screen.devicePixelRatio)
        readonly property int pixelWidth:Math.floor(Math.min(fitWidth,fitHeight*cardAspect)*scaleFactor+.000001)
        readonly property int pixelHeight:Math.floor(Math.min(fitHeight,fitWidth/cardAspect)*scaleFactor+.000001)
        width:pixelWidth/scaleFactor
        height:pixelHeight/scaleFactor
        visible:width>0&&height>0
        source:root.lightFace?"../assets/icons/save-card-light-face.svg":"../assets/icons/save-card.svg"
        sourceSize.width:Math.max(1,pixelWidth)
        sourceSize.height:Math.max(1,pixelHeight)
        fillMode:Image.PreserveAspectFit
        smooth:true
    }
    // A local sibling samples only the caption, never the whole card or
    // a translated parent. Existing ActionButton owners opt in with their
    // original state-dependent glow recipe.
    TextHashGlow {
        safeSource:root.captionGlowEnabled&&label.visible?label:null
        requestedVisible:root.captionGlowEnabled&&label.visible&&root.captionGlowOpacity>0
        foregroundColor:root.captionColor
        preferredGlowColor:root.captionGlowColor
        opacity:root.captionGlowOpacity
        radius:root.captionGlowRadius
        samples:root.captionGlowSamples
        z:-1
    }
    GohuText {
        id:label
        objectName:root.captionObjectName
        x:art.x+art.width+root.gap
        anchors.verticalCenter:parent.verticalCenter
        width:root.captionWidth
        visible:root.showsCaption
        text:root.caption
        color:root.captionColor
        font.pixelSize:root.captionPixelSize
        horizontalAlignment:Text.AlignHCenter
        elide:Text.ElideRight
        documentSelectionRole:"control"
    }
}
