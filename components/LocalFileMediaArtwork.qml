import QtQuick
import "MediaFormatArtwork.js" as Formats

MediaFormatIcon {
    id: mediaIcon
    property var fileRecord: null
    readonly property bool artworkReady: !!artworkName && status === Image.Ready
    format: Formats.supportedLocalMediaFormat(fileRecord)
    detailed: galleryPrintEnabled
    fileName: fileRecord?.name??""
    fileSizeBytes: fileRecord?.sizeBytes??-1
    coverPng: fileRecord?.coverPng ?? ""
    visible: artworkReady
    readonly property int iconRasterSize: Math.min(256,
        Math.max(64,Math.ceil(Math.max(width,height)*Screen.devicePixelRatio)))
    sourceSize: Qt.size(iconRasterSize,iconRasterSize)
    // The row/detail already exposes the file’s accessible name.
    Accessible.ignored: true
}
