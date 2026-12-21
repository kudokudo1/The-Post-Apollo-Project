import QtQuick
import Quickshell

// Use the painted chassis projection, not the full reserved slide viewport.
Region {
    id: body
    required property rect face
    property rect exposed: face
    property int corner: 10
    property bool present: false

    // Right/bottom edges are exclusive; whole pixels only in the bevel.
    function band(inset, top, bottom) {
        const x0 = Math.ceil(Math.max(face.x + inset, exposed.x));
        const x1 = Math.floor(Math.min(face.x + face.width - inset, exposed.x + exposed.width));
        const y0 = Math.ceil(Math.max(face.y + top, exposed.y));
        const y1 = Math.floor(Math.min(face.y + bottom, exposed.y + exposed.height));
        return Qt.rect(x0, y0, present ? Math.max(0, x1 - x0) : 0, Math.max(0, y1 - y0));
    }

    readonly property rect middle: band(0, corner, face.height - corner)
    x: middle.x
    y: middle.y
    width: middle.width
    height: middle.height
    intersection: Intersection.Combine

    component EdgeRow: Region {
        required property int row
        required property bool above
        readonly property real offset: above ? row : body.face.height - row - 1
        readonly property rect strip: body.band(body.corner - row, offset, offset + 1)
        x: strip.x
        y: strip.y
        width: row < body.corner ? strip.width : 0
        height: strip.height
        intersection: Intersection.Combine
    }
    EdgeRow { row: 0; above: true }
    EdgeRow { row: 1; above: true }
    EdgeRow { row: 2; above: true }
    EdgeRow { row: 3; above: true }
    EdgeRow { row: 4; above: true }
    EdgeRow { row: 5; above: true }
    EdgeRow { row: 6; above: true }
    EdgeRow { row: 7; above: true }
    EdgeRow { row: 8; above: true }
    EdgeRow { row: 9; above: true }
    EdgeRow { row: 0; above: false }
    EdgeRow { row: 1; above: false }
    EdgeRow { row: 2; above: false }
    EdgeRow { row: 3; above: false }
    EdgeRow { row: 4; above: false }
    EdgeRow { row: 5; above: false }
    EdgeRow { row: 6; above: false }
    EdgeRow { row: 7; above: false }
    EdgeRow { row: 8; above: false }
    EdgeRow { row: 9; above: false }
}
