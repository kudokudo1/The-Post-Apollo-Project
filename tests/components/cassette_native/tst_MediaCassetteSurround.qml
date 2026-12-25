import QtQuick
import QtTest
import "../../../components" as Components

Item {
    id: fixture
    width: 600; height: 250
    Rectangle {
        id: perimeter
        x: 20; y: 20
        width: pocket.width+2; height: pocket.height+2
        color: "#55cfca" // engraved lip outside the pocket
        Rectangle {
            id: pocket
            x: 1; y: 1
            width: 520; height: 138
            color: "#ff00ff" // any returning glass/sidewall leak is unmistakable
            Components.MediaCassetteFixedSurround {
                id: mask
                anchors.fill: parent
                leftCover: a.closedCoverReference
                rightCover: b.closedCoverReference
                plastic: a.plastic
            }
            Components.MediaCassetteBay {
                id: a
                x: 4; y: 0
                width: (pocket.width-24)/2; height: pocket.height
                flatPane: true; squarePane: true
                flatPaneWidth: width
                rearEdgeY: 10
                squareCoverSeal: mask.seal
            }
            Components.MediaCassetteBay {
                id: b
                x: a.x+a.width+16; y: a.y
                width: a.width; height: a.height
                flatPane: true; squarePane: true
                flatPaneWidth: width
                rearEdgeY: a.rearEdgeY
                squareCoverSeal: mask.seal
            }
        }
    }
    TestCase {
        name: "CassetteFixedSurroundRaster"
        when: windowShown
        function dark(pixel) {
            return pixel.r < 0.35 && pixel.g < 0.35 && pixel.b < 0.35;
        }
        function pixels(item) {
            // Qt 6.11 software QtTest grabs the window-origin pixels for
            // nested items rather than honoring their scene translation.
            // Capture the full fixture, then map each exact local sample.
            const image = grabImage(fixture);
            return { pixel: (x,y) => {
                const point = item.mapToItem(fixture,x,y);
                return image.pixel(Math.round(point.x),Math.round(point.y));
            }};
        }
        function test_full_footprint_does_not_cover_doors_or_cyan_lip() {
            for (const w of [360,520]) {
                pocket.width=w;
                a.lidOpen=false; b.lidOpen=false;
                tryCompare(a,"lidAngle",0);
                tryCompare(b,"lidAngle",0);
                // Disable just the paint of both physical doors, keeping their
                // actual geometry, to inspect the fixed plastic's precise holes.
                a.opacity=0; b.opacity=0;
                waitForRendering(pocket);
                verify(mask.visible);
                compare(mask.enabled,false);
                const image=pixels(pocket);
                const right=w-1, bottom=pocket.height-1;
                for (const [x,y] of [[0,0],[right,0],[0,bottom],[right,bottom],
                    [0,Math.floor(bottom/2)],[right,Math.floor(bottom/2)],
                    [1,1],[right-1,1],[1,bottom-1],[right-1,bottom-1]]) {
                    verify(dark(image.pixel(x,y)),"unmasked screen at "+x+","+y+" width "+w);
                }
                for (const opening of [mask.leftOpening,mask.rightOpening]) {
                    verify(Qt.colorEqual(image.pixel(Math.floor(opening.x+opening.width/2),
                        Math.floor(opening.y+opening.height/2)),"#ff00ff"),"actual cavity is not painted over");
                }
                const lip=pixels(perimeter);
                verify(Qt.colorEqual(lip.pixel(0,Math.floor(bottom/2)),"#55cfca"));
                verify(Qt.colorEqual(lip.pixel(w+1,Math.floor(bottom/2)),"#55cfca"));
                a.opacity=1; b.opacity=1;
                waitForRendering(pocket);
                const closed=pixels(pocket);
                const openRect=mask.leftOpening;
                mouseClick(a,a.width/2,16,Qt.LeftButton);
                tryCompare(a,"lidAngle",112);
                compare(b.lidAngle,0);
                compare(a.closedPaneDisplay,null);
                compare(mask.leftOpening,openRect);
                const opened=pixels(pocket);
                verify(Qt.colorEqual(closed.pixel(0,Math.floor(bottom/2)),opened.pixel(0,Math.floor(bottom/2))),
                    "fixed plastic cannot follow moving door");
                mouseClick(a,a.width/2,16,Qt.LeftButton);
                tryCompare(a,"lidAngle",0);
                verify(a.closedPaneDisplay !== null);
            }
        }
    }
}
