import QtQuick

// A physical projection at the precise painted bounds of the same receipt.
// Bay transports can paint MediaCassetteArtwork at their own registered
// plane origin with the same physicalCassette, without this offset adapter.
MediaCassetteArtwork {
    id: face
    readonly property real paperScale: physicalCassette?.scale ?? 0
    x: -frontPaintBounds.x*paperScale
    y: -frontPaintBounds.y*paperScale
    width: implicitWidth*paperScale
    height: implicitHeight*paperScale
    frontOn: true
}
