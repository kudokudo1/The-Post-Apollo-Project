import QtQuick
import QtTest
import "../../../components" as Components

Item {
    width: 360
    height: 220
    Rectangle { anchors.fill: parent; color: "#37e519" }
    Components.MediaCassetteArtwork {
        id: art
        objectName: "cassetteReliefUnderTest"
        width: 280; height: 165
        frontOn: true
    }

    TestCase {
        name: "CassetteRelief"
        when: windowShown
        function cleanup() { art.coverArt = "" }
        function test_cover_keeps_center_open() {
            art.coverArt = Qt.resolvedUrl("../../../assets/media/mp3-apollo-cassette.svg")
            tryCompare(art, "artworkReady", true)
            wait(50)
            verify(Qt.colorEqual(grabImage(art).pixel(130,72), "#37e519"),
                "a cover image must not bridge the clear cassette window")
        }
        function test_apertures_data() {
            return [{tag:"apollo", palette:"apollo"}, {tag:"retro-apollo", palette:"retro-apollo"}]
        }
        function test_apertures(data) {
            art.cassettePalette = data.palette
            const relief = findChild(art, "mediaCassetteMoldedDepth")
            verify(relief !== null)
            tryCompare(relief, "status", Image.Ready)
            tryCompare(findChild(art, "mediaCassetteFrontShell"), "status", Image.Ready)
            const snapshot = grabImage(art)
            verify(Qt.colorEqual(snapshot.pixel(130,72), "#37e519"), "the center window has no painted backfill")
            for (const point of [[73,140], [97,138], [163,138], [187,140]]) {
                verify(Qt.colorEqual(snapshot.pixel(point[0],point[1]), "#37e519"), "background shows through " + point)
            }
            for (const point of [[94,135], [99,140], [160,135], [165,140]])
                verify(Qt.colorEqual(snapshot.pixel(point[0],point[1]), "#37e519"), "square corners are open at " + point)
            for (const point of [[25,24], [25,141], [235,24], [235,141], [130,128]])
                verify(!Qt.colorEqual(snapshot.pixel(point[0],point[1]), "#37e519"), "former screw position is solid plastic at " + point)
            verify(Qt.colorEqual(snapshot.pixel(130,128), snapshot.pixel(124,128)), "center is plain mold, no screw")
            verify(!Qt.colorEqual(snapshot.pixel(115,139), "#37e519"), "trapezoid material stays solid between holes")
        }
    }
}
