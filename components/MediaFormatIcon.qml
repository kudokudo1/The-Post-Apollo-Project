import QtQuick
import "MediaFormatArtwork.js" as Formats

// The same editable carrier art can be used for a shelf icon or a physical drag.
Image {
    id: art
    property string fileName: ""
    property string format: Formats.formatFor(fileName)
    property bool detailed: false
    property bool galleryPrintEnabled:false
    readonly property var galleryDiscRim:galleryPrintEnabled&&detailed?Formats.galleryDiscRim(format):null
    readonly property var galleryPrintWindows:Formats.galleryPrintWindows(format)
    readonly property bool galleryPrintReady:galleryPrintEnabled&&detailed&&!!galleryPrintWindows
        &&status===Image.Ready&&paintedWidth>=55&&fileName.length>0
    // A spinning bay can paint this depth in fixed scene coordinates below
    // its rotor; portable detailed art owns its own underside instead.
    property bool undersideLipEnabled: true
    property double fileSizeBytes: -1
    property string coverPng: "" // exact media-owner receipt, never a path or URL
    readonly property string artworkName: Formats.artworkName(format)
    readonly property string spindleKind: Formats.spindleKind(format)
    source: artworkName ? Qt.resolvedUrl(detailed || !Formats.hasMiniArtwork(artworkName)
        ? "../assets/media/" + artworkName + ".svg"
        : "../assets/icons/" + artworkName + "-mini.svg") : ""
    fillMode: Image.PreserveAspectFit
    smooth: true
    sourceSize: Qt.size(detailed ? 480 : 64, detailed ? 480 : 64)
    Loader {
        id: portableLip
        objectName: "mediaFormatDiscUndersideLip"
        z: -1
        active: art.undersideLipEnabled && art.detailed && !!art.spindleKind
            && art.status === Image.Ready && art.paintedWidth > 0
        x: (art.width - width) / 2
        y: (art.height - height) / 2
        width: art.paintedWidth
        height: art.paintedHeight
        sourceComponent: MediaDiscUndersideLip {
            // Only the gallery restores the exact original SVG relief
            // envelope; seated rotor/other portable geometry is unchanged.
            radiusRatio:art.galleryDiscRim?art.galleryDiscRim.radius/art.galleryDiscRim.view:.487
            depth:art.galleryDiscRim?width*art.galleryDiscRim.depth/art.galleryDiscRim.view:Math.max(1.25,Math.min(3,width*.019))
            edgeColor:art.galleryDiscRim?"#08070b":"#342938"
            rimStrokeWidth:art.galleryDiscRim?width*art.galleryDiscRim.stroke/art.galleryDiscRim.view:0
            rimStrokeColor:art.galleryDiscRim?"#625e69":"transparent"
        }
    }
    Loader {
        id: coverPrint
        objectName: "mediaFormatDiscCoverPrint"
        readonly property var mask: Formats.discCoverMask(art.format, art.detailed)
        active: !!mask && art.status === Image.Ready && art.paintedWidth > 0
            && !!Formats.coverPngUrl(art.coverPng)
        x: (art.width - width) / 2
        y: (art.height - height) / 2
        width: art.paintedWidth
        height: art.paintedHeight
        sourceComponent: MediaDiscCoverPrint { discMask: coverPrint.mask; coverPng: art.coverPng }
    }
    // Position follows the painted SVG rather than the surrounding Item.
    Text {
        readonly property string sizeInk: Formats.fileSizeLabel(art.fileSizeBytes)
        visible: !art.galleryPrintEnabled && art.detailed && art.format === "mp3" && art.status === Image.Ready
            && art.paintedWidth >= 100 && sizeInk.length > 0
        x: (art.width - art.paintedWidth) / 2 + art.paintedWidth * (96.5 / 121) - width / 2
        y: (art.height - art.paintedHeight) / 2 + art.paintedHeight * (63 / 121) - height / 2
        text: sizeInk
        textFormat: Text.PlainText
        color: "#fff0c7"
        font.pixelSize: Math.max(1, Math.round(art.paintedWidth * (4.5 / 121)))
    }
    Text {
        objectName: "mediaFormatDvdSize"
        readonly property string sizeInk: Formats.fileSizeLabel(art.fileSizeBytes)
        visible: !art.galleryPrintEnabled && art.detailed && art.format === "mp4" && art.status === Image.Ready
            && art.paintedWidth > 0 && sizeInk.length > 0
        // Preserve the former DVD capacity print coordinates (SVG 99,71).
        x: (art.width - art.paintedWidth) / 2 + art.paintedWidth * (95.5 / 121) - width / 2
        y: (art.height - art.paintedHeight) / 2 + art.paintedHeight * (67.5 / 121) - baselineOffset
        text: sizeInk
        textFormat: Text.PlainText
        color: "#56415e"
        font.family: "Georgia"
        font.italic: true
        font.pixelSize: Math.max(1, Math.round(art.paintedWidth * (6.2 / 121)))
    }
    Loader {
        objectName:"mediaGalleryPrintOwner"
        active:art.galleryPrintReady
        x:(art.width-art.paintedWidth)/2
        y:(art.height-art.paintedHeight)/2
        width:art.paintedWidth;height:art.paintedHeight
        sourceComponent:MediaFormatGalleryPrint {
            printWindows:art.galleryPrintWindows
            fileName:art.fileName
            fileSizeBytes:art.fileSizeBytes
        }
    }
    Accessible.role: Accessible.Graphic
    Accessible.name: format.toUpperCase() + " media"
}
